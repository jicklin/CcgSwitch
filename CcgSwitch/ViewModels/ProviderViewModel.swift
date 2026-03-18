import SwiftUI
import Combine

@MainActor
class ToolViewModel: ObservableObject {
    // MARK: - 数据
    @Published var appData: AppData = AppData()
    @Published var selectedTool: AgentTool = .claudeCode
    @Published var selectedConfigId: UUID?
    
    // 编辑
    @Published var isEditing: Bool = false
    @Published var editingConfig: APIConfig = APIConfig()
    @Published var isAddingNew: Bool = false
    
    // 测速
    @Published var speedTestResults: [UUID: SpeedTestResult] = [:]
    @Published var isSpeedTesting: Bool = false
    
    // 模型
    @Published var modelList: [ModelInfo] = []
    @Published var isLoadingModels: Bool = false
    @Published var modelError: String?
    
    // 状态
    @Published var showAlert: Bool = false
    @Published var alertTitle: String = ""
    @Published var alertMessage: String = ""
    
    private let storage = StorageService.shared
    private let configSync = ConfigSyncService.shared
    private let apiService = APIService.shared
    
    // MARK: - Computed
    var currentToolData: ToolData {
        appData.tools[selectedTool] ?? ToolData(tool: selectedTool)
    }
    
    var configs: [APIConfig] {
        currentToolData.configs
    }
    
    var activeConfig: APIConfig? {
        currentToolData.activeConfig
    }
    
    var switchHistory: [SwitchRecord] {
        currentToolData.switchHistory
    }
    
    var selectedConfig: APIConfig? {
        configs.first { $0.id == selectedConfigId }
    }
    
    // MARK: - Init
    init() {
        appData = storage.load()
        autoDetectSystemConfigs()
    }
    
    // MARK: - 首次启动自动检测系统配置
    /// 如果某个工具下没有配置，则读取系统当前的配置文件自动创建一个默认配置
    private func autoDetectSystemConfigs() {
        var changed = false
        
        for tool in AgentTool.allCases {
            guard var toolData = appData.tools[tool],
                  toolData.configs.isEmpty else { continue }
            
            if let current = configSync.readCurrentConfig(for: tool),
               !current.baseUrl.isEmpty || !current.apiKey.isEmpty {
                let config = APIConfig(
                    name: "系统当前配置",
                    baseUrl: current.baseUrl,
                    apiKey: current.apiKey,
                    providerAlias: tool == .codex ? readCodexProviderAlias() : "default",
                    notes: "从 \(tool.configFileDescription) 自动读取"
                )
                toolData.configs.append(config)
                toolData.activeConfigId = config.id
                appData.tools[tool] = toolData
                changed = true
            }
        }
        
        if changed {
            storage.save(appData)
        }
    }
    
    /// 读取 Codex config.toml 中的 model_provider 值
    private func readCodexProviderAlias() -> String {
        let path = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex/config.toml")
        guard let content = try? String(contentsOf: path, encoding: .utf8) else { return "custom" }
        for line in content.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("model_provider") {
                if let start = trimmed.firstIndex(of: "\""),
                   let end = trimmed[trimmed.index(after: start)...].firstIndex(of: "\"") {
                    return String(trimmed[trimmed.index(after: start)..<end])
                }
            }
        }
        return "custom"
    }
    
    // MARK: - 工具切换
    func selectTool(_ tool: AgentTool) {
        selectedTool = tool
        selectedConfigId = currentToolData.activeConfigId ?? configs.first?.id
        isEditing = false
        isAddingNew = false
        modelList = []
        modelError = nil
    }
    
    // MARK: - CRUD
    func addConfig() {
        let newConfig = APIConfig(name: "新站点", baseUrl: "https://api.example.com")
        editingConfig = newConfig
        isEditing = true
        isAddingNew = true
    }
    
    func deleteConfig(_ config: APIConfig) {
        guard var toolData = appData.tools[selectedTool] else { return }
        toolData.configs.removeAll { $0.id == config.id }
        if toolData.activeConfigId == config.id {
            toolData.activeConfigId = nil
        }
        if selectedConfigId == config.id {
            selectedConfigId = toolData.configs.first?.id
        }
        appData.tools[selectedTool] = toolData
        save()
    }
    
    func startEditing(_ config: APIConfig) {
        editingConfig = config
        isEditing = true
        isAddingNew = false
    }
    
    func saveEditing() {
        guard var toolData = appData.tools[selectedTool] else { return }
        editingConfig.updatedAt = Date()
        
        // 清理 baseUrl 和 apiKey 中的换行、回车、多余空格
        editingConfig.baseUrl = sanitize(editingConfig.baseUrl)
        editingConfig.apiKey = sanitize(editingConfig.apiKey)
        
        if isAddingNew {
            toolData.configs.append(editingConfig)
            selectedConfigId = editingConfig.id
        } else if let index = toolData.configs.firstIndex(where: { $0.id == editingConfig.id }) {
            toolData.configs[index] = editingConfig
        }
        
        appData.tools[selectedTool] = toolData
        isEditing = false
        isAddingNew = false
        save()
    }
    
    /// 去除换行、回车、制表符，并 trim 首尾空格
    private func sanitize(_ input: String) -> String {
        input
            .replacingOccurrences(of: "\n", with: "")
            .replacingOccurrences(of: "\r", with: "")
            .replacingOccurrences(of: "\t", with: "")
            .trimmingCharacters(in: .whitespaces)
    }
    
    func cancelEditing() {
        isEditing = false
        isAddingNew = false
    }
    
    // MARK: - 激活配置（切换）
    func activateConfig(_ config: APIConfig) {
        guard var toolData = appData.tools[selectedTool] else { return }
        
        // 写入工具配置文件
        let result = configSync.syncConfig(config, for: selectedTool)
        
        switch result {
        case .success(let msg):
            // 更新激活状态
            toolData.activeConfigId = config.id
            
            // 记录切换历史
            let record = SwitchRecord(
                configId: config.id,
                configName: config.name,
                baseUrl: config.baseUrl
            )
            toolData.switchHistory.insert(record, at: 0)
            // 只保留最近 20 条历史
            if toolData.switchHistory.count > 20 {
                toolData.switchHistory = Array(toolData.switchHistory.prefix(20))
            }
            
            appData.tools[selectedTool] = toolData
            save()
            
            alertTitle = "切换成功 ✅"
            alertMessage = "\(selectedTool.rawValue) 已切换到「\(config.name)」\n\(msg)"
            
        case .failure(let error):
            alertTitle = "切换失败 ❌"
            alertMessage = error.localizedDescription
        }
        
        showAlert = true
    }
    
    // MARK: - 从历史快速切换
    func activateFromHistory(_ record: SwitchRecord) {
        guard let config = configs.first(where: { $0.id == record.configId }) else {
            alertTitle = "配置不存在"
            alertMessage = "该配置已被删除"
            showAlert = true
            return
        }
        activateConfig(config)
    }
    
    func clearHistory() {
        guard var toolData = appData.tools[selectedTool] else { return }
        toolData.switchHistory = []
        appData.tools[selectedTool] = toolData
        save()
    }
    
    // MARK: - 测速
    func speedTestAll() {
        isSpeedTesting = true
        let configsToTest = configs
        Task {
            for c in configsToTest {
                speedTestResults[c.id] = SpeedTestResult(configId: c.id, status: .testing)
            }
            await withTaskGroup(of: (UUID, SpeedTestResult).self) { group in
                for c in configsToTest {
                    group.addTask {
                        let result = await self.apiService.speedTest(config: c)
                        return (c.id, result)
                    }
                }
                for await (id, result) in group {
                    speedTestResults[id] = result
                }
            }
            isSpeedTesting = false
        }
    }
    
    func speedTestSingle(_ config: APIConfig) {
        speedTestResults[config.id] = SpeedTestResult(configId: config.id, status: .testing)
        Task {
            let result = await apiService.speedTest(config: config)
            speedTestResults[config.id] = result
        }
    }
    
    // MARK: - 模型
    @Published var allModelList: [ModelInfo] = []  // 未过滤的完整列表
    
    /// 按当前工具过滤后的模型列表
    var filteredModelList: [ModelInfo] {
        let tool = selectedTool
        let matched = allModelList.filter { tool.matchesModel($0.id) }
        return matched
    }
    
    func fetchModels(for config: APIConfig) {
        isLoadingModels = true
        modelError = nil
        modelList = []
        allModelList = []
        Task {
            do {
                let all = try await apiService.fetchModels(config: config)
                allModelList = all
                modelList = all.filter { selectedTool.matchesModel($0.id) }
            } catch {
                modelError = error.localizedDescription
            }
            isLoadingModels = false
        }
    }
    
    // MARK: - 当前状态
    func readCurrentConfig() -> ConfigSyncService.CurrentConfig? {
        configSync.readCurrentConfig(for: selectedTool)
    }
    
    // MARK: - 保存
    private func save() {
        storage.save(appData)
    }
}
