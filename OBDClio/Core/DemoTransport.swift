import Foundation

/// Liaison simulée : un faux ELM327 branché sur une Clio 2 virtuelle (mode démo et tests).
final class DemoTransport: OBDTransport {
    let events: AsyncStream<TransportEvent>
    private let continuation: AsyncStream<TransportEvent>.Continuation
    private let simulator: SimulatedELM
    private var inputBuffer = ""
    private var isOpen = false

    var displayName: String { "Démo (Clio 2 simulée)" }

    init(fastMode: Bool = false) {
        let pair = makeEventStream()
        events = pair.0
        continuation = pair.1
        simulator = SimulatedELM(fastMode: fastMode)
    }

    func open() {
        isOpen = true
        continuation.yield(.state(.connecting("Démarrage du simulateur…")))
        let delay: TimeInterval = simulator.fastMode ? 0 : 0.4
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self = self, self.isOpen else { return }
            self.continuation.yield(.state(.connected("Simulateur Clio 2")))
        }
    }

    func close() {
        guard isOpen else { return }
        isOpen = false
        continuation.yield(.state(.disconnected(nil)))
    }

    func write(_ data: Data) {
        guard isOpen else { return }
        inputBuffer += String(decoding: data, as: UTF8.self)
        while let index = inputBuffer.firstIndex(of: "\r") {
            let command = String(inputBuffer[..<index])
            inputBuffer.removeSubrange(...index)
            let result = simulator.process(command)
            deliver(result.text + ">", after: result.delay)
        }
    }

    /// Livre la réponse par morceaux de 20 octets, comme un adaptateur Bluetooth LE.
    private func deliver(_ text: String, after delay: TimeInterval) {
        let bytes = Array(text.utf8)
        var chunks: [Data] = []
        var index = 0
        while index < bytes.count {
            let end = min(index + 20, bytes.count)
            chunks.append(Data(bytes[index..<end]))
            index = end
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self = self, self.isOpen else { return }
            for chunk in chunks {
                self.continuation.yield(.data(chunk))
            }
        }
    }
}
