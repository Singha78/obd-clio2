import Foundation
import CoreLocation

/// Métadonnées d'un trajet enregistré (fichier .json à côté du .csv).
struct SessionMeta: Codable, Identifiable, Hashable {
    var id: String
    var start: Date
    var end: Date?
    var engineName: String
    var protocolName: String
    var columns: [String]
    var rowCount: Int
    var distanceKm: Double
    var fuelLiters: Double?
    var maxSpeed: Double
    var maxRPM: Double
    var hasGPS: Bool

    var duration: TimeInterval { max(0, (end ?? Date()).timeIntervalSince(start)) }

    var averageConsumption: Double? {
        guard let fuel = fuelLiters, distanceKm > 0.3 else { return nil }
        return fuel / distanceKm * 100
    }

    var averageSpeed: Double? {
        guard duration > 10 else { return nil }
        return distanceKm / (duration / 3600)
    }
}

enum SessionStore {
    static var directory: URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let folder = documents.appendingPathComponent("Trajets", isDirectory: true)
        if !FileManager.default.fileExists(atPath: folder.path) {
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        return folder
    }

    static func csvURL(_ id: String) -> URL { directory.appendingPathComponent(id + ".csv") }
    static func metaURL(_ id: String) -> URL { directory.appendingPathComponent(id + ".json") }

    static func list() -> [SessionMeta] {
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        var metas: [SessionMeta] = []
        for url in files where url.pathExtension.lowercased() == "csv" {
            let id = url.deletingPathExtension().lastPathComponent
            if let data = try? Data(contentsOf: metaURL(id)), let meta = try? decoder.decode(SessionMeta.self, from: data) {
                metas.append(meta)
            } else {
                // Trajet sans métadonnées (application fermée pendant l'enregistrement).
                let attributes = try? FileManager.default.attributesOfItem(atPath: url.path)
                let date = attributes?[.creationDate] as? Date ?? Date()
                metas.append(SessionMeta(id: id, start: date, end: attributes?[.modificationDate] as? Date,
                                         engineName: "", protocolName: "", columns: [], rowCount: 0,
                                         distanceKm: 0, fuelLiters: nil, maxSpeed: 0, maxRPM: 0, hasGPS: false))
            }
        }
        return metas.sorted { $0.start > $1.start }
    }

    static func save(_ meta: SessionMeta) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(meta) {
            try? data.write(to: metaURL(meta.id), options: .atomic)
        }
    }

    static func delete(_ meta: SessionMeta) {
        try? FileManager.default.removeItem(at: csvURL(meta.id))
        try? FileManager.default.removeItem(at: metaURL(meta.id))
    }

    static func fileSize(_ meta: SessionMeta) -> String {
        let attributes = try? FileManager.default.attributesOfItem(atPath: csvURL(meta.id).path)
        let bytes = (attributes?[.size] as? NSNumber)?.int64Value ?? 0
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}

// MARK: - Écriture CSV pendant la conduite

@MainActor
final class SessionRecorder {
    private struct Column {
        let id: String
        let decimals: Int
    }

    private(set) var meta: SessionMeta?
    private var handle: FileHandle?
    private var columns: [Column] = []
    private var separator = ";"
    private var decimalComma = true
    private var includeGPS = false
    private var startDate = Date()
    private var lastStatsSave = Date()
    private let timestampFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "fr_FR")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
        return formatter
    }()

    var isRecording: Bool { handle != nil }

    func start(signals: [SignalDef], engineName: String, protocolName: String, excelFR: Bool, gps: Bool) throws -> SessionMeta {
        let idFormatter = DateFormatter()
        idFormatter.locale = Locale(identifier: "en_US_POSIX")
        idFormatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        let now = Date()
        let id = "Trajet_" + idFormatter.string(from: now)

        separator = excelFR ? ";" : ","
        decimalComma = excelFR
        includeGPS = gps
        columns = signals.map { Column(id: $0.id, decimals: max($0.decimals, $0.isEnumerated ? 0 : 1)) }
        startDate = now

        var titles = ["Horodatage", "Temps (s)"] + signals.map { $0.columnTitle }
        if gps {
            titles += ["Latitude", "Longitude", "Altitude (m)", "Vitesse GPS (km/h)", "Précision GPS (m)"]
        }
        let headerLine = "\u{FEFF}" + titles.joined(separator: separator) + "\r\n"
        let url = SessionStore.csvURL(id)
        try Data(headerLine.utf8).write(to: url, options: .atomic)
        let fileHandle = try FileHandle(forWritingTo: url)
        _ = try? fileHandle.seekToEnd()
        handle = fileHandle

        let newMeta = SessionMeta(id: id, start: now, end: nil, engineName: engineName, protocolName: protocolName,
                                  columns: titles, rowCount: 0, distanceKm: 0, fuelLiters: nil,
                                  maxSpeed: 0, maxRPM: 0, hasGPS: gps)
        meta = newMeta
        SessionStore.save(newMeta)
        lastStatsSave = now
        return newMeta
    }

    func append(date: Date, values: [String: Double], location: CLLocation?) {
        guard let handle = handle else { return }
        var fields: [String] = [timestampFormatter.string(from: date), number(date.timeIntervalSince(startDate), 3)]
        for column in columns {
            if let value = values[column.id] {
                fields.append(number(value, column.decimals))
            } else {
                fields.append("")
            }
        }
        if includeGPS {
            if let loc = location, abs(loc.timestamp.timeIntervalSince(date)) < 10 {
                fields.append(number(loc.coordinate.latitude, 6))
                fields.append(number(loc.coordinate.longitude, 6))
                fields.append(number(loc.altitude, 1))
                fields.append(loc.speed >= 0 ? number(loc.speed * 3.6, 1) : "")
                fields.append(number(loc.horizontalAccuracy, 1))
            } else {
                fields += ["", "", "", "", ""]
            }
        }
        let line = fields.joined(separator: separator) + "\r\n"
        try? handle.write(contentsOf: Data(line.utf8))
        meta?.rowCount += 1
    }

    /// Met à jour les statistiques (sauvegardées régulièrement en cas de fermeture brutale).
    func updateStats(trip: TripComputer) {
        guard meta != nil else { return }
        meta?.distanceKm = trip.distanceKm
        meta?.fuelLiters = trip.fuelKnown ? trip.fuelLiters : nil
        meta?.maxSpeed = trip.maxSpeed
        meta?.maxRPM = trip.maxRPM
        meta?.end = Date()
        if Date().timeIntervalSince(lastStatsSave) > 15, let current = meta {
            SessionStore.save(current)
            lastStatsSave = Date()
        }
    }

    func stop(trip: TripComputer) -> SessionMeta? {
        updateStats(trip: trip)
        try? handle?.synchronize()
        try? handle?.close()
        handle = nil
        guard var finished = meta else { return nil }
        finished.end = Date()
        SessionStore.save(finished)
        meta = nil
        return finished
    }

    private func number(_ value: Double, _ decimals: Int) -> String {
        guard value.isFinite else { return "" }
        let text = String(format: "%.\(decimals)f", value)
        return decimalComma ? text.replacingOccurrences(of: ".", with: ",") : text
    }
}

// MARK: - Relecture d'un trajet

struct SessionData {
    var titles: [String] = []
    var times: [Double] = []
    var columns: [[Double?]] = []
    var latitudeIndex: Int?
    var longitudeIndex: Int?

    var plottableIndices: [Int] {
        titles.indices.filter { index in
            index != latitudeIndex && index != longitudeIndex && columns[index].contains(where: { $0 != nil })
        }
    }

    var coordinates: [CLLocationCoordinate2D] {
        guard let la = latitudeIndex, let lo = longitudeIndex else { return [] }
        var result: [CLLocationCoordinate2D] = []
        for i in times.indices {
            if let lat = columns[la][i], let lon = columns[lo][i] {
                result.append(CLLocationCoordinate2D(latitude: lat, longitude: lon))
            }
        }
        return result
    }

    static func load(id: String) -> SessionData? {
        guard let raw = try? String(contentsOf: SessionStore.csvURL(id), encoding: .utf8) else { return nil }
        var lines = raw.split(whereSeparator: { $0 == "\n" || $0 == "\r" || $0 == "\r\n" })
        guard !lines.isEmpty else { return nil }
        var header = String(lines.removeFirst())
        if header.hasPrefix("\u{FEFF}") { header.removeFirst() }
        let separator: Character = header.contains(";") ? ";" : ","
        let decimalComma = separator == ";"
        let allTitles = header.split(separator: separator, omittingEmptySubsequences: false).map(String.init)
        guard allTitles.count >= 2 else { return nil }

        var data = SessionData()
        data.titles = Array(allTitles.dropFirst(2))
        data.columns = Array(repeating: [], count: data.titles.count)
        data.latitudeIndex = data.titles.firstIndex(of: "Latitude")
        data.longitudeIndex = data.titles.firstIndex(of: "Longitude")

        for line in lines {
            let fields = line.split(separator: separator, omittingEmptySubsequences: false)
            guard fields.count >= 2, let time = parse(fields[1], decimalComma) else { continue }
            data.times.append(time)
            for i in 0..<data.titles.count {
                let index = i + 2
                data.columns[i].append(index < fields.count ? parse(fields[index], decimalComma) : nil)
            }
        }
        return data
    }

    private static func parse(_ field: Substring, _ decimalComma: Bool) -> Double? {
        if field.isEmpty { return nil }
        let text = decimalComma ? field.replacingOccurrences(of: ",", with: ".") : String(field)
        return Double(text)
    }
}
