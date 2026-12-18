# GeoPilot UI/UX 设计文档

> 设计方向：**Atlas Cockpit（地图驾驶舱）**
>
> 配套文档：[产品需求文档](prd.md) · [真机验收记录](device-acceptance.md)

| 项目 | 内容 |
| --- | --- |
| 文档版本 | 0.2 |
| 日期 | 2026-12-17 |
| 设计类型 | 移动端产品原型 / 设计规范 |
| 平台 | iPhone，iOS 27+，竖屏 |
| 界面语言 | 英文（与现有 SwiftUI 代码一致）；文档说明使用中文 |
| 主要设计输入 | 当前仓库 UI 与业务代码、[PRD](prd.md)、[真机验收记录](device-acceptance.md) |
| 修订 | 0.2 — 增加 iOS 27 Liquid Glass 材质系统；设计稿必须可见地呈现，不能停留在普通半透明模糊 |

## 1. 设计方向

### 1.1 一句话

**把 Apple Maps 当成舞台，把 GeoPilot 做成一块安静、精确、随时可以停下来的地图驾驶舱。**

GeoPilot 是一个开发者工具，但它的核心场景发生在真实地图上：选点、开始模拟、观察移动、结束并恢复。设计不应把地图缩小成网页里的一个演示图，也不应把状态藏在一排技术控件后面。地图应该始终是主画布，状态、模式和停止操作像仪表一样悬浮在地图边缘。

### 1.2 风格关键词

- **Atlas**：地理、路径、坐标、范围感。
- **Cockpit**：状态、遥测、模式、随时可停止。
- **Calm**：安静、克制，不做霓虹科幻 HUD。
- **Native**：像真正的 iOS 应用，而不是网页仪表盘或营销落地页。
- **Liquid Glass**：使用 iOS 27 原生的功能层液态玻璃材质；折射、镜面高光、自适应色调、流动分组与交互响应必须可感知。
- **Precise**：坐标和数值用等宽数字，层级清楚，线条和间距精确。

### 1.3 避免的方向

- 紫色/蓝色渐变、发光边框、玻璃堆叠的通用 SaaS 视觉；以及把 Liquid Glass 降级成普通 blur 毛玻璃、或给所有内容卡片都贴玻璃
- 科幻雷达、扫描线、霓虹、军事式 HUD
- 大片营销文案、假数据图表、对用户无意义的装饰性英雄区块
- 为了「设计感」牺牲可读性、触控面积或系统一致性
- 用大量浮层取代信息架构；地图内容被控件遮挡

## 2. 设计原则

1. **地图优先**
   地图占据主要可视面积；搜索、状态和上下文控制只在边缘悬浮。任何主界面都不应被多层卡片覆盖。

2. **状态先于控件**
   用户应随时回答两个问题：**现在能不能模拟？现在是不是在模拟？** 就绪状态和当前模式必须明确，不靠颜色单独表达。

3. **安全停止是产品的一部分**
   固定位置、路线和摇杆都必须在同一位置提供可发现的 **Stop & Restore Real Location**。错误状态、会话丢失、后台恢复失败都不能隐藏它。

4. **渐进披露**
   首次设置引导「配对 → 隧道 → 发现设备」三步；高级手动端点、技术细节和日志放在次级层级。日常使用只看到当前任务相关的控件。

5. **模式互斥、上下文单一**
   同一时间只展示一个上下文控制区：地点选择、固定模拟、路线或摇杆。不要让用户在同一屏同时处理多个互相竞争的模式卡片。

6. **仪器级精确**
   坐标、速度、距离、进度使用等宽数字；关键动作有明确状态反馈；错误信息给出下一步动作，而不是只显示异常。

7. **原生 iOS 工艺**
   使用 SF Pro、SF Symbols、iOS 27 Liquid Glass、系统弹层、系统分享面板与安全区。Liquid Glass 只用于控制/导航功能层；内容层保持标准材质或不透明。默认跟随系统浅色/深色和 Dynamic Type，而不是自定义一套网页组件。

## 3. 视觉系统

### 3.1 画布与双层结构

- **Content layer（内容层）**：Apple Maps 地图、地点/路线文本、收藏与历史列表、Device/Health/Settings 的表单和日志。内容层使用标准材质、系统分组背景或不透明表面，**不使用 Liquid Glass**。
- **Functional layer（功能层）**：搜索、就绪状态入口、工具菜单、地图快捷控制、Context Deck、Sheet 的导航/分段/工具栏控件、确认弹层。只有这一层使用 Liquid Glass；它浮在地图或内容之上，并让内容从下面透出。
- **Canvas**：Apple Maps 标准地图（真实高度），保留真实位置与模拟位置标记、路线折线。地图必须延伸到所有浮动控件下方，让 Liquid Glass 有真实内容可以取色与折射。
- **Sheets**：Device、Saved Places、Settings 的内容区域使用不透明系统背景，确保长文本和表单可读；Sheet 顶部的导航/分段控件属于功能层，可以使用 Liquid Glass。
- **Depth**：少用重阴影；优先用 Liquid Glass 的边缘高光、折射/透镜感、柔和阴影和表面层级表达层次。禁止装饰性发光与霓虹描边。
- **地图**：地图颜色由 Apple Maps 决定，适配浅色/深色；应用控件不要覆盖地图版权和法律信息。

### 3.2 Liquid Glass（iOS 27 液态玻璃）材质系统

> **本轮修正重点：** 0.1 版设计稿只使用了常规半透明材质与普通 blur，没有体现 iOS 27 Liquid Glass 的折射、镜面高光、自适应色调与交互流体感。0.2 版及 OpenDesign 修订稿必须在交互原型和屏幕画廊中**可见地**呈现 Liquid Glass；不能只在文字规范里描述。

Liquid Glass 是 iOS 27 的**功能层**材质：半透明、会取色于周围内容，带有镜面高光与边缘折射，并随浅色/深色环境、系统偏好与交互变化。它不是静态毛玻璃，也不是给每张内容卡片加一层 `blur`。

#### 3.2.1 使用边界

- 只把 Liquid Glass 放在浮在内容上方的**控制/导航功能层**；地图、列表、表单、日志、媒体和普通内容卡保持标准材质或不透明。
- 不在内容卡片里放 Liquid Glass，不做「玻璃叠玻璃」；同一屏内只保留少数几个真正重要的玻璃表面。
- 搜索、状态/就绪胶囊、工具菜单、Context Deck、Sheet 顶部控件和系统确认弹层是本 App 的重点玻璃表面。
- 系统已经提供的导航栏、Sheet、Alert、文件选择器和分享面板会自动使用平台材质；不要用自定义 CSS 渐变假装原生材质。

#### 3.2.2 变体与用法

| 变体 | 表现 | GeoPilot 中的用法 |
| --- | --- | --- |
| **Regular** | 较轻的模糊 + 更高不透明度，优先保证文字可读 | 搜索框、就绪状态胶囊、工具菜单、Context Deck、路线/摇杆控制面板、Sheet 顶部控件、确认弹层；大多数含文字的功能控件 |
| **Clear** | 更透明、保留更多底层内容，适合视觉丰富的背景 | 只用于地图上方的小型控件（如 locate/recenter、小型快捷按钮），并确保明亮地图上也有足够对比；必要时加深色暗化层（约 35% 黑色） |

- 文字较多的控件必须使用 Regular；Clear 不用于长文本或表单。
- 如果底层内容是明亮地图，优先选择 Regular 或给 Clear 增加足够的暗化/对比，而不是降低文字对比度。

#### 3.2.3 必须呈现的光学特征

HTML 设计稿应逼近、原生 SwiftUI 应还原以下特征；仅使用 `background: rgba(...)` + `backdrop-filter: blur(...)` 不算完成：

- **Translucency**：玻璃填充在 regular 下约 60–80% 不透明度，clear 下约 20–40%。
- **Backdrop blur + saturation**：Regular 约 20–40 px 模糊并提升约 1.2–1.5 倍饱和度；Clear 约 8–16 px。用 `-webkit-backdrop-filter` 与 `backdrop-filter` 兼容表达。
- **Specular rim / highlight**：1px 左右的亮边或顶部内高光，让边缘像玻璃切面；不要用均匀白描边替代。
- **Refraction / lensing**：通过边缘高光、内外阴影与轻微色散感表达「透镜」层次；不要把玻璃做成纯色半透明矩形。
- **Adaptive tint**：玻璃本身无固定色，随底层地图/内容的颜色与明暗变化；标签使用单色高对比文字，并按底层亮度选择浅/深文字方案。
- **Soft refraction shadow**：柔和、扩散的阴影与轻微边缘暗化；避免硬投影。
- **Interactive fluidity**：按下/拖动时高光或边缘亮度轻微响应；相邻玻璃控件可被组织成一组并产生轻微形变/融合（对应 SwiftUI `GlassEffectContainer` 的分组语义）。

建议 token（设计稿可微调，但必须保留角色）：

| Token | Light 参考 | Dark 参考 | 说明 |
| --- | --- | --- | --- |
| `glass-fill-regular` | `rgba(250,250,252,0.68)` | `rgba(28,28,30,0.62)` | 文字较多功能控件 |
| `glass-fill-clear` | `rgba(255,255,255,0.32)` | `rgba(28,28,30,0.28)` | 仅地图/媒体上的小控件 |
| `glass-rim` | `rgba(255,255,255,0.70)` | `rgba(255,255,255,0.24)` | 镜面边缘 |
| `glass-highlight` | `rgba(255,255,255,0.40)` | `rgba(255,255,255,0.14)` | 顶部内侧高光 |
| `glass-shadow` | `rgba(17,19,21,0.16)` | `rgba(0,0,0,0.48)` | 柔和扩散阴影 |
| `glass-blur` | `24–32px` regular / `10–14px` clear | 同左 | 含 saturation boost |

#### 3.2.4 颜色、强调与克制

- Liquid Glass 本身不携带品牌色；品牌色/强调色只用于主操作或状态指示。
- 主操作可以给玻璃**背景**着色（例如 danger 色用于 Stop & Restore）；不要给一整排控件同时染强调色。
- 玻璃上的文字、图标默认使用单色高对比；地图本身颜色丰富，所以不要在工具栏再叠加相似颜色。
- 每屏最多保留一个主强调动作；其余控件用中性玻璃或系统控件。
- 不把玻璃当作纯装饰层堆叠；优先减少表面数量，让地图和内容透出来。

#### 3.2.5 交互与动效

- 相邻玻璃控件可组织为同组（搜索 + 就绪入口、地图小工具、Context Deck 控件），在出现、切换和 Sheet 过渡时表现轻微形态融合/分离。
- 按压缩放、亮度/高光变化和轻触感用于即时反馈；路线/摇杆以 5 Hz 更新时，不做持续折射抖动或重复弹跳。
- 进入/退出 Sheet、切换模式时让玻璃表面有柔和的位移/高光变化，而不是硬切或闪烁。
- 所有金属高光、折射与形态动画都必须尊重 Reduce Motion。

#### 3.2.6 无障碍与降级

- **Reduce Transparency**：玻璃表面回退到不透明或标准材质（例如系统 grouped background），视为一等状态，不能继续使用透明/折射。
- **Increase Contrast**：增强填充和描边对比，保持文字和图标清晰。
- **Reduce Motion**：关闭形态融合、折射变化和按压缩放动画，但保留静态玻璃层次与点击反馈。
- 玻璃不能缩小触控区：仍保持至少 44×44 pt；文字保持 Dynamic Type 与高对比。
- 在明亮/复杂地图或媒体上使用 Clear 时，需要暗化层或改用 Regular，不能让文字失去可读性。

#### 3.2.7 SwiftUI 实现映射（供后续实现）

- iOS 27 的 SwiftUI 原生能力优先：`glassEffect(_:in:)`、`Glass.regular` / `Glass.clear`、`.tint(_:)`、`.interactive()`、`GlassEffectContainer`、`.buttonStyle(.glass)` / `.glassProminent`。
- 系统导航栏、工具栏、Tab/分段控件、Sheet、Alert 会自动采用平台 Liquid Glass；只在自定义控件上显式使用玻璃 API。
- 不要在 SwiftUI 中手写一层通用 blur 来冒充 Liquid Glass；浏览器设计稿中的 `backdrop-filter` 只是视觉近似，真机必须使用原生材质并验证系统偏好。

参考：[Apple HIG — Materials](https://developer.apple.com/design/human-interface-guidelines/materials) · [Adopting Liquid Glass](https://developer.apple.com/documentation/TechnologyOverviews/adopting-liquid-glass)

### 3.3 颜色 token

颜色按**语义角色**使用；不要把所有可点击元素都涂成同一种蓝色。

| 角色 | Light | Dark | 使用位置 |
| --- | --- | --- | --- |
| `action` | `#007AFF` | `#0A84FF` | 主按钮、选中态、链接 |
| `signal` | `#1E9E57` | `#30D158` | 模拟位置标记、激活指示、On 状态 |
| `route` | `#5856D6` | `#5E5CE6` | 路线折线、路线进度、路线编辑语义 |
| `attention` | `#C26A00` | `#FF9F0A` | 可恢复的警告、就绪度未完成 |
| `danger` | `#D70015` | `#FF453A` | Stop & Restore、严重错误、破坏性动作 |
| `telemetry` | `#0071BC` | `#64D2FF` | 坐标、速度、距离、会话遥测 |
| `text-primary` | `#111315` | `#F5F7FA` | 标题与主要数值 |
| `text-secondary` | `#5F6570` | `#A1A7B0` | 说明、单位、辅助信息 |
| `text-tertiary` | `#8E949E` | `#7C828C` | 时间戳、占位、禁用 |
| `separator` | `#00000014` | `#FFFFFF1F` | 分隔线、卡片描边 |

补充规则：

- 状态必须同时有**文字或图标 + 颜色**，不能只靠颜色。
- 红色只用于停止/恢复和危险状态；不要把普通错误、警告和停止混成同一种红色。
- 绿色只表示「模拟中/正常」；不要把普通主按钮设为绿色。
- 地图上模拟位置标记使用 `signal`，路线使用 `route`，真实位置使用系统定位蓝点。
- 深色模式保持相同语义，不发明新的色相。

### 3.4 字体与数字

- 系统字体：SF Pro Text / SF Pro Display，随 Dynamic Type 缩放；不引入外部字体。
- 等宽数字：坐标、速度、剩余距离、进度、端口/点数使用 `.monospacedDigit()` 或等宽字体。
- 建议层级：
  - 大标题 / 关键数值：28–34 pt，semibold。
  - 卡片标题 / 主按钮：17 pt，semibold。
  - 正文 / 行标题：15–17 pt，regular/medium。
  - 辅助说明 / 单位：13 pt，regular。
  - 微标签 / 时间：11–12 pt。
- 使用 sentence case；除极少数技术缩写外，不使用全大写标签。
- 数字变化时保持容器宽度稳定，避免路线 5 Hz 更新导致布局抖动。

### 3.5 间距与形状

- 8 pt 基准网格；主界面左右安全边距 16 pt。
- 顶部搜索/状态区域距安全区 8–12 pt；底部控制区尊重 home indicator。
- 最小可点击区域 44×44 pt；主按钮高度 48–52 pt。
- 卡片圆角 18–22 pt；按钮圆角 14 pt 或胶囊形；Sheet 顶部圆角 28 pt。
- 状态胶囊高度约 34–38 pt；不要把整排操作按钮做成过长的文字胶囊。
- 每屏强调元素不超过一个；主按钮、状态、次按钮之间的视觉权重保持稳定。

### 3.6 动效与触感

- 模式切换、Sheet 进出：180–280 ms，系统风格 spring/ease。
- 地图跟随模拟位置：约 220–260 ms ease-in-out；路线/摇杆 5 Hz 更新时不对数字做重复弹跳动画。
- 激活指示可有非常轻的呼吸或脉冲（约 2 s），但必须尊重 Reduce Motion，并可完全静态表示。
- Liquid Glass 的按压高光、分组形态融合/分离和折射变化遵 3.2.5；Reduce Motion 下只保留静态层次与即时反馈。
- 触感：开始/停止、模式切换、配对成功、恢复完成可用轻触感；持续 5 Hz 位置更新不使用触感。
- 错误出现用非阻塞方式：banner/行内提示/状态条徽标，不用闪屏或强制弹窗打断当前上下文。

## 4. 信息架构

### 4.1 推荐结构

```text
Map（根）
├─ 顶部：搜索 + 设备/就绪状态入口
├─ 底部：Context Deck（一次只出现一个）
│  ├─ Idle：Ready / Setup needed 提示
│  ├─ Place selected：地点卡
│  ├─ Fixed active：当前固定位置 + Stop
│  ├─ Route preview：路线卡
│  ├─ Route active：路线进度 + 控制 + Stop
│  └─ Joystick：摇杆控制 + Close + Stop
├─ Device（Sheet，分页）
│  ├─ Setup：Pairing → Tunnel → Device
│  ├─ Health：检查项与操作
│  └─ Diagnostics：日志与导出
├─ Saved Places（Sheet）
├─ Settings（Sheet）
└─ GPX 导入/导出（从路线卡或次级菜单进入）
```

### 4.2 状态模型

视觉上把「就绪度」和「当前活动」分开，但用同一套组件表达：

- **就绪度（Readiness）**
  - `Setup needed`（attention）：缺配对、隧道未连接、未发现设备等。
  - `Ready`（neutral/action）：已配对、隧道已连接、设备已发现，当前未开始模拟。
  - `Attention`（warning）：有拦截错误、后台保活不可用等需要注意的状态。
- **活动（Activity）**
  - `Idle`：未模拟。
  - `Restoring real location…`：停止中。
  - `Simulating`：固定位置、路线或摇杆激活，可附模式名。
  - `Route paused`：路线暂停，仍属于模拟中。
- **错误（Error）**
  - 错误**不覆盖**活动状态；它作为提示/徽标出现，活动仍然可停止。

状态入口应始终可以打开 Device；用户看到 `Setup needed` 时应能一步进入设置。

### 4.3 顶部与次级入口

为了让地图保持主导：

- 保留一个明显的**搜索字段**作为主要输入。
- 把当前状态/就绪度做成一个可点击的胶囊或条，放在搜索下方或与搜索同一浮层组中，点击打开 Device。
- 次级工具（Saved Places、Settings、Import GPX、Connection Health）收进一个清晰的 **More / Tools** 菜单或底部操作区，不要继续堆叠四个以上圆形按钮。
- 如果设计选择保留快捷图标，总数不超过三个，并且每个图标都有明确的 VoiceOver 标签；不要用无文字、含义模糊的图标作为唯一入口。

### 4.4 设备 Sheet 分页

**Setup**（首次设置）

1. **Pair this iPhone**：说明、Pair 按钮、PIN 展示、打开系统设置、重新生成/取消。
2. **Connect built-in tunnel**：连接、断开、授权等待、错误、状态。
3. **Find device**：发现到的服务和选择；无服务提示与刷新；手动端点放 Advanced。

每个步骤只显示当前需要的操作，已完成步骤显示勾选摘要；不要把所有原始字段一次性铺开。

**Health**：整体状态 + 逐项检查 + Run Health Check + Refresh Device Discovery。

**Diagnostics**：日志（最新在上）+ Export Diagnostics + 隐私说明；不把日志放在 Setup 主流程中。

### 4.5 设置与收藏

- **Settings**：Units & Map、Location Compatibility、About；版本号读取 Bundle，不写死。
- **Saved Places**：Favorites / Recent History，支持选择与删除；从地点卡或工具菜单打开。

## 5. 核心屏幕与状态

> 设计交付至少覆盖以下屏幕或状态；可以合并为同一页中的不同 iPhone 帧。每屏都必须使用真实业务内容，不使用 Lorem ipsum。
>
> 所有屏幕的浮动功能层都遵循 3.2 的 Liquid Glass 规则：玻璃只出现在搜索、状态、工具、Context Deck、Sheet 顶部控件和系统弹层上；地图、列表、表单和日志等内容层保持标准材质或不透明。

### S01 · 首次使用 / 设置引导

- 目标：让用户知道第一次使用要完成什么，以及为什么需要定位、配对和隧道。
- 内容：
  - 简短的三步说明（配对、连接隧道、找到设备）。
  - 定位权限与后台保活的说明；未授权时给出明确状态。
  - 「仅用于自己拥有并控制的设备」和「测试结束恢复真实位置」的简短提示。
  - 主按钮：Continue / Open Device；次要按钮：Not now（如果允许跳过）。
- 设计注意：不是营销页；最多一屏，明确进入主流程。

### S02 · 地图 / Idle / Ready

- 顶部搜索框（`Search place or lat, lon`），状态入口显示 `Ready` 或 `Setup needed`。
- 搜索框、就绪状态胶囊、工具菜单和地图快捷控制以少量 Liquid Glass 功能层浮在地图上；底层地图透过玻璃可见，并呈现高光/折射与 light/dark 自适应。不要把整张地图上的每个控件都做成独立玻璃按钮。
- 地图上可显示真实位置与已选地点。
- 底部不堆叠卡片；空闲时展示非常轻的就绪提示，例如「Ready · choose a destination」，或在不满足时显示「Setup needed」及进入 Device 的动作。
- 次级工具入口可见但不抢戏。

### S03 · 已选择地点

- 底部地点卡：
  - 名称、地址/坐标、收藏切换、关闭。
  - 主按钮 **Start Location**（若已模拟则显示 **Update Location**）。
  - **Route** 菜单（Walking / Cycling / Driving）。
- 地点卡作为 Context Deck 使用 regular Liquid Glass；地点卡内部不再叠加第二层玻璃，文本/次要控件保持单色高对比。
- 保留地图选点/搜索结果到地点卡的平滑闭环，不应跳页丢失地图。

### S04 · 固定位置模拟中

- 状态明确显示 `Simulating · Fixed`（或同等清晰表达），不能只靠地图绿点。
- 显示当前模拟坐标、必要时显示最近更新时间。
- **Stop & Restore Real Location** 始终可见且可点击。
- Context Deck 与 Stop 使用 Liquid Glass；Stop 作为主危险动作可以对玻璃背景使用 danger 着色（`glassProminent` 语义），但不要让页面上出现一排同样着色的玻璃按钮。
- 支持更新地点后仍保持当前模式；错误时保留停止入口并显示可操作错误。

### S05 · 路线预览

- 路线卡显示：路线名称、模式、剩余/总距离、速度控件。
- 主操作：开始路线；辅助动作：反向、关闭预览、导出 GPX。
- GPX 导入的路线也进入同一张预览卡，名称来自 GPX 或文件 fallback。
- 路线卡使用 regular Liquid Glass；地图上的路线折线透在玻璃下方，卡片内部用清晰的文字/数值层级保证可读。

### S06 · 路线运行 / 暂停

- 显示进度条、剩余距离、速度、暂停/恢复、反向、停止。
- 暂停是「路线暂停」而非「停止模拟」；暂停时仍明确属于模拟中。
- 路线完成时显示已到达终点的确认状态，并提供停止恢复入口。
- 路线控制面板为 regular Liquid Glass；暂停/恢复/反向使用中性玻璃或系统控件，只有主操作/停止可着色。

### S07 · 摇杆

- 摇杆控制区替代其他 Context Deck 内容，显示模式、速度、摇杆盘和 Close。
- 保持 Stop & Restore 可到达；不要在摇杆下方再堆一张地点卡。
- 关闭摇杆后回到合适的地图状态，不留下矛盾的「Joystick Active」标签。
- 摇杆是可交互功能控件：底盘/摇杆帽可使用 regular 或 clear Liquid Glass，并在拖动时提供轻微高光响应；Stop 仍保持可读与可触达。

### S08 · Device / Setup

- 以分步或清晰分组展示 Pairing、Tunnel、Device。
- Sheet 内容区域使用不透明系统分组背景；顶部导航、分段控件和主要操作按钮使用 Liquid Glass/系统材质。列表行和表单内容不是玻璃。
- Pairing：
  - 未配对：说明 + **Pair This iPhone**。
  - 配对中：PIN 大号等宽显示、监听端口/状态、**Open Settings**、**Cancel**。
  - 完成：已配对设备名、时间、移除配对。
- Tunnel：连接/断开按钮、系统授权等待、连接中、已连接、错误。
- Device：已发现服务、选中项、刷新、无服务说明；手动端点收进 Advanced。
- 所有技术细节使用简短说明，不遮挡主操作。

### S09 · Connection Health

- 顶部整体状态（OK / Idle / Needs attention / Error）与检查时间。
- Sheet 顶部控件可使用 Liquid Glass；检查项列表和长文本内容使用不透明表面，不能做成玻璃卡片墙。
- 检查项列表：配对、定位权限、内置隧道、设备发现、DVT 会话、位置模拟、后台保活、最后错误。
- 操作：**Run Health Check**、**Refresh Device Discovery**、**Export Diagnostics**。
- 每一项有图标/文字/颜色三重表达；较长 detail 可换行，不截断关键信息。

### S10 · Diagnostics

- 日志列表使用等宽小字，最新在上；支持滚动。
- 日志内容区使用不透明/标准背景；导出按钮等工具控件可以使用玻璃。
- **Export Diagnostics** 明确触发系统分享面板。
- 隐私说明：报告包含版本、设备信息、健康结果、日志；不包含配对密钥/配对 XML；日志可能包含坐标与设备名。
- 导出成功后应有轻量反馈（share sheet 本身也是一种反馈）。

### S11 · GPX 导入 / 导出

- 导入入口：地图工具菜单或路线区域，文案 **Import GPX Route**。
- 系统文件选择器/分享面板由 iOS 27 原生 Liquid Glass 提供；GeoPilot 自己不做仿造的文件选择器。
- 文件选择使用系统文件选择器，`.gpx` 可选。
- 导入成功：自动居中到路线，显示路线名称、点数/距离，进入路线预览；失败时显示明确错误。
- 导出入口：当前路线卡中的导出动作或工具菜单，文案 **Export GPX**；通过系统分享面板输出 `.gpx`。
- 路线运行中导入应被拒绝，并提示先停止当前路线。

### S12 · Saved Places

- Favorites / Recent History 两组；空态清晰。
- Sheet 工具栏/顶部控件使用系统 Liquid Glass；列表行使用不透明内容表面。
- 点击一行选择地点并回到地图；删除操作不误触。

### S13 · Settings

- Appearance：Theme（System / Light / Dark）；默认跟随系统。
- Units & Map：Distance & Speed、Follow Simulated Location。
- 表单内容使用不透明系统分组背景；Sheet 顶部工具栏按钮使用系统玻璃。
- Location Compatibility：Mainland China correction（Automatic / Off / Force GCJ-02 → WGS-84）及简短解释。
- Backup & Restore：导出/导入包含收藏、历史、路线库和设置/外观的 JSON；不包含配对密钥、配对 XML、隧道配置或诊断日志。
- About GeoPilot：Version（Bundle）、Protocol Core、Target OS。
- 本地化：界面跟随系统语言（English / 简体中文）；诊断日志与底层协议/网络错误保持英文。

### S14 · 错误、恢复与停止确认

- **Error banner**：图标 + 简短错误 + 下一步动作（Retry / Open Device / Stop）。不得覆盖地图关键信息或阻断 Stop。
- **Stop & Restore 确认**：简短解释将恢复真实位置，需要几秒；确认后进入 `Restoring real location…`。
- **确认弹层**：使用系统 Alert / 确认弹层（iOS 原生 Liquid Glass），玻璃浮在暗化的地图上；按钮层级清晰，Stop 是明确的破坏性动作。
- **恢复失败**：可重试；会话已结束时提示检查 Maps 中的实际位置；停止入口不能「消失」。
- **后台保活不可用**：Health 中给出原因与修复入口；主界面以轻量提示表达，不弹强制模态。

### S15 · Scenario Playback

- 入口：Tools → **Run Scenario**。使用 sheet，标题栏提供 Done。
- 场景区：场景名称与步骤数、Import Scenario、Run Scenario；无场景时显示导入说明。footer 说明开始场景会停止当前模拟、可用 Stop Scenario 取消并恢复真实位置。
- 步骤区：运行前显示步骤类型与摘要；运行后由报告替换，避免重复。
- 运行中：显示进度；底部 safe-area 固定显示 **Stop Scenario**，运行期间禁用 Done、Import、Run 与下滑关闭，避免丢失停止入口。
- 报告区：总体状态、开始/结束时间、结束时模拟状态、可导出 JSON；Step Results 显示每一步状态与错误。模拟仍在生效时，底部固定显示 **Stop & Restore Real Location**。
- 停止确认：停止场景或停止模拟前使用系统确认弹层；“Stop & Restore”为明确的破坏性动作。

## 6. 组件规范

- **Search Field**：高 48–52 pt，圆角 14–16 pt，**regular Liquid Glass**；左侧放大镜，右侧清除；不遮挡地图版权。
- **Readiness Pill / Status Button**：状态圆点 + 短标签 + 可选图标/chevron；regular Liquid Glass，可与搜索框组织在同一玻璃组；点击打开 Device；字号 13–15 pt；不使用无限长的完整错误消息。
- **Context Deck**：底部悬浮控制面，一次只出现一种模式；使用 regular Liquid Glass，内部不再叠加玻璃；标题、关键数值、主操作、次要操作层级明确；内容过多时允许滚动/展开，不要把 Stop 滚出视野。
- **Glass Group**：相邻的重要玻璃控件（搜索 + 就绪入口、地图快捷控制、Context Deck 内同一组操作）可作为一组处理，使用 iOS `GlassEffectContainer` 语义表现轻微融合/形变；不要形成玻璃墙。
- **Primary Button**：使用 action 着色或 `glassProminent` 语义的显著按钮，白字、48–52 pt 高；用于 Start / Update / Connect。每屏只保留一个主强调动作。
- **Secondary Button**：中性玻璃/系统 bordered 或低对比填充；用于 Reverse、Refresh、Open Settings；不要与主按钮一起着色。
- **Destructive Button**：danger 着色或 `glassProminent` + danger tint，仅在 Stop & Restore、Remove Pairing、Delete 等危险动作使用；不得把普通错误做成同样的实心红色。
- **Telemetry Label**：等宽数字 + 小号单位；坐标格式 `lat, lon`；速度与距离随单位设置变化。
- **Route Progress**：细进度条 + 剩余距离；完成时用明确的完成图标/文案，不只是进度到 100%。
- **Health Row**：状态图标（左）+ 标题/详情（中）+ 可选 action（右）；同一行内不出现三个不同颜色的强调。
- **List Row**：清晰标题 + 次要说明；Chevron 只表示可导航。
- **Joystick Pad**：大触控面积、清晰中心；底盘/摇杆帽可使用 Liquid Glass，拖动时有轻微的交互高光；释放后回中。
- **Empty State**：一句说明 + 一个明确动作（例如 Refresh Discovery / Search）。
- **Sheet Tabs**：Setup / Health / Diagnostics 三项；选中态使用系统分段控件/平台原生玻璃控件，不使用网页 tab 样式；内容列表保持在标准材质上。

## 7. 关键交互

### 7.1 就绪到开始

- 未就绪时，Start Location 应给出明确的前置状态和进入 Device 的入口，而不是只失败或显示技术错误。
- 点击 Start 后：按钮显示进度/禁用重复点击；状态依次从 `Connecting…` 到 `Simulating`；成功后轻触感。
- 模拟中更新地点：不退出模拟，只是更新当前目标；状态保持 `Simulating`。

### 7.2 Stop & Restore

- 可以在固定、路线、摇杆任意模式下触发。
- 确认后显示 `Restoring real location…`；期间避免误触重复操作。
- 成功后回到 Ready/Idle；失败时保留 Stop 入口并给出 Retry。
- 停止确认不应被其他 sheet、错误 banner 或摇杆遮挡。

### 7.3 配对

- 配对开始后展示 PIN 和「打开 iOS 设置」引导；用户切换设置再回来时状态不丢失。
- 取消、重新开始、移除配对要有明确反馈，不能让旧请求看起来像新结果。
- 配对成功后自动刷新设备发现，并让用户看到下一步（连接隧道）。

### 7.4 隧道与设备发现

- 首次连接显示系统 VPN 授权等待，不提前把状态写成 Connected。
- 发现服务为空时给出 Refresh Discovery 和检查底层原因的入口。
- 手动 Host/Port 作为 Advanced 展开，不占据首次设置的主视觉。

### 7.5 GPX

- 导入成功后路线预览即可操作，不要求用户再次搜索地点。
- 导出/导入过程使用系统文件选择器和分享面板；错误提示说明发生了什么（格式、点数、当前路线运行中）。
- 导入路线不会持久化：在预览卡或相关空态中可加一句轻提示，避免用户误以为已保存。

### 7.6 健康与诊断

- Health 从 Device 中一键进入；检查是一次主动快照，Refresh 后时间与结果更新。
- Export 生成文本报告；分享由系统面板完成；不要在没有用户动作时自动上传/发送。
- 诊断页面必须有隐私说明；详情中不显示配对 XML、IRK 或密钥。

### 7.7 后台与会话恢复

- 后台保活状态在 Health 中明确显示，主界面以状态徽标/轻提示表达，不新增常驻红色警告。
- App 回到前台后，状态要反映真实会话；若正在恢复，使用不打断地图的进行中状态。
- 系统定位指示由 iOS 控制，应用内不必再模拟系统蓝条。

## 8. 文案与术语

- App 内主 UI 使用英文，与现有代码和术语保持一致；PRD/UX 文档使用中文。
- 主流程避免技术实现细节；以下术语只放在 Setup、Health、Diagnostics 的解释/详情中：Remote Pairing、DVT、`_remotepairing._tcp`、alt IRK。
- 通用文案应简短、可操作、无营销腔：
  - `Ready to simulate` / `Setup needed` / `Simulating` / `Route paused` / `Restoring real location…`
  - `Start Location` / `Update Location`
  - `Stop & Restore Real Location`
  - `Import GPX Route` / `Export GPX`
  - `Connection Health` / `Diagnostics` / `Export Diagnostics`
  - `Pair This iPhone` / `Connect` / `Open Settings` / `Refresh Device Discovery`
  - `Route preview` / `Start Walking` / `Pause` / `Resume` / `Reverse`
- 文案必须为 Dynamic Type 留出换行空间，不依赖固定宽度或单行截断。

## 9. 无障碍

- 所有可点击控件至少 44×44 pt；不要用仅图标且无标签的按钮作为唯一入口。
- 状态不是只靠颜色；每个状态同时有文本和图标/形状。
- VoiceOver：
  - 状态胶囊读出「状态 + 当前模式 + 后续动作」。
  - 模拟位置标记读出「Simulated location」和坐标（若合适）。
  - 路线进度、剩余距离、速度使用可读的数值和单位。
  - 摇杆支持 VoiceOver 直接描述和可替代的方向控制（设计上至少标注清楚当前状态）。
- Dynamic Type：主标题、卡片标题和按钮文本可缩放；复杂卡片允许自然换行。
- Reduce Motion：关闭呼吸/脉冲和大幅过渡，保留状态文本。
- Reduce Transparency：所有 Liquid Glass 表面回退到不透明或标准材质；这是必须设计的状态，不是异常。
- Increase Contrast：增强玻璃填充和描边对比，保证文本/图标清晰；不要把系统对比度偏好覆盖成更低的对比。
- 对比度：文字与背景达到合适的对比；彩色状态点不承载唯一信息。
- 玻璃表面上的文字必须通过 Dynamic Type、VoiceOver 与对比度检查；地图复杂背景上优先用 Regular 或增加暗化，不能牺牲可读性。
- 触感只是增强，不是唯一反馈。

## 10. 设计交付与验收

### 10.1 OpenDesign 设计 Brief

- 产物类型：`product-prototype`（移动端产品原型）
- 平台：mobile
- 范围：product-shell（覆盖主界面 + 关键流程 + 状态）
- 完成度：polished
- 交付：可在浏览器打开的 HTML/CSS/JS 设计说明页，优先为 `index.html`；使用 iPhone 设备框展示多个屏幕/状态。
- 内容：主界面、地点卡、固定模拟、路线预览/运行、摇杆、Device Setup、Health、Diagnostics、GPX、Saved Places、Settings、错误/恢复、Stop 确认。
- 视觉：Apple Maps 原生气质 + Atlas Cockpit 仪表感；**必须可见地呈现 iOS 27 Liquid Glass**（regular/clear、镜面高光、折射/透镜边缘、adaptive tint、grouped glass），浅色为主并至少给出关键屏幕的深色版本；使用本文 token 与组件规则。
- 必须提供 Liquid Glass 材质示例：在真实地图/内容上展示 regular 与 clear 变体、light/dark，并展示 Reduce Transparency 的不透明回退（可在 handoff 的检查器中切换）。
- 约束：不新增 PRD 未列功能；不出现配对密钥；不依赖外部 CDN；不使用 Lorem ipsum、占位图片、假数据图表。
- 语言：界面文案英文；设计说明/注释可中文。
- 本轮交付位置：`design/geopilot-ui-ux/`；入口 `index.html`，附 `css/`、`js/`、`DESIGN-NOTES.md`、`BRIEF.md`。

### 10.2 验收清单

- [ ] 地图是主画布，顶部/底部控件不遮挡主要地图内容。
- [ ] Liquid Glass 在交互原型和屏幕画廊中清晰可见，符合 3.2 的功能层边界、光学特征与克制原则；不是普通的 `blur`/半透明填充。
- [ ] 至少展示 regular/clear 变体、light/dark 以及 Reduce Transparency 的不透明回退。
- [ ] 就绪度与当前活动状态区分清楚；`Setup needed`、`Ready`、`Simulating`、`Route paused`、`Restoring`、错误状态均有视觉。
- [ ] 固定/路线/摇杆/错误状态均有可达的 Stop & Restore。
- [ ] 配对、隧道、设备发现形成三步设置；手动端点和日志退到次级层级。
- [ ] Health 与 Diagnostics 有清晰入口、刷新/导出动作、隐私说明。
- [ ] GPX 导入/导出在界面中可发现，错误状态有说明。
- [ ] 收藏、历史、设置内容完整保留。
- [ ] 浅色/深色、Dynamic Type、VoiceOver 标签、44pt 触控面积、Reduce Motion 有说明或实现。
- [ ] 没有 Lorem ipsum、无效按钮或假功能。
- [ ] 交付的 HTML 可独立预览，源文件已放入 GeoPilot 仓库并通过评审。

## 11. 代码与设计对应

| 设计区域 | 代码依据 |
| --- | --- |
| 主地图、搜索、地点卡、Route 入口 | [MainMapView.swift](../GeoPilot/Views/MainMapView.swift) |
| 手动路线绘制、路线库 | [SavedRoute.swift](../GeoPilot/Models/SavedRoute.swift) · [RouteLibraryView.swift](../GeoPilot/Views/RouteLibraryView.swift) · [MainMapView.swift](../GeoPilot/Views/MainMapView.swift) |
| 首次使用引导 | [OnboardingView.swift](../GeoPilot/Views/OnboardingView.swift) |
| Device 分页与 Setup | [DeviceView.swift](../GeoPilot/Views/DeviceView.swift) · [DeviceSetupView.swift](../GeoPilot/Views/DeviceSetupView.swift) |
| 连接健康 | [ConnectionHealthView.swift](../GeoPilot/Views/ConnectionHealthView.swift) |
| Diagnostics 日志与导出 | [DiagnosticsView.swift](../GeoPilot/Views/DiagnosticsView.swift) |
| 设置、版本信息 | [SettingsView.swift](../GeoPilot/Views/SettingsView.swift) |
| 收藏与历史 | [SavedPlacesView.swift](../GeoPilot/Views/SavedPlacesView.swift) |
| Shortcuts / URL 深链 | [GeoPilotIntents.swift](../GeoPilot/Intents/GeoPilotIntents.swift) · [GeoPilotIntentBridge.swift](../GeoPilot/Intents/GeoPilotIntentBridge.swift) |
| 场景导入、回放与报告 | [ScenarioView.swift](../GeoPilot/Views/ScenarioView.swift) · [ScenarioExecutor.swift](../GeoPilot/Core/ScenarioExecutor.swift) |
| 本地化 | [Localizable.xcstrings](../GeoPilot/Localizable.xcstrings) · [zh-Hans/InfoPlist.strings](../GeoPilot/zh-Hans.lproj/InfoPlist.strings) |
| 摇杆控制 | [JoystickOverlayView.swift](../GeoPilot/Views/JoystickOverlayView.swift) |
| 状态、路线、后台、GPX、诊断方法 | [LocationEngine.swift](../GeoPilot/Core/LocationEngine.swift) |
| 模型与显示文案 | [GeoModels.swift](../GeoPilot/Models/GeoModels.swift) |
| 健康项模型 | [ConnectionHealth.swift](../GeoPilot/Models/ConnectionHealth.swift) |

> 设计目标是 UI/UX 规范与原型，不在本轮直接改造 SwiftUI 实现。后续实现时应以本文件、PRD 和实际业务状态为准，同时保留真机验收项。

## 12. 参考资料

- [Apple Human Interface Guidelines — Materials](https://developer.apple.com/design/human-interface-guidelines/materials)
- [Apple HIG — Liquid Glass](https://developer.apple.com/design/human-interface-guidelines/materials#liquid-glass)
- [Apple Developer — Adopting Liquid Glass](https://developer.apple.com/documentation/TechnologyOverviews/adopting-liquid-glass)
- [Apple HIG — Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)
