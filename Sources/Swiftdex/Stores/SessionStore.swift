import Foundation

@MainActor
final class SessionStore: ObservableObject {
    enum ConnectionState: String {
        case idle
        case starting
        case ready
        case reconnecting
        case failed
    }

    @Published var connectionState: ConnectionState = .idle
    @Published var userAgent = ""
    @Published var config: CodexConfig?
    @Published var models: [CodexModel] = []
    @Published var lastError: String?
    @Published var unsupportedRequests: [String] = []
    @Published var unsupportedNotifications: [String] = []

    private(set) var client: AppServerClient?

    private var requestedStop = false
    private var isConnecting = false
    private var retryCount = 0

    private var notificationHandler: (@MainActor (AppServerNotificationEvent) -> Void)?
    private var serverRequestHandler: (@MainActor (JSONRPCServerRequest) -> Void)?
    private var readyHandler: (@MainActor () async -> Void)?

    func start(
        notificationHandler: @escaping @MainActor (AppServerNotificationEvent) -> Void,
        serverRequestHandler: @escaping @MainActor (JSONRPCServerRequest) -> Void,
        readyHandler: @escaping @MainActor () async -> Void
    ) async {
        self.notificationHandler = notificationHandler
        self.serverRequestHandler = serverRequestHandler
        self.readyHandler = readyHandler
        requestedStop = false

        await connect(initial: true)
    }

    func stop() {
        requestedStop = true
        client?.stop()
        client = nil
        connectionState = .idle
        isConnecting = false
    }

    func seedReasoningPreferenceIfNeeded(into preferencesStore: PreferencesStore) {
        guard let config else { return }
        preferencesStore.seedFromConfigIfNeeded(config)
    }

    private func connect(initial: Bool) async {
        guard !isConnecting else { return }
        guard let notificationHandler, let serverRequestHandler else { return }

        isConnecting = true
        connectionState = initial ? .starting : .reconnecting
        lastError = nil
        var activeClient: AppServerClient?

        do {
            let process = CodexServerProcess()
            let client = AppServerClient(process: process)
            activeClient = client

            client.onNotification = { [weak self] event in
                Task { @MainActor in
                    guard let self else { return }
                    if case .unsupported(let method, _) = event {
                        self.unsupportedNotifications.append(method)
                    }
                    notificationHandler(event)
                }
            }

            client.onServerRequest = { [weak self] request in
                Task { @MainActor in
                    guard let self else { return }
                    self.unsupportedRequests.append(request.method)
                    serverRequestHandler(request)
                }
            }

            client.onTransportClosed = { [weak self] error in
                Task { @MainActor in
                    guard let self else { return }
                    self.client = nil
                    self.isConnecting = false

                    guard !self.requestedStop else {
                        self.connectionState = .idle
                        return
                    }

                    self.connectionState = .reconnecting
                    self.lastError = error?.localizedDescription ?? "Codex app-server disconnected"
                    await self.scheduleReconnect()
                }
            }

            try client.start()

            let initializeResponse = try await client.initialize(clientName: "swiftdex", clientVersion: "0.1.0")
            try client.sendInitialized()

            let configResponse = try await client.readConfig()
            let models = try await loadAllModels(using: client)

            self.client = client
            self.userAgent = initializeResponse.userAgent
            self.config = configResponse.config
            self.models = models
            self.connectionState = .ready
            self.retryCount = 0
            self.isConnecting = false
            if let readyHandler {
                await readyHandler()
            }
        } catch {
            activeClient?.stop()
            self.client = nil
            self.isConnecting = false
            self.connectionState = .failed
            self.lastError = error.localizedDescription

            guard !requestedStop else { return }
            await scheduleReconnect()
        }
    }

    private func scheduleReconnect() async {
        retryCount += 1
        let delay = min(5.0, Double(retryCount))
        try? await Task.sleep(for: .seconds(delay))

        guard !requestedStop else { return }
        await connect(initial: false)
    }

    private func loadAllModels(using client: AppServerClient) async throws -> [CodexModel] {
        var models: [CodexModel] = []
        var cursor: String?

        repeat {
            let response = try await client.listModels(cursor: cursor, limit: 100, includeHidden: false)
            models.append(contentsOf: response.data)
            cursor = response.nextCursor
        } while cursor != nil

        return models
    }
}
