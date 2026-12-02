import Foundation

/// État instantané du véhicule simulé.
struct SimulatedCarState {
    var speed: Double = 0
    var rpm: Double = 780
    var load: Double = 22
    var throttle: Double = 11.4
    var map: Double = 34
    var coolant: Double = 20
    var intakeAir: Double = 22
    var advance: Double = 10
    var o2Upstream: Double = 0.45
    var o2Downstream: Double = 0.68
    var shortTrim: Double = 0
    var longTrim: Double = 3.1
    var fuelStatus: UInt8 = 2
    var voltage: Double = 14.1
}

/// Émulateur d'ELM327 branché sur un calculateur de Clio 2 1.2 16V (ISO 14230-4 KWP2000, ligne K).
/// Sert au mode démo et aux tests automatiques.
final class SimulatedELM {
    private(set) var echo = true
    private(set) var spaces = true
    private(set) var headers = false
    private(set) var protocolSetting = "0"
    private(set) var busInitialized = false
    private(set) var storedDTCs: [UInt16] = [0x0133, 0x0304]
    private(set) var pendingDTCs: [UInt16] = [0x0171]
    private(set) var milOn = true
    private(set) var cleared = false

    let fastMode: Bool
    private let start = Date()

    static let supportedMode01: Set<UInt8> = [0x01, 0x03, 0x04, 0x05, 0x06, 0x07, 0x0B, 0x0C, 0x0D, 0x0E,
                                              0x0F, 0x11, 0x13, 0x14, 0x15, 0x1C, 0x20, 0x21]
    static let supportedFreeze: Set<UInt8> = [0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x0B, 0x0C, 0x0D, 0x0E, 0x0F, 0x11]

    init(fastMode: Bool = false) {
        self.fastMode = fastMode
    }

    var elapsed: TimeInterval { Date().timeIntervalSince(start) }

    // MARK: - Traitement d'une commande

    /// Renvoie le texte émis par l'adaptateur (sans l'invite ">") et le délai de réponse simulé.
    func process(_ rawCommand: String) -> (text: String, delay: TimeInterval) {
        let command = rawCommand.uppercased().replacingOccurrences(of: " ", with: "")
        var output = echo ? rawCommand + "\r" : ""
        if command.isEmpty { return (output + "\r", 0.01) }

        if command.hasPrefix("AT") {
            let result = handleAT(String(command.dropFirst(2)))
            output += result.text + "\r\r"
            return (output, fastMode ? 0 : result.delay)
        }

        guard command.allSatisfy({ $0.isHexDigit }), command.count >= 2 else {
            return (output + "?\r\r", fastMode ? 0 : 0.01)
        }

        var hex = command
        var singleResponse = false
        if hex.count % 2 == 1 {
            singleResponse = hex.removeLast() == "1"
        }
        guard let request = Hex.bytes(from: hex) else { return (output + "?\r\r", 0.01) }

        var delay: TimeInterval = singleResponse ? 0.06 : 0.11
        if !busInitialized {
            let auto = protocolSetting == "0" || protocolSetting.hasPrefix("A")
            let forced = auto ? "5" : protocolSetting
            if forced != "4" && forced != "5" {
                // Pas de réponse sur les autres protocoles : comme une vraie Clio 2.
                let text = forced == "3" ? "BUS INIT: ...ERROR" : "UNABLE TO CONNECT"
                return (output + text + "\r\r", fastMode ? 0 : 3.0)
            }
            busInitialized = true
            output += auto ? "SEARCHING...\r" : "BUS INIT: ...OK\r"
            delay += forced == "4" ? 2.6 : 1.2
        }

        let messages = respond(to: request)
        if messages.isEmpty {
            return (output + "NO DATA\r\r", fastMode ? 0 : delay + 0.1)
        }
        for message in messages {
            output += format(message) + "\r"
        }
        return (output + "\r", fastMode ? 0 : delay)
    }

    private func handleAT(_ cmd: String) -> (text: String, delay: TimeInterval) {
        switch cmd {
        case "Z", "WS":
            echo = true
            spaces = true
            headers = false
            busInitialized = false
            return ("\rELM327 v1.5", 0.5)
        case "D":
            echo = true
            spaces = true
            headers = false
            return ("OK", 0.02)
        case "E0": echo = false; return ("OK", 0.02)
        case "E1": echo = true; return ("OK", 0.02)
        case "S0": spaces = false; return ("OK", 0.02)
        case "S1": spaces = true; return ("OK", 0.02)
        case "H0": headers = false; return ("OK", 0.02)
        case "H1": headers = true; return ("OK", 0.02)
        case "I": return ("ELM327 v1.5", 0.02)
        case "@1": return ("OBDII to RS232 Interpreter (simulateur)", 0.02)
        case "RV":
            return (String(format: "%.1fV", state().voltage), 0.03)
        case "DPN":
            let auto = protocolSetting == "0" || protocolSetting.hasPrefix("A")
            if !busInitialized { return (auto ? "A0" : protocolSetting, 0.02) }
            return (auto ? "A5" : String(protocolSetting.suffix(1)), 0.02)
        case "DP":
            let auto = protocolSetting == "0" || protocolSetting.hasPrefix("A")
            let name = protocolSetting.hasSuffix("4") ? "ISO 14230-4 (KWP 5BAUD)" : "ISO 14230-4 (KWP FAST)"
            return ((auto ? "AUTO, " : "") + name, 0.02)
        default:
            break
        }
        if cmd.hasPrefix("SP") || cmd.hasPrefix("TP") {
            protocolSetting = String(cmd.dropFirst(2))
            if protocolSetting.isEmpty { return ("?", 0.01) }
            busInitialized = false
            return ("OK", 0.02)
        }
        let accepted = ["L0", "L1", "AT0", "AT1", "AT2", "M0", "M1", "CAF0", "CAF1", "PC", "KW0", "KW1", "AL", "NL", "R0", "R1"]
        if accepted.contains(cmd) || cmd.hasPrefix("ST") || cmd.hasPrefix("SH") || cmd.hasPrefix("IB") || cmd.hasPrefix("SW") || cmd.hasPrefix("WM") {
            if cmd == "PC" { busInitialized = false }
            return ("OK", 0.02)
        }
        return ("?", 0.01)
    }

    // MARK: - Réponses du calculateur

    private func respond(to request: [UInt8]) -> [[UInt8]] {
        guard let mode = request.first else { return [] }
        switch mode {
        case 0x01:
            guard request.count >= 2, let data = mode01(request[1]) else { return [] }
            return [[0x41, request[1]] + data]
        case 0x02:
            guard request.count >= 2, let data = mode02(request[1]) else { return [] }
            let frame: UInt8 = request.count >= 3 ? request[2] : 0
            return [[0x42, request[1], frame] + data]
        case 0x03:
            return dtcMessages(service: 0x43, codes: storedDTCs)
        case 0x07:
            return dtcMessages(service: 0x47, codes: pendingDTCs)
        case 0x04:
            storedDTCs = []
            pendingDTCs = []
            milOn = false
            cleared = true
            return [[0x44]]
        default:
            return [] // modes 05, 06, 09, 0A : non gérés par ce calculateur (NO DATA)
        }
    }

    private func dtcMessages(service: UInt8, codes: [UInt16]) -> [[UInt8]] {
        // Ligne K : 3 codes par message, complétés par des zéros.
        if codes.isEmpty { return [[service, 0, 0, 0, 0, 0, 0]] }
        var messages: [[UInt8]] = []
        var index = 0
        while index < codes.count {
            var message: [UInt8] = [service]
            for slot in 0..<3 {
                let code: UInt16 = index + slot < codes.count ? codes[index + slot] : 0
                message.append(UInt8(code >> 8))
                message.append(UInt8(code & 0xFF))
            }
            messages.append(message)
            index += 3
        }
        return messages
    }

    private func bitmask(_ supported: Set<UInt8>, base: UInt8) -> [UInt8] {
        var bytes: [UInt8] = [0, 0, 0, 0]
        for pid in supported where pid > base && Int(pid) <= Int(base) + 32 {
            let offset = Int(pid) - Int(base) - 1
            bytes[offset / 8] |= UInt8(0x80) >> UInt8(offset % 8)
        }
        return bytes
    }

    private func mode01(_ pid: UInt8) -> [UInt8]? {
        let s = state()
        switch pid {
        case 0x00: return bitmask(SimulatedELM.supportedMode01, base: 0x00)
        case 0x20: return bitmask(SimulatedELM.supportedMode01, base: 0x20)
        case 0x01:
            let count = UInt8(storedDTCs.count)
            let a: UInt8 = (milOn ? 0x80 : 0) | count
            let available: UInt8 = 0x61          // catalyseur, sondes lambda, chauffage sondes
            let incomplete: UInt8 = cleared ? 0x61 : 0x00
            return [a, 0x07, available, incomplete]
        case 0x03: return [s.fuelStatus, 0]
        case 0x04: return [byte(s.load * 255 / 100)]
        case 0x05: return [byte(s.coolant + 40)]
        case 0x06: return [byte(s.shortTrim * 128 / 100 + 128)]
        case 0x07: return [byte(s.longTrim * 128 / 100 + 128)]
        case 0x0B: return [byte(s.map)]
        case 0x0C:
            let raw = Int(s.rpm * 4)
            return [UInt8((raw >> 8) & 0xFF), UInt8(raw & 0xFF)]
        case 0x0D: return [byte(s.speed)]
        case 0x0E: return [byte((s.advance + 64) * 2)]
        case 0x0F: return [byte(s.intakeAir + 40)]
        case 0x11: return [byte(s.throttle * 255 / 100)]
        case 0x13: return [0x03]
        case 0x14:
            let trim: UInt8 = s.fuelStatus == 2 ? byte(s.shortTrim * 128 / 100 + 128) : 0xFF
            return [byte(s.o2Upstream / 0.005), trim]
        case 0x15: return [byte(s.o2Downstream / 0.005), 0xFF]
        case 0x1C: return [0x06]
        case 0x21: return milOn ? [0x00, 0x25] : [0x00, 0x00]
        default: return nil
        }
    }

    private func mode02(_ pid: UInt8) -> [UInt8]? {
        guard !cleared else { return nil }
        switch pid {
        case 0x00: return bitmask(SimulatedELM.supportedFreeze, base: 0x00)
        case 0x02: return [0x03, 0x04]
        case 0x03: return [0x02, 0x00]
        case 0x04: return [byte(71 * 255 / 100)]
        case 0x05: return [byte(89 + 40)]
        case 0x06: return [byte(1.6 * 128 / 100 + 128)]
        case 0x07: return [byte(3.1 * 128 / 100 + 128)]
        case 0x0B: return [78]
        case 0x0C:
            let raw = 2450 * 4
            return [UInt8(raw >> 8), UInt8(raw & 0xFF)]
        case 0x0D: return [63]
        case 0x0E: return [byte((12.5 + 64) * 2)]
        case 0x0F: return [byte(28 + 40)]
        case 0x11: return [byte(38 * 255 / 100)]
        default: return nil
        }
    }

    // MARK: - Formatage façon ELM327

    private func format(_ payload: [UInt8]) -> String {
        var bytes = payload
        if headers {
            // En-tête KWP2000 : format (adressage physique + longueur), cible (outil F1), source (calculateur 10)
            var frame: [UInt8] = [0x80 | UInt8(payload.count), 0xF1, 0x10] + payload
            let checksum = frame.reduce(0) { ($0 + Int($1)) & 0xFF }
            frame.append(UInt8(checksum))
            bytes = frame
        }
        let parts = bytes.map { String(format: "%02X", $0) }
        return spaces ? parts.joined(separator: " ") + " " : parts.joined()
    }

    private func byte(_ value: Double) -> UInt8 {
        UInt8(max(0, min(255, value.rounded())))
    }

    // MARK: - Modèle de conduite (cycle de 120 s)

    func state() -> SimulatedCarState {
        let t = elapsed
        var s = SimulatedCarState()
        let cycle = t.truncatingRemainder(dividingBy: 120)
        var accelerating = false
        var decelerating = false

        switch cycle {
        case ..<10:
            s.speed = 0
        case 10..<25:
            s.speed = (cycle - 10) / 15 * 50
            accelerating = true
        case 25..<50:
            s.speed = 50 + sin(t / 3) * 1.5
        case 50..<65:
            s.speed = 50 + (cycle - 50) / 15 * 40
            accelerating = true
        case 65..<95:
            s.speed = 90 + sin(t / 4) * 2
        case 95..<110:
            s.speed = 90 - (cycle - 95) / 15 * 90
            decelerating = true
        default:
            s.speed = 0
        }

        let ratios: [Double] = [125, 70, 48, 37, 30]
        let gear: Int
        switch s.speed {
        case ..<18: gear = 0
        case 18..<32: gear = 1
        case 32..<48: gear = 2
        case 48..<70: gear = 3
        default: gear = 4
        }

        if s.speed < 1 {
            s.rpm = 780 + sin(t * 2.3) * 15
            s.throttle = 11.4
            s.load = 22 + sin(t) * 1.5
            s.map = 34 + sin(t * 1.7)
            s.advance = 10 + sin(t * 3) * 1.5
        } else if accelerating {
            s.rpm = max(1300, s.speed * ratios[gear])
            s.throttle = 44 + sin(t * 2) * 4
            s.load = 74 + sin(t) * 4
            s.map = 86 + sin(t * 1.3) * 3
            s.advance = 17 + sin(t) * 2
        } else if decelerating {
            s.rpm = max(850, s.speed * ratios[gear])
            s.throttle = 11.4
            s.load = 12
            s.map = 22
            s.advance = 22
        } else {
            s.rpm = s.speed * ratios[gear]
            s.throttle = 16 + s.speed * 0.09
            s.load = 30 + s.speed * 0.2
            s.map = 44 + s.speed * 0.17
            s.advance = 30 + sin(t / 2) * 2
        }

        s.coolant = 20 + 70 * (1 - exp(-t / 150))
        s.intakeAir = 22 + 6 * (1 - exp(-t / 300)) + sin(t / 11) * 0.8

        if s.coolant < 45 {
            s.fuelStatus = 1
        } else if decelerating && s.rpm > 1100 {
            s.fuelStatus = 4
        } else {
            s.fuelStatus = 2
        }

        switch s.fuelStatus {
        case 2:
            s.o2Upstream = 0.45 + 0.38 * sin(2 * Double.pi * 1.3 * t)
            s.shortTrim = 2.5 * sin(2 * Double.pi * 0.21 * t)
        case 4:
            s.o2Upstream = 0.04
            s.shortTrim = 0
        default:
            s.o2Upstream = 0.1
            s.shortTrim = 0
        }
        s.o2Downstream = 0.68 + 0.02 * sin(t / 7)
        s.longTrim = 3.1
        s.voltage = s.rpm > 500 ? 14.1 + 0.05 * sin(t) : 12.4
        return s
    }
}
