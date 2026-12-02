import Foundation

enum SignalCategory: String, CaseIterable, Identifiable {
    case engine = "Moteur"
    case vehicle = "Véhicule"
    case air = "Admission / air"
    case fuel = "Carburant / mélange"
    case lambda = "Sondes lambda"
    case temperature = "Températures"
    case emissions = "Dépollution"
    case diagnostic = "Diagnostic"
    case computed = "Valeurs calculées"

    var id: String { rawValue }
}

/// Une grandeur affichable / enregistrable (un PID peut en contenir plusieurs).
struct SignalDef: Identifiable {
    let id: String
    let pid: UInt8?
    let name: String
    let shortName: String
    let unit: String
    let minValue: Double
    let maxValue: Double
    let decimals: Int
    let category: SignalCategory
    let decode: ([UInt8]) -> Double?
    var formatter: ((Double) -> String)?

    func format(_ value: Double) -> String {
        if let formatter = formatter { return formatter(value) }
        return SignalDef.number(value, decimals: decimals)
    }

    var isEnumerated: Bool { formatter != nil }

    static func number(_ value: Double, decimals: Int) -> String {
        guard value.isFinite else { return "—" }
        return String(format: "%.\(decimals)f", value).replacingOccurrences(of: ".", with: ",")
    }

    /// Nom de colonne CSV : "Régime moteur (tr/min)".
    var columnTitle: String {
        let base = name.replacingOccurrences(of: ";", with: " ").replacingOccurrences(of: ",", with: " ")
        return unit.isEmpty ? base : "\(base) (\(unit))"
    }
}

struct LiveValue: Equatable {
    var value: Double
    var date: Date
}

// MARK: - Lecture d'octets (fonctions libres : utilisables dans les closures sans `self`)

fileprivate func b(_ d: [UInt8], _ i: Int) -> Double? { i < d.count ? Double(d[i]) : nil }
fileprivate func w(_ d: [UInt8], _ i: Int) -> Double? {
    i + 1 < d.count ? Double(Int(d[i]) << 8 | Int(d[i + 1])) : nil
}
fileprivate func sw(_ d: [UInt8], _ i: Int) -> Double? {
    guard i + 1 < d.count else { return nil }
    let raw = UInt16(d[i]) << 8 | UInt16(d[i + 1])
    return Double(Int16(bitPattern: raw))
}
fileprivate func percent(_ d: [UInt8], _ i: Int = 0) -> Double? { b(d, i).map { $0 * 100 / 255 } }
fileprivate func trim(_ d: [UInt8], _ i: Int = 0) -> Double? { b(d, i).map { ($0 - 128) * 100 / 128 } }
fileprivate func temp(_ d: [UInt8], _ i: Int = 0) -> Double? { b(d, i).map { $0 - 40 } }
fileprivate func torque(_ d: [UInt8]) -> Double? { b(d, 0).map { $0 - 125 } }

// MARK: - Catalogue des PID du mode 01 (SAE J1979 / ISO 15031-5)

enum PIDCatalog {

    static let signals: [SignalDef] = buildSignals()
    static let byID: [String: SignalDef] = {
        var dict: [String: SignalDef] = [:]
        for s in signals { dict[s.id] = s }
        return dict
    }()
    static let byPID: [UInt8: [SignalDef]] = {
        var dict: [UInt8: [SignalDef]] = [:]
        for s in signals {
            if let pid = s.pid { dict[pid, default: []].append(s) }
        }
        return dict
    }()

    static func signals(for pid: UInt8) -> [SignalDef] { byPID[pid] ?? [] }

    static let o2Locations = ["B1S1", "B1S2", "B1S3", "B1S4", "B2S1", "B2S2", "B2S3", "B2S4"]

    static func o2Label(_ index: Int) -> String {
        let loc = o2Locations[index]
        if index == 0 { return "\(loc) (amont)" }
        if index == 1 { return "\(loc) (aval)" }
        return loc
    }

    /// PID dont la valeur ne change pas : lus une seule fois.
    static let staticPIDs: Set<UInt8> = [0x13, 0x1C, 0x1D, 0x1E, 0x4F, 0x50, 0x51, 0x5F, 0x63, 0x65]

    /// PID « masque » (liste des PID supportés), jamais interrogés en boucle.
    static func isSupportMask(_ pid: UInt8) -> Bool { pid % 0x20 == 0 }

    /// Période d'interrogation par défaut : 1 = rapide, 3 = normale, 10 = lente, 0 = une seule fois.
    static func defaultPeriod(for pid: UInt8) -> Int {
        if staticPIDs.contains(pid) { return 0 }
        switch pid {
        case 0x04, 0x0B, 0x0C, 0x0D, 0x10, 0x11, 0x5E:
            return 1
        case 0x03, 0x06, 0x07, 0x0E, 0x14, 0x15, 0x22, 0x23, 0x24...0x2C, 0x34...0x3B, 0x44, 0x45, 0x49, 0x4A, 0x4C, 0x59, 0x5A, 0x61, 0x62:
            return 3
        default:
            return 10
        }
    }

    // MARK: Construction

    private static func buildSignals() -> [SignalDef] {
        var list: [SignalDef] = []

        func add(_ id: String, _ pid: UInt8?, _ name: String, _ short: String, _ unit: String,
                 _ minV: Double, _ maxV: Double, _ dec: Int, _ cat: SignalCategory,
                 _ decode: @escaping ([UInt8]) -> Double?, formatter: ((Double) -> String)? = nil) {
            list.append(SignalDef(id: id, pid: pid, name: name, shortName: short, unit: unit,
                                  minValue: minV, maxValue: maxV, decimals: dec, category: cat,
                                  decode: decode, formatter: formatter))
        }

        // 0x01 – état des moniteurs
        add("01M", 0x01, "Témoin moteur (MIL)", "Témoin MIL", "", 0, 1, 0, .diagnostic,
            { d in b(d, 0).map { (UInt8($0) & 0x80) != 0 ? 1 : 0 } },
            formatter: { $0 >= 1 ? "Allumé" : "Éteint" })
        add("01N", 0x01, "Nombre de codes défaut mémorisés", "Nb défauts", "", 0, 20, 0, .diagnostic,
            { d in b(d, 0).map { Double(UInt8($0) & 0x7F) } })
        add("03", 0x03, "État du système carburant", "Boucle", "", 0, 16, 0, .fuel,
            { d in b(d, 0) }, formatter: { PIDCatalog.fuelSystemText($0) })
        add("04", 0x04, "Charge moteur calculée", "Charge", "%", 0, 100, 0, .engine, { d in percent(d) })
        add("05", 0x05, "Température du liquide de refroidissement", "T° eau", "°C", -40, 130, 0, .temperature, { d in temp(d) })
        add("06", 0x06, "Correction carburant court terme (banc 1)", "Corr. CT B1", "%", -25, 25, 1, .fuel, { d in trim(d) })
        add("07", 0x07, "Correction carburant long terme (banc 1)", "Corr. LT B1", "%", -25, 25, 1, .fuel, { d in trim(d) })
        add("08", 0x08, "Correction carburant court terme (banc 2)", "Corr. CT B2", "%", -25, 25, 1, .fuel, { d in trim(d) })
        add("09", 0x09, "Correction carburant long terme (banc 2)", "Corr. LT B2", "%", -25, 25, 1, .fuel, { d in trim(d) })
        add("0A", 0x0A, "Pression carburant (relative)", "P. carburant", "kPa", 0, 765, 0, .fuel, { d in b(d, 0).map { $0 * 3 } })
        add("0B", 0x0B, "Pression absolue du collecteur d'admission (MAP)", "MAP", "kPa", 0, 200, 0, .air, { d in b(d, 0) })
        add("0C", 0x0C, "Régime moteur", "Régime", "tr/min", 0, 7000, 0, .engine, { d in w(d, 0).map { $0 / 4 } })
        add("0D", 0x0D, "Vitesse du véhicule", "Vitesse", "km/h", 0, 200, 0, .vehicle, { d in b(d, 0) })
        add("0E", 0x0E, "Avance à l'allumage", "Avance", "°", -10, 50, 1, .engine, { d in b(d, 0).map { $0 / 2 - 64 } })
        add("0F", 0x0F, "Température de l'air d'admission", "T° air adm.", "°C", -20, 80, 0, .temperature, { d in temp(d) })
        add("10", 0x10, "Débit d'air (débitmètre MAF)", "Débit d'air", "g/s", 0, 150, 1, .air, { d in w(d, 0).map { $0 / 100 } })
        add("11", 0x11, "Position du papillon (absolue)", "Papillon", "%", 0, 100, 1, .engine, { d in percent(d) })
        add("12", 0x12, "État de l'air secondaire commandé", "Air second.", "", 0, 8, 0, .emissions,
            { d in b(d, 0) }, formatter: { PIDCatalog.secondaryAirText($0) })
        add("13", 0x13, "Sondes O2 présentes (2 bancs)", "Sondes O2", "", 0, 255, 0, .lambda,
            { d in b(d, 0) }, formatter: { PIDCatalog.o2PresentText($0, fourBanks: false) })

        for n in 0..<8 {
            let pid = UInt8(0x14 + n)
            let hex = String(format: "%02X", pid)
            let label = o2Label(n)
            add("\(hex)V", pid, "Sonde O2 \(label) – tension", "O2 \(o2Locations[n])", "V", 0, 1.1, 3, .lambda,
                { d in b(d, 0).map { $0 / 200 } })
            add("\(hex)T", pid, "Sonde O2 \(label) – correction court terme", "Corr. \(o2Locations[n])", "%", -25, 25, 1, .lambda,
                { d in
                    guard d.count > 1, d[1] != 0xFF else { return nil }
                    return (Double(d[1]) - 128) * 100 / 128
                })
        }

        add("1C", 0x1C, "Norme OBD du véhicule", "Norme OBD", "", 0, 255, 0, .diagnostic,
            { d in b(d, 0) }, formatter: { PIDCatalog.obdStandardText($0) })
        add("1D", 0x1D, "Sondes O2 présentes (4 bancs)", "Sondes O2", "", 0, 255, 0, .lambda,
            { d in b(d, 0) }, formatter: { PIDCatalog.o2PresentText($0, fourBanks: true) })
        add("1E", 0x1E, "Prise de force (PTO)", "PTO", "", 0, 1, 0, .vehicle,
            { d in b(d, 0).map { Double(UInt8($0) & 0x01) } }, formatter: { $0 >= 1 ? "Active" : "Inactive" })
        add("1F", 0x1F, "Temps depuis le démarrage du moteur", "Durée moteur", "s", 0, 7200, 0, .engine, { d in w(d, 0) })
        add("21", 0x21, "Distance parcourue avec le témoin MIL allumé", "Dist. MIL", "km", 0, 1000, 0, .diagnostic, { d in w(d, 0) })
        add("22", 0x22, "Pression de rampe (relative à la dépression)", "P. rampe rel.", "kPa", 0, 5177, 1, .fuel,
            { d in w(d, 0).map { $0 * 0.079 } })
        add("23", 0x23, "Pression de rampe carburant (diesel / injection directe)", "P. rampe", "bar", 0, 2000, 0, .fuel,
            { d in w(d, 0).map { $0 / 10 } })

        for n in 0..<8 {
            let pid = UInt8(0x24 + n)
            let hex = String(format: "%02X", pid)
            let label = o2Label(n)
            add("\(hex)L", pid, "Sonde O2 large bande \(label) – lambda", "λ \(o2Locations[n])", "λ", 0.5, 1.5, 3, .lambda,
                { d in w(d, 0).map { $0 * 2 / 65536 } })
            add("\(hex)V", pid, "Sonde O2 large bande \(label) – tension", "U \(o2Locations[n])", "V", 0, 8, 3, .lambda,
                { d in w(d, 2).map { $0 * 8 / 65536 } })
        }

        add("2C", 0x2C, "Taux d'EGR commandé", "EGR cmd", "%", 0, 100, 0, .emissions, { d in percent(d) })
        add("2D", 0x2D, "Erreur EGR", "Erreur EGR", "%", -100, 100, 1, .emissions, { d in trim(d) })
        add("2E", 0x2E, "Purge canister commandée", "Purge", "%", 0, 100, 0, .emissions, { d in percent(d) })
        add("2F", 0x2F, "Niveau de carburant", "Niveau", "%", 0, 100, 0, .fuel, { d in percent(d) })
        add("30", 0x30, "Montées en température depuis l'effacement des codes", "Chauffes", "", 0, 255, 0, .diagnostic, { d in b(d, 0) })
        add("31", 0x31, "Distance depuis l'effacement des codes", "Dist. effac.", "km", 0, 5000, 0, .diagnostic, { d in w(d, 0) })
        add("32", 0x32, "Pression des vapeurs de carburant (EVAP)", "P. EVAP", "Pa", -8192, 8192, 1, .emissions,
            { d in sw(d, 0).map { $0 / 4 } })
        add("33", 0x33, "Pression atmosphérique", "P. atmo", "kPa", 70, 110, 0, .air, { d in b(d, 0) })

        for n in 0..<8 {
            let pid = UInt8(0x34 + n)
            let hex = String(format: "%02X", pid)
            let label = o2Label(n)
            add("\(hex)L", pid, "Sonde O2 large bande \(label) – lambda (courant)", "λ \(o2Locations[n])", "λ", 0.5, 1.5, 3, .lambda,
                { d in w(d, 0).map { $0 * 2 / 65536 } })
            add("\(hex)I", pid, "Sonde O2 large bande \(label) – courant", "I \(o2Locations[n])", "mA", -5, 5, 2, .lambda,
                { d in w(d, 2).map { $0 / 256 - 128 } })
        }

        let catNames: [(UInt8, String)] = [(0x3C, "B1S1"), (0x3D, "B2S1"), (0x3E, "B1S2"), (0x3F, "B2S2")]
        for (pid, loc) in catNames {
            add(String(format: "%02X", pid), pid, "Température du catalyseur \(loc)", "T° cata \(loc)", "°C", 0, 1000, 0, .temperature,
                { d in w(d, 0).map { $0 / 10 - 40 } })
        }

        add("42", 0x42, "Tension d'alimentation du calculateur", "Tension ECU", "V", 10, 16, 2, .vehicle, { d in w(d, 0).map { $0 / 1000 } })
        add("43", 0x43, "Charge absolue", "Charge abs.", "%", 0, 100, 0, .engine, { d in w(d, 0).map { $0 * 100 / 255 } })
        add("44", 0x44, "Richesse commandée (lambda)", "λ commandé", "λ", 0.5, 1.5, 3, .fuel, { d in w(d, 0).map { $0 * 2 / 65536 } })
        add("45", 0x45, "Position relative du papillon", "Papillon rel.", "%", 0, 100, 1, .engine, { d in percent(d) })
        add("46", 0x46, "Température ambiante", "T° extérieure", "°C", -20, 50, 0, .temperature, { d in temp(d) })
        add("47", 0x47, "Position absolue du papillon B", "Papillon B", "%", 0, 100, 1, .engine, { d in percent(d) })
        add("48", 0x48, "Position absolue du papillon C", "Papillon C", "%", 0, 100, 1, .engine, { d in percent(d) })
        add("49", 0x49, "Position de la pédale d'accélérateur D", "Pédale D", "%", 0, 100, 1, .engine, { d in percent(d) })
        add("4A", 0x4A, "Position de la pédale d'accélérateur E", "Pédale E", "%", 0, 100, 1, .engine, { d in percent(d) })
        add("4B", 0x4B, "Position de la pédale d'accélérateur F", "Pédale F", "%", 0, 100, 1, .engine, { d in percent(d) })
        add("4C", 0x4C, "Commande de l'actionneur de papillon", "Cmd papillon", "%", 0, 100, 1, .engine, { d in percent(d) })
        add("4D", 0x4D, "Temps de fonctionnement avec MIL allumé", "Durée MIL", "min", 0, 6000, 0, .diagnostic, { d in w(d, 0) })
        add("4E", 0x4E, "Temps depuis l'effacement des codes", "Durée effac.", "min", 0, 6000, 0, .diagnostic, { d in w(d, 0) })
        add("4FL", 0x4F, "Valeur max. du rapport air/carburant (lambda)", "λ max", "λ", 0, 255, 0, .diagnostic, { d in b(d, 0) })
        add("4FV", 0x4F, "Valeur max. de tension de sonde O2", "U O2 max", "V", 0, 255, 0, .diagnostic, { d in b(d, 1) })
        add("4FI", 0x4F, "Valeur max. de courant de sonde O2", "I O2 max", "mA", 0, 255, 0, .diagnostic, { d in b(d, 2) })
        add("4FM", 0x4F, "Valeur max. de pression collecteur", "MAP max", "kPa", 0, 2550, 0, .diagnostic, { d in b(d, 3).map { $0 * 10 } })
        add("50", 0x50, "Débit d'air maximal du débitmètre", "MAF max", "g/s", 0, 2550, 0, .diagnostic, { d in b(d, 0).map { $0 * 10 } })
        add("51", 0x51, "Type de carburant", "Carburant", "", 0, 30, 0, .vehicle, { d in b(d, 0) }, formatter: { PIDCatalog.fuelTypeText($0) })
        add("52", 0x52, "Taux d'éthanol dans le carburant", "Éthanol", "%", 0, 100, 0, .fuel, { d in percent(d) })
        add("53", 0x53, "Pression absolue des vapeurs EVAP", "P. EVAP abs.", "kPa", 0, 330, 2, .emissions, { d in w(d, 0).map { $0 / 200 } })
        add("54", 0x54, "Pression des vapeurs EVAP (grande plage)", "P. EVAP", "Pa", -32768, 32767, 0, .emissions, { d in sw(d, 0) })

        let secondary: [(UInt8, String, String)] = [
            (0x55, "court terme", "1"), (0x56, "long terme", "1"),
            (0x57, "court terme", "2"), (0x58, "long terme", "2")
        ]
        for (pid, kind, bank) in secondary {
            let hex = String(format: "%02X", pid)
            let otherBank = bank == "1" ? "3" : "4"
            add("\(hex)A", pid, "Correction sonde secondaire \(kind) (banc \(bank))", "Corr. sec. B\(bank)", "%", -25, 25, 1, .lambda,
                { d in trim(d, 0) })
            add("\(hex)B", pid, "Correction sonde secondaire \(kind) (banc \(otherBank))", "Corr. sec. B\(otherBank)", "%", -25, 25, 1, .lambda,
                { d in trim(d, 1) })
        }

        add("59", 0x59, "Pression absolue de rampe carburant", "P. rampe abs.", "bar", 0, 2000, 0, .fuel, { d in w(d, 0).map { $0 / 10 } })
        add("5A", 0x5A, "Position relative de la pédale d'accélérateur", "Pédale rel.", "%", 0, 100, 1, .engine, { d in percent(d) })
        add("5B", 0x5B, "Durée de vie restante batterie hybride", "Batt. hybride", "%", 0, 100, 0, .vehicle, { d in percent(d) })
        add("5C", 0x5C, "Température de l'huile moteur", "T° huile", "°C", -40, 150, 0, .temperature, { d in temp(d) })
        add("5D", 0x5D, "Calage de l'injection", "Calage inj.", "°", -210, 302, 2, .fuel, { d in w(d, 0).map { $0 / 128 - 210 } })
        add("5E", 0x5E, "Débit de carburant du moteur", "Débit carburant", "L/h", 0, 30, 2, .fuel, { d in w(d, 0).map { $0 / 20 } })
        add("61", 0x61, "Couple demandé par le conducteur", "Couple demandé", "%", -125, 130, 0, .engine, { d in torque(d) })
        add("62", 0x62, "Couple moteur réel", "Couple réel", "%", -125, 130, 0, .engine, { d in torque(d) })
        add("63", 0x63, "Couple de référence du moteur", "Couple réf.", "N·m", 0, 1000, 0, .engine, { d in w(d, 0) })
        add("8E", 0x8E, "Couple de frottement du moteur", "Couple frott.", "%", -125, 130, 0, .engine, { d in torque(d) })
        add("A2", 0xA2, "Débit de carburant par cylindre", "Carburant/cyl.", "mg/coup", 0, 100, 1, .fuel, { d in w(d, 0).map { $0 / 32 } })
        add("A6", 0xA6, "Kilométrage (odomètre)", "Odomètre", "km", 0, 999_999, 1, .vehicle,
            { d in
                guard d.count >= 4 else { return nil }
                let raw = UInt32(d[0]) << 24 | UInt32(d[1]) << 16 | UInt32(d[2]) << 8 | UInt32(d[3])
                return Double(raw) / 10
            })

        // Valeurs calculées par l'application (pas de PID)
        add(Computed.battery, nil, "Tension batterie (prise OBD)", "Batterie", "V", 10, 16, 1, .vehicle, { _ in nil })
        add(Computed.fuelRate, nil, "Consommation instantanée (débit)", "Conso", "L/h", 0, 30, 2, .computed, { _ in nil })
        add(Computed.fuelPer100, nil, "Consommation instantanée", "Conso", "L/100", 0, 30, 1, .computed, { _ in nil })
        add(Computed.boost, nil, "Pression de suralimentation (MAP − pression atmosphérique)", "Turbo", "bar", -1, 1.5, 2, .computed, { _ in nil })
        add(Computed.tripDistance, nil, "Distance depuis la connexion", "Distance", "km", 0, 1000, 1, .computed, { _ in nil })
        add(Computed.tripAverage, nil, "Consommation moyenne depuis la connexion", "Conso moy.", "L/100", 0, 30, 1, .computed, { _ in nil })
        add(Computed.power, nil, "Puissance estimée (couple × régime)", "Puissance", "ch", 0, 250, 0, .computed, { _ in nil })

        return list
    }

    // MARK: Noms des PID non décodés

    static func pidName(_ pid: UInt8) -> String {
        if let first = byPID[pid]?.first {
            if byPID[pid]?.count == 1 { return first.name }
        }
        switch pid {
        case 0x00, 0x20, 0x40, 0x60, 0x80, 0xA0, 0xC0, 0xE0:
            return String(format: "PID supportés [%02lX-%02lX]", Int(pid) + 1, Int(pid) + 0x20)
        case 0x01: return "État des moniteurs depuis l'effacement des codes"
        case 0x02: return "Code ayant déclenché l'arrêt sur image"
        case 0x14...0x1B: return "Sonde O2 \(o2Locations[Int(pid) - 0x14])"
        case 0x24...0x2B: return "Sonde O2 large bande \(o2Locations[Int(pid) - 0x24])"
        case 0x34...0x3B: return "Sonde O2 large bande (courant) \(o2Locations[Int(pid) - 0x34])"
        case 0x41: return "État des moniteurs (cycle en cours)"
        case 0x4F: return "Valeurs maximales (lambda, tension, courant, MAP)"
        case 0x55...0x58: return "Correction sonde O2 secondaire"
        case 0x5F: return "Exigences d'émissions du véhicule"
        case 0x64: return "Données de couple moteur"
        case 0x65: return "Entrées / sorties auxiliaires"
        case 0x66: return "Débitmètre d'air (capteurs A/B)"
        case 0x67: return "Température liquide de refroidissement (capteurs)"
        case 0x68: return "Température d'air d'admission (capteurs)"
        case 0x69: return "EGR réelle / commandée / erreur"
        case 0x6A: return "Débit d'air diesel commandé"
        case 0x6B: return "Température EGR"
        case 0x6C: return "Commande du papillon et position relative"
        case 0x6D: return "Système de pression carburant"
        case 0x6E: return "Système de pression d'injection"
        case 0x6F: return "Pression d'entrée du compresseur (turbo)"
        case 0x70: return "Régulation de pression de suralimentation"
        case 0x71: return "Turbo à géométrie variable (VGT)"
        case 0x72: return "Commande de wastegate"
        case 0x73: return "Pression d'échappement"
        case 0x74: return "Régime du turbo"
        case 0x75, 0x76: return "Températures du turbo"
        case 0x77: return "Température d'air de suralimentation"
        case 0x78: return "Températures des gaz d'échappement (banc 1)"
        case 0x79: return "Températures des gaz d'échappement (banc 2)"
        case 0x7A, 0x7B: return "Filtre à particules – pression différentielle"
        case 0x7C: return "Filtre à particules – température"
        case 0x7D: return "Zone NTE NOx"
        case 0x7E: return "Zone NTE particules"
        case 0x7F: return "Temps de fonctionnement du moteur"
        case 0x83: return "Capteur NOx"
        case 0x84: return "Température de surface du collecteur"
        case 0x85: return "Système de réactif NOx (AdBlue)"
        case 0x86: return "Capteur de particules"
        case 0x87: return "Pression absolue du collecteur (capteurs)"
        case 0x9D: return "Débit de carburant du moteur"
        case 0x9E: return "Débit des gaz d'échappement"
        case 0xA4: return "Rapport de boîte engagé"
        default: return String(format: "PID 0x%02X", pid)
        }
    }

    // MARK: Textes des valeurs énumérées

    static func fuelSystemText(_ v: Double) -> String {
        switch Int(v) {
        case 0: return "Moteur arrêté"
        case 1: return "Boucle ouverte (moteur froid)"
        case 2: return "Boucle fermée (régulation par sonde)"
        case 4: return "Boucle ouverte (pleine charge ou coupure en décélération)"
        case 8: return "Boucle ouverte (défaut du système)"
        case 16: return "Boucle fermée avec défaut de sonde"
        default: return "Code \(Int(v))"
        }
    }

    static func secondaryAirText(_ v: Double) -> String {
        switch Int(v) {
        case 1: return "En amont du catalyseur"
        case 2: return "En aval du catalyseur"
        case 4: return "Vers l'atmosphère / arrêt"
        case 8: return "Pompe activée pour diagnostic"
        default: return "Code \(Int(v))"
        }
    }

    static func o2PresentText(_ v: Double, fourBanks: Bool) -> String {
        let mask = Int(v)
        let names: [String] = fourBanks
            ? ["B1S1", "B1S2", "B2S1", "B2S2", "B3S1", "B3S2", "B4S1", "B4S2"]
            : ["B1S1", "B1S2", "B1S3", "B1S4", "B2S1", "B2S2", "B2S3", "B2S4"]
        var present: [String] = []
        for bit in 0..<8 where mask & (1 << bit) != 0 { present.append(names[bit]) }
        return present.isEmpty ? "Aucune" : present.joined(separator: ", ")
    }

    static func obdStandardText(_ v: Double) -> String {
        let table: [Int: String] = [
            1: "OBD-II (Californie, CARB)", 2: "OBD (EPA fédéral)", 3: "OBD et OBD-II", 4: "OBD-I",
            5: "Non conforme OBD", 6: "EOBD (Europe)", 7: "EOBD et OBD-II", 8: "EOBD et OBD",
            9: "EOBD, OBD et OBD-II", 10: "JOBD (Japon)", 11: "JOBD et OBD-II", 12: "JOBD et EOBD",
            13: "JOBD, EOBD et OBD-II", 17: "EMD", 18: "EMD+", 19: "HD OBD-C", 20: "HD OBD",
            21: "WWH OBD", 23: "HD EOBD-I", 24: "HD EOBD-I N", 25: "HD EOBD-II", 26: "HD EOBD-II N",
            28: "OBDBr-1 (Brésil)", 29: "OBDBr-2 (Brésil)", 30: "KOBD (Corée)", 31: "IOBD I (Inde)",
            32: "IOBD II (Inde)", 33: "HD EOBD-IV"
        ]
        return table[Int(v)] ?? "Code \(Int(v))"
    }

    static func fuelTypeText(_ v: Double) -> String {
        let table: [Int: String] = [
            0: "Non disponible", 1: "Essence", 2: "Méthanol", 3: "Éthanol", 4: "Diesel", 5: "GPL",
            6: "GNV", 7: "Propane", 8: "Électrique", 9: "Bicarburation – essence",
            10: "Bicarburation – méthanol", 11: "Bicarburation – éthanol", 12: "Bicarburation – GPL",
            13: "Bicarburation – GNV", 14: "Bicarburation – propane", 15: "Bicarburation – électrique",
            16: "Bicarburation – électrique et thermique", 17: "Hybride essence", 18: "Hybride éthanol",
            19: "Hybride diesel", 20: "Hybride électrique", 21: "Hybride électrique et thermique",
            22: "Hybride régénératif", 23: "Bicarburation – diesel"
        ]
        return table[Int(v)] ?? "Code \(Int(v))"
    }
}

/// Identifiants des valeurs calculées.
enum Computed {
    static let battery = "VBAT"
    static let fuelRate = "FUEL_LH"
    static let fuelPer100 = "FUEL_100"
    static let boost = "BOOST"
    static let tripDistance = "TRIP_KM"
    static let tripAverage = "TRIP_AVG"
    static let power = "POWER"
}
