import Foundation

// MARK: - ConfigSyncService
// 将 APIConfig 写入对应工具的配置文件

class ConfigSyncService {
    static let shared = ConfigSyncService()
    
    private let fileManager = FileManager.default
    private let homeDir = FileManager.default.homeDirectoryForCurrentUser
    
    private var claudeSettingsPath: URL { homeDir.appendingPathComponent(".claude/settings.json") }
    private var codexAuthPath: URL { homeDir.appendingPathComponent(".codex/auth.json") }
    private var codexConfigPath: URL { homeDir.appendingPathComponent(".codex/config.toml") }
    private var zshrcPath: URL { homeDir.appendingPathComponent(".zshrc") }
    
    // MARK: - 同步入口：根据工具类型分发
    func syncConfig(_ config: APIConfig, for tool: AgentTool) -> Result<String, Error> {
        switch tool {
        case .claudeCode: return syncClaudeCode(config)
        case .geminiCLI: return syncGeminiCLI(config)
        case .codex: return syncCodex(config)
        }
    }
    
    // MARK: - Claude Code
    private func syncClaudeCode(_ config: APIConfig) -> Result<String, Error> {
        do {
            var settings: [String: Any] = [:]
            if fileManager.fileExists(atPath: claudeSettingsPath.path) {
                let data = try Data(contentsOf: claudeSettingsPath)
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    settings = json
                }
            }
            
            var env = (settings["env"] as? [String: String]) ?? [:]
            env["ANTHROPIC_AUTH_TOKEN"] = config.apiKey
            env["ANTHROPIC_BASE_URL"] = config.baseUrl
            settings["env"] = env
            
            let dir = claudeSettingsPath.deletingLastPathComponent()
            if !fileManager.fileExists(atPath: dir.path) {
                try fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
            }
            
            let data = try JSONSerialization.data(withJSONObject: settings, options: [.prettyPrinted, .sortedKeys])
            try data.write(to: claudeSettingsPath, options: .atomic)
            return .success("已更新 \(claudeSettingsPath.path)")
        } catch {
            return .failure(error)
        }
    }
    
    // MARK: - Gemini CLI
    private func syncGeminiCLI(_ config: APIConfig) -> Result<String, Error> {
        do {
            var content = ""
            if fileManager.fileExists(atPath: zshrcPath.path) {
                content = try String(contentsOf: zshrcPath, encoding: .utf8)
            }
            
            content = replaceOrAppendExport(in: content, key: "GEMINI_API_KEY", value: config.apiKey)
            content = replaceOrAppendExport(in: content, key: "GOOGLE_GEMINI_BASE_URL", value: config.baseUrl)
            
            try content.write(to: zshrcPath, atomically: true, encoding: .utf8)
            return .success("已更新 ~/.zshrc")
        } catch {
            return .failure(error)
        }
    }
    
    private func replaceOrAppendExport(in content: String, key: String, value: String) -> String {
        var lines = content.components(separatedBy: "\n")
        let pattern = "export \(key)="
        var found = false
        
        for i in 0..<lines.count {
            if lines[i].trimmingCharacters(in: .whitespaces).hasPrefix(pattern) {
                lines[i] = "export \(key)=\(value)"
                found = true
                break
            }
        }
        
        if !found {
            lines.append("export \(key)=\(value)")
        }
        
        return lines.joined(separator: "\n")
    }
    
    // MARK: - Codex
    private func syncCodex(_ config: APIConfig) -> Result<String, Error> {
        do {
            let dir = codexAuthPath.deletingLastPathComponent()
            if !fileManager.fileExists(atPath: dir.path) {
                try fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
            }
            
            // 1. auth.json
            let authDict: [String: String] = [
                "auth_mode": "apikey",
                "OPENAI_API_KEY": config.apiKey
            ]
            let authData = try JSONSerialization.data(withJSONObject: authDict, options: [.prettyPrinted, .sortedKeys])
            try authData.write(to: codexAuthPath, options: .atomic)
            
            // 2. config.toml
            try updateCodexConfigToml(config)
            
            return .success("已更新 ~/.codex/auth.json + config.toml")
        } catch {
            return .failure(error)
        }
    }
    
    private func updateCodexConfigToml(_ config: APIConfig) throws {
        var content = ""
        if fileManager.fileExists(atPath: codexConfigPath.path) {
            content = try String(contentsOf: codexConfigPath, encoding: .utf8)
        }
        
        let alias = config.providerAlias.isEmpty ? "custom" : config.providerAlias
        let baseUrl = normalizeBaseUrlForCodex(config.baseUrl)
        
        content = replaceOrSetTomlTopLevel(in: content, key: "model_provider", value: "\"\(alias)\"")
        
        let sectionHeader = "[model_providers.\(alias)]"
        if content.contains(sectionHeader) {
            content = updateTomlSectionValue(in: content, section: sectionHeader, key: "base_url", value: "\"\(baseUrl)\"")
        } else {
            content += """
            
            \(sectionHeader)
            name = "\(alias)"
            base_url = "\(baseUrl)"
            wire_api = "responses"
            requires_openai_auth = true
            """
        }
        
        try content.write(to: codexConfigPath, atomically: true, encoding: .utf8)
    }
    
    private func normalizeBaseUrlForCodex(_ url: String) -> String {
        var u = url.trimmingCharacters(in: .whitespacesAndNewlines)
        while u.hasSuffix("/") { u = String(u.dropLast()) }
        if !u.hasSuffix("/v1") { u += "/v1" }
        return u
    }
    
    private func replaceOrSetTomlTopLevel(in content: String, key: String, value: String) -> String {
        var lines = content.components(separatedBy: "\n")
        for i in 0..<lines.count {
            let trimmed = lines[i].trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("\(key) =") || trimmed.hasPrefix("\(key)=") {
                lines[i] = "\(key) = \(value)"
                return lines.joined(separator: "\n")
            }
        }
        lines.insert("\(key) = \(value)", at: 0)
        return lines.joined(separator: "\n")
    }
    
    private func updateTomlSectionValue(in content: String, section: String, key: String, value: String) -> String {
        var lines = content.components(separatedBy: "\n")
        var inSection = false
        for i in 0..<lines.count {
            let trimmed = lines[i].trimmingCharacters(in: .whitespaces)
            if trimmed == section { inSection = true; continue }
            if inSection {
                if trimmed.hasPrefix("[") { break }
                if trimmed.hasPrefix("\(key) =") || trimmed.hasPrefix("\(key)=") {
                    lines[i] = "\(key) = \(value)"
                    return lines.joined(separator: "\n")
                }
            }
        }
        return lines.joined(separator: "\n")
    }
    
    // MARK: - 读取当前配置
    struct CurrentConfig {
        var baseUrl: String
        var apiKey: String
    }
    
    func readCurrentConfig(for tool: AgentTool) -> CurrentConfig? {
        switch tool {
        case .claudeCode: return readClaudeCodeConfig()
        case .geminiCLI: return readGeminiConfig()
        case .codex: return readCodexConfig()
        }
    }
    
    private func readClaudeCodeConfig() -> CurrentConfig? {
        guard fileManager.fileExists(atPath: claudeSettingsPath.path),
              let data = try? Data(contentsOf: claudeSettingsPath),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let env = json["env"] as? [String: String] else { return nil }
        return CurrentConfig(baseUrl: env["ANTHROPIC_BASE_URL"] ?? "", apiKey: env["ANTHROPIC_AUTH_TOKEN"] ?? "")
    }
    
    private func readCodexConfig() -> CurrentConfig? {
        var apiKey = ""
        var baseUrl = ""
        if let data = try? Data(contentsOf: codexAuthPath),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: String] {
            apiKey = json["OPENAI_API_KEY"] ?? ""
        }
        if let content = try? String(contentsOf: codexConfigPath, encoding: .utf8) {
            for line in content.components(separatedBy: "\n") {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.hasPrefix("base_url") {
                    if let s = trimmed.firstIndex(of: "\""), let e = trimmed[trimmed.index(after: s)...].firstIndex(of: "\"") {
                        baseUrl = String(trimmed[trimmed.index(after: s)..<e])
                    }
                }
            }
        }
        if apiKey.isEmpty && baseUrl.isEmpty { return nil }
        return CurrentConfig(baseUrl: baseUrl, apiKey: apiKey)
    }
    
    private func readGeminiConfig() -> CurrentConfig? {
        guard let content = try? String(contentsOf: zshrcPath, encoding: .utf8) else { return nil }
        var apiKey = ""
        var baseUrl = ""
        for line in content.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("export GEMINI_API_KEY=") {
                apiKey = String(trimmed.dropFirst("export GEMINI_API_KEY=".count))
            } else if trimmed.hasPrefix("export GOOGLE_GEMINI_BASE_URL=") {
                baseUrl = String(trimmed.dropFirst("export GOOGLE_GEMINI_BASE_URL=".count))
            }
        }
        if apiKey.isEmpty && baseUrl.isEmpty { return nil }
        return CurrentConfig(baseUrl: baseUrl, apiKey: apiKey)
    }
}
