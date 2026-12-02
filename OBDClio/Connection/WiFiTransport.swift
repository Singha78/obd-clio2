import Foundation
import Network

/// Adaptateur ELM327 WiFi (TCP, en général 192.168.0.10:35000).
/// L'iPhone doit d'abord être connecté au réseau WiFi de l'adaptateur (ex. « WiFi_OBDII »).
final class WiFiTransport: OBDTransport {
    let events: AsyncStream<TransportEvent>
    private let continuation: AsyncStream<TransportEvent>.Continuation
    private let host: String
    private let port: UInt16
    private var connection: NWConnection?
    private var readyTimeout: DispatchWorkItem?
    private var isReady = false

    var displayName: String { "WiFi \(host):\(port)" }

    init(host: String, port: Int) {
        let pair = makeEventStream()
        events = pair.0
        continuation = pair.1
        self.host = host.trimmingCharacters(in: .whitespaces)
        self.port = UInt16(clamping: port)
    }

    func open() {
        guard let nwPort = NWEndpoint.Port(rawValue: port), !host.isEmpty else {
            continuation.yield(.state(.disconnected("Adresse ou port WiFi invalide.")))
            return
        }
        continuation.yield(.state(.connecting("Connexion à \(host):\(port)…")))
        let tcp = NWProtocolTCP.Options()
        tcp.noDelay = true
        tcp.connectionTimeout = 8
        let parameters = NWParameters(tls: nil, tcp: tcp)
        let conn = NWConnection(host: NWEndpoint.Host(host), port: nwPort, using: parameters)
        connection = conn
        conn.stateUpdateHandler = { [weak self] state in
            self?.handle(state)
        }
        conn.start(queue: .main)

        let work = DispatchWorkItem { [weak self] in
            guard let self = self, !self.isReady else { return }
            self.fail("Adaptateur WiFi injoignable. L'iPhone est-il connecté au WiFi de l'adaptateur ? L'accès au réseau local est-il autorisé (Réglages > Confidentialité > Réseau local) ?")
        }
        readyTimeout = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 10, execute: work)
    }

    func close() {
        readyTimeout?.cancel()
        isReady = false
        connection?.stateUpdateHandler = nil
        connection?.cancel()
        connection = nil
        continuation.yield(.state(.disconnected(nil)))
    }

    func write(_ data: Data) {
        connection?.send(content: data, completion: .contentProcessed { [weak self] error in
            if let error = error {
                self?.continuation.yield(.log("Erreur d'envoi WiFi : \(error.localizedDescription)"))
            }
        })
    }

    private func handle(_ state: NWConnection.State) {
        switch state {
        case .ready:
            isReady = true
            readyTimeout?.cancel()
            continuation.yield(.state(.connected(displayName)))
            receiveLoop()
        case .waiting(let error):
            continuation.yield(.log("WiFi en attente : \(error.localizedDescription)"))
        case .failed(let error):
            fail("Connexion WiFi perdue : \(error.localizedDescription)")
        case .cancelled:
            break
        default:
            break
        }
    }

    private func receiveLoop() {
        connection?.receive(minimumIncompleteLength: 1, maximumLength: 4096) { [weak self] data, _, isComplete, error in
            guard let self = self else { return }
            if let data = data, !data.isEmpty {
                self.continuation.yield(.data(data))
            }
            if isComplete || error != nil {
                self.fail(error.map { "Connexion WiFi fermée : \($0.localizedDescription)" } ?? "L'adaptateur a fermé la connexion.")
            } else {
                self.receiveLoop()
            }
        }
    }

    private func fail(_ message: String) {
        readyTimeout?.cancel()
        isReady = false
        connection?.stateUpdateHandler = nil
        connection?.cancel()
        connection = nil
        continuation.yield(.state(.disconnected(message)))
    }
}
