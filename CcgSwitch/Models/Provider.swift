import Foundation

// MARK: - Agent 工具类型（主维度）
enum AgentTool: String, Codable, CaseIterable, Identifiable {
    case claudeCode = "Claude Code"
    case geminiCLI = "Gemini CLI"
    case codex = "Codex"
    
    var id: String { rawValue }
    
    var assetIconName: String {
        switch self {
        case .claudeCode: return "ClaudeIcon"
        case .geminiCLI: return "GeminiIcon"
        case .codex: return "CodexIcon"
        }
    }
    
    var configFileDescription: String {
        switch self {
        case .claudeCode: return "~/.claude/settings.json"
        case .geminiCLI: return "~/.zshrc 环境变量"
        case .codex: return "~/.codex/auth.json + config.toml"
        }
    }
    
    var color: String {
        switch self {
        case .claudeCode: return "orange"
        case .geminiCLI: return "blue"
        case .codex: return "green"
        }
    }
    
    /// 用于过滤该工具可用的模型关键词（模型名包含任一关键词即匹配）
    var modelKeywords: [String] {
        switch self {
        case .claudeCode:
            return ["claude", "anthropic"]
        case .geminiCLI:
            return ["gemini", "google"]
        case .codex:
            return ["gpt", "o1", "o3", "o4", "codex", "chatgpt", "dall-e", "whisper", "tts", "text-embedding"]
        }
    }
    
    /// 判断模型是否属于该工具
    func matchesModel(_ modelId: String) -> Bool {
        let lowered = modelId.lowercased()
        return modelKeywords.contains { lowered.contains($0) }
    }
}

// MARK: - API 站点配置（每个工具下的配置项）
struct APIConfig: Identifiable, Codable, Equatable, Hashable {
    var id: UUID
    var name: String           // 显示名称，如 "OpenRouter", "本地代理"
    var baseUrl: String        // API 基础地址
    var apiKey: String         // API 密钥
    var providerAlias: String  // Codex config.toml 中 model_provider 名
    var notes: String          // 备注
    var createdAt: Date
    var updatedAt: Date
    
    init(
        id: UUID = UUID(),
        name: String = "",
        baseUrl: String = "",
        apiKey: String = "",
        providerAlias: String = "custom",
        notes: String = "",
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.baseUrl = baseUrl
        self.apiKey = apiKey
        self.providerAlias = providerAlias
        self.notes = notes
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
    
    static func == (lhs: APIConfig, rhs: APIConfig) -> Bool {
        lhs.id == rhs.id
    }
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

// MARK: - 切换历史记录
struct SwitchRecord: Identifiable, Codable {
    let id: UUID
    let configId: UUID         // 关联的 APIConfig
    let configName: String     // 冗余存储名称，方便显示
    let baseUrl: String        // 冗余存储，方便显示
    let switchedAt: Date       // 切换时间
    
    init(id: UUID = UUID(), configId: UUID, configName: String, baseUrl: String, switchedAt: Date = Date()) {
        self.id = id
        self.configId = configId
        self.configName = configName
        self.baseUrl = baseUrl
        self.switchedAt = switchedAt
    }
}

// MARK: - 每个工具的完整数据
struct ToolData: Codable {
    var tool: AgentTool
    var configs: [APIConfig]          // 该工具下的所有配置
    var activeConfigId: UUID?         // 当前激活的配置ID
    var switchHistory: [SwitchRecord] // 切换历史
    
    init(tool: AgentTool, configs: [APIConfig] = [], activeConfigId: UUID? = nil, switchHistory: [SwitchRecord] = []) {
        self.tool = tool
        self.configs = configs
        self.activeConfigId = activeConfigId
        self.switchHistory = switchHistory
    }
    
    var activeConfig: APIConfig? {
        configs.first { $0.id == activeConfigId }
    }
}

// MARK: - 整体应用数据
struct AppData: Codable {
    var tools: [AgentTool: ToolData]
    
    init() {
        tools = [:]
        for tool in AgentTool.allCases {
            tools[tool] = ToolData(tool: tool)
        }
    }
}
