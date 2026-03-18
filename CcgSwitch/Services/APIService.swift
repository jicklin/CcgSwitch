import Foundation

// MARK: - APIService

class APIService {
    static let shared = APIService()
    
    private let session: URLSession
    
    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 30
        self.session = URLSession(configuration: config)
    }
    
    // MARK: - 测速
    func speedTest(config: APIConfig) async -> SpeedTestResult {
        let startTime = CFAbsoluteTimeGetCurrent()
        let urlString = normalizeBaseUrl(config.baseUrl) + "/v1/models"
        
        guard let url = URL(string: urlString) else {
            return SpeedTestResult(configId: config.id, status: .failed, errorMessage: "无效URL")
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(config.apiKey)", forHTTPHeaderField: "Authorization")
        request.timeoutInterval = 10
        
        do {
            let (_, response) = try await session.data(for: request)
            let elapsed = (CFAbsoluteTimeGetCurrent() - startTime) * 1000
            
            if let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) {
                return SpeedTestResult(configId: config.id, latencyMs: elapsed, status: .success)
            } else {
                let code = (response as? HTTPURLResponse)?.statusCode ?? -1
                return SpeedTestResult(configId: config.id, latencyMs: elapsed, status: .failed, errorMessage: "HTTP \(code)")
            }
        } catch let error as URLError where error.code == .timedOut {
            return SpeedTestResult(configId: config.id, status: .timeout, errorMessage: "超时")
        } catch {
            return SpeedTestResult(configId: config.id, status: .failed, errorMessage: error.localizedDescription)
        }
    }
    
    // MARK: - 获取模型列表
    func fetchModels(config: APIConfig) async throws -> [ModelInfo] {
        let urlString = normalizeBaseUrl(config.baseUrl) + "/v1/models"
        guard let url = URL(string: urlString) else { throw URLError(.badURL) }
        
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(config.apiKey)", forHTTPHeaderField: "Authorization")
        request.timeoutInterval = 15
        
        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw NSError(domain: "APIService", code: http.statusCode,
                         userInfo: [NSLocalizedDescriptionKey: "HTTP \(http.statusCode)"])
        }
        
        let modelsResponse = try JSONDecoder().decode(ModelsResponse.self, from: data)
        return modelsResponse.data.map { d in
            ModelInfo(id: d.id, ownedBy: d.owned_by, created: d.created.map { Date(timeIntervalSince1970: TimeInterval($0)) })
        }.sorted { $0.id < $1.id }
    }
    
    private func normalizeBaseUrl(_ url: String) -> String {
        var n = url.trimmingCharacters(in: .whitespacesAndNewlines)
        while n.hasSuffix("/") { n = String(n.dropLast()) }
        if n.hasSuffix("/v1") { n = String(n.dropLast(3)) }
        return n
    }
}
