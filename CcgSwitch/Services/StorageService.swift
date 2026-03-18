import Foundation

// MARK: - StorageService
// 以工具为维度存储所有配置和切换历史

class StorageService {
    static let shared = StorageService()
    
    private let fileName = "app_data.json"
    private let fileManager = FileManager.default
    
    private var storageDirectory: URL {
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("CcgSwitch")
        if !fileManager.fileExists(atPath: dir.path) {
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }
    
    private var storageFileURL: URL {
        storageDirectory.appendingPathComponent(fileName)
    }
    
    func load() -> AppData {
        guard fileManager.fileExists(atPath: storageFileURL.path),
              let data = try? Data(contentsOf: storageFileURL) else {
            return AppData()
        }
        
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        
        do {
            var appData = try decoder.decode(AppData.self, from: data)
            // 确保所有工具都有数据
            for tool in AgentTool.allCases {
                if appData.tools[tool] == nil {
                    appData.tools[tool] = ToolData(tool: tool)
                }
            }
            return appData
        } catch {
            print("❌ 解析配置失败: \(error)")
            return AppData()
        }
    }
    
    func save(_ appData: AppData) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        
        do {
            let data = try encoder.encode(appData)
            try data.write(to: storageFileURL, options: .atomic)
        } catch {
            print("❌ 保存失败: \(error)")
        }
    }
    
    func exportData(_ appData: AppData, to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(appData)
        try data.write(to: url, options: .atomic)
    }
    
    func importData(from url: URL) throws -> AppData {
        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(AppData.self, from: data)
    }
}
