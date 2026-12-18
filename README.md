# GeoPilot

在 iPhone 本机上选择、测试并移动 iOS 所报告的位置。

GeoPilot 是一个独立的 iOS 27+ 实验项目：SwiftUI 界面负责地图与交互，Rust 核心负责 Remote Pairing 与 DVT `LocationSimulation`，App 内置一个 `/24` 回环 Packet Tunnel，因此不需要额外的 LocalDevVPN 客户端。

> **灵感来源：** GeoPilot 的产品形态和交互流程受 [Roam Control](https://github.com/seanhowarthdev/Roam-Control) 启发。Roam Control 由 Sean Howarth 开发，源码不公开。本项目与其作者和维护者没有隶属关系，也没有复用其安装包、源码或图片资源；GeoPilot 是一个独立实现。再次感谢 Roam Control 为这类工具提供的思路和参照。

## 当前状态

版本 **0.1.0**，处于早期 MVP 阶段。核心链路已经打通：本机配对 → 内置回环隧道 → 发现 `_remotepairing._tcp` 服务 → 建立 DVT 会话 → 更新或恢复模拟位置。

已实现：

- iOS 27+ 本机配对（Bonjour 广播 `_remotepairing-pairable-host._tcp`，Rust 侧实现 `PairableHost`）
- 内置本地回环隧道（`10.7.0.0/24`，`NEPacketTunnelProvider`），不依赖外部 VPN App
- 搜索地点、输入经纬度、地图落点选点
- 固定模拟位置与位置更新
- 基于 Apple Maps 路线的步行 / 骑行 / 驾车模拟（5 Hz 推进），支持暂停、继续、反向
- 5 Hz 屏幕摇杆，不创建路线也能自由移动
- 收藏与最近历史
- Apple Maps / CoreLocation 在中国大陆的 GCJ-02 → WGS-84 自动修正（可关闭或强制开启）
- 诊断日志
- Stop & Restore，恢复真实位置
- 后台定位保活与会话自动恢复：模拟期间启用后台定位更新，会话丢失后自动重连并重新应用最后位置
- 连接健康检查与诊断导出：查看配对、定位权限、隧道、设备发现、DVT 会话、模拟状态和后台保活；导出文本报告（不包含配对密钥或配对 XML）
- GPX 路线导入导出：支持 `rte`、`trk`（含多个 `trkseg`）和 `wpt` 回退；导入后成为当前路线预览，可导出当前路线
- XCTest 单元测试：坐标转换、路线推进、模拟状态机、GPX 编解码、路线库、健康报告与诊断导出、备份恢复、Shortcuts/URL 解析、本地化资源与场景回放
- iOS 27 Liquid Glass 主界面功能层：搜索、状态、地图工具按钮、Context Deck、摇杆与 Stop & Restore 使用原生 `glassEffect`、`GlassEffectContainer` 和 `glassProminent`；系统 Reduce Transparency / Increase Contrast 自动生效
- UI/UX 结构改造：首次使用引导；Device 的 Setup / Health / Diagnostics 分页；顶部 Tools 菜单收纳 Saved Places、GPX 和 Settings；就绪/错误/恢复中 Context Deck 状态
- 手动路线与路线库：在顶部 Tools → Draw Route 点选地图添加点位，支持撤销、清空、命名和模式选择；Saved Routes 可保存当前 Apple Maps / GPX 路线预览、加载已保存路线，路线库数据跨启动持久化
- App Icon：自定义蓝底导航箭头图标，包含浅色、深色和着色（tinted）变体，并提供首次引导使用的 AppMark 资产
- 外观与可访问性：Settings → Appearance → Theme 支持 System / Light / Dark；VoiceOver 标签与 44pt 关键点击区；地图/摇杆遵循 Reduce Motion；RTL 方向图标翻转；已在辅助功能大号字体下检查主界面
- CI：GitHub Actions 在 `xcode-27` runner 上构建 Rust XCFramework、生成 Xcode 工程并运行 iPhone Simulator 测试（测试时关闭代码签名）
- 备份与恢复：Settings → Backup & Restore 导出/导入 JSON，覆盖收藏、历史、路线库、单位、坐标修正、Follow 设置和外观；不包含配对密钥、配对 XML、隧道配置或诊断日志。单位和位置偏好也会跨启动持久化
- Shortcuts / App Intents：Open Device Setup、Open Saved Routes、Set GeoPilot Location（经纬度/名称）和 Stop GeoPilot Simulation；同时提供 `geopilot://device`、`routes`、`stop`、`location` URL scheme 供 Shortcuts/自动化使用。Set Location 只打开并选中地点，不会静默开始模拟；Stop 只打开确认框
- 本地化：界面跟随系统语言，支持 English / 简体中文；`Localizable.xcstrings` 覆盖引导、主界面、设备/健康/诊断、设置、备份恢复、路线库、App Intents 标题和主要错误文案，并补充中文 `InfoPlist.strings` 权限说明。诊断日志、底层 NetworkExtension/协议错误仍保留英文
- 场景文件与回放：Tools → Run Scenario 导入 JSON 场景，支持固定位置、等待、路线、Stop & Restore 步骤；可取消回放，并生成可导出的 JSON 运行报告。具体格式与限制见 [场景文档](docs/scenarios.md)

本轮计划的应用层功能已完成。真机专属验证（Developer Mode 配对、隧道、DVT 会话、后台保活、Shortcuts 真机行为等）仍需按[真机验收记录](docs/device-acceptance.md)逐项完成。

**UI/UX 改版状态**：设计基线（[PRD](docs/prd.md)、[UI/UX 设计文档](docs/ui-ux.md)）与 OpenDesign 设计源文件（[design/geopilot-ui-ux](design/geopilot-ui-ux/README.md)，含 iOS 27 Liquid Glass 修订）已完成；**Liquid Glass 主界面与 Device / Onboarding / Tools / Context Deck 结构改造已实装**。

## 环境要求

- macOS + Xcode 27.2 或更新版本
- iOS 27.0+ 的 iPhone，且已开启 Developer Mode
- Rust 工具链，并安装 iOS 目标：
  ```sh
  rustup target add aarch64-apple-ios aarch64-apple-ios-sim
  ```
- [XcodeGen](https://github.com/yonaskolb/XcodeGen)：`brew install xcodegen`
- 你自己的 Apple Development 签名团队，以及支持 Network Extension（Packet Tunnel）的 App ID 与描述文件

模拟器可以编译和查看界面，但真正的配对、回环隧道和位置模拟需要在 iPhone 上验证。

## 构建

1. 生成 Rust 核心的 XCFramework（`Frameworks/GeoPilotCore.xcframework` 是生成产物，不提交到仓库）：
   ```sh
   ./scripts/build_xcframework.sh
   ```
2. 生成 Xcode 工程并打开：
   ```sh
   xcodegen generate
   open GeoPilot.xcodeproj
   ```
3. 在 [project.yml](project.yml) 中把 `DEVELOPMENT_TEAM` 改为你自己的 Team ID，并确认 `dev.geopilot.app` / `dev.geopilot.app.tunnel` 的签名配置。若 Bundle ID 已被占用，请同时修改两处 `PRODUCT_BUNDLE_IDENTIFIER` 和 `LocalTunnelManager.providerBundleIdentifier` 的派生规则。
4. 连接 iPhone，选择 `GeoPilot` scheme，运行到真机。

`.build/`、`rust/geopilot_core/target/` 和 `Frameworks/GeoPilotCore.xcframework/` 已加入 `.gitignore`；提交前可以运行 `git status` 确认没有把大体积构建产物加入版本控制。

## 测试

纯逻辑回归位于 `GeoPilotTests/`，覆盖坐标转换、路线进度推进、位置模拟状态机、GPX 编解码以及健康/诊断报告。测试不需要连接真机，但会在模拟器上启动 App 宿主：

```sh
xcodebuild test \
  -project GeoPilot.xcodeproj \
  -scheme GeoPilot \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
  -derivedDataPath .build
```

真机专属验收项见 [真机验收记录](docs/device-acceptance.md)。

推送或提交 PR 时，GitHub Actions 会运行 [CI workflow](.github/workflows/ci.yml)：安装 Rust iOS 目标与 XcodeGen，构建 XCFramework，并动态选择一个可用的 iPhone Simulator 执行 `GeoPilotTests`。

## 使用流程

1. 启动 GeoPilot。首次启动会出现设置引导，可点 **Open Device** 或 **Not now**；之后点顶部状态胶囊进入 **Device**。
2. 点 **Pair This iPhone**。App 会广播配对服务并显示 6 位配对码；按 iOS 提示在 **设置 → 隐私与安全性 → 开发者模式 → 与 GeoPilot 配对** 中输入配对码。
3. 在 **Setup** 标签的 **Connect built-in tunnel** 中连接隧道，并允许系统添加 VPN 配置。等待状态变为 `Connected (10.7.0.1)`。
4. 回到地图，搜索地点、输入 `纬度, 经度` 或点击地图选点，然后点 **Start Location**。
5. 可以用 **Route** 预览并模拟路线；通过顶部 **Tools → Draw Route** 点选地图绘制新路线，通过 **Tools → Saved Routes** 保存或加载路线；也可以打开摇杆自由移动。
6. 结束测试时务必点 **Stop & Restore Real Location**，确认真实定位已恢复后再离开 App。

**Device → Health** 可以查看各组件状态并导出诊断报告；**Device → Diagnostics** 显示最新优先的日志并导出报告。**GPX 路线**可通过顶部 **Tools** 菜单导入，或把当前路线导出为 `.gpx` 文件。GPX 导入的路线会替换当前路线预览，但不会跨 App 启动持久化。

首次使用需要允许定位权限；否则前台位置显示仍可使用，但后台保活不可用。模拟激活后切到后台时，iOS 可能显示定位指示，App 会尝试保持 DVT 会话存活。

配对、隧道或连接失败时，先查看 **Device → Diagnostics**。隧道首次连接会弹出系统 VPN 授权，必须等待用户完成授权，GeoPilot 会等到状态真正变为 `.connected` 后才继续发现设备。

## Shortcuts 与 URL 自动化

GeoPilot 提供 App Intents 和以下 URL scheme，可用于 iOS 快捷指令或自动化：

```text
geopilot://device
geopilot://routes
geopilot://stop
geopilot://location?lat=37.7955&lon=-122.3937&name=Ferry%20Building
```

`Set GeoPilot Location` / `geopilot://location` 只会打开 App、选好地点并把地图移过去；需要用户再点 **Start Location**。`Stop` intent / `geopilot://stop` 只会在有模拟进行时打开 **Stop & Restore** 确认框，不会在后台静默恢复位置。系统首次从外部 URL 打开 App 时可能显示“Open in GeoPilot?”确认。

## 文档

- [产品需求文档（PRD）](docs/prd.md)：面向 UI/UX 改版的产品范围、核心流程、功能需求与验收标准。
- [UI/UX 设计文档](docs/ui-ux.md)：Atlas Cockpit 设计方向、视觉系统、信息架构、组件与屏幕状态。
- [应用场景、方向分类与改编机会](docs/use-cases.md)：技术/行业场景、地图类 App 近期趋势、产品形态与可改编方向。
- [Apple Watch 地区配对与健康功能分析](docs/apple-watch-region-features.md)：GeoPilot 能否用于 Apple Watch 地区配对或解锁地区受限健康功能的可行性结论。
- [UI/UX 设计源文件](design/geopilot-ui-ux/README.md)：OpenDesign 生成的交互原型、状态画廊与 iOS 27 Liquid Glass 材质示例；入口为 [index.html](design/geopilot-ui-ux/index.html)。
- [场景文件与回放](docs/scenarios.md)：JSON 场景格式、校验限制、回放语义、报告字段与当前限制。
- [示例场景](docs/examples/ferry-building-walk.json)：可直接导入的 Ferry Building 场景。
- [真机验收记录](docs/device-acceptance.md)：必须在真实 iPhone 上完成的配对、隧道、位置模拟和恢复验收项及记录表格。
- [Rust + iOS 方向备忘](docs/rust-ios-ideas.md)

## 架构

| 路径 | 作用 |
| --- | --- |
| `GeoPilot/` | SwiftUI App：地图、配对、摇杆、路线、设置、`LocationEngine` 状态机 |
| `GeoPilot/Core/GPXRoute.swift` | GPX 路线解析、导出与临时文件生成 |
| `GeoPilot/Models/SavedRoute.swift` | 持久化路线模型与路线库错误类型 |
| `GeoPilot/Models/AppBackup.swift` | JSON 备份模型、编解码和 schema 校验 |
| `GeoPilot/Views/RouteLibraryView.swift` | 当前路线保存、路线库加载与删除 |
| `GeoPilot/Intents/GeoPilotIntents.swift` | App Intents 与 App Shortcuts 定义 |
| `GeoPilot/Intents/GeoPilotIntentBridge.swift` | 待处理 intent 队列与 `geopilot://` URL 解析 |
| `GeoPilot/Models/LocationScenario.swift` | 场景 JSON 模型、校验和 codec |
| `GeoPilot/Models/ScenarioRunReport.swift` | 运行报告模型与报告导出 |
| `GeoPilot/Core/ScenarioExecutor.swift` · `ScenarioDriver.swift` · `LocationEngineScenarioDriver.swift` | 场景步骤执行、状态机与 LocationEngine 适配 |
| `GeoPilot/Views/ScenarioView.swift` | 场景导入、回放控制和报告界面 |
| `GeoPilot/Localizable.xcstrings` | English / 简体中文 String Catalog（含 App Intents 与主要错误文案） |
| `GeoPilot/en.lproj/InfoPlist.strings` · `GeoPilot/zh-Hans.lproj/InfoPlist.strings` | 权限说明与类型描述本地化 |
| `GeoPilot/Assets.xcassets/` | App Icon（浅色/深色/着色）与首次引导使用的 AppMark |
| `scripts/generate_app_icon.py` | App Icon 生成脚本（需要 Pillow） |
| `GeoPilot/Views/ConnectionHealthView.swift` | 连接健康检查与诊断导出界面 |
| `GeoPilotTests/` | XCTest 单元测试：坐标转换、路线推进、模拟状态机、GPX、路线库、健康与诊断、备份、Shortcuts/URL、本地化与场景 |
| `design/geopilot-ui-ux/` | OpenDesign 生成的 UI/UX 交互原型与设计源文件（HTML/CSS/JS） |
| `GeoPilotTunnel/` | `NEPacketTunnelProvider`：本地 `10.7.0.0/24` 回环隧道 |
| `rust/geopilot_core/` | Rust 核心：C ABI、Remote Pairing、DVT `LocationSimulation` 会话 |
| `Frameworks/` | 构建生成的 `GeoPilotCore.xcframework`（已忽略） |
| `scripts/build_xcframework.sh` | 为真机和模拟器构建 Rust 静态库并合成 XCFramework |
| `.github/workflows/ci.yml` | GitHub Actions：Rust XCFramework、XcodeGen 与 iPhone Simulator 测试 |
| `docs/rust-ios-ideas.md` | 项目相关的 Rust + iOS 方向备忘 |

核心调用链：

```
SwiftUI / LocationEngine
        │
        ▼
GeoPilotBridge (C ABI) ──► geopilot_core (Rust)
        │                         │
        │                         ├─ RemotePairing (PairableHost / validate_pairing / CDTunnel)
        │                         └─ DVT LocationSimulationClient
        │
        ▼
NETunnelProviderManager ──► GeoPilotTunnel (10.7.0.1/24 回环)
```

## 可靠性说明与已知限制

- 会话句柄使用引用计数保护 FFI 指针：`disconnect()` 只在所有进行中的原生调用返回后释放 `GpSession`，避免 use-after-free。
- 配对监听器停止时会等待 Rust 配对任务真正退出，确保回调不会在 Swift 上下文释放后继续触发。
- 模拟是否生效（`isSimulationActive`）与展示状态、错误信息分离；更新失败后 **Stop & Restore** 入口仍会保留。
- 如果清除模拟位置失败，App 会保留会话并显示错误，以便重试；成功恢复真实位置后才会断开。
- 内置隧道会等待 `NEVPNStatus == .connected`，不再依赖固定时长的 `sleep`。
- 地图跟随同时监听经纬度，东西向移动也会自动跟随。
- 模拟激活时会启用后台定位更新，并显示系统定位指示；App 进入后台或锁屏后会尝试保持会话。会话丢失时，watchdog 会在前台/后台可运行时自动重连并重新应用最后位置，回到前台时也会再做一次校验。
- 连接建立会合并并发请求，摇杆、路线和恢复流程不会同时创建多个 DVT 会话。
- 后台保活依赖系统定位权限和 `UIBackgroundModes: location`。如果用户强制结束 App、重启设备，或系统限制后台定位，无法保证会话持续；重新打开 App 后会根据当前状态尝试恢复。
- 连接健康检查基于当前运行时状态，不会主动重建会话；诊断导出包含设备信息、健康项和诊断日志（日志可能包含坐标与设备名），但明确排除配对密钥与配对 XML。
- 场景回放开始时会先停止现有模拟并清理路线预览；成功结束但没有 `stop` 步骤时会保留最后的模拟位置。取消场景会尝试恢复真实位置；步骤失败时会保留当前模拟状态并在报告中记录，场景页底部始终提供安全停止入口。
- GPX 文件导入后只会进入当前路线预览，不会自动入库；可通过 Saved Routes 手动保存到路线库。导入时会拒绝覆盖正在进行的路线模拟。
- 自动化测试目前覆盖纯逻辑与本地化资源（坐标转换、路线推进、模拟状态机、GPX 编解码、路线库、健康/诊断报告、备份恢复、Shortcuts/URL 与本地化）；连接与真机流程仍需按 [真机验收记录](docs/device-acceptance.md) 人工验证。
- 项目当前只针对 iPhone（非 iPad）和 iOS 27+。

## 责任使用

GeoPilot 仅用于你自己拥有并控制的设备上的开发、测试和质量保证。

位置模拟会影响 iPhone 上所有使用系统定位的 App。测试结束后请恢复真实位置，再进行导航、紧急求助、安全、交通或位置共享相关操作。请不要将本项目用于欺骗、规避访问控制、伪造行程或任何违法用途。

## 许可证

本仓库目前尚未声明开源许可证。在添加许可证之前，请默认保留所有权利。

## 致谢

- [Roam Control](https://github.com/seanhowarthdev/Roam-Control)：产品方向与交互灵感的来源
- [idevice](https://crates.io/crates/idevice)：Remote Pairing、RSD/DVT 与 LocationSimulation 的 Rust 实现
- Apple 的 SwiftUI、MapKit、NetworkExtension 与 CoreLocation 框架
