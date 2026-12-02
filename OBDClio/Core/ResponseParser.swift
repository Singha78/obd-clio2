import Foundation

/// Transforme les lignes texte de l'ELM327 en messages calculateur (en-têtes, sommes de contrôle
/// et trames multiples ISO-TP gérés).
enum ResponseParser {

    static func parse(lines: [String], protocolInfo: OBDProtocolInfo, headers: Bool) -> [ECUMessage] {
        if protocolInfo.isCAN {
            return headers ? parseCANWithHeaders(lines, is29Bit: protocolInfo.is29Bit) : parseCANNoHeaders(lines)
        }
        return headers ? parseLegacyWithHeaders(lines, protocolInfo: protocolInfo) : parseNoHeaders(lines)
    }

    // MARK: - Découpage

    /// Découpe une ligne en jetons hexadécimaux ("41 0C 1A F8" ou "410C1AF8").
    /// `firstTokenLength` : longueur du premier jeton quand il n'y a pas d'espaces (identifiant CAN 11 bits = 3).
    static func tokens(_ line: String, firstTokenLength: Int? = nil) -> [String]? {
        let upper = line.uppercased().trimmingCharacters(in: .whitespaces)
        guard !upper.isEmpty else { return nil }
        if upper.contains(" ") {
            let parts = upper.split(separator: " ").map(String.init)
            for part in parts where !part.allSatisfy({ $0.isHexDigit }) { return nil }
            return parts
        }
        guard upper.allSatisfy({ $0.isHexDigit }) else { return nil }
        var result: [String] = []
        var rest = Substring(upper)
        if let n = firstTokenLength, rest.count > n {
            result.append(String(rest.prefix(n)))
            rest = rest.dropFirst(n)
        }
        guard rest.count % 2 == 0 else { return nil }
        while !rest.isEmpty {
            result.append(String(rest.prefix(2)))
            rest = rest.dropFirst(2)
        }
        return result
    }

    private static func byteValues(_ tokens: ArraySlice<String>) -> [UInt8]? {
        var bytes: [UInt8] = []
        bytes.reserveCapacity(tokens.count)
        for token in tokens {
            guard token.count == 2, let value = UInt8(token, radix: 16) else { return nil }
            bytes.append(value)
        }
        return bytes
    }

    // MARK: - CAN (ISO 15765-4)

    static func parseCANWithHeaders(_ lines: [String], is29Bit: Bool) -> [ECUMessage] {
        var messages: [ECUMessage] = []
        var pendingLength: [String: Int] = [:]
        var pendingData: [String: [UInt8]] = [:]

        for line in lines {
            guard let toks = tokens(line, firstTokenLength: is29Bit ? nil : 3) else { continue }
            let headerCount = is29Bit ? 4 : 1
            guard toks.count > headerCount else { continue }
            if !is29Bit && toks[0].count != 3 { continue }
            let ecu = is29Bit ? toks[3] : toks[0]
            guard let bytes = byteValues(toks[headerCount...]), let pci = bytes.first else { continue }

            switch pci >> 4 {
            case 0: // trame unique
                let length = Int(pci & 0x0F)
                let payload = Array(bytes.dropFirst().prefix(length))
                if !payload.isEmpty { messages.append(ECUMessage(ecu: ecu, bytes: payload)) }
            case 1: // première trame d'un message long
                guard bytes.count >= 2 else { continue }
                pendingLength[ecu] = (Int(pci & 0x0F) << 8) | Int(bytes[1])
                pendingData[ecu] = Array(bytes.dropFirst(2))
            case 2: // trame consécutive
                guard let expected = pendingLength[ecu], var data = pendingData[ecu] else { continue }
                data.append(contentsOf: bytes.dropFirst())
                if data.count >= expected {
                    messages.append(ECUMessage(ecu: ecu, bytes: Array(data.prefix(expected))))
                    pendingLength[ecu] = nil
                    pendingData[ecu] = nil
                } else {
                    pendingData[ecu] = data
                }
            default:
                continue
            }
        }
        // Message incomplet : on renvoie ce qui a été reçu.
        for (ecu, data) in pendingData where !data.isEmpty {
            messages.append(ECUMessage(ecu: ecu, bytes: data))
        }
        return messages
    }

    /// CAN sans en-têtes (formatage automatique ATCAF1) : "014" puis "0: ..", "1: ..".
    static func parseCANNoHeaders(_ lines: [String]) -> [ECUMessage] {
        var messages: [ECUMessage] = []
        var expected: Int?
        var buffer: [UInt8] = []

        func flush() {
            if !buffer.isEmpty {
                if let e = expected {
                    messages.append(ECUMessage(ecu: "", bytes: Array(buffer.prefix(e))))
                } else {
                    messages.append(ECUMessage(ecu: "", bytes: buffer))
                }
            }
            buffer = []
            expected = nil
        }

        for raw in lines {
            let line = raw.trimmingCharacters(in: .whitespaces).uppercased()
            if line.count == 3, !line.contains(" "), let length = Int(line, radix: 16) {
                flush()
                expected = length
                continue
            }
            if let colon = line.firstIndex(of: ":") {
                let prefix = line[..<colon].trimmingCharacters(in: .whitespaces)
                guard Int(prefix, radix: 16) != nil else { continue }
                let rest = String(line[line.index(after: colon)...])
                if let toks = tokens(rest), let bytes = byteValues(toks[...]) {
                    buffer.append(contentsOf: bytes)
                }
                if let e = expected, buffer.count >= e { flush() }
                continue
            }
            if expected != nil { flush() }
            if let toks = tokens(line), let bytes = byteValues(toks[...]), !bytes.isEmpty {
                messages.append(ECUMessage(ecu: "", bytes: bytes))
            }
        }
        flush()
        return messages
    }

    // MARK: - Ligne K / J1850

    static func parseLegacyWithHeaders(_ lines: [String], protocolInfo: OBDProtocolInfo) -> [ECUMessage] {
        var messages: [ECUMessage] = []
        for line in lines {
            guard let toks = tokens(line), let bytes = byteValues(toks[...]), bytes.count >= 4 else { continue }
            let ecu = String(format: "%02X", bytes[2])
            var payload: [UInt8]

            let isKWP = protocolInfo.number == 4 || protocolInfo.number == 5
            if isKWP {
                // KWP2000 : la longueur est dans l'octet de format, ou dans un 4e octet d'en-tête.
                let lengthInFormat = Int(bytes[0] & 0x3F)
                if lengthInFormat > 0 {
                    payload = Array(bytes.dropFirst(3).prefix(lengthInFormat))
                } else {
                    let length = Int(bytes[3])
                    payload = Array(bytes.dropFirst(4).prefix(length))
                }
            } else {
                payload = Array(bytes.dropFirst(3))
                if protocolInfo.isJ1850 {
                    if !payload.isEmpty { payload.removeLast() } // CRC
                } else if let last = bytes.last {
                    // ISO 9141-2 : somme de contrôle = somme des octets précédents (mod 256)
                    let sum = bytes.dropLast().reduce(0) { ($0 + Int($1)) & 0xFF }
                    if UInt8(sum) == last && !payload.isEmpty { payload.removeLast() }
                }
            }
            if !payload.isEmpty { messages.append(ECUMessage(ecu: ecu, bytes: payload)) }
        }
        return messages
    }

    static func parseNoHeaders(_ lines: [String]) -> [ECUMessage] {
        var messages: [ECUMessage] = []
        for line in lines {
            guard let toks = tokens(line), let bytes = byteValues(toks[...]), !bytes.isEmpty else { continue }
            messages.append(ECUMessage(ecu: "", bytes: bytes))
        }
        return messages
    }
}

// MARK: - Décodages génériques

struct RawDTC: Equatable {
    let ecu: String
    let code: String
}

enum OBDDecoding {

    /// Deux octets → code défaut (ex. 0x01 0x33 → "P0133").
    static func dtcCode(_ a: UInt8, _ b: UInt8) -> String {
        let letters = ["P", "C", "B", "U"]
        let letter = letters[Int(a >> 6)]
        let firstDigit = Int((a >> 4) & 0x03)
        return letter + String(firstDigit) + String(format: "%lX%02lX", Int(a & 0x0F), Int(b))
    }

    /// Codes défaut d'une réponse aux modes 03 / 07 / 0A (0x43 / 0x47 / 0x4A).
    static func dtcs(from messages: [ECUMessage], responseService: UInt8, isCAN: Bool) -> [RawDTC] {
        var result: [RawDTC] = []
        for message in messages where message.bytes.first == responseService {
            var data = Array(message.bytes.dropFirst())
            if isCAN && !data.isEmpty { data.removeFirst() } // nombre de codes (CAN uniquement)
            var i = 0
            while i + 1 < data.count {
                let a = data[i]
                let b = data[i + 1]
                i += 2
                if a == 0 && b == 0 { continue }
                let entry = RawDTC(ecu: message.ecu, code: dtcCode(a, b))
                if !result.contains(entry) { result.append(entry) }
            }
        }
        return result
    }

    /// Masque de 4 octets → PID supportés (base 0x00, 0x20, 0x40...).
    static func supportedPIDs(from data: [UInt8], base: UInt8) -> Set<UInt8> {
        var result = Set<UInt8>()
        for (i, byte) in data.prefix(4).enumerated() {
            for bit in 0..<8 {
                let mask: UInt8 = 0x80 >> UInt8(bit)
                if byte & mask != 0 {
                    let pid = Int(base) + i * 8 + bit + 1
                    if pid <= 0xFF { result.insert(UInt8(pid)) }
                }
            }
        }
        return result
    }

    /// Données d'une réponse mode 09, regroupées par calculateur.
    static func mode09Payloads(from messages: [ECUMessage], pid: UInt8, isCAN: Bool) -> [String: [UInt8]] {
        let relevant = messages.filter { $0.bytes.count > 2 && $0.bytes[0] == 0x49 && $0.bytes[1] == pid }
        var byECU: [String: [UInt8]] = [:]
        if isCAN {
            for message in relevant {
                byECU[message.ecu, default: []].append(contentsOf: message.bytes.dropFirst(3))
            }
        } else {
            // Ligne K : un message par bloc de 4 octets, numéroté par l'octet 2.
            let grouped = Dictionary(grouping: relevant, by: { $0.ecu })
            for (ecu, list) in grouped {
                let sorted = list.sorted { $0.bytes[2] < $1.bytes[2] }
                var data: [UInt8] = []
                for message in sorted { data.append(contentsOf: message.bytes.dropFirst(3)) }
                byECU[ecu] = data
            }
        }
        return byECU
    }

    static func ascii(_ bytes: [UInt8]) -> String {
        let chars = bytes.filter { $0 >= 0x20 && $0 < 0x7F }.map { Character(UnicodeScalar($0)) }
        return String(chars).trimmingCharacters(in: .whitespaces)
    }
}
