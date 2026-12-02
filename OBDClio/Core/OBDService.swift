import Foundation

struct ELMConfig {
    var protocolCommand: String = "ATSPA5"
    var headers: Bool = true
    var singleResponse: Bool = true
    var adaptiveTiming: Int = 1
}

struct ConnectionInfo {
    var elmVersion = ""
    var deviceDescription = ""
    var protocolInfo = OBDProtocolInfo(number: 0)
    var protocolDescription = ""
    var ecus: [String] = []
    var primaryECU: String?
}

/// État des moniteurs de diagnostic (PID 01) : témoin MIL, nombre de défauts, tests de préparation.
struct MonitorStatus {
    struct Monitor: Identifiable {
        let id: String
        let name: String
        let available: Bool
        let complete: Bool
    }

    let milOn: Bool
    let dtcCount: Int
    let isDiesel: Bool
    let monitors: [Monitor]

    init?(data: [UInt8]) {
        guard data.count >= 4 else { return nil }
        let a = data[0], b = data[1], c = data[2], d = data[3]
        let diesel = (b & 0x08) != 0
        var list: [Monitor] = []
        let continuous: [(String, String)] = [
            ("misfire", "Ratés d'allumage"),
            ("fuel", "Système d'alimentation"),
            ("components", "Composants (surveillance globale)")
        ]
        for (i, item) in continuous.enumerated() {
            let availableBit = UInt8(1) << UInt8(i)
            let incompleteBit = UInt8(1) << UInt8(i + 4)
            list.append(Monitor(id: item.0, name: item.1,
                                available: (b & availableBit) != 0,
                                complete: (b & incompleteBit) == 0))
        }
        let names: [String] = diesel
            ? ["Catalyseur NMHC", "Traitement des NOx / SCR", "Réservé", "Pression de suralimentation",
               "Réservé", "Capteur de gaz d'échappement", "Filtre à particules", "EGR / distribution variable"]
            : ["Catalyseur", "Catalyseur chauffé", "Système EVAP (vapeurs d'essence)", "Air secondaire",
               "Climatisation (fluide frigorigène)", "Sondes lambda", "Chauffage des sondes lambda", "EGR / distribution variable"]
        for i in 0..<8 {
            if diesel && (i == 2 || i == 4) { continue }
            let bit = UInt8(1) << UInt8(i)
            list.append(Monitor(id: "m\(i)", name: names[i],
                                available: (c & bit) != 0,
                                complete: (d & bit) == 0))
        }
        self.milOn = (a & 0x80) != 0
        self.dtcCount = Int(a & 0x7F)
        self.isDiesel = diesel
        self.monitors = list
    }
}

struct FreezeFrameItem: Identifiable {
    let pid: UInt8
    let data: [UInt8]
    var id: UInt8 { pid }
}

struct FreezeFrame {
    let dtc: String?
    let items: [FreezeFrameItem]
}

struct VehicleInfo {
    var vin: String?
    var calibrationIDs: [String] = []
    var cvns: [String] = []
    var ecuNames: [String] = []
    var supportedMode09: Set<UInt8> = []
}

/// Résultat d'un test embarqué (mode 06), valeurs brutes non mises à l'échelle.
struct Mode06Result: Identifiable {
    let id = UUID()
    let monitorID: UInt8
    let testID: UInt8
    let componentOrUnit: UInt8
    let value: Int
    let minLimit: Int?
    let maxLimit: Int?

    var passed: Bool {
        if let minLimit = minLimit, value < minLimit { return false }
        if let maxLimit = maxLimit, value > maxLimit { return false }
        return true
    }
}

/// Opérations OBD de haut niveau au-dessus de l'ELM327.
@MainActor
final class OBDService {
    let elm: ELM327
    private(set) var config = ELMConfig()
    private(set) var info = ConnectionInfo()
    private(set) var supportedPIDs: Set<UInt8> = []
    private(set) var singleResponseActive = false

    var protocolInfo: OBDProtocolInfo { info.protocolInfo }

    init(elm: ELM327) {
        self.elm = elm
    }

    // MARK: - Initialisation

    func initialize(config: ELMConfig, progress: (String) -> Void) async throws {
        self.config = config
        info = ConnectionInfo()
        supportedPIDs = []
        singleResponseActive = false

        progress("Réinitialisation de l'adaptateur…")
        var reset = try? await elm.send("ATZ", timeout: 5)
        if reset == nil {
            reset = try? await elm.send("ATI", timeout: 3)
        }
        if let line = reset?.lines.first(where: { $0.uppercased().contains("ELM") || $0.uppercased().contains("STN") }) {
            info.elmVersion = line
        }

        // L'écho doit être coupé : si l'adaptateur ne répond pas ici, inutile d'aller plus loin.
        let echo = try await elm.send("ATE0", timeout: 3)
        if echo.status == .unknownCommand { throw OBDError.invalidResponse("ATE0 refusé") }
        _ = try? await elm.send("ATL0", timeout: 2)
        _ = try? await elm.send("ATS1", timeout: 2)
        _ = try? await elm.send(config.headers ? "ATH1" : "ATH0", timeout: 2)
        _ = try? await elm.send("ATAT\(config.adaptiveTiming)", timeout: 2)
        if info.elmVersion.isEmpty, let version = try? await elm.send("ATI", timeout: 2) {
            info.elmVersion = version.lines.first ?? ""
        }
        if let description = try? await elm.send("AT@1", timeout: 2), description.status == nil {
            info.deviceDescription = description.lines.first ?? ""
        }

        progress("Connexion au calculateur…\n\(ProtocolChoice.label(for: config.protocolCommand))\n(jusqu'à 30 s sur la ligne K)")
        let setProtocol = try await elm.send(config.protocolCommand, timeout: 3)
        if setProtocol.status == .unknownCommand {
            _ = try await elm.send("ATSP0", timeout: 3)
        }

        // La première requête déclenche l'initialisation du bus (ligne K : init 5 bauds ou rapide).
        let first = try await elm.send("0100", timeout: 35)
        if let status = first.status, first.lines.isEmpty {
            throw OBDError.elm(status)
        }

        if let dpn = try? await elm.send("ATDPN", timeout: 2), let line = dpn.lines.first,
           let detected = OBDProtocolInfo.fromDPN(line) {
            info.protocolInfo = detected
        }
        if let dp = try? await elm.send("ATDP", timeout: 2), let line = dp.lines.first {
            info.protocolDescription = line
        }

        progress("Lecture des PID supportés…")
        let messages = parse(first)
        var perECU: [String: Set<UInt8>] = [:]
        for message in messages where message.bytes.count >= 6 && message.bytes[0] == 0x41 && message.bytes[1] == 0x00 {
            let pids = OBDDecoding.supportedPIDs(from: Array(message.bytes[2..<6]), base: 0)
            perECU[message.ecu, default: []].formUnion(pids)
        }
        guard !perECU.isEmpty else { throw OBDError.noResponse }

        info.ecus = perECU.keys.sorted()
        info.primaryECU = perECU.max(by: { lhs, rhs in
            if lhs.value.count != rhs.value.count { return lhs.value.count < rhs.value.count }
            return ["7E8", "10", "11", "E8"].contains(rhs.key)
        })?.key

        var supported = Set<UInt8>()
        for (_, pids) in perECU { supported.formUnion(pids) }
        var base: UInt8 = 0x20
        while supported.contains(base) {
            guard let response = try? await elm.send(String(format: "01%02X", base), timeout: 4) else { break }
            let pids = supportedFromResponse(response, mode: 0x01, base: base)
            if pids.isEmpty { break }
            supported.formUnion(pids)
            if base >= 0xE0 { break }
            base += 0x20
        }
        supportedPIDs = supported

        // Optimisation : avec un seul calculateur, demander « 1 réponse » évite d'attendre la fin du délai.
        if config.singleResponse && info.ecus.count == 1 {
            if let test = try? await elm.send("01001", timeout: 4), test.status == nil {
                let ok = parse(test).contains { $0.bytes.count >= 2 && $0.bytes[0] == 0x41 && $0.bytes[1] == 0x00 }
                singleResponseActive = ok
            }
        }
        progress("Connecté")
    }

    /// Réapplique les réglages de l'adaptateur (après usage du terminal).
    func reapplySettings() async {
        _ = try? await elm.send("ATE0", timeout: 2)
        _ = try? await elm.send("ATL0", timeout: 2)
        _ = try? await elm.send("ATS1", timeout: 2)
        _ = try? await elm.send(config.headers ? "ATH1" : "ATH0", timeout: 2)
    }

    // MARK: - Analyse

    func parse(_ response: ELMResponse) -> [ECUMessage] {
        ResponseParser.parse(lines: response.lines, protocolInfo: info.protocolInfo, headers: config.headers)
    }

    private func supportedFromResponse(_ response: ELMResponse, mode: UInt8, base: UInt8) -> Set<UInt8> {
        let offset = mode == 0x02 ? 3 : 2
        var result = Set<UInt8>()
        for message in parse(response)
        where message.bytes.count >= offset + 4 && message.bytes[0] == mode + 0x40 && message.bytes[1] == base {
            result.formUnion(OBDDecoding.supportedPIDs(from: Array(message.bytes[offset..<(offset + 4)]), base: base))
        }
        return result
    }

    /// Données d'une réponse (service, pid), en privilégiant le calculateur principal.
    func extract(_ messages: [ECUMessage], service: UInt8, pid: UInt8, skip: Int = 2) -> [UInt8]? {
        let matching = messages.filter { $0.bytes.count >= skip && $0.bytes[0] == service && $0.bytes[1] == pid }
        let chosen = matching.first(where: { $0.ecu == info.primaryECU }) ?? matching.first
        return chosen.map { Array($0.bytes.dropFirst(skip)) }
    }

    // MARK: - Mode 01

    func readPID(_ pid: UInt8) async throws -> [UInt8]? {
        let command = String(format: "01%02X", pid) + (singleResponseActive ? "1" : "")
        let response = try await elm.send(command, timeout: 3)
        if let status = response.status, response.lines.isEmpty {
            if status == .noData { return nil }
            if status == .unknownCommand && singleResponseActive {
                singleResponseActive = false
                return try await readPID(pid)
            }
            throw OBDError.elm(status)
        }
        return extract(parse(response), service: 0x41, pid: pid)
    }

    func readMonitorStatus() async throws -> MonitorStatus? {
        guard let data = try await readPID(0x01) else { return nil }
        return MonitorStatus(data: data)
    }

    func readBatteryVoltage() async -> Double? {
        guard let response = try? await elm.send("ATRV", timeout: 2), let line = response.lines.first else { return nil }
        let cleaned = line.uppercased()
            .replacingOccurrences(of: "V", with: "")
            .replacingOccurrences(of: ",", with: ".")
            .trimmingCharacters(in: .whitespaces)
        return Double(cleaned)
    }

    // MARK: - Codes défaut (modes 03, 07, 0A, 04)

    /// nil = service non supporté / pas de réponse ; [] = aucun code.
    func readDTCs(service: UInt8) async throws -> [RawDTC]? {
        let response = try await elm.send(String(format: "%02X", service), timeout: 6)
        if let status = response.status, response.lines.isEmpty {
            if status == .noData { return nil }
            throw OBDError.elm(status)
        }
        let messages = parse(response)
        let positive = messages.contains { $0.bytes.first == service + 0x40 }
        if !positive { return nil }
        return OBDDecoding.dtcs(from: messages, responseService: service + 0x40, isCAN: protocolInfo.isCAN)
    }

    func clearDTCs() async throws -> Bool {
        let response = try await elm.send("04", timeout: 10)
        if let status = response.status, response.lines.isEmpty {
            throw OBDError.elm(status)
        }
        return parse(response).contains { $0.bytes.first == 0x44 }
    }

    // MARK: - Mode 02 (arrêt sur image)

    func readFreezeFrame() async -> FreezeFrame? {
        var dtc: String?
        if let response = try? await elm.send("020200", timeout: 4) {
            if let data = extract(parse(response), service: 0x42, pid: 0x02, skip: 3), data.count >= 2,
               data[0] != 0 || data[1] != 0 {
                dtc = OBDDecoding.dtcCode(data[0], data[1])
            }
        }
        let supported = await readSupported(mode: 0x02)
        var items: [FreezeFrameItem] = []
        for pid in supported.sorted() where pid != 0x02 && !PIDCatalog.isSupportMask(pid) {
            guard let response = try? await elm.send(String(format: "02%02X00", pid), timeout: 3) else { continue }
            if let data = extract(parse(response), service: 0x42, pid: pid, skip: 3), !data.isEmpty {
                items.append(FreezeFrameItem(pid: pid, data: data))
            }
        }
        if dtc == nil && items.isEmpty { return nil }
        return FreezeFrame(dtc: dtc, items: items)
    }

    // MARK: - PID supportés (modes 02, 06, 09)

    func readSupported(mode: UInt8) async -> Set<UInt8> {
        var result = Set<UInt8>()
        var base: UInt8 = 0
        while true {
            let command = mode == 0x02 ? String(format: "02%02X00", base) : String(format: "%02X%02X", mode, base)
            guard let response = try? await elm.send(command, timeout: 4) else { break }
            let pids = supportedFromResponse(response, mode: mode, base: base)
            if pids.isEmpty { break }
            result.formUnion(pids)
            if base >= 0xE0 || !result.contains(base + 0x20) { break }
            base += 0x20
        }
        return result
    }

    // MARK: - Mode 09 (identification)

    func readVehicleInfo() async -> VehicleInfo {
        var result = VehicleInfo()
        let supported = await readSupported(mode: 0x09)
        result.supportedMode09 = supported
        if supported.isEmpty { return result }

        if supported.contains(0x02) {
            let payloads = await mode09(0x02)
            result.vin = payloads.map { OBDDecoding.ascii($0) }.first(where: { $0.count >= 11 })
        }
        if supported.contains(0x04) {
            let calibrationPayloads = await mode09(0x04)
            for payload in calibrationPayloads {
                result.calibrationIDs += chunks(payload, size: 16).map { OBDDecoding.ascii($0) }.filter { !$0.isEmpty }
            }
        }
        if supported.contains(0x06) {
            let cvnPayloads = await mode09(0x06)
            for payload in cvnPayloads {
                result.cvns += chunks(payload, size: 4).map { $0.hexString.replacingOccurrences(of: " ", with: "") }
            }
        }
        if supported.contains(0x0A) {
            let namePayloads = await mode09(0x0A)
            for payload in namePayloads {
                result.ecuNames += chunks(payload, size: 20).map { OBDDecoding.ascii($0) }.filter { !$0.isEmpty }
            }
        }
        return result
    }

    private func mode09(_ pid: UInt8) async -> [[UInt8]] {
        guard let response = try? await elm.send(String(format: "09%02X", pid), timeout: 6) else { return [] }
        let payloads = OBDDecoding.mode09Payloads(from: parse(response), pid: pid, isCAN: protocolInfo.isCAN)
        return payloads.keys.sorted().compactMap { payloads[$0] }
    }

    private func chunks(_ bytes: [UInt8], size: Int) -> [[UInt8]] {
        stride(from: 0, to: bytes.count, by: size).map { Array(bytes[$0..<min($0 + size, bytes.count)]) }
    }

    // MARK: - Mode 06 (résultats des tests embarqués)

    func readMode06() async -> [Mode06Result] {
        let supported = await readSupported(mode: 0x06)
        var results: [Mode06Result] = []
        for id in supported.sorted() where !PIDCatalog.isSupportMask(id) {
            guard let response = try? await elm.send(String(format: "06%02X", id), timeout: 4) else { continue }
            for message in parse(response) where message.bytes.first == 0x46 {
                let data = Array(message.bytes.dropFirst())
                if protocolInfo.isCAN {
                    // [MID, TID, UASID, valeur(2), min(2), max(2)] répétés
                    var i = 0
                    while i + 9 <= data.count {
                        let value = Int(data[i + 3]) << 8 | Int(data[i + 4])
                        let minimum = Int(data[i + 5]) << 8 | Int(data[i + 6])
                        let maximum = Int(data[i + 7]) << 8 | Int(data[i + 8])
                        results.append(Mode06Result(monitorID: data[i], testID: data[i + 1], componentOrUnit: data[i + 2],
                                                    value: value, minLimit: minimum, maxLimit: maximum))
                        i += 9
                    }
                } else if data.count >= 6 {
                    // Ligne K : [TID, CID, valeur(2), limite(2)] ; bit 7 du CID : 1 = limite minimale
                    let cid = data[1]
                    let value = Int(data[2]) << 8 | Int(data[3])
                    let limit = Int(data[4]) << 8 | Int(data[5])
                    let isMinimum = (cid & 0x80) != 0
                    results.append(Mode06Result(monitorID: data[0], testID: data[0], componentOrUnit: cid & 0x7F,
                                                value: value, minLimit: isMinimum ? limit : nil, maxLimit: isMinimum ? nil : limit))
                }
            }
        }
        return results
    }
}
