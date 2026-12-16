# Rust + XCFramework + SwiftUI iOS 应用方向备忘

Rust 具备 **无 GC、极低内存峰值、原生高并发、一核多端（iOS / macOS / Android / CLI）** 等优势，尤其适合 iOS 端对内存限制极严的 App Extension（15MB–50MB）和重底层计算/协议场景。

---

## 一、网络与系统极客工具
1. **免电脑 iOS 本机开发者工具箱**
   - 复用 `idevice` + 内置 `NEPacketTunnelProvider`（如 `GeoPilotTunnel`）。
   - 能力：`syslog_relay` / `os_trace_relay` 实时日志、`sysmontap` / `energy_monitor` 性能与功耗监控、`crashreportcopymobile` 崩溃日志导出、`afc` / `house_arrest` 沙盒文件管理。
2. **超省电 Mesh VPN / 抓包代理内核**
   - Crates：`boringtun`（WireGuard）、`smoltcp`（用户态 TCP/IP 协议栈）、`quinn`（QUIC/HTTP3）、`rustls`。
   - 场景：个人内网穿透、局域网组网、移动端 HTTPS/HTTP3 抓包分析（完美避开 iOS Network Extension 50MB 内存红线）。
3. **跨平台 P2P 极速传文件**
   - Crates：`iroh`（QUIC P2P 打洞与直传）、`libp2p`。
   - 场景：iPhone ↔ Mac ↔ Windows ↔ Linux ↔ Android 无中转服务器加密直传文件、剪贴板与相册增量同步。

## 二、端侧 AI 与离线个人知识库
1. **纯端侧 AI 工具（Metal 加速）**
   - Crates：`candle`（HuggingFace 纯 Rust ML 框架，支持 Apple Metal）、`ort`。
   - 场景：离线 Whisper 语音转写、OCR、图像抠图、轻量端侧模型推理。
2. **毫秒级本地全文 + 语义搜索引擎**
   - Crates：`tantivy`（Rust 版 Lucene）、`usearch` / `sqlite-vec`、`lopdf`。
   - 场景：本地 Markdown 笔记、PDF、电子书、聊天记录断网秒搜。

## 三、创意排版与音视频处理
1. **移动端实时排版工具（Typst）**
   - Crates：`typst`（纯 Rust 新一代高速排版引擎）。
   - 场景：iPad/iPhone 所见即所得论文、简历、电子书实时预览与 PDF 导出。
2. **实时音频合成器 / 无损播放器 / 播客降噪（AUv3）**
   - Crates：`symphonia`（全格式音频解码）、`fundsp`、`dasp`。
   - 场景：高解析无损播放器、实时合成器、吉他效果器、人声降噪插件（无 GC 停顿，契合实时音频线程）。

## 四、Local-First（本地优先）加密协同应用
1. **离线协同笔记 / 密码管理器**
   - Crates：`automerge` / `yrs`（CRDT 无冲突协同引擎）、`chacha20poly1305`、`argon2`。
   - 场景：断网可编辑、联网自动无冲突合并、端到端零信任云同步，配合 UniFFI 全平台复用内核。

## 五、图形渲染与复古游戏模拟器
1. **多平台复古模拟器 / 3D 模型查看器**
   - Crates：`wgpu`（底层直走 Metal）。
   - 场景：低发热高帧率复古掌机模拟器（GBA/NES/PS1）、本地 3D 点云 / CAD / GLTF 极速预览器。

## 六、AI 自动摄影 / 摄像构图助手（重点扩展）
- **核心思路**：Apple 原生层（`AVFoundation` + `Vision`/`CoreML` + `Metal`）负责相机采集与 Neural Engine 实时推理；Rust `XCFramework` 负责 60Hz 构图几何求解、防抖滤波（Kalman / One-Euro Filter）、参考图骨架匹配与虚拟运镜轨迹规划。
- **三个产品层次**：
  1. **L1 实时拍照构图教练**：识别主体、人体姿态与地平线，给出单一极简微调指令（左移/蹲低/换 2x 焦段），构图达标 + 表情睁眼微笑时自动快门抓拍。
  2. **L2 视频无云台自动运镜（Auto-Reframe）**：4K 超广角录制，AI 追踪主体并在 1080p/2K 窗口内做电影感平滑裁切推拉，或实时指导手持运镜速度与水平。
  3. **L3 参考图骨架对齐**：导入任意样片/网红图，提取构图比例与透视骨架，半透明叠加在取景器中引导对齐出片。
- **工程避坑**：
  - 推理分层调度（30–60fps 跟踪 + 陀螺仪，5–10fps AI 检测/评分，Rust 滤波融合为 60fps 丝滑引导）。
  - 交互克制：加滞回区间避免箭头乱跳，每次只给出最关键的一条调整指令。
