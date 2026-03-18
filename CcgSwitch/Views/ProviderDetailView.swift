import SwiftUI

// MARK: - 工具详情页：配置列表 + 历史 + 操作
struct ToolDetailView: View {
    @ObservedObject var viewModel: ToolViewModel
    @State private var showModelList = false
    @State private var showSpeedTest = false
    
    var body: some View {
        VStack(spacing: 0) {
            // 顶部工具信息栏
            toolHeaderView
            
            Divider()
            
            // 编辑面板 vs 内容面板
            if viewModel.isEditing {
                configEditView
            } else {
                HSplitView {
                    // 左侧：配置列表
                    configListSection
                        .frame(minWidth: 280)
                    
                    // 右侧：切换历史 + 当前状态
                    rightPanelView
                        .frame(minWidth: 240)
                }
            }
        }
        .sheet(isPresented: $showModelList) {
            ModelListSheet(viewModel: viewModel)
                .frame(width: 550, height: 450)
        }
        .sheet(isPresented: $showSpeedTest) {
            SpeedTestSheet(viewModel: viewModel)
                .frame(width: 550, height: 380)
        }
    }
    
    // MARK: - 顶部工具信息
    private var toolHeaderView: some View {
        HStack(spacing: 12) {
            ToolIconView(tool: viewModel.selectedTool, size: 36)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(viewModel.selectedTool.rawValue)
                    .font(.title2.bold())
                Text("配置文件: \(viewModel.selectedTool.configFileDescription)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            // 当前状态
            if let active = viewModel.activeConfig {
                HStack(spacing: 4) {
                    Circle().fill(Color.green).frame(width: 8, height: 8)
                    Text(active.name)
                        .font(.subheadline.bold())
                        .foregroundColor(.green)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Color.green.opacity(0.1))
                .cornerRadius(6)
            }
            
            // 操作按钮
            HStack(spacing: 6) {
                Button(action: { showSpeedTest = true }) {
                    Label("测速", systemImage: "bolt.fill")
                }
                .help("批量测速")
                
                Button(action: { showModelList = true }) {
                    Label("模型", systemImage: "list.bullet")
                }
                .help("获取模型列表")
                
                Button(action: { viewModel.addConfig() }) {
                    Label("添加", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(16)
        .background(Color(nsColor: .controlBackgroundColor))
    }
    
    // MARK: - 配置列表
    private var configListSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("API 配置")
                    .font(.headline)
                Spacer()
                Text("\(viewModel.configs.count) 项")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            
            Divider()
            
            if viewModel.configs.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "server.rack")
                        .font(.system(size: 32))
                        .foregroundColor(.secondary)
                    Text("暂无配置")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    Text("点击右上角「添加」创建第一个站点配置")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(selection: $viewModel.selectedConfigId) {
                    ForEach(viewModel.configs) { config in
                        configRow(config)
                            .tag(config.id)
                    }
                }
                .listStyle(.inset)
            }
        }
    }
    
    private func configRow(_ config: APIConfig) -> some View {
        HStack(spacing: 8) {
            // 激活状态
            Circle()
                .fill(viewModel.currentToolData.activeConfigId == config.id ? Color.green : Color.gray.opacity(0.3))
                .frame(width: 8, height: 8)
            
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(config.name)
                        .font(.system(.body, weight: viewModel.currentToolData.activeConfigId == config.id ? .bold : .regular))
                    
                    if viewModel.currentToolData.activeConfigId == config.id {
                        Text("当前")
                            .font(.caption2)
                            .fontWeight(.semibold)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(Color.green.opacity(0.2))
                            .foregroundColor(.green)
                            .cornerRadius(3)
                    }
                }
                
                Text(config.baseUrl)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                
                Text("Key: \(maskKey(config.apiKey))")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            // 测速标签
            if let result = viewModel.speedTestResults[config.id] {
                speedBadge(result)
            }
        }
        .padding(.vertical, 4)
        .contextMenu {
            Button("⚡ 激活此配置") { viewModel.activateConfig(config) }
            Divider()
            Button("编辑") { viewModel.startEditing(config) }
            Button("测速") { viewModel.speedTestSingle(config) }
            Divider()
            Button("删除", role: .destructive) { viewModel.deleteConfig(config) }
        }
    }
    
    // MARK: - 右侧面板：历史 + 当前状态
    private var rightPanelView: some View {
        VStack(alignment: .leading, spacing: 0) {
            // 选中配置的操作
            if let config = viewModel.selectedConfig {
                selectedConfigActions(config)
                Divider()
            }
            
            // 切换历史
            historySection
        }
    }
    
    private func selectedConfigActions(_ config: APIConfig) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("选中配置")
                .font(.headline)
            
            VStack(alignment: .leading, spacing: 6) {
                infoRow("名称", config.name)
                infoRow("Base URL", config.baseUrl)
                infoRow("API Key", maskKey(config.apiKey))
                if viewModel.selectedTool == .codex {
                    infoRow("别名", config.providerAlias)
                }
                if !config.notes.isEmpty {
                    infoRow("备注", config.notes)
                }
            }
            
            HStack(spacing: 8) {
                if viewModel.currentToolData.activeConfigId != config.id {
                    Button(action: { viewModel.activateConfig(config) }) {
                        Label("激活", systemImage: "bolt.fill")
                    }
                    .buttonStyle(.borderedProminent)
                }
                
                Button(action: { viewModel.startEditing(config) }) {
                    Label("编辑", systemImage: "pencil")
                }
                
                Button(role: .destructive, action: { viewModel.deleteConfig(config) }) {
                    Label("删除", systemImage: "trash")
                }
            }
        }
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor))
    }
    
    private var historySection: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("切换历史")
                    .font(.headline)
                Spacer()
                if !viewModel.switchHistory.isEmpty {
                    Button("清空") { viewModel.clearHistory() }
                        .font(.caption)
                        .buttonStyle(.plain)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            
            Divider()
            
            if viewModel.switchHistory.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 24))
                        .foregroundColor(.secondary)
                    Text("暂无切换记录")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(viewModel.switchHistory) { record in
                        historyRow(record)
                    }
                }
                .listStyle(.inset)
            }
        }
    }
    
    private func historyRow(_ record: SwitchRecord) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.caption)
                .foregroundColor(.secondary)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(record.configName)
                    .font(.system(.caption, weight: .medium))
                Text(record.baseUrl)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                Text(formatDate(record.switchedAt))
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            // 快速恢复按钮
            Button(action: { viewModel.activateFromHistory(record) }) {
                Text("启用")
                    .font(.caption)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .padding(.vertical, 2)
    }
    
    // MARK: - 编辑面板
    private var configEditView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(viewModel.isAddingNew ? "添加配置" : "编辑配置")
                        .font(.title3.bold())
                    Spacer()
                    Button("取消") { viewModel.cancelEditing() }
                    Button("保存") { viewModel.saveEditing() }
                        .buttonStyle(.borderedProminent)
                        .disabled(viewModel.editingConfig.name.isEmpty || viewModel.editingConfig.baseUrl.isEmpty)
                }
                
                Divider()
                
                formField("名称", text: $viewModel.editingConfig.name, icon: "textformat", placeholder: "如: OpenRouter, API2D")
                formField("Base URL", text: $viewModel.editingConfig.baseUrl, icon: "link", placeholder: "如: https://api.example.com")
                formField("API Key", text: $viewModel.editingConfig.apiKey, icon: "key.fill", placeholder: "sk-xxx...")
                
                if viewModel.selectedTool == .codex {
                    formField("Provider 别名", text: $viewModel.editingConfig.providerAlias, icon: "tag.fill", placeholder: "如: cch, openrouter")
                }
                
                formField("备注", text: $viewModel.editingConfig.notes, icon: "note.text", placeholder: "可选备注")
                
                Spacer()
            }
            .padding(20)
        }
    }
    
    // MARK: - Helpers
    private func formField(_ label: String, text: Binding<String>, icon: String, placeholder: String) -> some View {
        // 创建一个拦截换行符的 Binding，强制单行
        let singleLineBinding = Binding<String>(
            get: { text.wrappedValue },
            set: { newValue in
                let filtered = newValue.replacingOccurrences(of: "\n", with: "").replacingOccurrences(of: "\r", with: "")
                if text.wrappedValue != filtered {
                    text.wrappedValue = filtered
                }
            }
        )
        
        return HStack(alignment: .center) {
            Image(systemName: icon).frame(width: 16).foregroundColor(toolColor)
            Text(label).frame(width: 90, alignment: .leading)
            TextField(placeholder, text: singleLineBinding)
                .textFieldStyle(.roundedBorder)
                .lineLimit(1)
        }
    }
    
    private func infoRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(label + ":").font(.caption).foregroundColor(.secondary).frame(width: 60, alignment: .leading)
            Text(value).font(.system(.caption, design: .monospaced)).textSelection(.enabled).lineLimit(2)
        }
    }
    
    private func speedBadge(_ result: SpeedTestResult) -> some View {
        HStack(spacing: 2) {
            switch result.status {
            case .testing:
                ProgressView().controlSize(.mini)
            case .success:
                let color: Color = (result.latencyMs ?? 9999) < 500 ? .green : (result.latencyMs ?? 9999) < 1500 ? .orange : .red
                Image(systemName: "checkmark.circle.fill").foregroundColor(color).font(.caption)
                Text(result.latencyDisplay).font(.caption).foregroundColor(color)
            case .failed, .timeout:
                Image(systemName: "xmark.circle.fill").foregroundColor(.red).font(.caption)
            case .idle:
                EmptyView()
            }
        }
    }
    
    private func maskKey(_ key: String) -> String {
        guard key.count > 8 else { return "****" }
        return "\(key.prefix(4))****\(key.suffix(4))"
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        return formatter.localizedString(for: date, relativeTo: Date())
    }
    
    private var toolColor: Color {
        switch viewModel.selectedTool {
        case .claudeCode: return .orange
        case .geminiCLI: return .blue
        case .codex: return .green
        }
    }
}

// MARK: - 测速弹窗
struct SpeedTestSheet: View {
    @ObservedObject var viewModel: ToolViewModel
    @Environment(\.dismiss) private var dismiss
    
    var sortedConfigs: [(APIConfig, SpeedTestResult?)] {
        viewModel.configs.map { ($0, viewModel.speedTestResults[$0.id]) }
            .sorted { ($0.1?.latencyMs ?? .infinity) < ($1.1?.latencyMs ?? .infinity) }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("⚡ \(viewModel.selectedTool.rawValue) 测速")
                    .font(.title2.bold())
                Spacer()
                Button(action: { viewModel.speedTestAll() }) {
                    Label(viewModel.isSpeedTesting ? "测试中..." : "开始测速", systemImage: "bolt.fill")
                }
                .buttonStyle(.borderedProminent)
                .disabled(viewModel.isSpeedTesting || viewModel.configs.isEmpty)
                
                Button("关闭") { dismiss() }
            }
            .padding()
            
            Divider()
            
            if viewModel.configs.isEmpty {
                VStack { Text("暂无配置").foregroundColor(.secondary) }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(Array(sortedConfigs.enumerated()), id: \.element.0.id) { index, item in
                        let (config, result) = item
                        HStack {
                            Text("#\(index + 1)").font(.system(.body, design: .rounded, weight: .bold))
                                .foregroundColor(index < 3 ? .accentColor : .secondary).frame(width: 30)
                            Circle()
                                .fill(viewModel.currentToolData.activeConfigId == config.id ? Color.green : Color.gray.opacity(0.3))
                                .frame(width: 8, height: 8)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(config.name).fontWeight(viewModel.currentToolData.activeConfigId == config.id ? .bold : .regular)
                                Text(config.baseUrl).font(.caption).foregroundColor(.secondary).lineLimit(1)
                            }
                            Spacer()
                            if let r = result {
                                HStack(spacing: 2) {
                                    switch r.status {
                                    case .testing: ProgressView().controlSize(.mini)
                                    case .success:
                                        let c: Color = (r.latencyMs ?? 9999) < 500 ? .green : (r.latencyMs ?? 9999) < 1500 ? .orange : .red
                                        Image(systemName: "checkmark.circle.fill").foregroundColor(c).font(.caption)
                                        Text(r.latencyDisplay).font(.caption).foregroundColor(c)
                                    case .failed, .timeout:
                                        Image(systemName: "xmark.circle.fill").foregroundColor(.red).font(.caption)
                                        Text(r.errorMessage ?? "失败").font(.caption2).foregroundColor(.red)
                                    case .idle: EmptyView()
                                    }
                                }
                            }
                        }
                        .padding(.vertical, 3)
                    }
                }
            }
        }
    }
}

// MARK: - 模型列表弹窗
struct ModelListSheet: View {
    @ObservedObject var viewModel: ToolViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""
    @State private var selectedConfig: APIConfig?
    @State private var showAllModels = false
    
    var displayModels: [ModelInfo] {
        let base = showAllModels ? viewModel.allModelList : viewModel.modelList
        if searchText.isEmpty { return base }
        return base.filter { $0.id.localizedCaseInsensitiveContains(searchText) }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("📋 \(viewModel.selectedTool.rawValue) 模型列表")
                    .font(.title2.bold())
                Spacer()
                Picker("站点", selection: $selectedConfig) {
                    Text("选择配置").tag(nil as APIConfig?)
                    ForEach(viewModel.configs) { c in Text(c.name).tag(c as APIConfig?) }
                }
                .frame(width: 150)
                Button(action: { if let c = selectedConfig { viewModel.fetchModels(for: c) } }) {
                    Label("获取", systemImage: "arrow.clockwise")
                }
                .disabled(selectedConfig == nil || viewModel.isLoadingModels)
                Button("关闭") { dismiss() }
            }
            .padding()
            
            Divider()
            
            if !viewModel.allModelList.isEmpty {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                    TextField("搜索模型...", text: $searchText).textFieldStyle(.plain)
                    
                    Spacer()
                    
                    Toggle("显示全部", isOn: $showAllModels)
                        .toggleStyle(.checkbox)
                        .font(.caption)
                }
                .padding(8)
                .background(Color(nsColor: .controlBackgroundColor))
                Divider()
            }
            
            if viewModel.isLoadingModels {
                VStack { ProgressView(); Text("获取中...").foregroundColor(.secondary) }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let err = viewModel.modelError {
                VStack {
                    Image(systemName: "exclamationmark.triangle.fill").font(.largeTitle).foregroundColor(.orange)
                    Text(err).font(.caption).foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if viewModel.allModelList.isEmpty {
                VStack {
                    Image(systemName: "list.bullet.rectangle").font(.largeTitle).foregroundColor(.secondary)
                    Text("选择配置并点击获取").foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    HStack {
                        Text("\(viewModel.selectedTool.rawValue) 可用: \(viewModel.modelList.count) 个")
                            .font(.caption).fontWeight(.medium).foregroundColor(.accentColor)
                        Text("/ 站点共 \(viewModel.allModelList.count) 个模型")
                            .font(.caption).foregroundColor(.secondary)
                    }
                    .listRowSeparator(.hidden)
                    
                    ForEach(displayModels) { model in
                        HStack {
                            Image(systemName: "cpu").foregroundColor(
                                viewModel.selectedTool.matchesModel(model.id) ? .accentColor : .secondary
                            )
                            Text(model.id)
                                .font(.system(.body, design: .monospaced))
                                .foregroundColor(viewModel.selectedTool.matchesModel(model.id) ? .primary : .secondary)
                                .textSelection(.enabled)
                            Spacer()
                            Button(action: {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(model.id, forType: .string)
                            }) {
                                Image(systemName: "doc.on.doc")
                            }
                            .buttonStyle(.plain).help("复制模型名")
                        }
                    }
                }
            }
        }
        .onAppear { selectedConfig = viewModel.activeConfig ?? viewModel.configs.first }
    }
}
