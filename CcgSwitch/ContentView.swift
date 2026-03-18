import SwiftUI

// MARK: - 主视图：左侧工具选择 + 右侧内容
struct ContentView: View {
    @StateObject private var viewModel = ToolViewModel()
    
    var body: some View {
        NavigationSplitView {
            // 左侧：工具列表
            ToolSidebarView(viewModel: viewModel)
                .frame(minWidth: 200)
        } detail: {
            // 右侧：选中工具的配置管理
            ToolDetailView(viewModel: viewModel)
                .frame(minWidth: 500)
        }
        .alert(viewModel.alertTitle, isPresented: $viewModel.showAlert) {
            Button("确定", role: .cancel) {}
        } message: {
            Text(viewModel.alertMessage)
        }
        .frame(minWidth: 780, minHeight: 500)
    }
}

// MARK: - 左侧工具栏
struct ToolSidebarView: View {
    @ObservedObject var viewModel: ToolViewModel
    
    var body: some View {
        List(selection: Binding(
            get: { viewModel.selectedTool },
            set: { if let t = $0 { viewModel.selectTool(t) } }
        )) {
            Section("Agent 工具") {
                ForEach(AgentTool.allCases) { tool in
                    toolRow(tool)
                        .tag(tool)
                }
            }
        }
        .listStyle(.sidebar)
    }
    
    private func toolRow(_ tool: AgentTool) -> some View {
        HStack(spacing: 10) {
            ToolIconView(tool: tool, size: 30)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(tool.rawValue)
                    .font(.system(.body, weight: .medium))
                
                if let active = viewModel.appData.tools[tool]?.activeConfig {
                    Text(active.name)
                        .font(.caption)
                        .foregroundColor(.green)
                        .lineLimit(1)
                } else {
                    Text("未配置")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            Spacer()
            
            // 该工具下配置数量
            let count = viewModel.appData.tools[tool]?.configs.count ?? 0
            if count > 0 {
                Text("\(count)")
                    .font(.caption2)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.secondary.opacity(0.15))
                    .cornerRadius(8)
            }
        }
        .padding(.vertical, 4)
    }
    
    private func toolColor(_ tool: AgentTool) -> Color {
        switch tool {
        case .claudeCode: return .orange
        case .geminiCLI: return .blue
        case .codex: return .green
        }
    }
}

#Preview {
    ContentView()
}
