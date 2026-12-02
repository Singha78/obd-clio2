import Foundation

// Tests du cœur OBD (sans interface). Compilés et exécutés sur le Mac de compilation (GitHub Actions) :
//   swiftc -parse-as-library OBDClio/Core/*.swift Tests/CoreTests.swift -o coretests && ./coretests

@main
struct CoreTests {
    static var passes = 0
    static var failures = 0

    static func check(_ condition: Bool, _ message: String, line: Int = #line) {
        if condition {
            passes += 1
        } else {
            failures += 1
            print("❌ ÉCHEC (ligne \(line)) : \(message)")
        }
    }

    @MainActor
    static func main() async {
        testELMResponse()
        testParser()
        testDecoding()
        testDTC()
        testScheduler()
        await testSimulatorFlow(headers: true)
        await testSimulatorFlow(headers: false)
        print("✅ \(passes) vérifications réussies, \(failures) échec(s)")
        exit(failures == 0 ? 0 : 1)
    }

    // MARK: - Réponses ELM327

    static func testELMResponse() {
        let r1 = ELMResponse(command: "0100", raw: "0100\rSEARCHING...\r41 00 BE 3E B8 11 \r\r")
        check(r1.lines == ["41 00 BE 3E B8 11"], "écho et SEARCHING retirés : \(r1.lines)")
        check(r1.status == nil, "pas d'erreur")
        let r2 = ELMResponse(command: "010C", raw: "NO DATA\r\r")
        check(r2.status == .noData && r2.lines.isEmpty, "NO DATA détecté")
        let r3 = ELMResponse(command: "0100", raw: "BUS INIT: ...ERROR\r\r")
        check(r3.status == .busInitError, "BUS INIT ERROR détecté")
        let r4 = ELMResponse(command: "0100", raw: "BUS INIT: ...OK\r83 F1 11 41 0D 00 D3\r\r")
        check(r4.status == nil && r4.lines.count == 1, "BUS INIT OK ignoré")
        let r5 = ELMResponse(command: "ATXYZ", raw: "?\r\r")
        check(r5.status == .unknownCommand, "commande inconnue")
        check(OBDProtocolInfo.fromDPN("A5")?.number == 5, "ATDPN A5")
        check(OBDProtocolInfo.fromDPN("6")?.number == 6, "ATDPN 6")
        check(OBDProtocolInfo.fromDPN("A0") == nil, "ATDPN A0 = inconnu")
    }

    // MARK: - Analyse des trames

    static func testParser() {
        let kwp = OBDProtocolInfo(number: 5)
        let iso = OBDProtocolInfo(number: 3)
        let can11 = OBDProtocolInfo(number: 6)
        let can29 = OBDProtocolInfo(number: 7)

        var m = ResponseParser.parse(lines: ["84 F1 10 41 0C 1A F8 E4"], protocolInfo: kwp, headers: true)
        check(m.count == 1 && m[0].ecu == "10" && m[0].bytes == [0x41, 0x0C, 0x1A, 0xF8], "KWP avec en-têtes : \(m)")

        m = ResponseParser.parse(lines: ["83 F1 11 41 0D 00 D3"], protocolInfo: kwp, headers: true)
        check(m.count == 1 && m[0].ecu == "11" && m[0].bytes == [0x41, 0x0D, 0x00], "KWP calculateur 11 : \(m)")

        m = ResponseParser.parse(lines: ["48 6B 10 41 0C 1A F8 22"], protocolInfo: iso, headers: true)
        check(m.count == 1 && m[0].bytes == [0x41, 0x0C, 0x1A, 0xF8], "ISO 9141 somme de contrôle retirée : \(m)")

        m = ResponseParser.parse(lines: ["410C1AF8"], protocolInfo: kwp, headers: false)
        check(m.count == 1 && m[0].bytes == [0x41, 0x0C, 0x1A, 0xF8], "sans espaces ni en-têtes")

        m = ResponseParser.parse(lines: ["7E8 06 41 00 BE 3E B8 11"], protocolInfo: can11, headers: true)
        check(m.count == 1 && m[0].ecu == "7E8" && m[0].bytes == [0x41, 0x00, 0xBE, 0x3E, 0xB8, 0x11], "CAN 11 bits")

        m = ResponseParser.parse(lines: ["7E8064100BE3EB811"], protocolInfo: can11, headers: true)
        check(m.count == 1 && m[0].ecu == "7E8" && m[0].bytes.count == 6, "CAN 11 bits sans espaces")

        m = ResponseParser.parse(lines: ["18 DA F1 10 03 41 0D 32"], protocolInfo: can29, headers: true)
        check(m.count == 1 && m[0].ecu == "10" && m[0].bytes == [0x41, 0x0D, 0x32], "CAN 29 bits")

        let vinFrames = ["7E8 10 14 49 02 01 57 50 30", "7E8 21 5A 5A 5A 39 39 5A 54", "7E8 22 53 33 39 32 31 32 34"]
        m = ResponseParser.parse(lines: vinFrames, protocolInfo: can11, headers: true)
        check(m.count == 1 && m[0].bytes.count == 20, "ISO-TP multi-trames : \(m)")
        if let first = m.first {
            check(OBDDecoding.ascii(Array(first.bytes.dropFirst(3))) == "WP0ZZZ99ZTS392124", "VIN CAN")
        }

        let noHeader = ["014", "0: 49 02 01 57 50 30", "1: 5A 5A 5A 39 39 5A 54", "2: 53 33 39 32 31 32 34"]
        m = ResponseParser.parse(lines: noHeader, protocolInfo: can11, headers: false)
        check(m.count == 1 && m[0].bytes.count == 20, "CAN sans en-têtes multi-trames : \(m)")

        let kLineVIN: [ECUMessage] = [
            ECUMessage(ecu: "10", bytes: [0x49, 0x02, 0x02, 0x56, 0x46, 0x31, 0x42]),
            ECUMessage(ecu: "10", bytes: [0x49, 0x02, 0x01, 0x00, 0x00, 0x00, 0x56])
        ]
        let payloads = OBDDecoding.mode09Payloads(from: kLineVIN, pid: 0x02, isCAN: false)
        check(OBDDecoding.ascii(payloads["10"] ?? []) == "VVF1B", "VIN ligne K réordonné")
    }

    // MARK: - Décodage des PID

    static func testDecoding() {
        func value(_ id: String, _ data: [UInt8]) -> Double? { PIDCatalog.byID[id]?.decode(data) }
        check(value("0C", [0x1A, 0xF8]) == 1726, "régime 1726")
        check(value("05", [0x7B]) == 83, "température 83 °C")
        check(value("14V", [0x5A, 0x80]) == 0.45, "sonde O2 0,45 V")
        check(value("14T", [0x5A, 0x80]) == 0, "correction 0 %")
        check(value("14T", [0x5A, 0xFF]) == nil, "sonde non utilisée pour la correction")
        check(value("06", [0x90]) == 12.5, "correction +12,5 %")
        check(value("0E", [0x80]) == 0, "avance 0°")
        check(value("01M", [0x82, 0x07, 0x61, 0x00]) == 1, "MIL allumé")
        check(value("01N", [0x82, 0x07, 0x61, 0x00]) == 2, "2 défauts")
        check(PIDCatalog.byID["03"]?.format(2) == "Boucle fermée (régulation par sonde)", "texte boucle")
        check(PIDCatalog.byID["1C"]?.format(6) == "EOBD (Europe)", "norme EOBD")
        check(PIDCatalog.byID["13"]?.format(3) == "B1S1, B1S2", "sondes présentes")
        check(PIDCatalog.byID.count == PIDCatalog.signals.count, "identifiants uniques")

        let supported = OBDDecoding.supportedPIDs(from: [0xBE, 0x3E, 0xB8, 0x11], base: 0)
        check(supported.contains(0x0C) && supported.contains(0x20) && !supported.contains(0x02), "masque PID supportés")
        check(supported.count == 17, "17 PID dans le masque : \(supported.count)")
        let high = OBDDecoding.supportedPIDs(from: [0xFF, 0xFF, 0xFF, 0xFF], base: 0xE0)
        check(high.count == 31 && high.contains(0xFF), "pas de dépassement après 0xFF")

        let status = MonitorStatus(data: [0x82, 0x07, 0x61, 0x00])
        check(status?.milOn == true && status?.dtcCount == 2 && status?.isDiesel == false, "état des moniteurs")
        check(status?.monitors.first(where: { $0.name == "Catalyseur" })?.available == true, "moniteur catalyseur")

        let rate = FuelEstimator.fuelRateLH(values: ["0C": 2500, "0B": 40, "0F": 27, "0D": 85],
                                             fuel: .petrol, displacementL: 1.149, ve: 0.85)
        check(rate != nil && rate! > 2.5 && rate! < 4, "débit carburant estimé : \(String(describing: rate))")
        let cut = FuelEstimator.fuelRateLH(values: ["0C": 2500, "0B": 22, "03": 4], fuel: .petrol, displacementL: 1.149, ve: 0.85)
        check(cut == 0, "coupure d'injection en décélération")
        check(FuelEstimator.fuelRateLH(values: ["0C": 2000], fuel: .diesel, displacementL: 1.461, ve: 0.9) == nil, "diesel sans débit")

        var trip = TripComputer()
        let t0 = Date()
        trip.update(at: t0, speedKmh: 90, rpm: 2700, fuelRateLH: 5.4)
        trip.update(at: t0.addingTimeInterval(2), speedKmh: 90, rpm: 2700, fuelRateLH: 5.4)
        check(abs(trip.distanceKm - 0.05) < 0.0001, "distance intégrée")
        check(abs(trip.fuelLiters - 0.003) < 0.00001, "carburant intégré")
    }

    // MARK: - Codes défaut

    static func testDTC() {
        check(OBDDecoding.dtcCode(0x01, 0x33) == "P0133", "P0133")
        check(OBDDecoding.dtcCode(0xC1, 0x00) == "U0100", "U0100")
        check(OBDDecoding.dtcCode(0x41, 0x23) == "C0123", "C0123")
        check(OBDDecoding.dtcCode(0x81, 0x23) == "B0123", "B0123")
        check(OBDDecoding.dtcCode(0x13, 0x00) == "P1300", "P1300")
        check(OBDDecoding.dtcCode(0x2A, 0xBC) == "P2ABC", "P2ABC")

        let kLine = [ECUMessage(ecu: "10", bytes: [0x43, 0x01, 0x33, 0x03, 0x04, 0x00, 0x00])]
        check(OBDDecoding.dtcs(from: kLine, responseService: 0x43, isCAN: false).map { $0.code } == ["P0133", "P0304"], "codes ligne K")
        let can = [ECUMessage(ecu: "7E8", bytes: [0x43, 0x02, 0x01, 0x33, 0xC1, 0x00])]
        check(OBDDecoding.dtcs(from: can, responseService: 0x43, isCAN: true).map { $0.code } == ["P0133", "U0100"], "codes CAN")

        check(DTCDatabase.description(for: "P0133").contains("réponse lente"), "P0133 décrit")
        check(DTCDatabase.description(for: "P0133").contains("banc 1 sonde 1"), "P0133 sonde amont")
        check(DTCDatabase.description(for: "P0150").contains("banc 2 sonde 1 – circuit défaillant"), "P0150 : \(DTCDatabase.description(for: "P0150"))")
        check(DTCDatabase.description(for: "P0141").contains("banc 1 sonde 2"), "P0141")
        check(DTCDatabase.description(for: "P0301").contains("cylindre 1"), "P0301")
        check(DTCDatabase.description(for: "P0263").contains("cylindre 1 – contribution"), "P0263")
        check(DTCDatabase.description(for: "P0352").contains("Bobine d'allumage B (cylindre 2)"), "P0352")
        check(DTCDatabase.description(for: "P0420").contains("catalyseur"), "P0420")
        check(DTCDatabase.description(for: "P0171").contains("pauvre"), "P0171")
        check(DTCDatabase.description(for: "P1234").contains("constructeur"), "P1234 constructeur")
        check(DTCDatabase.description(for: "U0100").contains("calculateur moteur"), "U0100")
        check(DTCDatabase.table.count > 800, "table complète : \(DTCDatabase.table.count)")
        check(DTCDatabase.clioTip(for: "P0302") != nil, "piste Clio pour P0302")
    }

    // MARK: - Ordonnanceur

    static func testScheduler() {
        var scheduler = PollScheduler()
        let periods: [UInt8: Int] = [0x0C: 1, 0x05: 10, 0x1C: 0, 0x99: -1]
        check(scheduler.next(periods: periods) == 0x1C, "PID unique lu en premier")
        var counts: [UInt8: Int] = [:]
        for _ in 0..<220 {
            if let pid = scheduler.next(periods: periods) { counts[pid, default: 0] += 1 }
        }
        check(counts[0x1C] == nil, "PID unique lu une seule fois")
        check(counts[0x99] == nil, "PID désactivé jamais lu")
        let fast = counts[0x0C] ?? 0
        let slow = counts[0x05] ?? 0
        check(slow >= 10 && fast > slow * 6, "répartition rapide/lent : \(fast)/\(slow)")
    }

    // MARK: - Scénario complet avec le simulateur

    @MainActor
    static func testSimulatorFlow(headers: Bool) async {
        let label = headers ? "[en-têtes]" : "[sans en-têtes]"
        let transport = DemoTransport(fastMode: true)
        let elm = ELM327(transport: transport)
        elm.start()
        var waited = 0
        while !elm.isOpen && waited < 200 {
            try? await Task.sleep(nanoseconds: 10_000_000)
            waited += 1
        }
        check(elm.isOpen, "\(label) le simulateur doit se connecter")

        let service = OBDService(elm: elm)
        var config = ELMConfig()
        config.headers = headers
        do {
            try await service.initialize(config: config, progress: { _ in })
            check(service.protocolInfo.number == 5, "\(label) protocole KWP rapide : \(service.protocolInfo.number)")
            check(service.supportedPIDs.contains(0x0C), "\(label) PID 0C supporté")
            check(service.supportedPIDs.contains(0x21), "\(label) PID 21 supporté (2e plage)")
            if headers {
                check(service.info.ecus == ["10"], "\(label) calculateur 10 : \(service.info.ecus)")
            }
            check(service.singleResponseActive, "\(label) optimisation « 1 réponse »")

            let rpmData = try await service.readPID(0x0C)
            let rpm = rpmData.flatMap { PIDCatalog.byID["0C"]?.decode($0) }
            check(rpm != nil && rpm! > 600 && rpm! < 4000, "\(label) régime plausible : \(String(describing: rpm))")

            let stored = try await service.readDTCs(service: 0x03) ?? []
            check(stored.map { $0.code } == ["P0133", "P0304"], "\(label) codes mémorisés : \(stored)")
            let pending = try await service.readDTCs(service: 0x07) ?? []
            check(pending.map { $0.code } == ["P0171"], "\(label) codes en attente : \(pending)")
            let permanent = try await service.readDTCs(service: 0x0A)
            check(permanent == nil, "\(label) mode 0A non supporté")

            let monitor = try await service.readMonitorStatus()
            check(monitor?.milOn == true && monitor?.dtcCount == 2, "\(label) MIL + 2 codes")

            let frame = await service.readFreezeFrame()
            check(frame?.dtc == "P0304", "\(label) arrêt sur image : \(String(describing: frame?.dtc))")
            check(frame?.items.contains(where: { $0.pid == 0x0C }) == true, "\(label) arrêt sur image avec régime")

            let vehicle = await service.readVehicleInfo()
            check(vehicle.vin == nil && vehicle.supportedMode09.isEmpty, "\(label) pas de mode 09")

            let voltage = await service.readBatteryVoltage()
            check(voltage != nil && voltage! > 12, "\(label) tension batterie : \(String(describing: voltage))")

            let cleared = try await service.clearDTCs()
            check(cleared, "\(label) effacement accepté")
            let after = try await service.readDTCs(service: 0x03)
            check(after?.isEmpty == true, "\(label) plus de codes après effacement")
        } catch {
            check(false, "\(label) scénario simulateur : \(error)")
        }
        elm.stop()
        check(!elm.isOpen, "\(label) déconnexion")
    }
}
