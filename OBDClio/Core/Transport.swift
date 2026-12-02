import Foundation

/// Appareil Bluetooth découvert pendant la recherche.
struct DiscoveredDevice: Identifiable, Equatable {
    let id: UUID
    let name: String
    var rssi: Int

    /// Nom qui ressemble à un adaptateur OBD.
    var looksLikeOBD: Bool {
        let n = name.uppercased()
        let hints = ["OBD", "ELM", "VLINK", "V-LINK", "VGATE", "ICAR", "VEEPEAK", "KONNWEI", "CARISTA", "VIECAR", "LELINK", "SCAN", "KIWI", "BLUEDRIVER", "IOS-VLINK", "ANDROID-VLINK", "OBDLINK"]
        return hints.contains { n.contains($0) }
    }
}

enum TransportState: Equatable {
    case connecting(String)
    case connected(String)
    case disconnected(String?)
}

enum TransportEvent {
    case state(TransportState)
    case data(Data)
    case discovered(DiscoveredDevice)
    case log(String)
}

/// Liaison physique vers l'adaptateur (Bluetooth LE, WiFi ou simulateur).
/// Les événements sont livrés dans l'ordre via `events` (un seul lecteur : ELM327).
protocol OBDTransport: AnyObject {
    var events: AsyncStream<TransportEvent> { get }
    var displayName: String { get }
    func open()
    func close()
    func write(_ data: Data)
}

/// Verrou asynchrone : sérialise les commandes envoyées à l'ELM327.
@MainActor
final class AsyncLock {
    private var locked = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    func lock() async {
        if !locked {
            locked = true
            return
        }
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            waiters.append(continuation)
        }
    }

    func unlock() {
        if waiters.isEmpty {
            locked = false
        } else {
            let next = waiters.removeFirst()
            next.resume()
        }
    }
}

/// Crée un flux d'événements et son point d'entrée.
func makeEventStream() -> (AsyncStream<TransportEvent>, AsyncStream<TransportEvent>.Continuation) {
    var captured: AsyncStream<TransportEvent>.Continuation?
    let stream = AsyncStream<TransportEvent>(bufferingPolicy: .unbounded) { continuation in
        captured = continuation
    }
    return (stream, captured!)
}
