# GeoPilot UI/UX 设计源文件

本目录保存 GeoPilot UI/UX 改版的 OpenDesign 设计交付（Atlas Cockpit）。

## 预览

直接用浏览器打开 [index.html](index.html) 即可，或在仓库根目录执行：

```sh
open design/geopilot-ui-ux/index.html
```

页面全部使用本地 CSS/JS，无外部 CDN、外链字体或图片依赖。地图、地图瓦片之外的系统弹层（VPN 授权、文件选择器、分享面板等）是设计稿中的模拟表现，不是对真实系统界面的截图。

## 内容

| 文件 | 用途 |
| --- | --- |
| `index.html` | 设计交付入口：交互原型、完整状态画廊、Liquid Glass 材质示例、token、组件、动效与无障碍说明 |
| `css/` | 设计 token、iPhone 设备框、App 内 UI、handoff 页面样式 |
| `js/` | 设计数据、SVG 地图、App 渲染器、交互状态机、画廊和 inspector |
| `DESIGN-NOTES.md` | 屏幕覆盖表、设计决策、Liquid Glass 实现说明、已知边界 |
| `BRIEF.md` | 交给 OpenDesign 的产品/设计 brief（仓库路径版本） |

## 设计基线

- [产品需求文档](../../docs/prd.md)
- [UI/UX 设计文档](../../docs/ui-ux.md)

设计稿版本 0.2 包含 **iOS 27 Liquid Glass** 修订：功能/控制层使用 regular / clear 液态玻璃、镜面高光、折射/透镜边缘、柔和阴影、自适应 light/dark 与分组玻璃；地图、列表、表单、日志等内容层保持不透明或标准材质。交互原型的 inspector 可切换 Appearance、Reduce Transparency、Increase Contrast 并跳转到各核心状态。

## 验证记录

- 使用 Playwright / Chromium headless 打开 `index.html`，页面无 JS 运行时错误。
- 交互原型中的 Fixed active 状态、可见 Liquid Glass 渲染、深色模式、Reduce Transparency 切换与材质示例均已实际渲染检查。
- 完整状态画廊包含 Map、Place、Fixed、Route、Joystick、Device Setup/Health/Diagnostics、GPX、Saved Places、Settings、错误/恢复与 Stop 确认等核心屏幕。

## 边界

- 这是 **设计源文件**，不是可直接编译的 SwiftUI 实现；当前 App 代码尚未按本设计稿改造。
- 地图为代码绘制的示意 SVG，实现时应替换为 MapKit 的真实地图。
- 设计稿中的设备名、PIN、坐标和日志内容是示例数据，不代表真实设备状态。
- 后续实现应使用 iOS 27 原生 Liquid Glass API（如 `glassEffect(_:in:)`、`GlassEffectContainer`、`.buttonStyle(.glass)` / `.glassProminent`），而不是手工模拟 blur；同时保留 Reduce Transparency / Increase Contrast / Reduce Motion 降级。
