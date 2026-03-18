import Foundation

// MARK: - 测速状态
enum SpeedTestStatus: String, Codable {
    case idle = "待测"
    case testing = "测试中..."
    case success = "成功"
    case failed = "失败"
    case timeout = "超时"
}

// MARK: - 测速结果
struct SpeedTestResult: Identifiable, Codable {
    let id: UUID
    let configId: UUID
    var latencyMs: Double?
    var status: SpeedTestStatus
    var errorMessage: String?
    var testedAt: Date
    
    init(
        id: UUID = UUID(),
        configId: UUID,
        latencyMs: Double? = nil,
        status: SpeedTestStatus = .idle,
        errorMessage: String? = nil,
        testedAt: Date = Date()
    ) {
        self.id = id
        self.configId = configId
        self.latencyMs = latencyMs
        self.status = status
        self.errorMessage = errorMessage
        self.testedAt = testedAt
    }
    
    var latencyDisplay: String {
        if let ms = latencyMs {
            return String(format: "%.0fms", ms)
        }
        return "--"
    }
}

// MARK: - 模型信息
struct ModelInfo: Identifiable, Codable, Hashable {
    var id: String
    var ownedBy: String?
    var created: Date?
    
    var displayName: String { id }
}

// MARK: - /v1/models API 响应
struct ModelsResponse: Codable {
    let object: String?
    let data: [ModelData]
    
    struct ModelData: Codable {
        let id: String
        let object: String?
        let created: Int?
        let owned_by: String?
    }
}
