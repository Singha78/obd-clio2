import Foundation
import SwiftUI

enum ConnectionType: String, CaseIterable, Identifiable {
    case bluetooth = "Bluetooth LE"
    case wifi = "WiFi"
    case demo = "Démo"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .bluetooth: return "dot.radiowaves.left.and.right"
        case .wifi: return "wifi"
        case .demo: return "play.circle"
        }
    }
}

/// Réglages persistants de l'application.
@MainActor
final class AppSettings: ObservableObject {
    private enum Keys {
        static let connectionType = "connectionType"
        static let wifiHost = "wifiHost"
        static let wifiPort = "wifiPort"
        static let lastBLEDevice = "lastBLEDevice"
        static let lastBLEName = "lastBLEName"
        static let autoConnect = "autoConnect"
        static let engineID = "engineID"
        static let ve = "volumetricEfficiency"
        static let customDisplacement = "customDisplacement"
        static let customDiesel = "customDiesel"
        static let protocolCommand = "protocolCommand"
        static let headersOn = "headersOn"
        static let singleResponse = "singleResponse"
        static let adaptiveTiming = "adaptiveTiming"
        static let logRateHz = "logRateHz"
        static let gpsLogging = "gpsLogging"
        static let backgroundRecording = "backgroundRecording"
        static let csvExcelFR = "csvExcelFR"
        static let keepScreenOn = "keepScreenOn"
        static let dashboardSignals = "dashboardSignals"
        static let periodOverrides = "periodOverrides"
    }

    private let defaults = UserDefaults.standard

    @Published var connectionType: ConnectionType { didSet { defaults.set(connectionType.rawValue, forKey: Keys.connectionType) } }
    @Published var wifiHost: String { didSet { defaults.set(wifiHost, forKey: Keys.wifiHost) } }
    @Published var wifiPort: Int { didSet { defaults.set(wifiPort, forKey: Keys.wifiPort) } }
    @Published var lastBLEDevice: String { didSet { defaults.set(lastBLEDevice, forKey: Keys.lastBLEDevice) } }
    @Published var lastBLEName: String { didSet { defaults.set(lastBLEName, forKey: Keys.lastBLEName) } }
    @Published var autoConnect: Bool { didSet { defaults.set(autoConnect, forKey: Keys.autoConnect) } }
    @Published var engineID: String { didSet { defaults.set(engineID, forKey: Keys.engineID) } }
    @Published var volumetricEfficiency: Double { didSet { defaults.set(volumetricEfficiency, forKey: Keys.ve) } }
    @Published var customDisplacement: Double { didSet { defaults.set(customDisplacement, forKey: Keys.customDisplacement) } }
    @Published var customDiesel: Bool { didSet { defaults.set(customDiesel, forKey: Keys.customDiesel) } }
    @Published var protocolCommand: String { didSet { defaults.set(protocolCommand, forKey: Keys.protocolCommand) } }
    @Published var headersOn: Bool { didSet { defaults.set(headersOn, forKey: Keys.headersOn) } }
    @Published var singleResponse: Bool { didSet { defaults.set(singleResponse, forKey: Keys.singleResponse) } }
    @Published var adaptiveTiming: Int { didSet { defaults.set(adaptiveTiming, forKey: Keys.adaptiveTiming) } }
    @Published var logRateHz: Double { didSet { defaults.set(logRateHz, forKey: Keys.logRateHz) } }
    @Published var gpsLogging: Bool { didSet { defaults.set(gpsLogging, forKey: Keys.gpsLogging) } }
    @Published var backgroundRecording: Bool { didSet { defaults.set(backgroundRecording, forKey: Keys.backgroundRecording) } }
    @Published var csvExcelFR: Bool { didSet { defaults.set(csvExcelFR, forKey: Keys.csvExcelFR) } }
    @Published var keepScreenOn: Bool { didSet { defaults.set(keepScreenOn, forKey: Keys.keepScreenOn) } }
    @Published var dashboardSignals: [String] { didSet { defaults.set(dashboardSignals, forKey: Keys.dashboardSignals) } }
    @Published var periodOverrides: [String: Int] { didSet { defaults.set(periodOverrides, forKey: Keys.periodOverrides) } }

    init() {
        let d = UserDefaults.standard
        connectionType = ConnectionType(rawValue: d.string(forKey: Keys.connectionType) ?? "") ?? .bluetooth
        wifiHost = d.string(forKey: Keys.wifiHost) ?? "192.168.0.10"
        wifiPort = d.object(forKey: Keys.wifiPort) as? Int ?? 35000
        lastBLEDevice = d.string(forKey: Keys.lastBLEDevice) ?? ""
        lastBLEName = d.string(forKey: Keys.lastBLEName) ?? ""
        autoConnect = d.object(forKey: Keys.autoConnect) as? Bool ?? true
        let engine = d.string(forKey: Keys.engineID) ?? "D4F"
        engineID = engine
        volumetricEfficiency = d.object(forKey: Keys.ve) as? Double ?? EngineProfile.find(engine).defaultVE
        customDisplacement = d.object(forKey: Keys.customDisplacement) as? Double ?? 1.4
        customDiesel = d.object(forKey: Keys.customDiesel) as? Bool ?? false
        protocolCommand = d.string(forKey: Keys.protocolCommand) ?? "ATSPA5"
        headersOn = d.object(forKey: Keys.headersOn) as? Bool ?? true
        singleResponse = d.object(forKey: Keys.singleResponse) as? Bool ?? true
        adaptiveTiming = d.object(forKey: Keys.adaptiveTiming) as? Int ?? 1
        logRateHz = d.object(forKey: Keys.logRateHz) as? Double ?? 2
        gpsLogging = d.object(forKey: Keys.gpsLogging) as? Bool ?? true
        backgroundRecording = d.object(forKey: Keys.backgroundRecording) as? Bool ?? true
        csvExcelFR = d.object(forKey: Keys.csvExcelFR) as? Bool ?? true
        keepScreenOn = d.object(forKey: Keys.keepScreenOn) as? Bool ?? true
        let fuel = EngineProfile.find(engine).fuel
        dashboardSignals = d.stringArray(forKey: Keys.dashboardSignals) ?? AppSettings.defaultDashboard(for: fuel)
        periodOverrides = d.dictionary(forKey: Keys.periodOverrides) as? [String: Int] ?? [:]
    }

    // MARK: - Valeurs dérivées

    var engine: EngineProfile { EngineProfile.find(engineID) }
    var isCustomEngine: Bool { engineID == "CUSTOM" }
    var displacement: Double { isCustomEngine ? customDisplacement : engine.displacementL }
    var fuelKind: FuelKind { isCustomEngine ? (customDiesel ? .diesel : .petrol) : engine.fuel }
    var redline: Double { engine.redline }

    var elmConfig: ELMConfig {
        ELMConfig(protocolCommand: protocolCommand, headers: headersOn,
                  singleResponse: singleResponse, adaptiveTiming: adaptiveTiming)
    }

    static func defaultDashboard(for fuel: FuelKind) -> [String] {
        switch fuel {
        case .petrol:
            return ["05", "04", "11", "0B", "0F", "0E", "14V", "06", "07", Computed.battery, Computed.fuelPer100, Computed.tripAverage]
        case .diesel:
            return ["05", "04", "0B", Computed.boost, "23", "0F", "11", Computed.battery, Computed.tripDistance]
        }
    }

    /// Période d'interrogation d'un PID (réglage utilisateur ou valeur par défaut).
    func period(for pid: UInt8) -> Int {
        periodOverrides[String(format: "%02X", pid)] ?? PIDCatalog.defaultPeriod(for: pid)
    }

    func setPeriod(_ period: Int?, for pid: UInt8) {
        let key = String(format: "%02X", pid)
        if let period = period { periodOverrides[key] = period } else { periodOverrides[key] = nil }
    }

    func resetEngineDefaults() {
        volumetricEfficiency = engine.defaultVE
        dashboardSignals = AppSettings.defaultDashboard(for: fuelKind)
    }
}
