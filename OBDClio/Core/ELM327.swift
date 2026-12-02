import Foundation

/// Couche commande de l'adaptateur ELM327 : envoie une commande, attend l'invite ">",
/// gère les délais et sérialise les échanges (une seule commande à la fois).
@MainActor
final class ELM327 {
    let transport: OBDTransport
    var onEvent: ((TransportEvent) -> Void)?
    var onLog: ((String) -> Void)?
    private(set) var isOpen = false

    private var buffer = ""
    private var pending: CheckedContinuation<String, Error>?
    private var token = 0
    private var timeoutTask: Task<Void, Never>?
    private var readerTask: Task<Void, Never>?
    private let lock = AsyncLock()
    private var needsDrain = false

    init(transport: OBDTransport) {
        self.transport = transport
    }

    /// Démarre la lecture des événements puis ouvre la liaison.
    func start() {
        guard readerTask == nil else { return }
        let stream = transport.events
        readerTask = Task { [weak self] in
            for await event in stream {
                guard let self = self else { break }
                self.handle(event)
            }
        }
        transport.open()
    }

    func stop() {
        transport.close()
        readerTask?.cancel()
        readerTask = nil
        isOpen = false
        failPending(OBDError.disconnected)
    }

    // MARK: - Envoi

    /// Envoie une commande (AT ou OBD) et renvoie la réponse analysée.
    func send(_ command: String, timeout: TimeInterval = 3) async throws -> ELMResponse {
        await lock.lock()
        defer { lock.unlock() }
        guard isOpen else { throw OBDError.notConnected }
        if needsDrain {
            // Après un délai dépassé, l'adaptateur peut encore répondre : on vide le tampon.
            needsDrain = false
            try? await Task.sleep(nanoseconds: 400_000_000)
            buffer = ""
        }
        let raw = try await exchange(command, timeout: timeout)
        return ELMResponse(command: command, raw: raw)
    }

    private func exchange(_ command: String, timeout: TimeInterval) async throws -> String {
        buffer = ""
        token &+= 1
        let current = token
        onLog?("→ \(command)")

        timeoutTask?.cancel()
        let nanoseconds = UInt64(max(0.05, timeout) * 1_000_000_000)
        timeoutTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: nanoseconds)
            if Task.isCancelled { return }
            self?.timeoutFired(current)
        }

        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<String, Error>) in
            self.pending = continuation
            self.transport.write(Data((command + "\r").utf8))
        }
    }

    // MARK: - Réception

    private func handle(_ event: TransportEvent) {
        switch event {
        case .data(let data):
            receive(data)
        case .state(let state):
            switch state {
            case .connected:
                isOpen = true
            case .disconnected:
                isOpen = false
                failPending(OBDError.disconnected)
            case .connecting:
                break
            }
            onEvent?(event)
        case .log(let text):
            onLog?(text)
        case .discovered:
            onEvent?(event)
        }
    }

    private func receive(_ data: Data) {
        let text = String(decoding: data, as: UTF8.self).replacingOccurrences(of: "\0", with: "")
        buffer += text
        while let index = buffer.firstIndex(of: ">") {
            let response = String(buffer[..<index])
            buffer.removeSubrange(...index)
            complete(response)
        }
        if buffer.count > 16_384 {
            buffer = String(buffer.suffix(4096))
        }
    }

    private func complete(_ response: String) {
        guard let continuation = pending else {
            let trimmed = response.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { onLog?("← (non sollicité) \(ELM327.printable(trimmed))") }
            return
        }
        pending = nil
        timeoutTask?.cancel()
        timeoutTask = nil
        onLog?("← \(ELM327.printable(response))")
        continuation.resume(returning: response)
    }

    private func timeoutFired(_ expected: Int) {
        guard expected == token, let continuation = pending else { return }
        pending = nil
        timeoutTask = nil
        needsDrain = true
        onLog?("⏱ délai dépassé")
        continuation.resume(throwing: OBDError.timeout)
    }

    private func failPending(_ error: Error) {
        timeoutTask?.cancel()
        timeoutTask = nil
        if let continuation = pending {
            pending = nil
            continuation.resume(throwing: error)
        }
    }

    nonisolated static func printable(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\r\r", with: "\r")
            .replacingOccurrences(of: "\r", with: " ⏎ ")
            .replacingOccurrences(of: "\n", with: " ⏎ ")
    }
}
