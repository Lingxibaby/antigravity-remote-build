import Foundation

enum MainTab: String, CaseIterable, Identifiable {
    case workbench = "工作台"
    case sessions = "会话"
    case settings = "设置"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .workbench: return "square.grid.2x2.fill"
        case .sessions: return "bubble.left.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

enum WorkbenchSection: String, CaseIterable, Identifiable {
    case overview = "总览"
    case models = "模型"
    case quota = "配额"

    var id: String { rawValue }
}

enum TimeRangeFilter: String, CaseIterable, Identifiable {
    case all = "全部"
    case days30 = "30 天"
    case days7 = "7 天"

    var id: String { rawValue }

    var queryParam: String {
        switch self {
        case .all: return "all"
        case .days30: return "30d"
        case .days7: return "7d"
        }
    }
}

enum ReasoningEffort: String, CaseIterable, Identifiable, Codable {
    case low = "低"
    case medium = "中"
    case high = "高"

    var id: String { rawValue }
}

struct DeviceNode: Identifiable, Codable, Equatable {
    let id: String
    var name: String
    var isOnline: Bool
    var connectionLabel: String
    var activeTaskCount: Int
    var lastHeartbeat: Date
}

struct QuotaPool: Identifiable, Codable, Equatable {
    let id: String
    var providerName: String
    var statusLabel: String // e.g. "充裕", "适中", "紧张"
    var fiveHourPercent: Int
    var weeklyPercent: Int
    var fiveHourResetText: String
    var weeklyResetText: String
}

struct HeatmapCell: Identifiable, Codable, Equatable {
    let id: String
    var dateString: String
    var weekIndex: Int
    var dayOfWeek: Int // 0 = Mon ... 6 = Sun
    var level: Int     // 0...4
    var sessionCount: Int
    var tokens: Int
}

struct ModelStatItem: Identifiable, Codable, Equatable {
    let id: String
    var modelName: String
    var provider: String
    var calls: Int
    var totalTokens: Int
    var cacheHitRate: Int
    var avgLatencySec: Double
}

struct DashboardSnapshot: Codable, Equatable {
    var device: DeviceNode
    var projects: [String]
    var quotaPools: [QuotaPool]
    var heatmap: [HeatmapCell]
    var sessionCount: Int
    var modelCallCount: Int
    var totalTokens: Int
    var mainAgentSharePercent: Int
    var activeDays: Int
    var cacheHitRate: Int
    var modelStats: [ModelStatItem]

    /// 1 book of Harry Potter and the Philosopher's Stone ≈ 100,000 tokens
    var harryPotterBooksEquivalent: Int {
        max(1, totalTokens / 100_000)
    }

    var formattedTotalTokens: String {
        if totalTokens >= 100_000_000 {
            let value = Double(totalTokens) / 100_000_000.0
            return String(format: "%.2f 亿", value)
        } else if totalTokens >= 10_000 {
            let value = Double(totalTokens) / 10_000.0
            return String(format: "%.1f 万", value)
        } else {
            return "\(totalTokens)"
        }
    }
}

struct ChatMessage: Identifiable, Codable, Equatable {
    let id: String
    var role: String // "user" | "assistant" | "system"
    var content: String
    var timestamp: Date
    var modelUsed: String?
    var toolCallStatus: String? // e.g. "pending_approval", "running", "done"
}

struct AgentSession: Identifiable, Codable, Equatable {
    let id: String
    var title: String
    var project: String
    var model: String
    var status: String // "running", "idle", "waiting_approval", "archived"
    var isArchived: Bool
    var updatedAt: Date
    var tokenCount: Int
    var messages: [ChatMessage]
}

struct CreateTaskRequest: Codable {
    var prompt: String
    var model: String
    var effort: String
    var project: String?
    var sessionId: String?
}

struct CreateTaskResponse: Codable {
    var sessionId: String
    var status: String
    var reply: String?
}

struct ServerConfig: Codable, Equatable {
    var baseURL: String
    var apiToken: String
    var useDemoMode: Bool

    static let defaultConfig = ServerConfig(
        baseURL: "http://192.168.1.100:8765",
        apiToken: "",
        useDemoMode: true
    )
}
