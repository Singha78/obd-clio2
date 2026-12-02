import Foundation
import SwiftUI
import UIKit
import CoreLocation

/// État de la liaison affiché dans l'interface.
enum LinkState: Equatable {
    case idle
    case scanning
    case connecting(String)
    case connected
    case reconnecting(String)
    case failed(String)

    var isConnected: Bool {
        if case .connected = self { return true }
        return false
    }

    var isBusy: Bool {
        switch self {
        case .scanning, .connecting, .reconnecting: return true
        default: return false
        }
    }

    var title: String {
        switch self {
        case .idle: return "Non connecté"
        case .scanning: return "Recherche…"
        case .connecting: return "Connexion…"
        case .connected: return "Connecté"
        case .reconnecting: return "Reconnexion…"
        case .failed: return "Échec"
        }
    }

    var detail: String? {
        switch self {
        case .connecting(let m), .reconnecting(let m), .failed(let m): return m
        default: return nil
        }
    }

    var color: Color {
        switch self {
        case .connected: return .green
        case .failed: return .red
        case .idle: return .gray
        default: return .orange
        }
    }
}

/// Résultat d'une lecture complète des défauts.
struct DTCReport {
    var date: Date?
    var monitor: MonitorStatus?
    var stored: [DTCInfo]?
    var pending: [DTCInfo]?
    var permanent: [DTCInfo]?
    var permanentChecked = false
    var freezeFrame: FreezeFrame?
    var error: String?
}

/// Chef d'orchestre : connexion, relevé des données, enregistrement, diagnostic.
@MainActor
final class OBDManager: ObservableObject {
    let settings: AppSettings
    let location = LocationProvider()

    @Published private(set) var state: LinkState = .idle
    @Published private(set) var devices: [DiscoveredDevice] = []
    @Published private(set) var live: [String: LiveValue] = [:]
    @Published private(set) var history: [String: [Double]] = [:]
    @Published private(set) var rawData: [UInt8: [UInt8]] = [:]
    @Published private(set) var supportedPIDs: Set<UInt8> = []
    @Published private(set) var info = ConnectionInfo()
    @Published private(set) var singleResponseActive = false
    @Published private(set) var trip = TripComputer()
    @Published private(set) var isRecording = false
    @Published private(set) var recordingStart: Date?
    @Published private(set) var recordedRows = 0
    @Published private(set) var activeSessionID: String?
    @Published private(set) var lastFinishedSession: SessionMeta?
    @Published private(set) var sessionsVersion = 0
    @Published private(set) var requestsPerSecond: Double = 0
    @Published private(set) var logLines: [String] = []
    @Published private(set) var dtcReport = DTCReport()
    @Published private(set) var vehicleInfo: VehicleInfo?
    @Published private(set) var mode06Results: [Mode06Result]?
    @Published private(set) var operationInProgress: String?
    @Published var lastError: String?
    @Published var allDataVisible = false
    @Published var terminalActive = false {
        didSet {
            if !terminalActive && oldValue && terminalDirty {
                terminalDirty = false
                Task { await self.reinitializeAfterTerminal() }
            }
        }
    }

    private var transport: OBDTransport?
    private var elm: ELM327?
    private var service: OBDService?
    private var pollTask: Task<Void, Never>?
    private var recordTask: Task<Void, Never>?
    private var retryTask: Task<Void, Never>?
    private var scheduler = PollScheduler()
    private let recorder = SessionRecorder()
    private var consecutiveFailures = 0
    private var userDisconnected = false
    private var hadSession = false
    private var terminalDirty = false
    private var pauseCount = 0
    private var requestStamps: [Date] = []
    private let historyLength = 120
    private let logTimeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss.SSS"
        return formatter
    }()

    init(settings: AppSettings) {
        self.settings = settings
    }

    // MARK: - Connexion

    var canAutoConnect: Bool {
        switch settings.connectionType {
        case .bluetooth: return !settings.lastBLEDevice.isEmpty
        case .wifi, .demo: return true
        }
    }

    func autoConnectIfNeeded() {
        guard settings.autoConnect, canAutoConnect, case .idle = state else { return }
        connect()
    }

    func connect() {
        teardown()
        userDisconnected = false
        hadSession = false
        devices = []
        let newTransport: OBDTransport
        switch settings.connectionType {
        case .bluetooth:
            let remembered = UUID(uuidString: settings.lastBLEDevice)
            let ble = BLETransport(remembered: remembered)
            newTransport = ble
            state = remembered == nil ? .scanning : .connecting("Connexion à \(settings.lastBLEName)…")
        case .wifi:
            newTransport = WiFiTransport(host: settings.wifiHost, port: settings.wifiPort)
            state = .connecting("Connexion à \(settings.wifiHost):\(settings.wifiPort)…")
        case .demo:
            newTransport = DemoTransport()
            state = .connecting("Démarrage du mode démo…")
        }
        let newELM = ELM327(transport: newTransport)
        newELM.onEvent = { [weak self] event in self?.handle(event) }
        newELM.onLog = { [weak self] line in self?.appendLog(line) }
        transport = newTransport
        elm = newELM
        service = OBDService(elm: newELM)
        appendLog("Ouverture de la liaison : \(newTransport.displayName)")
        newELM.start()
        if let ble = newTransport as? BLETransport, settings.lastBLEDevice.isEmpty {
            ble.startScan()
        }
    }

    func scanForDevices() {
        if settings.connectionType != .bluetooth { return }
        if transport as? BLETransport == nil { connect() }
        devices = []
        state = .scanning
        (transport as? BLETransport)?.startScan()
    }

    func choose(_ device: DiscoveredDevice) {
        settings.lastBLEDevice = device.id.uuidString
        settings.lastBLEName = device.name
        state = .connecting("Connexion à \(device.name)…")
        (transport as? BLETransport)?.connect(to: device.id)
    }

    func forgetDevice() {
        settings.lastBLEDevice = ""
        settings.lastBLEName = ""
    }

    func disconnect() {
        userDisconnected = true
        if isRecording { stopRecording() }
        teardown()
        state = .idle
        applyIdleTimer()
    }

    func retry() {
        retryTask?.cancel()
        if let elm = elm, elm.isOpen {
            Task { await initializeSession() }
        } else {
            connect()
        }
    }

    private func teardown() {
        pollTask?.cancel()
        pollTask = nil
        retryTask?.cancel()
        retryTask = nil
        elm?.onEvent = nil
        elm?.stop()
        elm = nil
        service = nil
        transport = nil
    }

    private func handle(_ event: TransportEvent) {
        switch event {
        case .discovered(let device):
            if let index = devices.firstIndex(where: { $0.id == device.id }) {
                devices[index].rssi = device.rssi
            } else {
                devices.append(device)
            }
            devices.sort { lhs, rhs in
                if lhs.looksLikeOBD != rhs.looksLikeOBD { return lhs.looksLikeOBD }
                return lhs.rssi > rhs.rssi
            }
        case .state(let transportState):
            switch transportState {
            case .connecting(let message):
                if state.isConnected { break }
                state = message.hasPrefix("Recherche") ? .scanning : .connecting(message)
            case .connected(let name):
                appendLog("Liaison établie avec \(name)")
                Task { await self.initializeSession() }
            case .disconnected(let reason):
                handleDisconnect(reason)
            }
        case .log(let text):
            appendLog(text)
        case .data:
            break
        }
    }

    private func handleDisconnect(_ reason: String?) {
        pollTask?.cancel()
        pollTask = nil
        let suffix = reason.map { " : " + $0 } ?? ""
        appendLog("Liaison fermée" + suffix)
        if userDisconnected {
            state = .idle
            return
        }
        state = .failed(reason ?? "Adaptateur déconnecté.")
        // Reconnexion automatique si une session avait fonctionné (adaptateur débranché/rebranché…)
        if (hadSession || isRecording) && settings.autoConnect {
            retryTask?.cancel()
            retryTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: 4_000_000_000)
                guard let self = self, !Task.isCancelled, !self.userDisconnected else { return }
                if case .failed = self.state { self.connect() }
            }
        }
    }

    private func initializeSession() async {
        guard let service = service else { return }
        pollTask?.cancel()
        state = .connecting("Initialisation de l'adaptateur…")
        do {
            try await service.initialize(config: settings.elmConfig) { [weak self] message in
                self?.state = .connecting(message)
            }
            info = service.info
            supportedPIDs = service.supportedPIDs
            singleResponseActive = service.singleResponseActive
            consecutiveFailures = 0
            scheduler.reset()
            if !isRecording { trip.reset() }
            hadSession = true
            state = .connected
            appendLog("Calculateur connecté – \(info.protocolInfo.name) – \(supportedPIDs.count) PID supportés")
            applyIdleTimer()
            startPolling()
        } catch {
            let text = describe(error)
            state = .failed(text)
            appendLog("Échec de l'initialisation : \(text)")
            scheduleInitRetry()
        }
    }

    /// Contact coupé, calculateur muet… : nouvel essai régulier tant que la liaison adaptateur est ouverte.
    private func scheduleInitRetry() {
        guard settings.autoConnect, !userDisconnected else { return }
        retryTask?.cancel()
        retryTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            guard let self = self, !Task.isCancelled, !self.userDisconnected else { return }
            guard case .failed = self.state, self.elm?.isOpen == true else { return }
            await self.initializeSession()
        }
    }

    // MARK: - Relevé des données

    private func startPolling() {
        pollTask?.cancel()
        pollTask = Task { [weak self] in
            await self?.pollLoop()
        }
    }

    private func pollLoop() async {
        var lastVoltage = Date.distantPast
        while !Task.isCancelled {
            guard state.isConnected, let service = service else { return }
            if pauseCount > 0 || terminalActive {
                try? await Task.sleep(nanoseconds: 200_000_000)
                continue
            }
            if Date().timeIntervalSince(lastVoltage) > 3 {
                lastVoltage = Date()
                if let voltage = await service.readBatteryVoltage() {
                    setValue(Computed.battery, voltage, at: Date())
                }
                continue
            }
            guard let pid = scheduler.next(periods: currentPeriods()) else {
                try? await Task.sleep(nanoseconds: 300_000_000)
                continue
            }
            do {
                let data = try await service.readPID(pid)
                countRequest()
                if let data = data {
                    consecutiveFailures = 0
                    apply(pid: pid, data: data)
                } else {
                    consecutiveFailures += 1
                }
            } catch {
                if let obdError = error as? OBDError {
                    switch obdError {
                    case .disconnected, .notConnected:
                        return
                    default:
                        break
                    }
                }
                consecutiveFailures += 1
            }
            if singleResponseActive != service.singleResponseActive {
                singleResponseActive = service.singleResponseActive
            }
            if consecutiveFailures >= 8 {
                let recovered = await recoverECU()
                if !recovered { return }
            }
        }
    }

    private func recoverECU() async -> Bool {
        guard let service = service else { return false }
        appendLog("Le calculateur ne répond plus : tentative de reconnexion")
        while !Task.isCancelled && !userDisconnected && elm?.isOpen == true {
            state = .reconnecting("Le calculateur ne répond plus (contact coupé ?). Nouvelle tentative…")
            do {
                try await service.initialize(config: settings.elmConfig) { _ in }
                info = service.info
                supportedPIDs = service.supportedPIDs
                consecutiveFailures = 0
                scheduler.reset()
                state = .connected
                appendLog("Calculateur de nouveau joignable")
                return true
            } catch {
                state = .reconnecting("En attente du calculateur… \(describe(error))")
                try? await Task.sleep(nanoseconds: 5_000_000_000)
            }
        }
        return false
    }

    /// PID à interroger et leur période selon l'écran affiché et l'enregistrement.
    private func currentPeriods() -> [UInt8: Int] {
        let dashboardPIDs = Set(settings.dashboardSignals.compactMap { PIDCatalog.byID[$0]?.pid })
        var needed: Set<UInt8> = [0x0C, 0x0D, 0x0B, 0x0F, 0x10, 0x03, 0x5E, 0x33, 0x44, 0x01]
        if settings.dashboardSignals.contains(Computed.power) { needed.formUnion([0x62, 0x63]) }
        var result: [UInt8: Int] = [:]
        for pid in supportedPIDs where !PIDCatalog.isSupportMask(pid) {
            var period = settings.period(for: pid)
            if period < 0 { continue }
            let shown = dashboardPIDs.contains(pid) || needed.contains(pid)
            if !isRecording && !allDataVisible && !shown { continue }
            if pid == 0x0C || pid == 0x0D { period = period == 0 ? 0 : 1 }
            if dashboardPIDs.contains(pid) && period > 3 { period = 3 }
            result[pid] = period
        }
        return result
    }

    private func apply(pid: UInt8, data: [UInt8]) {
        let now = Date()
        rawData[pid] = data
        for signal in PIDCatalog.signals(for: pid) {
            if let value = signal.decode(data) {
                setValue(signal.id, value, at: now)
            }
        }
        if [0x0C, 0x0D, 0x0B, 0x10, 0x5E].contains(pid) {
            updateComputed(at: now)
        }
    }

    private func setValue(_ id: String, _ value: Double, at date: Date) {
        guard value.isFinite else { return }
        live[id] = LiveValue(value: value, date: date)
        var series = history[id] ?? []
        series.append(value)
        if series.count > historyLength { series.removeFirst(series.count - historyLength) }
        history[id] = series
    }

    private func updateComputed(at date: Date) {
        var values: [String: Double] = [:]
        for (key, entry) in live where date.timeIntervalSince(entry.date) < 10 {
            values[key] = entry.value
        }
        let rate = FuelEstimator.fuelRateLH(values: values, fuel: settings.fuelKind,
                                             displacementL: settings.displacement,
                                             ve: settings.volumetricEfficiency)
        if let rate = rate { setValue(Computed.fuelRate, rate, at: date) }
        if let per100 = FuelEstimator.litersPer100(rateLH: rate, speedKmh: values["0D"]) {
            setValue(Computed.fuelPer100, per100, at: date)
        } else {
            live[Computed.fuelPer100] = nil
        }
        if let map = values["0B"] {
            let baro = values["33"] ?? 101.3
            setValue(Computed.boost, (map - baro) / 100, at: date)
        }
        if let torque = values["62"], let reference = values["63"], let rpm = values["0C"] {
            let kW = torque / 100 * reference * rpm / 9549
            setValue(Computed.power, max(0, kW * 1.36), at: date)
        }
        trip.update(at: date, speedKmh: values["0D"], rpm: values["0C"], fuelRateLH: rate)
        setValue(Computed.tripDistance, trip.distanceKm, at: date)
        if let average = trip.averageLitersPer100 {
            setValue(Computed.tripAverage, average, at: date)
        }
    }

    private func countRequest() {
        let now = Date()
        requestStamps.append(now)
        requestStamps.removeAll { now.timeIntervalSince($0) > 5 }
        requestsPerSecond = Double(requestStamps.count) / 5
    }

    // MARK: - Valeurs pour l'interface

    func value(_ id: String) -> Double? { live[id]?.value }

    func isFresh(_ id: String) -> Bool {
        guard let entry = live[id] else { return false }
        return Date().timeIntervalSince(entry.date) < 15
    }

    /// Signaux disponibles (connecté : PID supportés ; sinon tout le catalogue).
    var availableSignals: [SignalDef] {
        let computedIDs: Set<String> = [Computed.battery, Computed.fuelRate, Computed.fuelPer100, Computed.boost,
                                        Computed.tripDistance, Computed.tripAverage, Computed.power]
        if supportedPIDs.isEmpty { return PIDCatalog.signals }
        return PIDCatalog.signals.filter { signal in
            if let pid = signal.pid { return supportedPIDs.contains(pid) }
            return computedIDs.contains(signal.id)
        }
    }

    // MARK: - Enregistrement

    func startRecording() {
        guard !isRecording, state.isConnected else { return }
        var signals: [SignalDef] = []
        for pid in supportedPIDs.sorted() where !PIDCatalog.isSupportMask(pid) && settings.period(for: pid) >= 0 {
            signals += PIDCatalog.signals(for: pid)
        }
        let computed = [Computed.battery, Computed.fuelRate, Computed.fuelPer100, Computed.boost, Computed.tripDistance, Computed.tripAverage]
        for id in computed {
            if id == Computed.boost && !supportedPIDs.contains(0x0B) { continue }
            if let signal = PIDCatalog.byID[id] { signals.append(signal) }
        }
        do {
            let meta = try recorder.start(signals: signals, engineName: settings.engine.name,
                                          protocolName: info.protocolInfo.name,
                                          excelFR: settings.csvExcelFR, gps: settings.gpsLogging)
            trip.reset()
            isRecording = true
            recordingStart = meta.start
            recordedRows = 0
            activeSessionID = meta.id
            if settings.gpsLogging || settings.backgroundRecording {
                location.start(background: settings.backgroundRecording)
            }
            startRecordLoop()
            applyIdleTimer()
            appendLog("Enregistrement démarré : \(meta.id).csv (\(signals.count) colonnes)")
        } catch {
            lastError = "Impossible de créer le fichier d'enregistrement : \(error.localizedDescription)"
        }
    }

    func stopRecording() {
        guard isRecording else { return }
        recordTask?.cancel()
        recordTask = nil
        writeRow()
        lastFinishedSession = recorder.stop(trip: trip)
        isRecording = false
        recordingStart = nil
        activeSessionID = nil
        location.stop()
        sessionsVersion += 1
        applyIdleTimer()
        appendLog("Enregistrement terminé (\(recordedRows) lignes)")
    }

    private func startRecordLoop() {
        recordTask?.cancel()
        recordTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self = self else { return }
                self.writeRow()
                let rate = max(0.5, min(10, self.settings.logRateHz))
                try? await Task.sleep(nanoseconds: UInt64(1_000_000_000 / rate))
            }
        }
    }

    private func writeRow() {
        let now = Date()
        var values: [String: Double] = [:]
        for (key, entry) in live where now.timeIntervalSince(entry.date) < 20 {
            values[key] = entry.value
        }
        recorder.append(date: now, values: values, location: settings.gpsLogging ? location.lastLocation : nil)
        recorder.updateStats(trip: trip)
        recordedRows = recorder.meta?.rowCount ?? recordedRows
    }

    func applyIdleTimer() {
        UIApplication.shared.isIdleTimerDisabled = settings.keepScreenOn && (isRecording || state.isConnected)
    }

    // MARK: - Diagnostic (polling suspendu pendant les opérations)

    private func runOperation<T>(_ title: String, _ body: (OBDService) async throws -> T) async throws -> T {
        guard let service = service, state.isConnected else { throw OBDError.notConnected }
        pauseCount += 1
        operationInProgress = title
        defer {
            pauseCount -= 1
            operationInProgress = nil
        }
        return try await body(service)
    }

    func readDTCs() async {
        var report = DTCReport()
        do {
            report = try await runOperation("Lecture des codes défaut…") { service in
                var r = DTCReport()
                r.monitor = try await service.readMonitorStatus()
                if let stored = try await service.readDTCs(service: 0x03) {
                    r.stored = stored.map { DTCInfo(code: $0.code, ecu: $0.ecu, kind: .stored) }
                }
                if let pending = try await service.readDTCs(service: 0x07) {
                    r.pending = pending.map { DTCInfo(code: $0.code, ecu: $0.ecu, kind: .pending) }
                } else {
                    r.pending = nil
                }
                if service.protocolInfo.isCAN {
                    r.permanentChecked = true
                    if let permanent = try await service.readDTCs(service: 0x0A) {
                        r.permanent = permanent.map { DTCInfo(code: $0.code, ecu: $0.ecu, kind: .permanent) }
                    }
                }
                r.freezeFrame = await service.readFreezeFrame()
                return r
            }
        } catch {
            report.error = describe(error)
        }
        report.date = Date()
        dtcReport = report
        if let monitor = report.monitor {
            setValue("01M", monitor.milOn ? 1 : 0, at: Date())
            setValue("01N", Double(monitor.dtcCount), at: Date())
        }
    }

    func clearDTCs() async -> Bool {
        do {
            let ok = try await runOperation("Effacement des codes défaut…") { service in
                try await service.clearDTCs()
            }
            appendLog(ok ? "Codes défaut effacés" : "Effacement refusé par le calculateur")
            await readDTCs()
            return ok
        } catch {
            lastError = describe(error)
            return false
        }
    }

    func readVehicleInfo() async {
        do {
            vehicleInfo = try await runOperation("Lecture de l'identification…") { service in
                await service.readVehicleInfo()
            }
        } catch {
            lastError = describe(error)
        }
    }

    func readMode06() async {
        do {
            mode06Results = try await runOperation("Lecture des tests embarqués…") { service in
                await service.readMode06()
            }
        } catch {
            lastError = describe(error)
        }
    }

    // MARK: - Terminal

    func sendTerminal(_ command: String) async -> String {
        guard let elm = elm, elm.isOpen else { return "Non connecté à l'adaptateur." }
        let compact = command.uppercased().replacingOccurrences(of: " ", with: "")
        let readOnly = ["ATRV", "ATI", "AT@1", "ATDP", "ATDPN", "ATIGN"]
        if compact.hasPrefix("AT") && !readOnly.contains(compact) {
            terminalDirty = true
        }
        do {
            let response = try await elm.send(command, timeout: 12)
            var text = response.lines.joined(separator: "\n")
            if let status = response.status {
                text += (text.isEmpty ? "" : "\n") + status.message
            }
            return text.isEmpty ? "(réponse vide)" : text
        } catch {
            return "Erreur : \(describe(error))"
        }
    }

    /// Des commandes AT ont pu changer la configuration : on repart d'une initialisation propre.
    private func reinitializeAfterTerminal() async {
        guard elm?.isOpen == true else { return }
        appendLog("Réglages modifiés dans le terminal : réinitialisation de l'adaptateur")
        await initializeSession()
    }

    // MARK: - Journal

    func appendLog(_ line: String) {
        logLines.append("\(logTimeFormatter.string(from: Date()))  \(line)")
        if logLines.count > 800 { logLines.removeFirst(logLines.count - 800) }
    }

    func clearLog() { logLines = [] }

    func exportLog() -> URL? {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("journal-obd.txt")
        var header = "OBD Clio – journal de communication\n"
        header += "Adaptateur : \(info.elmVersion) \(info.deviceDescription)\n"
        header += "Protocole : \(info.protocolInfo.name) (\(info.protocolDescription))\n"
        header += "Calculateurs : \(info.ecus.joined(separator: ", "))\n\n"
        let text = header + logLines.joined(separator: "\n")
        do {
            try text.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }

    func describe(_ error: Error) -> String {
        (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
    }
}
