import Foundation

/// Code défaut décodé avec sa description en français.
struct DTCInfo: Identifiable, Hashable {
    enum Kind: String {
        case stored = "Mémorisé"
        case pending = "En attente"
        case permanent = "Permanent"
    }

    let code: String
    let ecu: String
    let kind: Kind
    var id: String { "\(kind.rawValue)-\(ecu)-\(code)" }

    var description: String { DTCDatabase.description(for: code) }
    var system: String { DTCDatabase.systemName(for: code) }
    var clioTip: String? { DTCDatabase.clioTip(for: code) }
    var isManufacturerSpecific: Bool { DTCDatabase.isManufacturerSpecific(code) }
}

enum DTCDatabase {

    /// Description française d'un code (base générique SAE J2012 + familles calculées).
    static func description(for code: String) -> String {
        let upper = code.uppercased()
        if let text = table[upper] { return text }
        if let text = patternDescription(upper) { return text }
        if isManufacturerSpecific(upper) {
            return "Code spécifique au constructeur (Renault) – \(subsystemName(for: upper).lowercased())"
        }
        return "Code générique non répertorié – \(subsystemName(for: upper).lowercased())"
    }

    static func isManufacturerSpecific(_ code: String) -> Bool {
        let chars = Array(code.uppercased())
        guard chars.count == 5 else { return false }
        switch chars[0] {
        case "P":
            if chars[1] == "1" { return true }
            if chars[1] == "3" { return !(chars[2] == "4") } // P34xx = générique (désactivation cylindres)
            return false
        case "B", "C", "U":
            return chars[1] == "1" || chars[1] == "2"
        default:
            return false
        }
    }

    static func systemName(for code: String) -> String {
        switch code.uppercased().first {
        case "P": return "Groupe motopropulseur"
        case "C": return "Châssis"
        case "B": return "Carrosserie"
        case "U": return "Réseau / communication"
        default: return "Inconnu"
        }
    }

    static func subsystemName(for code: String) -> String {
        let chars = Array(code.uppercased())
        guard chars.count == 5 else { return "Système inconnu" }
        if chars[0] != "P" { return systemName(for: code) }
        switch chars[2] {
        case "0": return "Dosage air/carburant et dépollution"
        case "1", "2": return "Dosage air/carburant"
        case "3": return "Allumage / ratés d'allumage"
        case "4": return "Dépollution auxiliaire"
        case "5": return "Vitesse véhicule / ralenti / entrées"
        case "6": return "Calculateur et circuits de sortie"
        case "7", "8", "9": return "Transmission"
        case "A", "B", "C": return "Propulsion hybride"
        default: return "Groupe motopropulseur"
        }
    }

    // MARK: - Familles régulières générées

    private static func patternDescription(_ code: String) -> String? {
        guard code.count == 5, code.hasPrefix("P0") else { return nil }
        // Les 3 derniers chiffres lus en décimal (ex. P0133 -> 133) ; nil si lettre hexadécimale.
        guard let decimal = Int(code.dropFirst(2)) else { return nil }

        // Sondes O2 : P0130-P0147 (banc 1) et P0150-P0167 (banc 2), 6 codes par sonde
        var o2Index: Int?
        if decimal >= 130 && decimal <= 147 { o2Index = decimal - 130 }
        if decimal >= 150 && decimal <= 167 { o2Index = decimal - 150 + 18 }
        if let index = o2Index {
            let sensors = ["banc 1 sonde 1 (amont)", "banc 1 sonde 2 (aval)", "banc 1 sonde 3",
                           "banc 2 sonde 1", "banc 2 sonde 2", "banc 2 sonde 3"]
            let faults = ["circuit défaillant", "tension basse", "tension haute",
                          "réponse lente", "aucune activité détectée", "circuit de chauffage défaillant"]
            return "Sonde à oxygène (lambda) \(sensors[index / 6]) – \(faults[index % 6])"
        }
        do {
            if decimal >= 201 && decimal <= 212 {
                return "Injecteur cylindre \(decimal - 200) – circuit défaillant"
            }
            if decimal >= 261 && decimal <= 296 {
                let cylinder = (decimal - 261) / 3 + 1
                let kinds = ["circuit bas", "circuit haut", "contribution / équilibrage"]
                return "Injecteur cylindre \(cylinder) – \(kinds[(decimal - 261) % 3])"
            }
            if decimal >= 301 && decimal <= 312 {
                return "Ratés d'allumage détectés – cylindre \(decimal - 300)"
            }
            if decimal >= 351 && decimal <= 362 {
                let letter = Character(UnicodeScalar(UInt8(64 + decimal - 350)))
                return "Bobine d'allumage \(letter) (cylindre \(decimal - 350)) – circuit primaire/secondaire défaillant"
            }
            if decimal >= 671 && decimal <= 682 {
                return "Bougie de préchauffage cylindre \(decimal - 670) – circuit défaillant"
            }
        }
        return nil
    }

    // MARK: - Pistes fréquentes sur Clio 2

    static func clioTip(for code: String) -> String? {
        let c = code.uppercased()
        if let tip = clioTips[c] { return tip }
        if ["P0300", "P0301", "P0302", "P0303", "P0304", "P0351", "P0352", "P0353", "P0354"].contains(c) {
            return "Sur les Clio 2 essence (1.2 16V D4F, 1.4/1.6 16V), les bobines d'allumage crayon sont une cause classique de ratés. Permutez la bobine du cylindre concerné avec une autre : si le défaut suit la bobine, elle est HS. Vérifiez aussi bougies et injecteur."
        }
        if c >= "P0130" && c <= "P0141" {
            return "Sondes lambda : contrôlez d'abord le connecteur et le faisceau (souvent abîmés par la chaleur), puis une éventuelle prise d'air à l'échappement avant la sonde."
        }
        return nil
    }

    private static let clioTips: [String: String] = [
        "P0105": "Capteur de pression collecteur (MAP) : vérifiez la durite de dépression et le connecteur du capteur.",
        "P0106": "Capteur MAP : durite de dépression fendue ou prise d'air à l'admission fréquentes.",
        "P0107": "Capteur MAP : signal bas, contrôlez l'alimentation 5 V et le connecteur.",
        "P0108": "Capteur MAP : signal haut, connecteur ou masse du capteur.",
        "P0115": "Sonde de température d'eau : sur Clio 2, une sonde défaillante peut faire tourner le motoventilateur en permanence.",
        "P0116": "Sonde de température d'eau incohérente : vérifiez aussi le thermostat (bloqué ouvert).",
        "P0117": "Sonde de température d'eau : signal bas (court-circuit), souvent connecteur oxydé.",
        "P0118": "Sonde de température d'eau : signal haut (circuit ouvert), connecteur débranché ou sonde HS.",
        "P0120": "Potentiomètre papillon : contrôlez le connecteur ; un boîtier papillon encrassé perturbe aussi le ralenti.",
        "P0128": "Thermostat probablement bloqué ouvert : le moteur chauffe trop lentement.",
        "P0170": "Mélange : cherchez une prise d'air (durites, joint de collecteur) ou un problème d'alimentation carburant.",
        "P0171": "Mélange trop pauvre : prise d'air après le capteur MAP, injecteurs encrassés ou pression d'essence faible.",
        "P0172": "Mélange trop riche : injecteur qui fuit, capteur MAP ou sonde de température faussés.",
        "P0325": "Capteur de cliquetis : vérifiez le serrage du capteur sur le bloc et son connecteur.",
        "P0335": "Capteur de régime/PMH (volant moteur) : défaut fréquent de non-démarrage ; vérifiez l'entrefer, la propreté et le connecteur.",
        "P0340": "Capteur d'arbre à cames (phase) : connecteur et capteur ; sur moteurs 16V, contrôlez aussi le calage de distribution.",
        "P0400": "EGR (diesel 1.5 dCi) : vanne EGR encrassée très fréquente, un nettoyage suffit souvent.",
        "P0401": "Débit EGR insuffisant : vanne ou conduit EGR encrassé (fréquent sur 1.5 dCi).",
        "P0420": "Efficacité du catalyseur : vérifiez d'abord la sonde aval et l'absence de fuite d'échappement avant de changer le catalyseur.",
        "P0500": "Capteur de vitesse véhicule (boîte de vitesses) : connecteur ou capteur ; le compteur peut aussi être affecté.",
        "P0505": "Régulation de ralenti : nettoyez le boîtier papillon / la vanne ou moteur pas-à-pas de ralenti.",
        "P0506": "Ralenti trop bas : boîtier papillon encrassé ou moteur pas-à-pas de ralenti grippé.",
        "P0507": "Ralenti trop haut : prise d'air ou boîtier papillon à réinitialiser/nettoyer.",
        "P0560": "Tension système : contrôlez batterie, alternateur et masses (tension visible dans le tableau de bord).",
        "P0562": "Tension basse : alternateur ou batterie fatigués, ou mauvaise masse.",
        "P0563": "Tension haute : régulateur d'alternateur défaillant.",
        "P0600": "Communication interne du calculateur : vérifiez alimentations et masses du calculateur avant tout.",
        "P0605": "Mémoire du calculateur : défaut interne possible ; vérifiez d'abord alimentations et masses.",
        "P0650": "Commande du témoin moteur : ampoule/LED du combiné ou câblage.",
        "P0087": "Pression de rampe trop basse (diesel) : filtre à gasoil colmaté, désamorçage ou pompe haute pression.",
        "P0088": "Pression de rampe trop haute (diesel) : régulateur de pression ou capteur de pression rampe.",
        "P0190": "Capteur de pression rampe (diesel) : connecteur et faisceau à contrôler.",
        "P0234": "Surpression turbo (diesel) : commande de wastegate/géométrie variable grippée.",
        "P0299": "Pression turbo insuffisante : durite d'air percée, échangeur ou turbo à contrôler.",
        "P0380": "Préchauffage (diesel) : boîtier de préchauffage ou bougies ; contrôlez chaque bougie à l'ohmmètre.",
        "P0670": "Boîtier de préchauffage (diesel) : relais/boîtier ou alimentation."
    ]

    // MARK: - Table générique (SAE J2012) en français

    static let table: [String: String] = {
        var dict: [String: String] = [:]
        for line in rawTable.split(separator: "\n") {
            guard let sep = line.firstIndex(of: "|") else { continue }
            let key = line[..<sep].trimmingCharacters(in: .whitespaces)
            let value = line[line.index(after: sep)...].trimmingCharacters(in: .whitespaces)
            if !key.isEmpty { dict[key] = value }
        }
        return dict
    }()
}
