import Foundation

enum APIError: LocalizedError {
    case invalidURL
    case unauthorized
    case serverError(Int, String)
    case decodingError(String)
    case networkError(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "服务器地址格式无效，请检查是否包含 http:// 或 https://"
        case .unauthorized:
            return "认证失败 (401)：访问令牌无效，请重新扫码配对或核对 Bearer Token。"
        case let .serverError(code, message):
            return "服务器返回错误 (\(code))：\(message)"
        case let .decodingError(detail):
            return "数据解析失败：\(detail)"
        case let .networkError(detail):
            return "网络连接失败：\(detail)"
        }
    }
}

final class AntigravityAPIClient {
    private let session: URLSession
    private var webSocketTask: URLSessionWebSocketTask?
    private var receiveTask: Task<Void, Never>?
    private var pingTask: Task<Void, Never>?

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 18
        config.timeoutIntervalForResource = 60
        config.waitsForConnectivity = true
        self.session = URLSession(configuration: config)
    }

    // MARK: - Health & Connectivity Probe

    func checkHealth(baseURL: String) async throws -> HealthResponse {
        let normalized = normalizeBase(baseURL)
        guard let url = URL(string: "\(normalized)/api/health") else {
            throw APIError.invalidURL
        }
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.timeoutInterval = 8
        return try await perform(req)
    }

    // MARK: - Dashboard & Sessions REST

    func fetchDashboard(
        host: HostProfile,
        range: TimeRangeFilter,
        project: String,
        includeArchived: Bool
    ) async throws -> DashboardSnapshot {
        var components = URLComponents(string: "\(host.normalizedBaseURL)/api/dashboard")
        components?.queryItems = [
            URLQueryItem(name: "range", value: range.rawValue),
            URLQueryItem(name: "project", value: project),
            URLQueryItem(name: "includeArchived", value: includeArchived ? "true" : "false")
        ]
        guard let url = components?.url else { throw APIError.invalidURL }
        let req = authorizedRequest(url: url, method: "GET", token: host.token)
        return try await perform(req)
    }

    func fetchSessions(
        host: HostProfile,
        project: String,
        includeArchived: Bool
    ) async throws -> [SessionSummary] {
        var components = URLComponents(string: "\(host.normalizedBaseURL)/api/sessions")
        components?.queryItems = [
            URLQueryItem(name: "project", value: project),
            URLQueryItem(name: "includeArchived", value: includeArchived ? "true" : "false")
        ]
        guard let url = components?.url else { throw APIError.invalidURL }
        let req = authorizedRequest(url: url, method: "GET", token: host.token)
        let response: SessionsListResponse = try await perform(req)
        return response.sessions
    }

    func fetchSessionDetail(host: HostProfile, sessionId: String) async throws -> SessionDetailResponse {
        let encoded = sessionId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? sessionId
        guard let url = URL(string: "\(host.normalizedBaseURL)/api/sessions/\(encoded)") else {
            throw APIError.invalidURL
        }
        let req = authorizedRequest(url: url, method: "GET", token: host.token)
        return try await perform(req)
    }

    func createSession(
        host: HostProfile,
        prompt: String,
        model: String,
        effort: EffortLevel,
        command: String,
        projectPath: String,
        mode: ExecutionMode
    ) async throws -> CreateSessionResponse {
        guard let url = URL(string: "\(host.normalizedBaseURL)/api/sessions") else {
            throw APIError.invalidURL
        }
        var req = authorizedRequest(url: url, method: "POST", token: host.token)
        let body: [String: String] = [
            "prompt": prompt,
            "model": model,
            "effort": effort.rawValue,
            "command": command,
            "projectPath": projectPath,
            "mode": mode.rawValue
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        return try await perform(req)
    }

    func sendMessage(
        host: HostProfile,
        sessionId: String,
        prompt: String,
        model: String,
        effort: EffortLevel,
        command: String,
        mode: ExecutionMode
    ) async throws -> CreateSessionResponse {
        let encoded = sessionId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? sessionId
        guard let url = URL(string: "\(host.normalizedBaseURL)/api/sessions/\(encoded)/messages") else {
            throw APIError.invalidURL
        }
        var req = authorizedRequest(url: url, method: "POST", token: host.token)
        let body: [String: String] = [
            "prompt": prompt,
            "model": model,
            "effort": effort.rawValue,
            "command": command,
            "mode": mode.rawValue
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        return try await perform(req)
    }

    func cancelSession(host: HostProfile, sessionId: String) async throws {
        let encoded = sessionId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? sessionId
        guard let url = URL(string: "\(host.normalizedBaseURL)/api/sessions/\(encoded)/cancel") else {
            throw APIError.invalidURL
        }
        let req = authorizedRequest(url: url, method: "POST", token: host.token)
        let (_, response) = try await session.data(for: req)
        try validateHTTP(response, data: Data())
    }

    func setArchived(host: HostProfile, sessionId: String, archived: Bool) async throws -> SessionSummary {
        let encoded = sessionId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? sessionId
        guard let url = URL(string: "\(host.normalizedBaseURL)/api/sessions/\(encoded)/archive") else {
            throw APIError.invalidURL
        }
        var req = authorizedRequest(url: url, method: "POST", token: host.token)
        req.httpBody = try JSONSerialization.data(withJSONObject: ["archived": archived])
        let res: ArchiveSessionResponse = try await perform(req)
        return res.session
    }

    // MARK: - WebSocket Real-time Streaming

    func connectWebSocket(
        host: HostProfile,
        onEvent: @escaping @MainActor (BridgeStreamEvent) -> Void,
        onDisconnect: @escaping @MainActor (String?) -> Void
    ) {
        disconnectWebSocket()

        let base = host.normalizedBaseURL
        let wsString: String
        if base.hasPrefix("https://") {
            wsString = "wss://" + base.dropFirst("https://".count) + "/ws"
        } else if base.hasPrefix("http://") {
            wsString = "ws://" + base.dropFirst("http://".count) + "/ws"
        } else {
            return
        }

        var components = URLComponents(string: wsString)
        components?.queryItems = [URLQueryItem(name: "token", value: host.token)]
        guard let url = components?.url else { return }

        var req = URLRequest(url: url)
        req.setValue("Bearer \(host.token)", forHTTPHeaderField: "Authorization")

        let task = session.webSocketTask(with: req)
        self.webSocketTask = task
        task.resume()

        receiveTask = Task { [weak self] in
            let decoder = JSONDecoder()
            while !Task.isCancelled {
                do {
                    let message = try await task.receive()
                    let payloadData: Data?
                    switch message {
                    case let .string(text):
                        payloadData = text.data(using: .utf8)
                    case let .data(data):
                        payloadData = data
                    @unknown default:
                        payloadData = nil
                    }
                    if let data = payloadData,
                       let event = try? decoder.decode(BridgeStreamEvent.self, from: data) {
                        await onEvent(event)
                    }
                } catch {
                    if !Task.isCancelled {
                        await onDisconnect(error.localizedDescription)
                    }
                    break
                }
            }
            _ = self
        }

        pingTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(18))
                if Task.isCancelled { break }
                let pingJSON = "{\"type\":\"ping\",\"ts\":\(Int(Date().timeIntervalSince1970 * 1000))}"
                try? await task.send(.string(pingJSON))
            }
        }
    }

    func disconnectWebSocket() {
        receiveTask?.cancel()
        receiveTask = nil
        pingTask?.cancel()
        pingTask = nil
        webSocketTask?.cancel(with: .normalClosure, reason: nil)
        webSocketTask = nil
    }

    // MARK: - Internal Helpers

    private func normalizeBase(_ raw: String) -> String {
        var trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while trimmed.hasSuffix("/") { trimmed.removeLast() }
        if !trimmed.contains("://") { trimmed = "http://\(trimmed)" }
        return trimmed
    }

    private func authorizedRequest(url: URL, method: String, token: String) -> URLRequest {
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        return req
    }

    private func perform<T: Decodable>(_ request: URLRequest) async throws -> T {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw APIError.networkError(error.localizedDescription)
        }
        try validateHTTP(response, data: data)
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw APIError.decodingError(error.localizedDescription)
        }
    }

    private func validateHTTP(_ response: URLResponse, data: Data) throws {
        guard let http = response as? HTTPURLResponse else {
            throw APIError.networkError("无效的 HTTP 响应")
        }
        if http.statusCode == 401 {
            throw APIError.unauthorized
        }
        guard (200...299).contains(http.statusCode) else {
            struct ErrBody: Decodable { let error: String? }
            let msg = (try? JSONDecoder().decode(ErrBody.self, from: data))?.error
                ?? HTTPURLResponse.localizedString(forStatusCode: http.statusCode)
            throw APIError.serverError(http.statusCode, msg)
        }
    }
}
