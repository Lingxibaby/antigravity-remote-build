import Foundation
import Observation
import SwiftUI

@Observable
@MainActor
final class AppStore {
    // MARK: - Dependencies
    let api = AntigravityAPIClient()
    let network = NetworkMonitor()

    // MARK: - Navigation & Global UI State
    var selectedTab: RootTab = .workbench
    var workbenchSubTab: WorkbenchSubTab = .overview
    var selectedSessionId: String? = nil

    // Sheets
    var showQRScanner: Bool = false
    var showAddServerSheet: Bool = false
    var showHostSwitcher: Bool = false
    var showModelPicker: Bool = false
    var showCommandPicker: Bool = false

    // MARK: - Filter State (Workbench)
    var timeRange: TimeRangeFilter = .all
    var selectedProjectId: String = "all"
    var includeArchived: Bool = true

    // MARK: - Composer State
    var composerText: String = ""
    var selectedModelId: String = "Gemini 4 Neon"
    var selectedEffort: EffortLevel = .high
    var selectedCommand: CommandPreset = CommandPreset.presets[0]
    var executionMode: ExecutionMode = .auto
    var isSendingTask: Bool = false

    // MARK: - Saved Hosts & Connection State
    var hosts: [HostProfile] = []
    var activeHostId: UUID = HostProfile.builtInDemo.id
    var isConnected: Bool = true
    var isRefreshing: Bool = false
    var connectionError: String? = nil
    var toastMessage: String? = nil

    // MARK: - Live Data
    var dashboard: DashboardSnapshot
    var sessions: [SessionSummary] = []
    var messagesBySession: [String: [ChatMessage]] = [:]
    var artifactsBySession: [String: [ArtifactItem]] = [:]

    private var reconnectTask: Task<Void, Never>?
    private var demoStreamTasks: [String: Task<Void, Never>] = [:]

    var activeHost: HostProfile {
        hosts.first(where: { $0.id == activeHostId }) ?? .builtInDemo
    }

    var activeProjectName: String {
        dashboard.projects.first(where: { $0.id == selectedProjectId })?.name ?? "全部项目"
    }

    var connectionSubtitleCN: String {
        if !isConnected {
            return "连接已断开 · 点击右上角重连"
        }
        let remotePart = (activeHost.mode == "remote" || activeHost.normalizedBaseURL.hasPrefix("https://"))
            ? "外网远程"
            : "局域网直连"
        let transport = activeHost.isDemo ? "蜂窝网络" : network.transportLabelCN
        return "\(remotePart) · \(transport)"
    }

    var activeTaskCount: Int {
        let runningInList = sessions.filter { $0.status == "running" }.count
        return max(runningInList, dashboard.host.activeTaskCount)
    }

    init() {
        let saved = KeychainStore.loadHosts()
        if saved.isEmpty {
            self.hosts = [.builtInDemo]
            self.activeHostId = HostProfile.builtInDemo.id
        } else {
            var all = saved
            if !all.contains(where: { $0.isDemo }) {
                all.append(.builtInDemo)
            }
            self.hosts = all
            self.activeHostId = saved.first?.id ?? HostProfile.builtInDemo.id
        }

        self.dashboard = Self.makeDemoDashboard(range: .all, project: "all", includeArchived: true)
        let seed = Self.makeDemoSessions()
        self.sessions = seed.summaries
        self.messagesBySession = seed.messages
        self.artifactsBySession = seed.artifacts
    }

    // MARK: - Lifecycle & Sync

    func start() async {
        await connectToActiveHost()
    }

    func selectHost(_ host: HostProfile) async {
        activeHostId = host.id
        connectionError = nil
        selectedSessionId = nil
        await connectToActiveHost()
    }

    func connectToActiveHost() async {
        reconnectTask?.cancel()
        api.disconnectWebSocket()

        if activeHost.isDemo {
            isConnected = true
            connectionError = nil
            await refreshAll()
            return
        }

        await refreshAll()
        if isConnected {
            openWebSocket()
        }
    }

    func refreshAll() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        if activeHost.isDemo {
            try? await Task.sleep(for: .milliseconds(180))
            dashboard = Self.makeDemoDashboard(
                range: timeRange,
                project: selectedProjectId,
                includeArchived: includeArchived,
                runningOverride: sessions.filter { $0.status == "running" }.count
            )
            isConnected = true
            connectionError = nil
            return
        }

        do {
            async let dashTask = api.fetchDashboard(
                host: activeHost,
                range: timeRange,
                project: selectedProjectId,
                includeArchived: includeArchived
            )
            async let sessionsTask = api.fetchSessions(
                host: activeHost,
                project: selectedProjectId,
                includeArchived: includeArchived
            )
            let (newDashboard, newSessions) = try await (dashTask, sessionsTask)
            self.dashboard = newDashboard
            self.sessions = newSessions
            self.isConnected = true
            self.connectionError = nil
            markHostConnected(activeHost.id)
        } catch {
            self.isConnected = false
            self.connectionError = error.localizedDescription
        }
    }

    func loadSessionDetail(sessionId: String) async {
        if activeHost.isDemo { return }
        do {
            let detail = try await api.fetchSessionDetail(host: activeHost, sessionId: sessionId)
            messagesBySession[sessionId] = detail.messages
            artifactsBySession[sessionId] = detail.artifacts
            upsertSessionSummary(detail.session)
        } catch {
            showToast("加载会话失败：\(error.localizedDescription)")
        }
    }

    // MARK: - Pairing & Host Management

    func handleIncomingURL(_ url: URL) async {
        guard let payload = PairingPayload.parse(url.absoluteString) else { return }
        await applyPairingPayload(payload)
    }

    func applyPairingPayload(_ payload: PairingPayload) async {
        let host = HostProfile(
            name: payload.name,
            baseURL: payload.url,
            token: payload.token,
            mode: payload.mode,
            isDemo: false,
            lastConnectedAt: Date()
        )
        await addOrUpdateHost(host, switchImmediately: true)
        showToast("已配对主机：\(host.name)")
    }

    func addOrUpdateHost(_ host: HostProfile, switchImmediately: Bool = true) async {
        if let idx = hosts.firstIndex(where: { !$0.isDemo && $0.normalizedBaseURL == host.normalizedBaseURL }) {
            var updated = host
            updated.lastConnectedAt = Date()
            hosts[idx] = updated
            if switchImmediately {
                activeHostId = updated.id
            }
        } else {
            hosts.insert(host, at: 0)
            if switchImmediately {
                activeHostId = host.id
            }
        }
        persistNonDemoHosts()
        if switchImmediately {
            await connectToActiveHost()
        }
    }

    func deleteHost(_ host: HostProfile) async {
        guard !host.isDemo else { return }
        hosts.removeAll { $0.id == host.id }
        persistNonDemoHosts()
        if activeHostId == host.id {
            activeHostId = hosts.first?.id ?? HostProfile.builtInDemo.id
            await connectToActiveHost()
        }
    }

    private func markHostConnected(_ id: UUID) {
        if let idx = hosts.firstIndex(where: { $0.id == id }) {
            hosts[idx].lastConnectedAt = Date()
            persistNonDemoHosts()
        }
    }

    private func persistNonDemoHosts() {
        let realHosts = hosts.filter { !$0.isDemo }
        KeychainStore.saveHosts(realHosts)
    }

    // MARK: - Task Dispatch & Follow-Up

    func submitNewTaskFromComposer() async {
        let prompt = composerText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty, !isSendingTask else { return }
        isSendingTask = true
        let command = selectedCommand.slash
        composerText = ""
        selectedCommand = CommandPreset.presets[0]

        defer { isSendingTask = false }

        if activeHost.isDemo {
            let newId = "demo-\(UUID().uuidString.prefix(8).lowercased())"
            let nowISO = ISO8601DateFormatter().string(from: Date())
            let fullPrompt = command.isEmpty ? prompt : "\(command) \(prompt)"
            let proj = dashboard.projects.first(where: { $0.id == selectedProjectId && $0.id != "all" })
                ?? dashboard.projects.dropFirst().first
                ?? ProjectItem(id: "/home/dev/antigravity-remote", name: "antigravity-remote", path: "/home/dev/antigravity-remote")

            let summary = SessionSummary(
                id: newId,
                title: String(fullPrompt.prefix(38)),
                projectName: proj.name,
                projectPath: proj.path,
                model: selectedModelId,
                effort: selectedEffort.rawValue,
                status: "running",
                isArchived: false,
                messageCount: 1,
                totalTokens: 120_000,
                cacheHitRatePercent: 93,
                createdAt: nowISO,
                updatedAt: nowISO,
                lastPreview: "正在连接 Linux agy CLI 执行任务..."
            )
            let userMsg = ChatMessage(
                id: UUID().uuidString,
                role: "user",
                content: fullPrompt,
                thinking: nil,
                tools: nil,
                model: nil,
                tokens: nil,
                timestamp: nowISO
            )
            sessions.insert(summary, at: 0)
            messagesBySession[newId] = [userMsg]
            selectedTab = .sessions
            selectedSessionId = newId
            simulateDemoStream(sessionId: newId, prompt: fullPrompt, model: selectedModelId, effort: selectedEffort)
            return
        }

        do {
            let projectPath = selectedProjectId == "all" ? "" : selectedProjectId
            let created = try await api.createSession(
                host: activeHost,
                prompt: prompt,
                model: selectedModelId,
                effort: selectedEffort,
                command: command,
                projectPath: projectPath,
                mode: executionMode
            )
            upsertSessionSummary(created.session)
            let nowISO = ISO8601DateFormatter().string(from: Date())
            messagesBySession[created.session.id] = [
                ChatMessage(
                    id: UUID().uuidString,
                    role: "user",
                    content: command.isEmpty ? prompt : "\(command) \(prompt)",
                    thinking: nil,
                    tools: nil,
                    model: nil,
                    tokens: nil,
                    timestamp: nowISO
                )
            ]
            selectedTab = .sessions
            selectedSessionId = created.session.id
        } catch {
            composerText = prompt
            showToast("发送失败：\(error.localizedDescription)")
        }
    }

    func sendFollowUp(sessionId: String, prompt: String) async {
        let trimmed = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        if activeHost.isDemo {
            let nowISO = ISO8601DateFormatter().string(from: Date())
            var msgs = messagesBySession[sessionId] ?? []
            msgs.append(
                ChatMessage(
                    id: UUID().uuidString,
                    role: "user",
                    content: trimmed,
                    thinking: nil,
                    tools: nil,
                    model: nil,
                    tokens: nil,
                    timestamp: nowISO
                )
            )
            messagesBySession[sessionId] = msgs
            if let idx = sessions.firstIndex(where: { $0.id == sessionId }) {
                sessions[idx].status = "running"
                sessions[idx].updatedAt = nowISO
                sessions[idx].messageCount = msgs.count
            }
            simulateDemoStream(sessionId: sessionId, prompt: trimmed, model: selectedModelId, effort: selectedEffort)
            return
        }

        do {
            let nowISO = ISO8601DateFormatter().string(from: Date())
            var msgs = messagesBySession[sessionId] ?? []
            msgs.append(
                ChatMessage(
                    id: UUID().uuidString,
                    role: "user",
                    content: trimmed,
                    thinking: nil,
                    tools: nil,
                    model: nil,
                    tokens: nil,
                    timestamp: nowISO
                )
            )
            messagesBySession[sessionId] = msgs
            let response = try await api.sendMessage(
                host: activeHost,
                sessionId: sessionId,
                prompt: trimmed,
                model: selectedModelId,
                effort: selectedEffort,
                command: "",
                mode: executionMode
            )
            upsertSessionSummary(response.session)
        } catch {
            showToast("续发失败：\(error.localizedDescription)")
        }
    }

    func cancelTask(sessionId: String) async {
        if activeHost.isDemo {
            demoStreamTasks[sessionId]?.cancel()
            demoStreamTasks.removeValue(forKey: sessionId)
            if let idx = sessions.firstIndex(where: { $0.id == sessionId }) {
                sessions[idx].status = "idle"
                sessions[idx].lastPreview = "任务已手动中止"
            }
            return
        }
        do {
            try await api.cancelSession(host: activeHost, sessionId: sessionId)
            if let idx = sessions.firstIndex(where: { $0.id == sessionId }) {
                sessions[idx].status = "idle"
                sessions[idx].lastPreview = "任务已中止"
            }
        } catch {
            showToast("中止失败：\(error.localizedDescription)")
        }
    }

    func toggleArchive(session: SessionSummary) async {
        let target = !session.isArchived
        if activeHost.isDemo {
            if let idx = sessions.firstIndex(where: { $0.id == session.id }) {
                sessions[idx].isArchived = target
            }
            return
        }
        do {
            let updated = try await api.setArchived(host: activeHost, sessionId: session.id, archived: target)
            upsertSessionSummary(updated)
        } catch {
            showToast("归档操作失败：\(error.localizedDescription)")
        }
    }

    func showToast(_ message: String) {
        toastMessage = message
        Task {
            try? await Task.sleep(for: .seconds(3.2))
            if self.toastMessage == message {
                self.toastMessage = nil
            }
        }
    }

    // MARK: - WebSocket Handling

    private func openWebSocket() {
        let currentHost = activeHost
        api.connectWebSocket(
            host: currentHost,
            onEvent: { [weak self] event in
                self?.handleStreamEvent(event)
            },
            onDisconnect: { [weak self] _ in
                self?.scheduleReconnect(for: currentHost.id)
            }
        )
    }

    private func scheduleReconnect(for hostId: UUID) {
        reconnectTask?.cancel()
        reconnectTask = Task {
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled, self.activeHostId == hostId, !self.activeHost.isDemo else { return }
            await self.refreshAll()
            if self.isConnected {
                self.openWebSocket()
            } else {
                self.scheduleReconnect(for: hostId)
            }
        }
    }

    private func handleStreamEvent(_ event: BridgeStreamEvent) {
        switch event.type {
        case "connected":
            isConnected = true
            connectionError = nil
        case "session.started":
            if let summary = event.session {
                upsertSessionSummary(summary)
            }
        case "session.delta":
            guard let sid = event.sessionId, let mid = event.messageId else { return }
            var msgs = messagesBySession[sid] ?? []
            if let idx = msgs.firstIndex(where: { $0.id == mid }) {
                if let d = event.delta, !d.isEmpty {
                    msgs[idx].content += d
                }
                if let td = event.thinkingDelta, !td.isEmpty {
                    msgs[idx].thinking = (msgs[idx].thinking ?? "") + td
                }
            } else {
                msgs.append(
                    ChatMessage(
                        id: mid,
                        role: "assistant",
                        content: event.delta ?? "",
                        thinking: event.thinkingDelta,
                        tools: [],
                        model: selectedModelId,
                        tokens: nil,
                        timestamp: ISO8601DateFormatter().string(from: Date())
                    )
                )
            }
            messagesBySession[sid] = msgs
            if let idx = sessions.firstIndex(where: { $0.id == sid }),
               let last = msgs.last, !last.content.isEmpty {
                sessions[idx].lastPreview = String(last.content.replacingOccurrences(of: "\n", with: " ").prefix(80))
            }
        case "session.tool":
            guard let sid = event.sessionId, let mid = event.messageId, let name = event.toolName else { return }
            var msgs = messagesBySession[sid] ?? []
            if !msgs.contains(where: { $0.id == mid }) {
                msgs.append(
                    ChatMessage(
                        id: mid,
                        role: "assistant",
                        content: "",
                        thinking: nil,
                        tools: [],
                        model: selectedModelId,
                        tokens: nil,
                        timestamp: ISO8601DateFormatter().string(from: Date())
                    )
                )
            }
            if let idx = msgs.firstIndex(where: { $0.id == mid }) {
                var tools = msgs[idx].tools ?? []
                let status = event.toolStatus ?? "running"
                let summary = event.summary ?? name
                if let tIdx = tools.firstIndex(where: { $0.name == name && $0.status == "running" }),
                   status == "completed" {
                    tools[tIdx].status = "completed"
                    tools[tIdx].summary = summary
                } else {
                    tools.append(ToolExecutionItem(name: name, status: status, summary: summary))
                }
                msgs[idx].tools = tools
            }
            messagesBySession[sid] = msgs
        case "session.completed":
            if let summary = event.session {
                upsertSessionSummary(summary)
            }
            if let sid = event.sessionId, let finalMsg = event.message {
                var msgs = messagesBySession[sid] ?? []
                if let idx = msgs.firstIndex(where: { $0.id == finalMsg.id }) {
                    msgs[idx] = finalMsg
                } else {
                    msgs.append(finalMsg)
                }
                messagesBySession[sid] = msgs
            }
            Task { await refreshAll() }
        case "session.error":
            if let sid = event.sessionId {
                if let idx = sessions.firstIndex(where: { $0.id == sid }) {
                    sessions[idx].status = "failed"
                    sessions[idx].lastPreview = event.error ?? "执行失败"
                }
                if let err = event.error {
                    showToast("执行异常：\(err)")
                }
            }
        case "session.cancelled":
            if let sid = event.sessionId, let idx = sessions.firstIndex(where: { $0.id == sid }) {
                sessions[idx].status = "idle"
                sessions[idx].lastPreview = "任务已中止"
            }
        default:
            break
        }
    }

    private func upsertSessionSummary(_ summary: SessionSummary) {
        if let idx = sessions.firstIndex(where: { $0.id == summary.id }) {
            sessions[idx] = summary
        } else {
            sessions.insert(summary, at: 0)
        }
    }

    // MARK: - Built-in Offline Demo Simulator (Matches Reference Screenshot)

    private func simulateDemoStream(sessionId: String, prompt: String, model: String, effort: EffortLevel) {
        demoStreamTasks[sessionId]?.cancel()
        demoStreamTasks[sessionId] = Task {
            let msgId = UUID().uuidString
            let nowISO = ISO8601DateFormatter().string(from: Date())
            var msgs = self.messagesBySession[sessionId] ?? []
            msgs.append(
                ChatMessage(
                    id: msgId,
                    role: "assistant",
                    content: "",
                    thinking: "使用 \(model) (推理强度：\(effort.shortLabelCN)) 正在连接 Linux 主机并检索工作区上下文...",
                    tools: [ToolExecutionItem(name: "agy_cli_exec", status: "running", summary: "在 Linux 工作区执行 agy -p")],
                    model: model,
                    tokens: 0,
                    timestamp: nowISO
                )
            )
            self.messagesBySession[sessionId] = msgs

            try? await Task.sleep(for: .milliseconds(450))
            if Task.isCancelled { return }

            if var current = self.messagesBySession[sessionId],
               let idx = current.firstIndex(where: { $0.id == msgId }) {
                current[idx].tools = [ToolExecutionItem(name: "agy_cli_exec", status: "completed", summary: "Linux 工作区扫描完成")]
                self.messagesBySession[sessionId] = current
            }

            let chunks = [
                "已收到你的远程指令：「\(prompt)」。\n\n",
                "当前处于 **内置演示模式**，你可以随时前往底部「设置」→「扫码一键配对」或「手动连接服务器」，接入你 Linux 电脑上的真实 `agy` CLI 桥接服务。\n\n",
                "连接成功后，这里将实时流式输出：\n",
                "• Linux `agy -p --output-format stream-json` 思考与回答流\n",
                "• 文件修改、终端命令工具调用状态\n",
                "• 真实 5h / 周配额池、26 周活动热力图与会话历史。"
            ]

            for chunk in chunks {
                try? await Task.sleep(for: .milliseconds(160))
                if Task.isCancelled { return }
                if var current = self.messagesBySession[sessionId],
                   let idx = current.firstIndex(where: { $0.id == msgId }) {
                    current[idx].content += chunk
                    current[idx].tokens = (current[idx].tokens ?? 0) + chunk.count * 14
                    self.messagesBySession[sessionId] = current
                }
            }

            if let sIdx = self.sessions.firstIndex(where: { $0.id == sessionId }) {
                self.sessions[sIdx].status = "completed"
                self.sessions[sIdx].updatedAt = ISO8601DateFormatter().string(from: Date())
                self.sessions[sIdx].lastPreview = "演示响应已完成，前往「设置」扫码连接真实 Linux agy CLI。"
                self.sessions[sIdx].messageCount = self.messagesBySession[sessionId]?.count ?? 2
            }
            self.demoStreamTasks.removeValue(forKey: sessionId)
        }
    }

    static func makeDemoDashboard(
        range: TimeRangeFilter,
        project: String,
        includeArchived: Bool,
        runningOverride: Int = 1
    ) -> DashboardSnapshot {
        var scale: Double = 1.0
        if project != "all" { scale *= 0.44 }
        if !includeArchived { scale *= 0.88 }
        if range == .sevenDays { scale *= 0.80 }
        else if range == .thirtyDays { scale *= 0.94 }

        let totalTokens = Int(Double(218_000_000) * scale)
        let books = max(1, Int(round(Double(totalTokens) / 100_138.0)))
        let booksFormatted = AGFormatters.formatGroupedInt(books)

        // Generate 26 x 7 = 182 days matching the clean screenshot aesthetic (rightmost column active blue)
        let totalDays = 26 * 7
        let calendar = Calendar(identifier: .gregorian)
        let today = calendar.startOfDay(for: Date())
        let isoFmt = DateFormatter()
        isoFmt.dateFormat = "yyyy-MM-dd"
        isoFmt.timeZone = TimeZone(secondsFromGMT: 0)

        var heatmap: [HeatmapDay] = []
        heatmap.reserveCapacity(totalDays)
        for offset in stride(from: totalDays - 1, through: 0, by: -1) {
            let date = calendar.date(byAdding: .day, value: -offset, to: today) ?? today
            let dateStr = isoFmt.string(from: date)
            let level: Int
            let count: Int
            let tokens: Int
            switch offset {
            case 0:
                level = 5; count = 16; tokens = 78_400_000
            case 5:
                level = 4; count = 12; tokens = 64_200_000
            case 6:
                level = 5; count = 15; tokens = 75_400_000
            default:
                level = 0; count = 0; tokens = 0
            }
            heatmap.append(HeatmapDay(date: dateStr, count: count, tokens: tokens, level: level))
        }

        let models: [ModelStat] = [
            ModelStat(id: "Gemini 4 Neon", displayName: "Gemini 4 Neon", provider: "gemini", calls: Int(642 * scale), tokens: Int(134_500_000 * scale), cacheHitRatePercent: 94, avgLatencyMs: 1380, supportedEfforts: ["low", "medium", "high", "xhigh"], defaultEffort: "high"),
            ModelStat(id: "Gemini 4 Carbon", displayName: "Gemini 4 Carbon", provider: "gemini", calls: Int(248 * scale), tokens: Int(46_200_000 * scale), cacheHitRatePercent: 92, avgLatencyMs: 1850, supportedEfforts: ["low", "medium", "high", "xhigh"], defaultEffort: "high"),
            ModelStat(id: "Gemini 3.8 Flash", displayName: "Gemini 3.8 Flash", provider: "gemini", calls: Int(154 * scale), tokens: Int(18_400_000 * scale), cacheHitRatePercent: 91, avgLatencyMs: 620, supportedEfforts: ["low", "medium", "high"], defaultEffort: "medium"),
            ModelStat(id: "Claude 5.5 Sonnet", displayName: "Claude 5.5 Sonnet", provider: "claude_gpt", calls: Int(96 * scale), tokens: Int(14_800_000 * scale), cacheHitRatePercent: 93, avgLatencyMs: 1520, supportedEfforts: ["low", "medium", "high"], defaultEffort: "high"),
            ModelStat(id: "GPT-OSS 120B", displayName: "GPT-OSS 120B", provider: "claude_gpt", calls: Int(33 * scale), tokens: Int(4_500_000 * scale), cacheHitRatePercent: 88, avgLatencyMs: 1120, supportedEfforts: ["low", "medium", "high"], defaultEffort: "medium")
        ]

        let projects: [ProjectItem] = [
            ProjectItem(id: "all", name: "全部项目", path: ""),
            ProjectItem(id: "/home/dev/antigravity-remote", name: "antigravity-remote", path: "/home/dev/antigravity-remote"),
            ProjectItem(id: "/home/dev/backend-api", name: "backend-api", path: "/home/dev/backend-api"),
            ProjectItem(id: "/home/dev/ml-pipeline", name: "ml-pipeline", path: "/home/dev/ml-pipeline")
        ]

        return DashboardSnapshot(
            host: HostStatusInfo(
                name: "miracle0914的 Linux",
                hostname: "ubuntu-devbox",
                platform: "linux",
                arch: "x64",
                agyVersion: "1.6.2 (演示)",
                agyInstalled: true,
                online: true,
                connectionMode: "remote",
                activeTaskCount: runningOverride,
                defaultWorkspace: "/home/dev/antigravity-remote",
                uptimeSeconds: 18420
            ),
            quotaPools: [
                QuotaPool(
                    id: "gemini",
                    title: "Gemini",
                    status: "abundant",
                    statusLabel: "充裕",
                    fiveHourRemainingPercent: 85,
                    fiveHourResetInSeconds: 7440,
                    weeklyRemainingPercent: 79,
                    weeklyResetInSeconds: 268200,
                    source: "agy-cli"
                ),
                QuotaPool(
                    id: "claude_gpt",
                    title: "Claude / GPT",
                    status: "abundant",
                    statusLabel: "充裕",
                    fiveHourRemainingPercent: 100,
                    fiveHourResetInSeconds: 18000,
                    weeklyRemainingPercent: 72,
                    weeklyResetInSeconds: 342000,
                    source: "agy-cli"
                )
            ],
            heatmap: heatmap,
            tokenFunFact: TokenFunFact(
                totalTokens: totalTokens,
                equivalentBooks: books,
                bookTitle: "《哈利·波特与魔法石》",
                summaryText: "你的 Token 用量相当于 \(booksFormatted) 本《哈利·波特与魔法石》。"
            ),
            metrics: DashboardMetrics(
                sessionCount: max(1, Int(round(28 * scale))),
                modelCalls: max(1, Int(round(1173 * scale))),
                totalTokens: totalTokens,
                primaryAgentSharePercent: 94,
                activeDays: 3,
                cacheHitRatePercent: 93,
                inputTokens: Int(Double(totalTokens) * 0.89),
                outputTokens: Int(Double(totalTokens) * 0.11),
                cachedTokens: Int(Double(totalTokens) * 0.89 * 0.93)
            ),
            models: models,
            projects: projects,
            quotaDetails: QuotaDetails(
                source: "agy -p /usage --output-format json (演示数据)",
                lastUpdatedAt: ISO8601DateFormatter().string(from: Date()),
                planName: "Google AI Ultra",
                rawNote: "前往「设置」扫码配对 Linux 主机即可切换为你的真实 agy CLI 实时配额。"
            ),
            timestamp: ISO8601DateFormatter().string(from: Date())
        )
    }

    static func makeDemoSessions() -> (summaries: [SessionSummary], messages: [String: [ChatMessage]], artifacts: [String: [ArtifactItem]]) {
        let now = Date()
        let fmt = ISO8601DateFormatter()
        let t1 = fmt.string(from: now.addingTimeInterval(-120))
        let t2 = fmt.string(from: now.addingTimeInterval(-14400))
        let t3 = fmt.string(from: now.addingTimeInterval(-86400))
        let t4 = fmt.string(from: now.addingTimeInterval(-604800))

        let s1 = SessionSummary(
            id: "demo-session-1",
            title: "重构 Linux agy 桥接服务的 WebSocket 重连守护",
            projectName: "antigravity-remote",
            projectPath: "/home/dev/antigravity-remote",
            model: "Gemini 4 Neon",
            effort: "high",
            status: "running",
            isArchived: false,
            messageCount: 4,
            totalTokens: 12_400_000,
            cacheHitRatePercent: 94,
            createdAt: fmt.string(from: now.addingTimeInterval(-2200)),
            updatedAt: t1,
            lastPreview: "正在执行蜂窝网络切换重连压力测试并验证消息幂等性..."
        )
        let s2 = SessionSummary(
            id: "demo-session-2",
            title: "配置 systemd 用户级守护进程与自动日志轮转",
            projectName: "backend-api",
            projectPath: "/home/dev/backend-api",
            model: "Gemini 4 Neon",
            effort: "high",
            status: "completed",
            isArchived: false,
            messageCount: 8,
            totalTokens: 86_200_000,
            cacheHitRatePercent: 93,
            createdAt: fmt.string(from: now.addingTimeInterval(-21600)),
            updatedAt: t2,
            lastPreview: "已完成 antigravity-bridge.service 部署并通过 systemctl --user 验证。"
        )
        let s3 = SessionSummary(
            id: "demo-session-3",
            title: "排查 PyTorch DataLoader GPU 显存缓慢增长问题",
            projectName: "ml-pipeline",
            projectPath: "/home/dev/ml-pipeline",
            model: "Claude 5.5 Sonnet",
            effort: "high",
            status: "completed",
            isArchived: false,
            messageCount: 12,
            totalTokens: 74_800_000,
            cacheHitRatePercent: 95,
            createdAt: fmt.string(from: now.addingTimeInterval(-95000)),
            updatedAt: t3,
            lastPreview: "修复 metrics_buffer 未调用 .item() 导致的 autograd 计算图泄漏。"
        )
        let s4 = SessionSummary(
            id: "demo-session-4",
            title: "清理历史 v1 API 路由与 Postgres 冗余索引（已归档）",
            projectName: "backend-api",
            projectPath: "/home/dev/backend-api",
            model: "Gemini 3.8 Flash",
            effort: "medium",
            status: "completed",
            isArchived: true,
            messageCount: 6,
            totalTokens: 45_000_000,
            cacheHitRatePercent: 90,
            createdAt: fmt.string(from: now.addingTimeInterval(-690000)),
            updatedAt: t4,
            lastPreview: "已完成索引瘦身，查询 P95 延迟降低 38%。"
        )

        let msgs: [String: [ChatMessage]] = [
            "demo-session-1": [
                ChatMessage(
                    id: "dm-1",
                    role: "user",
                    content: "帮我优化 Linux 桥接服务的 WebSocket 心跳重连，确保手机从 Wi-Fi 切到 5G 蜂窝网络时流式输出不断裂。",
                    thinking: nil,
                    tools: nil,
                    model: nil,
                    tokens: nil,
                    timestamp: fmt.string(from: now.addingTimeInterval(-2200))
                ),
                ChatMessage(
                    id: "dm-2",
                    role: "assistant",
                    content: "已分析 `bridge/src/server.js` 与 iOS `AntigravityAPIClient.swift`：\n\n1. 在客户端增加每 18 秒 JSON Ping 保活，并结合 `NWPathMonitor` 监听网络接口切换\n2. 在 Linux 桥接端对 `session.delta` 与 `session.tool` 广播增加状态快照恢复\n3. 正在运行端到端断网恢复测试。",
                    thinking: "对比 URLSessionWebSocketTask 在蜂窝切换下的 NSPOSIXErrorDomain 57 错误与指数退避间隔。",
                    tools: [
                        ToolExecutionItem(name: "read_file", status: "completed", summary: "读取 bridge/src/server.js"),
                        ToolExecutionItem(name: "npm_test", status: "running", summary: "运行 WebSocket 断线重连测试")
                    ],
                    model: "Gemini 4 Neon",
                    tokens: 4_200_000,
                    timestamp: t1
                )
            ],
            "demo-session-2": [
                ChatMessage(
                    id: "dm-3",
                    role: "user",
                    content: "/plan 写一个 systemd 用户级守护配置，让 Linux 重启后自动拉起反重力桥接服务。",
                    thinking: nil,
                    tools: nil,
                    model: nil,
                    tokens: nil,
                    timestamp: fmt.string(from: now.addingTimeInterval(-21600))
                ),
                ChatMessage(
                    id: "dm-4",
                    role: "assistant",
                    content: "已生成 `antigravity-bridge.service`，包含 `Restart=always` 与 `After=network-online.target`。执行 `loginctl enable-linger $USER` 后即可在退出 SSH 后持续运行。",
                    thinking: nil,
                    tools: [ToolExecutionItem(name: "write_file", status: "completed", summary: "生成 systemd 服务文件")],
                    model: "Gemini 4 Neon",
                    tokens: 18_500_000,
                    timestamp: t2
                )
            ],
            "demo-session-3": [
                ChatMessage(
                    id: "dm-5",
                    role: "user",
                    content: "训练第 3 个 epoch 后显存缓慢上涨，帮我定位并修复。",
                    thinking: nil,
                    tools: nil,
                    model: nil,
                    tokens: nil,
                    timestamp: fmt.string(from: now.addingTimeInterval(-95000))
                ),
                ChatMessage(
                    id: "dm-6",
                    role: "assistant",
                    content: "已定位问题：`train_loop.py` 第 142 行直接将张量 `loss` 追加到了日志列表，导致计算图被长期引用。修改为 `loss.detach().item()` 后连续运行 10 个 epoch 显存稳定在 14.2 GB。",
                    thinking: nil,
                    tools: [ToolExecutionItem(name: "edit_file", status: "completed", summary: "修复 train_loop.py")],
                    model: "Claude 5.5 Sonnet",
                    tokens: 11_200_000,
                    timestamp: t3
                )
            ],
            "demo-session-4": [
                ChatMessage(
                    id: "dm-7",
                    role: "user",
                    content: "清理已废弃的 v1 API 路由和重复索引。",
                    thinking: nil,
                    tools: nil,
                    model: nil,
                    tokens: nil,
                    timestamp: fmt.string(from: now.addingTimeInterval(-690000))
                ),
                ChatMessage(
                    id: "dm-8",
                    role: "assistant",
                    content: "已下线 9 个 v1 路由并移除 3 个冗余联合索引，主库写入吞吐提升 24%，P95 延迟下降 38%。",
                    thinking: nil,
                    tools: nil,
                    model: "Gemini 3.8 Flash",
                    tokens: 9_100_000,
                    timestamp: t4
                )
            ]
        ]

        let artifacts: [String: [ArtifactItem]] = [
            "demo-session-1": [
                ArtifactItem(
                    name: "implementation_plan.md",
                    path: "brain/demo-session-1/implementation_plan.md",
                    updatedAt: t1,
                    preview: "# WebSocket 蜂窝网络无缝重连方案\n\n- NWPathMonitor 实时感知 Wi-Fi / 5G 切换\n- 18s 心跳保活 + 指数退避重连"
                )
            ]
        ]

        return ([s1, s2, s3, s4], msgs, artifacts)
    }
}
