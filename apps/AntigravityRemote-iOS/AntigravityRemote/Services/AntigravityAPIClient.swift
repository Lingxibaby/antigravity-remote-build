import Foundation
import Network
import Combine

@MainActor
final class AntigravityStore: ObservableObject {
    @Published var selectedTab: MainTab = .workbench
    @Published var workbenchSection: WorkbenchSection = .overview
    @Published var timeRange: TimeRangeFilter = .all
    @Published var selectedProject: String = "全部项目"
    @Published var includeArchived: Bool = true

    @Published var selectedModel: String = "Gemini 4 Neon"
    @Published var selectedEffort: ReasoningEffort = .high
    @Published var availableModels: [String] = [
        "Gemini 4 Neon",
        "Gemini 3.5 Pro",
        "Claude 4 Sonnet",
        "GPT-5 Codex"
    ]

    @Published var config: ServerConfig {
        didSet { saveConfig() }
    }

    @Published var snapshot: DashboardSnapshot
    @Published var sessions: [AgentSession]
    @Published var isLoading: Bool = false
    @Published var lastError: String?
    @Published var networkTransportLabel: String = "外网远程 · 蜂窝网络"
    @Published var composerText: String = ""
    @Published var activeSessionForNavigation: AgentSession?

    private let configKey = "antigravity_remote_config_v1"
    private let pathMonitor = NWPathMonitor()
    private let monitorQueue = DispatchQueue(label: "com.antigravity.netmonitor")

    init() {
        let loadedConfig: ServerConfig
        if let data = UserDefaults.standard.data(forKey: "antigravity_remote_config_v1"),
           let decoded = try? JSONDecoder().decode(ServerConfig.self, from: data) {
            loadedConfig = decoded
        } else {
            loadedConfig = .defaultConfig
        }
        self.config = loadedConfig
        self.snapshot = Self.makeDemoSnapshot()
        self.sessions = Self.makeDemoSessions()

        startNetworkMonitoring()
        Task {
            await refreshAll()
        }
    }

    deinit {
        pathMonitor.cancel()
    }

    private func saveConfig() {
        if let data = try? JSONEncoder().encode(config) {
            UserDefaults.standard.set(data, forKey: configKey)
        }
    }

    private func startNetworkMonitoring() {
        pathMonitor.pathUpdateHandler = { [weak self] path in
            let label: String
            if path.usesInterfaceType(.cellular) {
                label = "外网远程 · 蜂窝网络"
            } else if path.usesInterfaceType(.wifi) {
                label = "局域网 / 远程 · Wi-Fi"
            } else if path.status == .satisfied {
                label = "已连接 · 远程隧道"
            } else {
                label = "网络未连接"
            }
            Task { @MainActor in
                self?.networkTransportLabel = label
                self?.snapshot.device.connectionLabel = label
            }
        }
        pathMonitor.start(queue: monitorQueue)
    }

    func refreshAll() async {
        isLoading = true
        lastError = nil
        defer { isLoading = false }

        if config.useDemoMode {
            try? await Task.sleep(nanoseconds: 250_000_000)
            var demo = Self.makeDemoSnapshot(
                range: timeRange,
                project: selectedProject,
                includeArchived: includeArchived
            )
            demo.device.connectionLabel = networkTransportLabel
            self.snapshot = demo
            return
        }

        do {
            let fetchedSnapshot: DashboardSnapshot = try await request(
                path: "/api/dashboard?range=\(timeRange.queryParam)&project=\(selectedProject.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")&archived=\(includeArchived ? "1" : "0")"
            )
            var updated = fetchedSnapshot
            updated.device.connectionLabel = networkTransportLabel
            self.snapshot = updated

            let fetchedSessions: [AgentSession] = try await request(path: "/api/sessions")
            self.sessions = fetchedSessions
        } catch {
            self.lastError = "连接桌面端失败：\(error.localizedDescription)"
            self.snapshot.device.isOnline = false
        }
    }

    func testConnection() async -> Result<String, Error> {
        if config.useDemoMode {
            return .success("当前处于演示模式，已加载本地模拟数据。")
        }
        do {
            let status: DeviceNode = try await request(path: "/api/status")
            self.snapshot.device = status
            return .success("已连接到 \(status.name)（在线）")
        } catch {
            return .failure(error)
        }
    }

    func submitNewTask(prompt: String, targetSessionId: String? = nil) async {
        let trimmed = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        composerText = ""

        if config.useDemoMode {
            let now = Date()
            let userMsg = ChatMessage(
                id: UUID().uuidString,
                role: "user",
                content: trimmed,
                timestamp: now,
                modelUsed: nil,
                toolCallStatus: nil
            )
            let replyMsg = ChatMessage(
                id: UUID().uuidString,
                role: "assistant",
                content: "已通过远程通道派发至 \(snapshot.device.name)（模型：\(selectedModel) · 推理深度：\(selectedEffort.rawValue)）。\n\n正在扫描工作区上下文并准备执行计划...",
                timestamp: now.addingTimeInterval(1),
                modelUsed: selectedModel,
                toolCallStatus: "running"
            )

            if let sid = targetSessionId, let idx = sessions.firstIndex(where: { $0.id == sid }) {
                sessions[idx].messages.append(userMsg)
                sessions[idx].messages.append(replyMsg)
                sessions[idx].updatedAt = now
                sessions[idx].status = "running"
                activeSessionForNavigation = sessions[idx]
            } else {
                let newSession = AgentSession(
                    id: "sess_\(Int(now.timeIntervalSince1970))",
                    title: String(trimmed.prefix(24)),
                    project: selectedProject == "全部项目" ? "Antigravity-Workspace" : selectedProject,
                    model: selectedModel,
                    status: "running",
                    isArchived: false,
                    updatedAt: now,
                    tokenCount: 1840,
                    messages: [userMsg, replyMsg]
                )
                sessions.insert(newSession, at: 0)
                snapshot.sessionCount += 1
                snapshot.device.activeTaskCount += 1
                selectedTab = .sessions
                activeSessionForNavigation = newSession
            }
            return
        }

        do {
            let payload = CreateTaskRequest(
                prompt: trimmed,
                model: selectedModel,
                effort: selectedEffort.rawValue,
                project: selectedProject == "全部项目" ? nil : selectedProject,
                sessionId: targetSessionId
            )
            let response: CreateTaskResponse = try await post(path: "/api/tasks", body: payload)
            await refreshAll()
            if let matched = sessions.first(where: { $0.id == response.sessionId }) {
                selectedTab = .sessions
                activeSessionForNavigation = matched
            }
        } catch {
            self.lastError = "发送任务失败：\(error.localizedDescription)"
        }
    }

    // MARK: - Networking Helpers

    private func buildURL(path: String) throws -> URL {
        let base = config.baseURL.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: base + path) else {
            throw URLError(.badURL)
        }
        return url
    }

    private func request<T: Decodable>(path: String) async throws -> T {
        let url = try buildURL(path: path)
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.timeoutInterval = 12
        if !config.apiToken.isEmpty {
            req.setValue("Bearer \(config.apiToken)", forHTTPHeaderField: "Authorization")
        }

        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(T.self, from: data)
    }

    private func post<B: Encodable, T: Decodable>(path: String, body: B) async throws -> T {
        let url = try buildURL(path: path)
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 20
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !config.apiToken.isEmpty {
            req.setValue("Bearer \(config.apiToken)", forHTTPHeaderField: "Authorization")
        }
        req.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(T.self, from: data)
    }

    // MARK: - Demo Data (Faithful to Reference UI)

    static func makeDemoSnapshot(
        range: TimeRangeFilter = .all,
        project: String = "全部项目",
        includeArchived: Bool = true
    ) -> DashboardSnapshot {
        let scale: Double = {
            switch range {
            case .all: return 1.0
            case .days30: return 0.72
            case .days7: return 0.36
            }
        }()

        let archivedMultiplier = includeArchived ? 1.0 : 0.82
        let factor = scale * archivedMultiplier

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let today = Date()
        var cells: [HeatmapCell] = []
        let totalWeeks = 26
        for w in 0..<totalWeeks {
            for d in 0..<7 {
                let daysAgo = (totalWeeks - 1 - w) * 7 + (6 - d)
                let date = Calendar.current.date(byAdding: .day, value: -daysAgo, to: today) ?? today
                var level = 0
                var sess = 0
                var toks = 0

                if w == 25 && d == 0 { level = 4; sess = 9; toks = 84_000_000 }
                else if w == 25 && d == 1 { level = 3; sess = 7; toks = 56_000_000 }
                else if w == 24 && d == 6 { level = 4; sess = 12; toks = 78_000_000 }

                cells.append(HeatmapCell(
                    id: "\(w)_\(d)",
                    dateString: formatter.string(from: date),
                    weekIndex: w,
                    dayOfWeek: d,
                    level: level,
                    sessionCount: sess,
                    tokens: toks
                ))
            }
        }

        return DashboardSnapshot(
            device: DeviceNode(
                id: "macbook-primary",
                name: "miracle0914 的 MacBook Pro",
                isOnline: true,
                connectionLabel: "外网远程 · 蜂窝网络",
                activeTaskCount: 1,
                lastHeartbeat: Date()
            ),
            projects: ["全部项目", "Antigravity-iOS", "Backend-API", "Docs-Site"],
            quotaPools: [
                QuotaPool(
                    id: "gemini",
                    providerName: "Gemini",
                    statusLabel: "充裕",
                    fiveHourPercent: 85,
                    weeklyPercent: 79,
                    fiveHourResetText: "2 小时 18 分后重置",
                    weeklyResetText: "周日 00:00 重置"
                ),
                QuotaPool(
                    id: "claude_gpt",
                    providerName: "Claude / GPT",
                    statusLabel: "充裕",
                    fiveHourPercent: 100,
                    weeklyPercent: 72,
                    fiveHourResetText: "当前满额可用",
                    weeklyResetText: "周一 00:00 重置"
                )
            ],
            heatmap: cells,
            sessionCount: max(1, Int(28.0 * factor)),
            modelCallCount: max(1, Int(1172.0 * factor)),
            totalTokens: max(100_000, Int(217_700_000.0 * factor)),
            mainAgentSharePercent: 94,
            activeDays: range == .days7 ? 3 : 3,
            cacheHitRate: 93,
            modelStats: [
                ModelStatItem(id: "m1", modelName: "Gemini 4 Neon", provider: "Google", calls: 742, totalTokens: 148_200_000, cacheHitRate: 95, avgLatencySec: 1.4),
                ModelStatItem(id: "m2", modelName: "Claude 4 Sonnet", provider: "Anthropic", calls: 298, totalTokens: 49_500_000, cacheHitRate: 91, avgLatencySec: 2.1),
                ModelStatItem(id: "m3", modelName: "GPT-5 Codex", provider: "OpenAI", calls: 132, totalTokens: 20_000_000, cacheHitRate: 88, avgLatencySec: 2.6)
            ]
        )
    }

    static func makeDemoSessions() -> [AgentSession] {
        let now = Date()
        return [
            AgentSession(
                id: "sess_live_01",
                title: "重构远程控制 WebSocket 心跳与断线重连",
                project: "Antigravity-iOS",
                model: "Gemini 4 Neon",
                status: "running",
                isArchived: false,
                updatedAt: now.addingTimeInterval(-120),
                tokenCount: 428_500,
                messages: [
                    ChatMessage(
                        id: "m1",
                        role: "user",
                        content: "帮我检查蜂窝网络切 Wi-Fi 时的 WebSocket 重连逻辑，确保后台任务不断开。",
                        timestamp: now.addingTimeInterval(-300),
                        modelUsed: nil,
                        toolCallStatus: nil
                    ),
                    ChatMessage(
                        id: "m2",
                        role: "assistant",
                        content: "已定位到 `AntigravityAPIClient.swift` 中的网络监听回调。我已补充指数退避重连与 `NWPathMonitor` 自动探测，正在运行单元测试验证。",
                        timestamp: now.addingTimeInterval(-120),
                        modelUsed: "Gemini 4 Neon",
                        toolCallStatus: "running"
                    )
                ]
            ),
            AgentSession(
                id: "sess_02",
                title: "优化模型配额池统计接口缓存命中率",
                project: "Backend-API",
                model: "Claude 4 Sonnet",
                status: "idle",
                isArchived: false,
                updatedAt: now.addingTimeInterval(-5400),
                tokenCount: 1_240_000,
                messages: [
                    ChatMessage(
                        id: "m3",
                        role: "user",
                        content: "把 `/api/dashboard` 的聚合查询加上本地内存缓存，TTL 设为 15 秒。",
                        timestamp: now.addingTimeInterval(-5600),
                        modelUsed: nil,
                        toolCallStatus: nil
                    ),
                    ChatMessage(
                        id: "m4",
                        role: "assistant",
                        content: "已完成优化，缓存命中率提升至 93%，平均响应耗时从 420ms 降至 18ms。",
                        timestamp: now.addingTimeInterval(-5400),
                        modelUsed: "Claude 4 Sonnet",
                        toolCallStatus: "done"
                    )
                ]
            ),
            AgentSession(
                id: "sess_03",
                title: "整理近 26 周热力图数据导出脚本",
                project: "Docs-Site",
                model: "Gemini 4 Neon",
                status: "archived",
                isArchived: true,
                updatedAt: now.addingTimeInterval(-86400 * 2),
                tokenCount: 312_000,
                messages: [
                    ChatMessage(
                        id: "m5",
                        role: "user",
                        content: "写一个 Python 脚本按周聚合 `~/.gemini` 里的日志生成热力图 JSON。",
                        timestamp: now.addingTimeInterval(-86400 * 2),
                        modelUsed: nil,
                        toolCallStatus: nil
                    ),
                    ChatMessage(
                        id: "m6",
                        role: "assistant",
                        content: "已集成至 `antigravity_bridge.py`，支持按 7 天 / 30 天 / 全部动态筛选。",
                        timestamp: now.addingTimeInterval(-86400 * 2 + 60),
                        modelUsed: "Gemini 4 Neon",
                        toolCallStatus: "done"
                    )
                ]
            )
        ]
    }
}
