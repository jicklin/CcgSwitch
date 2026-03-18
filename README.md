# CcgSwitch

CcgSwitch 是一款专为 Mac 平台原生的 AI 工具快捷配置切换器，支持为当前主流的 AI 编程辅助工具一键切换 API 站点及模型配置。

<p align="center">
  <img src="./CcgSwitch/Assets.xcassets/AppIcon.appiconset/icon_512x512.png" width="128" alt="CcgSwitch App Icon">
</p>

## 核心功能

*   **多工具管理：** 专门针对开发者常用的三大 AI 辅助工具量身定制：
    *   **Claude Code** (`claude`)
    *   **Gemini CLI** (`gemini`)
    *   **OpenAI Codex / ChatGPT** (`codex`)
*   **配置项便捷切换：** 
    *   可视化编辑 API Base URL 及 API Key。
    *   自动抓取并解析你系统中现有的配置文件（例如 `~/.claude/settings.json`、`~/.codex/config.toml` 或 `~/.zshrc` 中的通用环境变量配置）。
    *   保存历史配置记录，随时通过一键“启用”应用之前的配置。
*   **模型测试及筛选：** 
    *   一键测试当前 API Base URL 的连通性及响应测速。
    *   自动提取当前站点可用的模型列表，并智能过滤出与当前选中工具匹配的模型名称（支持关键字高亮识别及一键复制）。
    *   保存配置时自动清理非法换行符、回车与前后空格，避免因复制粘贴引发的配置错误。
*   **原生极致体验：** 采用 SwiftUI 构建纯原生 macOS 界面，提供平滑丝滑的交互动画与现代化的界面风格。适配深色及浅色模式。拥有完美适配 macOS 规范的自带透明圆角与阴影反馈的高清图标。

## 系统要求

*   macOS 13.0 (Ventura) 及以上。

## 编译与安装

1.  克隆本仓库到本地：
    ```bash
    git clone git@github.com:jicklin/CcgSwitch.git
    cd CcgSwitch
    ```
2.  使用 Xcode 打开 `CcgSwitch.xcodeproj` 项目文件。
3.  按 `Cmd + R` 编译并在模拟器或物理机上运行。

> **提示：** 预编译的 Release 版本可能会在项目的 GitHub [Releases 页面](https://github.com/jicklin/CcgSwitch/releases) 发布。

## 数据存储

你的所有配置和历史记录都以纯本文 JSON 格式保存在本地，方便且安全：
* `~/Library/Application Support/CcgSwitch/app_data.json`

## 目录结构分析

*   **Models:** 包含应用的状态及核心数据模型定义。
    *   `Provider.swift`: 定义 `AgentTool` 枚举，绑定各自的配置文件读取路径与过滤模型的正则关键字。
    *   `SpeedTestResult.swift` : 定义 API 测速结果与返回的 Model 列表模型。
*   **ViewModels:** 处理业务逻辑及向 UI 抛出状态变更。
    *   `ProviderViewModel.swift` : 控制整个工具及配置切换流程的核心大脑。
*   **Views:** UI 展示层。
    *   `SidebarView.swift`: 左侧工具选择及系统当前配置信息展示面板。
    *   `ProviderDetailView.swift`: 右侧具体配置管理界面，包含历史记录、新增/编辑面板与测速/模型展示底栏等组件。
    *   `ToolIconView.swift` : 提供不同工具高清官方标志矢量的通用渲染。
*   **Services:** 后端支撑。
    *   `ConfigurationManager.swift`: 直接与宿主机的文件系统交互，读取、写入 `~/.claude` 等对应的环境并绕过系统限制。
    *   `APIService.swift`: 负责发送网络请求至配置的 Base URL 测试连通性和提供模型 JSON 的拉取。
    *   `StorageService.swift`: 负责存取用户设置和历史配置项的本地化保存。

## 故障排查

*   **Q: 无法正确读取系统当前的配置文件状态或受到 `App Sandbox` 限制？**
    *   **A:** 我们需要读写位于用户主目录下的系统隐式配置文件，因此必需确保项目的 `App Sandbox` 已彻底禁用。如果你遇到读取文件报错，请检查 Xcode 内 **Signing & Capabilities** 页面下是否移除了 App Sandbox 权限项，或者查看 `.pbxproj` 文件中对应选项是否设置为 `NO`。

## 许可证

此项目基于 [MIT 许可证](LICENSE) 开放源代码。
