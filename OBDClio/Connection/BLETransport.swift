import Foundation
import CoreBluetooth

/// Adaptateur ELM327 en Bluetooth Low Energy (BLE 4.0+).
/// Remarque : les adaptateurs « Bluetooth classique » (SPP) ne sont pas utilisables sur iPhone.
final class BLETransport: NSObject, OBDTransport {
    let events: AsyncStream<TransportEvent>
    private let continuation: AsyncStream<TransportEvent>.Continuation

    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var writeCharacteristic: CBCharacteristic?
    private var notifyCharacteristic: CBCharacteristic?
    private var writeType: CBCharacteristicWriteType = .withResponse
    private var discovered: [UUID: CBPeripheral] = [:]
    private var pendingServiceCount = 0
    private var wantsScan = false
    private var targetID: UUID?
    private var connectTimeout: DispatchWorkItem?
    private(set) var connectedName = ""

    var displayName: String { connectedName.isEmpty ? "Bluetooth LE" : connectedName }

    /// Couples (service, écriture, notification) connus des adaptateurs ELM327 BLE.
    private static let knownProfiles: [(service: String, write: String, notify: String)] = [
        ("FFF0", "FFF2", "FFF1"),
        ("FFE0", "FFE1", "FFE1"),
        ("18F0", "2AF1", "2AF0"),
        ("E7810A71-73AE-499D-8C15-FAA9AEF0C3F2", "BEF8D6C9-9C21-4C9E-B632-BD58C1009F9F", "BEF8D6C9-9C21-4C9E-B632-BD58C1009F9F")
    ]
    private static let ignoredServices: Set<CBUUID> = [CBUUID(string: "1800"), CBUUID(string: "1801"),
                                                        CBUUID(string: "180A"), CBUUID(string: "180F")]

    /// - remembered : identifiant du dernier adaptateur utilisé (connexion directe sans recherche).
    init(remembered: UUID?) {
        let pair = makeEventStream()
        events = pair.0
        continuation = pair.1
        targetID = remembered
        super.init()
    }

    // MARK: - OBDTransport

    func open() {
        if central == nil {
            central = CBCentralManager(delegate: self, queue: nil)
        } else {
            startIfReady()
        }
    }

    func close() {
        wantsScan = false
        targetID = nil
        connectTimeout?.cancel()
        if central != nil, central.isScanning { central.stopScan() }
        if let p = peripheral {
            central?.cancelPeripheralConnection(p)
        }
        peripheral = nil
        writeCharacteristic = nil
        notifyCharacteristic = nil
        continuation.yield(.state(.disconnected(nil)))
    }

    func write(_ data: Data) {
        guard let p = peripheral, let characteristic = writeCharacteristic else { return }
        let maxLength = max(20, p.maximumWriteValueLength(for: writeType))
        var offset = 0
        while offset < data.count {
            let end = min(offset + maxLength, data.count)
            p.writeValue(data.subdata(in: offset..<end), for: characteristic, type: writeType)
            offset = end
        }
    }

    // MARK: - Recherche / connexion

    func startScan() {
        wantsScan = true
        targetID = nil
        startIfReady()
    }

    func stopScan() {
        wantsScan = false
        if central != nil, central.isScanning { central.stopScan() }
    }

    func connect(to id: UUID) {
        stopScan()
        targetID = id
        startIfReady()
    }

    private func startIfReady() {
        guard central != nil, central.state == .poweredOn else { return }
        if let id = targetID {
            if let known = discovered[id] {
                connectPeripheral(known)
            } else if let retrieved = central.retrievePeripherals(withIdentifiers: [id]).first {
                connectPeripheral(retrieved)
            } else {
                // Adaptateur mémorisé introuvable : on recherche.
                wantsScan = true
                targetID = nil
                beginScan()
            }
        } else if wantsScan {
            beginScan()
        }
    }

    private func beginScan() {
        guard !central.isScanning else { return }
        continuation.yield(.state(.connecting("Recherche des adaptateurs Bluetooth…")))
        central.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
    }

    private func connectPeripheral(_ p: CBPeripheral) {
        peripheral = p
        connectedName = p.name ?? "Adaptateur BLE"
        continuation.yield(.state(.connecting("Connexion à \(connectedName)…")))
        central.connect(p, options: nil)
        connectTimeout?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self = self, self.notifyCharacteristic == nil else { return }
            if let p = self.peripheral { self.central.cancelPeripheralConnection(p) }
            self.continuation.yield(.state(.disconnected("L'adaptateur ne répond pas (contact mis ? adaptateur alimenté ?)")))
        }
        connectTimeout = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 15, execute: work)
    }

    // MARK: - Sélection des caractéristiques

    private func selectCharacteristics(of p: CBPeripheral) {
        let services = p.services ?? []
        for profile in BLETransport.knownProfiles {
            guard let service = services.first(where: { $0.uuid == CBUUID(string: profile.service) }) else { continue }
            let characteristics = service.characteristics ?? []
            let write = characteristics.first(where: { $0.uuid == CBUUID(string: profile.write) })
            let notify = characteristics.first(where: { $0.uuid == CBUUID(string: profile.notify) })
            if let w = write, let n = notify, canWrite(w), canNotify(n) {
                finishSetup(p, write: w, notify: n)
                return
            }
        }
        // Repli générique : une caractéristique « notify » et une « write », de préférence dans le même service.
        for service in services where !BLETransport.ignoredServices.contains(service.uuid) {
            let characteristics = service.characteristics ?? []
            if let n = characteristics.first(where: canNotify), let w = characteristics.first(where: canWrite) {
                finishSetup(p, write: w, notify: n)
                return
            }
        }
        let all = services.filter { !BLETransport.ignoredServices.contains($0.uuid) }.flatMap { $0.characteristics ?? [] }
        if let n = all.first(where: canNotify), let w = all.first(where: canWrite) {
            finishSetup(p, write: w, notify: n)
            return
        }
        continuation.yield(.log("Services trouvés : \(services.map { $0.uuid.uuidString }.joined(separator: ", "))"))
        central.cancelPeripheralConnection(p)
        continuation.yield(.state(.disconnected("Cet appareil ne ressemble pas à un adaptateur OBD ELM327 BLE.")))
    }

    private func canWrite(_ c: CBCharacteristic) -> Bool {
        c.properties.contains(.write) || c.properties.contains(.writeWithoutResponse)
    }

    private func canNotify(_ c: CBCharacteristic) -> Bool {
        c.properties.contains(.notify) || c.properties.contains(.indicate)
    }

    private func finishSetup(_ p: CBPeripheral, write: CBCharacteristic, notify: CBCharacteristic) {
        writeCharacteristic = write
        notifyCharacteristic = notify
        writeType = write.properties.contains(.writeWithoutResponse) ? .withoutResponse : .withResponse
        continuation.yield(.log("BLE : écriture \(write.uuid.uuidString), notification \(notify.uuid.uuidString)"))
        p.setNotifyValue(true, for: notify)
    }
}

// MARK: - CBCentralManagerDelegate

extension BLETransport: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            startIfReady()
        case .poweredOff:
            continuation.yield(.state(.disconnected("Le Bluetooth est désactivé.")))
        case .unauthorized:
            continuation.yield(.state(.disconnected("Accès Bluetooth refusé : autorisez-le dans Réglages > Confidentialité > Bluetooth.")))
        case .unsupported:
            continuation.yield(.state(.disconnected("Bluetooth LE non disponible sur cet appareil.")))
        default:
            break
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        let advertisedName = advertisementData[CBAdvertisementDataLocalNameKey] as? String
        guard let name = peripheral.name ?? advertisedName, !name.isEmpty else { return }
        discovered[peripheral.identifier] = peripheral
        continuation.yield(.discovered(DiscoveredDevice(id: peripheral.identifier, name: name, rssi: RSSI.intValue)))
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.delegate = self
        continuation.yield(.state(.connecting("Lecture des services de \(connectedName)…")))
        peripheral.discoverServices(nil)
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        connectTimeout?.cancel()
        continuation.yield(.state(.disconnected("Connexion impossible : \(error?.localizedDescription ?? "erreur inconnue")")))
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        connectTimeout?.cancel()
        writeCharacteristic = nil
        notifyCharacteristic = nil
        let reason = error.map { "Adaptateur déconnecté : \($0.localizedDescription)" }
        continuation.yield(.state(.disconnected(reason)))
    }
}

// MARK: - CBPeripheralDelegate

extension BLETransport: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        let services = peripheral.services ?? []
        if services.isEmpty {
            selectCharacteristics(of: peripheral)
            return
        }
        pendingServiceCount = services.count
        for service in services {
            peripheral.discoverCharacteristics(nil, for: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        pendingServiceCount -= 1
        if pendingServiceCount <= 0 {
            selectCharacteristics(of: peripheral)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
        guard characteristic.uuid == notifyCharacteristic?.uuid else { return }
        connectTimeout?.cancel()
        if let error = error {
            continuation.yield(.state(.disconnected("Notifications refusées : \(error.localizedDescription)")))
            return
        }
        continuation.yield(.state(.connected(connectedName)))
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard error == nil, let value = characteristic.value, !value.isEmpty else { return }
        continuation.yield(.data(value))
    }
}
