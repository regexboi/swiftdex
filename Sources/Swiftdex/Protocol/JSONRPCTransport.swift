import Foundation

struct JSONRPCErrorPayload: Codable, Error {
    let code: Int
    let message: String
    let data: JSONValue?
}

extension JSONRPCErrorPayload: LocalizedError {
    var errorDescription: String? {
        if let data {
            return "\(message) (\(data.description))"
        }
        return message
    }
}

struct JSONRPCServerRequest {
    let id: JSONValue
    let method: String
    let params: JSONValue?
}

struct JSONRPCNotification {
    let method: String
    let params: JSONValue?
}

private struct IncomingMessage: Decodable {
    let id: JSONValue?
    let result: JSONValue?
    let error: JSONRPCErrorPayload?
    let method: String?
    let params: JSONValue?
}

private struct OutgoingRequest<Params: Encodable>: Encodable {
    let jsonrpc = "2.0"
    let id: Int
    let method: String
    let params: Params?
}

private struct OutgoingNotification<Params: Encodable>: Encodable {
    let jsonrpc = "2.0"
    let method: String
    let params: Params?
}

private struct OutgoingErrorResponse: Encodable {
    let jsonrpc = "2.0"
    let id: JSONValue
    let error: JSONRPCErrorPayload
}

final class JSONRPCTransport: @unchecked Sendable {
    private let input: FileHandle
    private let output: FileHandle
    private let queue = DispatchQueue(label: "Swiftdex.JSONRPCTransport")
    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()

    private var buffer = Data()
    private var nextRequestID = 1
    private var pending: [String: (Result<JSONValue, Error>) -> Void] = [:]
    private var isClosed = false

    var onNotification: ((JSONRPCNotification) -> Void)?
    var onServerRequest: ((JSONRPCServerRequest) -> Void)?
    var onClosed: ((Error?) -> Void)?

    init(input: FileHandle, output: FileHandle) {
        self.input = input
        self.output = output
    }

    func start() {
        input.readabilityHandler = { [weak self] handle in
            self?.consume(handle.availableData)
        }
    }

    func stop() {
        queue.sync {
            guard !isClosed else { return }
            isClosed = true
            input.readabilityHandler = nil
            finishPending(with: NSError(domain: "Swiftdex.JSONRPCTransport", code: -999, userInfo: [NSLocalizedDescriptionKey: "Transport stopped"]))
        }
    }

    func sendRequest<Params: Encodable, Response: Decodable>(
        method: String,
        params: Params?,
        responseType: Response.Type
    ) async throws -> Response {
        let requestID = queue.sync { () -> Int in
            let value = nextRequestID
            nextRequestID += 1
            return value
        }

        let resultValue: JSONValue = try await withCheckedThrowingContinuation { continuation in
            queue.async {
                self.pending[String(requestID)] = { result in
                    continuation.resume(with: result)
                }

                do {
                    try self.writeLocked(OutgoingRequest(id: requestID, method: method, params: params))
                } catch {
                    let callback = self.pending.removeValue(forKey: String(requestID))
                    callback?(.failure(error))
                }
            }
        }

        return try resultValue.decode(Response.self)
    }

    func sendNotification<Params: Encodable>(method: String, params: Params?) throws {
        try queue.sync {
            try writeLocked(OutgoingNotification(method: method, params: params))
        }
    }

    func sendErrorResponse(id: JSONValue, code: Int, message: String, data: JSONValue? = nil) throws {
        try queue.sync {
            try writeLocked(OutgoingErrorResponse(id: id, error: JSONRPCErrorPayload(code: code, message: message, data: data)))
        }
    }

    private func consume(_ data: Data) {
        queue.async {
            if data.isEmpty {
                self.closeLocked(error: nil)
                return
            }

            self.buffer.append(data)

            while let newlineIndex = self.buffer.firstIndex(of: 0x0A) {
                let lineData = self.buffer.prefix(upTo: newlineIndex)
                self.buffer.removeSubrange(...newlineIndex)

                guard !lineData.isEmpty else { continue }
                self.handleLineLocked(Data(lineData))
            }
        }
    }

    private func handleLineLocked(_ lineData: Data) {
        do {
            let message = try decoder.decode(IncomingMessage.self, from: lineData)

            if let method = message.method, let id = message.id {
                onServerRequest?(JSONRPCServerRequest(id: id, method: method, params: message.params))
                return
            }

            if let method = message.method {
                onNotification?(JSONRPCNotification(method: method, params: message.params))
                return
            }

            if let id = message.id {
                let callback = pending.removeValue(forKey: id.identifierString)
                if let error = message.error {
                    callback?(.failure(error))
                } else if let result = message.result {
                    callback?(.success(result))
                } else {
                    callback?(.failure(NSError(domain: "Swiftdex.JSONRPCTransport", code: -2, userInfo: [NSLocalizedDescriptionKey: "Response missing result and error"])))
                }
            }
        } catch {
            onNotification?(JSONRPCNotification(method: "error", params: .object([
                "message": .string("Failed to decode server payload"),
                "details": .string(String(decoding: lineData, as: UTF8.self))
            ])))
        }
    }

    private func writeLocked<T: Encodable>(_ value: T) throws {
        guard !isClosed else {
            throw NSError(domain: "Swiftdex.JSONRPCTransport", code: -1, userInfo: [NSLocalizedDescriptionKey: "Transport is closed"])
        }

        var data = try encoder.encode(value)
        data.append(0x0A)
        try output.write(contentsOf: data)
    }

    private func closeLocked(error: Error?) {
        guard !isClosed else { return }
        isClosed = true
        input.readabilityHandler = nil
        finishPending(with: error ?? NSError(domain: "Swiftdex.JSONRPCTransport", code: -3, userInfo: [NSLocalizedDescriptionKey: "Transport closed"]))
        onClosed?(error)
    }

    private func finishPending(with error: Error) {
        let callbacks = pending.values
        pending.removeAll()
        callbacks.forEach { $0(.failure(error)) }
    }
}
