import Foundation

// MARK: - App Navigation & Filter Enums

enum RootTab: String, CaseIterable, Identifiable {
    case workbench = "工作台"
    case sessions = "会话"
    case settings = "设置"

    var id: String { rawValue }

    var iconName: String {
        switch self {
        case .workbench: return "square.grid.2x2.fill"
        case .sessions: return "bubble.left.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

enum WorkbenchSubTab: String, CaseIterable, Identifiable {
    case overview = "总览"
    case models = "模型"
    case quota = "配额"

    var id: String { rawValue }
}

enum TimeRangeFilter: String, CaseIterable, Identifiable {
    case all = "all"
    case thirtyDays = "30d"
    case sevenDays = "7d"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "全部"
        case .thirtyDays: return "30 天"
        case .sevenDays: return "7 天"
        }
    }
}

enum EffortLevel: String, CaseIterable, Identifiable, Codable {
    case low
    case medium
    case high
    case xhigh

    var id: String { rawValue }

    var shortLabelCN: String {
        switch self {
        case .low: return "低"
        case .medium: return "中"
        case .high: return "高"
        case .xhigh: return "极高"
        }
    }

    var descriptionCN: String {
        switch self {
        case .low: return "轻量快速，适合简单查询与小修改"
        case .medium: return "速度与推理质量平衡，日常开发推荐"
        case .high: return "深度推理，适合架构设计与复杂排查"
        case .xhigh: return "超高推理预算，处理高难度多文件重构"
        }
    }
}

enum ExecutionMode: String, CaseIterable, Identifiable, Codable {
    case auto
    case `default`

    var id: String { rawValue }

    var titleCN: String {
        switch self {
        case .auto: return "自动执行 (--mode=auto)"
        case .default: return "标准模式 (--mode=default)"
        }
    }
}

struct CommandPreset: Identifiable, Hashable {
    let id: String
    let slash: String
    let title: String
    let subtitle: String
    let icon: String

    static let presets: [CommandPreset] = [
        CommandPreset(id: "none", slash: "", title: "普通任务", subtitle: "直接向 Linux agy CLI 发送任务提示", icon: "sparkles"),
        CommandPreset(id: "plan", slash: "/plan", title: "/plan 规划方案", subtitle: "先生成实施计划与步骤拆解", icon: "list.bullet.clipboard"),
        CommandPreset(id: "goal", slash: "/goal", title: "/goal 目标模式", subtitle: "持续执行直到端到端验证通过", icon: "target"),
        CommandPreset(id: "review", slash: "/review", title: "/review 代码审查", subtitle: "审查变更风险、边界条件与性能", icon: "checkmark.shield"),
        CommandPreset(id: "diff", slash: "/diff", title: "/diff 查看差异", subtitle: "汇总当前工作区 Git 修改内容", icon: "doc.text.magnifyingglass"),
        CommandPreset(id: "compact", slash: "/compact", title: "/compact 压缩上下文", subtitle: "精简历史上下文以节省 Token", icon: "arrow.down.right.and.arrow.up.left")
    ]
}

// MARK: - Saved Host & Pairing Payload

struct HostProfile: Identifiable, Codable, Equatable, Hashable {
    let id: UUID
    var name: String
    var baseURL: String
    var token: String
    var mode: String // "remote" or "lan"
    var isDemo: Bool
    var lastConnectedAt: Date?

    init(
        id: UUID = UUID(),
        name: String,
        baseURL: String,
        token: String,
        mode: String = "remote",
        isDemo: Bool = false,
        lastConnectedAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.baseURL = baseURL
        self.token = token
        self.mode = mode
        self.isDemo = isDemo
        self.lastConnectedAt = lastConnectedAt
    }

    var normalizedBaseURL: String {
        var trimmed = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        while trimmed.hasSuffix("/") {
            trimmed.removeLast()
        }
        if !trimmed.isEmpty && !trimmed.contains("://") {
            trimmed = "http://\(trimmed)"
        }
        return trimmed
    }

    static let builtInDemo = HostProfile(
        id: UUID(uuidString: "00000000-0000-0000-0000-00000000D3B0")!,
        name: "miracle0914的 Linux (演示)",
        baseURL: "demo://local",
        token: "demo",
        mode: "remote",
        isDemo: true,
        lastConnectedAt: Date()
    )
}

struct PairingPayload: Equatable {
    let url: String
    let token: String
    let name: String
    let mode: String

    /// Parses QR code payloads in any of these formats:
    /// 1) `antigravity://pair?v=1&url=...&token=...&name=...&mode=...`
    /// 2) JSON: `{"url":"...","token":"...","name":"...","mode":"remote"}`
    /// 3) Plain URL with query token: `https://host.example.com?token=...`
    static func parse(_ raw: String) -> PairingPayload? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // 1. JSON payload
        if trimmed.hasPrefix("{"), let data = trimmed.data(using: .utf8) {
            struct JSONPair: Decodable {
                let url: String
                let token: String
                let name: String?
                let mode: String?
            }
            if let decoded = try? JSONDecoder().decode(JSONPair.self, from: data),
               !decoded.url.isEmpty, !decoded.token.isEmpty {
                return PairingPayload(
                    url: decoded.url,
                    token: decoded.token,
                    name: decoded.name ?? "Linux 主机",
                    mode: decoded.mode ?? (decoded.url.hasPrefix("https://") ? "remote" : "lan")
                )
            }
        }

        // 2. antigravity://pair?...
        if let components = URLComponents(string: trimmed),
           components.scheme?.lowercased() == "antigravity" {
            let items = components.queryItems ?? []
            let map = Dictionary(uniqueKeysWithValues: items.compactMap { item -> (String, String)? in
                guard let val = item.value else { return nil }
                return (item.name, val)
            })
            if let url = map["url"], let token = map["token"], !url.isEmpty, !token.isEmpty {
                let name = map["name"] ?? "Linux 主机"
                let mode = map["mode"] ?? (url.hasPrefix("https://") ? "remote" : "lan")
                return PairingPayload(url: url, token: token, name: name, mode: mode)
            }
        }

        // 3. Direct http(s) URL with ?token=
        if var components = URLComponents(string: trimmed),
           let scheme = components.scheme?.lowercased(),
           (scheme == "http" || scheme == "https"),
           let token = components.queryItems?.first(where: { $0.name == "token" })?.value,
           !token.isEmpty {
            let name = components.queryItems?.first(where: { $0.name == "name" })?.value ?? (components.host ?? "Linux 主机")
            components.query = nil
            let cleanURL = components.string ?? trimmed
            return PairingPayload(
                url: cleanURL,
                token: token,
                name: name,
                mode: scheme == "https" ? "remote" : "lan"
            )
        }

        return nil
    }
}

// MARK: - Bridge REST & WebSocket DTOs

struct HealthResponse: Codable {
    let ok: Bool
    let service: String?
    let version: String?
    let hostName: String?
    let demoMode: Bool?
    let activeTaskCount: Int?
}

struct DashboardSnapshot: Codable {
    let host: HostStatusInfo
    let quotaPools: [QuotaPool]
    let heatmap: [HeatmapDay]
    let tokenFunFact: TokenFunFact
    let metrics: DashboardMetrics
    let models: [ModelStat]
    let projects: [ProjectItem]
    let quotaDetails: QuotaDetails
    let timestamp: String
}

struct HostStatusInfo: Codable {
    let name: String
    let hostname: String
    let platform: String
    let arch: String
    let agyVersion: String
    let agyInstalled: Bool
    let online: Bool
    let connectionMode: String
    let activeTaskCount: Int
    let defaultWorkspace: String
    let uptimeSeconds: Int
}

struct QuotaPool: Identifiable, Codable {
    let id: String
    let title: String
    let status: String // abundant, moderate, low, unknown
    let statusLabel: String
    let fiveHourRemainingPercent: Int
    let fiveHourResetInSeconds: Int
    let weeklyRemainingPercent: Int
    let weeklyResetInSeconds: Int
    let source: String
}

struct HeatmapDay: Identifiable, Codable {
    var id: String { date }
    let date: String
    let count: Int
    let tokens: Int
    let level: Int
}

struct TokenFunFact: Codable {
    let totalTokens: Int
    let equivalentBooks: Int
    let bookTitle: String
    let summaryText: String
}

struct DashboardMetrics: Codable {
    let sessionCount: Int
    let modelCalls: Int
    let totalTokens: Int
    let primaryAgentSharePercent: Int
    let activeDays: Int
    let cacheHitRatePercent: Int
    let inputTokens: Int
    let outputTokens: Int
    let cachedTokens: Int
}

struct ModelStat: Identifiable, Codable, Hashable {
    let id: String
    let displayName: String
    let provider: String
    let calls: Int
    let tokens: Int
    let cacheHitRatePercent: Int
    let avgLatencyMs: Int
    let supportedEfforts: [String]
    let defaultEffort: String
}

struct ProjectItem: Identifiable, Codable, Hashable {
    let id: String
    let name: String
    let path: String
}

struct QuotaDetails: Codable {
    let source: String
    let lastUpdatedAt: String
    let planName: String
    let rawNote: String
}

struct SessionsListResponse: Codable {
    let sessions: [SessionSummary]
}

struct SessionSummary: Identifiable, Codable, Hashable {
    let id: String
    var title: String
    var projectName: String
    var projectPath: String
    var model: String
    var effort: String
    var status: String // running, idle, completed, failed
    var isArchived: Bool
    var messageCount: Int
    var totalTokens: Int
    var cacheHitRatePercent: Int
    var createdAt: String
    var updatedAt: String
    var lastPreview: String
}

struct SessionDetailResponse: Codable {
    let session: SessionSummary
    let messages: [ChatMessage]
    let artifacts: [ArtifactItem]
}

struct CreateSessionResponse: Codable {
    let session: SessionSummary
    let taskId: String
}

struct ArchiveSessionResponse: Codable {
    let session: SessionSummary
}

struct ChatMessage: Identifiable, Codable, Hashable {
    let id: String
    let role: String // "user" or "assistant"
    var content: String
    var thinking: String?
    var tools: [ToolExecutionItem]?
    var model: String?
    var tokens: Int?
    let timestamp: String
}

struct ToolExecutionItem: Identifiable, Codable, Hashable {
    var id: String { "\(name)-\(summary)" }
    let name: String
    var status: String // "running" or "completed"
    var summary: String
}

struct ArtifactItem: Identifiable, Codable, Hashable {
    var id: String { path }
    let name: String
    let path: String
    let updatedAt: String
    let preview: String
}

// MARK: - WebSocket Push Events

struct BridgeStreamEvent: Decodable {
    let type: String
    let sessionId: String?
    let messageId: String?
    let delta: String?
    let thinkingDelta: String?
    let toolName: String?
    let toolStatus: String?
    let summary: String?
    let error: String?
    let session: SessionSummary?
    let message: ChatMessage?
    let activeTaskCount: Int?
}
