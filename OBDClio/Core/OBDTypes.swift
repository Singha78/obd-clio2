import Foundation

// MARK: - Protocoles OBD (numérotation ELM327 : ATSPx / ATDPN)

struct OBDProtocolInfo: Equatable {
    let number: Int // 0...12 (A = 10, B = 11, C = 12)

    var isCAN: Bool { (6...12).contains(number) }
    var is29Bit: Bool { number == 7 || number == 9 || number == 10 }
    var isKLine: Bool { (3...5).contains(number) }
    var isJ1850: Bool { number == 1 || number == 2 }

    var name: String {
        switch number {
        case 0: return "Automatique"
        case 1: return "SAE J1850 PWM (41,6 kbauds)"
        case 2: return "SAE J1850 VPW (10,4 kbauds)"
        case 3: return "ISO 9141-2 (ligne K, init 5 bauds)"
        case 4: return "ISO 14230-4 KWP2000 (ligne K, init 5 bauds)"
        case 5: return "ISO 14230-4 KWP2000 (ligne K, init rapide)"
        case 6: return "ISO 15765-4 CAN (11 bits, 500 kbauds)"
        case 7: return "ISO 15765-4 CAN (29 bits, 500 kbauds)"
        case 8: return "ISO 15765-4 CAN (11 bits, 250 kbauds)"
        case 9: return "ISO 15765-4 CAN (29 bits, 250 kbauds)"
        case 10: return "SAE J1939 CAN (29 bits, 250 kbauds)"
        case 11: return "USER1 CAN"
        case 12: return "USER2 CAN"
        default: return "Inconnu"
        }
    }

    /// Interprète la réponse à ATDPN : "A5" (auto, protocole 5) ou "5".
    static func fromDPN(_ text: String) -> OBDProtocolInfo? {
        var s = text.uppercased().filter { $0.isHexDigit }
        if s.count >= 2 && s.hasPrefix("A") { s.removeFirst() }
        guard s.count == 1, let n = Int(s, radix: 16), n > 0 else { return nil }
        return OBDProtocolInfo(number: n)
    }
}

/// Choix de protocole proposés dans les réglages.
struct ProtocolChoice: Identifiable, Hashable {
    let id: String       // commande envoyée à l'ELM327
    let label: String

    static let all: [ProtocolChoice] = [
        ProtocolChoice(id: "ATSPA5", label: "Auto (essaie d'abord KWP rapide – conseillé Clio 2)"),
        ProtocolChoice(id: "ATSP0", label: "Automatique (recherche complète)"),
        ProtocolChoice(id: "ATSP5", label: "ISO 14230-4 KWP2000 init rapide"),
        ProtocolChoice(id: "ATSP4", label: "ISO 14230-4 KWP2000 init 5 bauds"),
        ProtocolChoice(id: "ATSP3", label: "ISO 9141-2"),
        ProtocolChoice(id: "ATSP6", label: "CAN 11 bits 500 kbauds"),
        ProtocolChoice(id: "ATSP7", label: "CAN 29 bits 500 kbauds"),
        ProtocolChoice(id: "ATSP8", label: "CAN 11 bits 250 kbauds"),
        ProtocolChoice(id: "ATSP9", label: "CAN 29 bits 250 kbauds"),
        ProtocolChoice(id: "ATSP1", label: "SAE J1850 PWM"),
        ProtocolChoice(id: "ATSP2", label: "SAE J1850 VPW")
    ]

    static func label(for id: String) -> String {
        all.first(where: { $0.id == id })?.label ?? id
    }
}

// MARK: - Messages et erreurs

/// Message reçu d'un calculateur, en-têtes retirés.
/// `bytes` commence à l'octet de service (ex. 0x41 pour une réponse au mode 01).
struct ECUMessage: Equatable {
    var ecu: String
    var bytes: [UInt8]
}

/// États / erreurs renvoyés en texte par l'ELM327.
enum ELMStatus: Equatable {
    case noData
    case unableToConnect
    case busInitError
    case busError
    case busBusy
    case canError
    case dataError
    case bufferFull
    case stopped
    case unknownCommand
    case feedbackError
    case lowVoltageReset
    case rxError
    case other(String)

    var message: String {
        switch self {
        case .noData: return "Pas de données (NO DATA) : le calculateur ne connaît pas cette demande."
        case .unableToConnect: return "Impossible de se connecter au calculateur (UNABLE TO CONNECT). Le contact est-il mis ?"
        case .busInitError: return "Échec de l'initialisation de la ligne K (BUS INIT ERROR). Contact mis ? Essayez un autre protocole."
        case .busError: return "Erreur de bus (BUS ERROR)."
        case .busBusy: return "Bus occupé (BUS BUSY)."
        case .canError: return "Erreur CAN (CAN ERROR) : ce véhicule n'utilise probablement pas le CAN."
        case .dataError: return "Données corrompues (DATA ERROR)."
        case .bufferFull: return "Mémoire de l'adaptateur pleine (BUFFER FULL)."
        case .stopped: return "Commande interrompue (STOPPED)."
        case .unknownCommand: return "Commande non reconnue par l'adaptateur (?)."
        case .feedbackError: return "Erreur de retour (FB ERROR) : problème de câblage/adaptateur."
        case .lowVoltageReset: return "Tension trop basse, l'adaptateur a redémarré (LV RESET)."
        case .rxError: return "Erreur de réception (RX ERROR)."
        case .other(let s): return "Erreur adaptateur : \(s)"
        }
    }
}

enum OBDError: LocalizedError {
    case timeout
    case disconnected
    case notConnected
    case elm(ELMStatus)
    case noResponse
    case invalidResponse(String)

    var errorDescription: String? {
        switch self {
        case .timeout: return "Pas de réponse de l'adaptateur (délai dépassé)."
        case .disconnected: return "Adaptateur déconnecté."
        case .notConnected: return "Non connecté."
        case .elm(let status): return status.message
        case .noResponse: return "Le calculateur n'a pas répondu."
        case .invalidResponse(let s): return "Réponse invalide : \(s)"
        }
    }
}

// MARK: - Réponse brute de l'ELM327

struct ELMResponse {
    let command: String
    let raw: String
    /// Lignes utiles (sans écho, sans invite, sans "SEARCHING...").
    let lines: [String]
    let status: ELMStatus?

    init(command: String, raw: String) {
        self.command = command
        self.raw = raw
        let normalizedCommand = command.uppercased().replacingOccurrences(of: " ", with: "")
        var result: [String] = []
        var detected: ELMStatus?
        let parts = raw.components(separatedBy: CharacterSet(charactersIn: "\r\n"))
        for part in parts {
            let line = part.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line == ">" { continue }
            let compact = line.uppercased().replacingOccurrences(of: " ", with: "")
            if result.isEmpty && compact == normalizedCommand { continue } // écho
            if compact.hasPrefix("SEARCHING") { continue }
            if compact.hasPrefix("BUSINIT") {
                if compact.contains("ERROR") { detected = detected ?? .busInitError }
                continue
            }
            if let status = ELMResponse.status(for: compact) {
                detected = detected ?? status
                continue
            }
            result.append(line)
        }
        self.lines = result
        // "NO DATA" n'est une erreur que si rien d'autre n'est arrivé.
        if detected == .noData && !result.isEmpty {
            self.status = nil
        } else {
            self.status = detected
        }
    }

    var text: String { lines.joined(separator: "\n") }
    var isOK: Bool { lines.contains { $0.uppercased() == "OK" } }

    private static func status(for compact: String) -> ELMStatus? {
        if compact == "?" { return .unknownCommand }
        if compact.hasPrefix("NODATA") { return .noData }
        if compact.contains("UNABLETOCONNECT") { return .unableToConnect }
        if compact.hasPrefix("BUSERROR") { return .busError }
        if compact.hasPrefix("BUSBUSY") { return .busBusy }
        if compact.hasPrefix("CANERROR") { return .canError }
        if compact.contains("DATAERROR") { return .dataError }
        if compact.hasPrefix("BUFFERFULL") { return .bufferFull }
        if compact.hasPrefix("STOPPED") { return .stopped }
        if compact.hasPrefix("FBERROR") { return .feedbackError }
        if compact.hasPrefix("LVRESET") { return .lowVoltageReset }
        if compact.contains("RXERROR") { return .rxError }
        if compact.hasPrefix("ERR") && compact.count <= 6 { return .other(compact) }
        if compact.hasPrefix("ACTALERT") { return .other("ACT ALERT") }
        return nil
    }
}

// MARK: - Outils hexadécimaux

extension Array where Element == UInt8 {
    var hexString: String { map { String(format: "%02X", $0) }.joined(separator: " ") }
}

enum Hex {
    /// Convertit "41 0C 1A F8" ou "410C1AF8" en octets. Renvoie nil si un caractère n'est pas hexadécimal.
    static func bytes(from text: String) -> [UInt8]? {
        let compact = text.replacingOccurrences(of: " ", with: "")
        guard !compact.isEmpty, compact.count % 2 == 0 else { return nil }
        var result: [UInt8] = []
        result.reserveCapacity(compact.count / 2)
        var index = compact.startIndex
        while index < compact.endIndex {
            let next = compact.index(index, offsetBy: 2)
            guard let value = UInt8(compact[index..<next], radix: 16) else { return nil }
            result.append(value)
            index = next
        }
        return result
    }

    static func byte(_ token: Substring) -> UInt8? {
        guard token.count == 2 else { return nil }
        return UInt8(token, radix: 16)
    }
}
