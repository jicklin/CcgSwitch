import SwiftUI

// MARK: - 各工具品牌图标（使用真实图标文件）

struct ToolIconView: View {
    let tool: AgentTool
    var size: CGFloat = 28
    
    var body: some View {
        Image(tool.assetIconName)
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(width: size, height: size)
    }
}

// MARK: - Preview
#Preview {
    HStack(spacing: 20) {
        VStack {
            ToolIconView(tool: .claudeCode, size: 40)
            Text("Claude").font(.caption)
        }
        VStack {
            ToolIconView(tool: .geminiCLI, size: 40)
            Text("Gemini").font(.caption)
        }
        VStack {
            ToolIconView(tool: .codex, size: 40)
            Text("Codex").font(.caption)
        }
    }
    .padding()
}
