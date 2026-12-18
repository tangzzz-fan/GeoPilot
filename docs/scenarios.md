# 场景文件与回放

GeoPilot 支持通过 JSON 场景文件回放一组位置操作，并在运行结束后生成可导出的报告。当前版本面向开发者/QA 的“可重复位置场景”第一步：场景文件由用户准备，App 内导入、回放和查看结果。

示例场景：[ferry-building-walk.json](examples/ferry-building-walk.json)

## 使用方式

1. 打开 GeoPilot 主地图，点击右上角 **Tools**（`…`）→ **Run Scenario**。
2. 点击 **Import Scenario**，从“文件”中选择一个 `.json` 场景文件。
3. 点击 **Run Scenario** 开始回放。若当前已有模拟位置/路线/摇杆，App 会先要求确认停止当前模拟。
4. 运行期间底部固定显示 **Stop Scenario**；点击后会取消剩余步骤并尝试恢复真实位置。运行期间不能通过下滑或 Done 关闭页面。
5. 运行结束后显示 **Run Report** 和 **Step Results**，可点击 **Export Report** 导出 JSON 报告。
6. 如果结束时仍有模拟位置生效，底部会显示 **Stop & Restore Real Location**；关闭场景页后也可以使用主地图的 Stop & Restore。

## 场景文件格式

文件必须是 JSON，顶层结构如下：

```json
{
  "schemaVersion": 1,
  "name": "Ferry Building Walk",
  "steps": [
    {
      "type": "setLocation",
      "name": "Ferry Building",
      "latitude": 37.7955,
      "longitude": -122.3937
    },
    { "type": "wait", "seconds": 2 },
    {
      "type": "route",
      "name": "Embarcadero",
      "mode": "walking",
      "speedMPS": 3.5,
      "points": [
        { "latitude": 37.7955, "longitude": -122.3937 },
        { "latitude": 37.7958, "longitude": -122.3940 }
      ]
    },
    { "type": "stop" }
  ]
}
```

### 步骤类型

| `type` | 字段 | 说明 |
| --- | --- | --- |
| `setLocation` | `name`（可选）、`latitude`、`longitude` | 设置一个固定模拟位置。 |
| `wait` | `seconds` | 等待指定秒数，再进行下一步。 |
| `route` | `name`（可选）、`mode`、`speedMPS`（可选）、`points` | 加载并运行一条由至少两个点组成的路线，直到路线结束。 |
| `stop` | 无 | 调用 Stop & Restore，清除模拟位置并尝试恢复真实位置。 |

- `mode` 使用现有模式值：`walking`、`cycling`、`driving`。
- `speedMPS` 省略时，使用该模式的默认速度。
- 路线按现有 5 Hz 路线模拟真实推进；场景回放不会加速路线。
- 场景中的位置坐标按 **WGS-84** 原样发送（与 App 内手动输入坐标相同），不会套用“中国大陆 GCJ-02 自动修正”。使用 GCJ-02 数据时，请先自行转换为 WGS-84。

## 校验与限制

导入时会校验以下条件，失败时页面显示对应错误，不会覆盖当前已加载的场景：

- `schemaVersion` 必须为 `1`；
- `name` 不能为空；
- 文件名内容必须是合法 JSON，文件不超过 **2 MB**；
- 步骤数为 **1–100**；
- 每个坐标必须为有限值且纬度在 `-90...90`、经度在 `-180...180`；
- `wait.seconds` 必须大于 `0`，最大为 `3600`；
- 每条 `route` 需要 **2–5000** 个点；
- `route` 的 `speedMPS` 若提供，必须在 `0.5...mode.maxSpeedMPS` 范围内。

## 运行语义与安全

- **开始场景会清除当前模拟**：如果当前有 Simulated Location、活动路线或摇杆，App 会先调用 Stop & Restore；UI 会在需要时要求确认。未运行的旧路线预览也会被清除。
- **步骤失败**：当前步骤标记为 `failed`，后续步骤标记为 `skipped`，回放停止。已生效的模拟位置不会被自动恢复；页面底部仍提供 Stop & Restore，报告记录失败时的最终模拟状态。
- **手动停止**：底部 Stop Scenario 会请求确认，确认后取消当前步骤并调用 Stop & Restore；报告状态为 `cancelled`。如果恢复真实位置失败，报告会保留 `cancelled` 状态并记录错误信息。
- **正常结束**：如果场景包含 `stop`，结束时真实位置已尝试恢复；否则最后的固定/路线位置可能保持模拟状态，直到用户手动 Stop & Restore。
- **安全停止**：场景页在模拟位置仍在生效时，底部固定显示 Stop & Restore（不依赖列表滚动位置）。
- **数据提示**：报告包含场景坐标、步骤状态和时间；分享前请确认是否适合公开。

## 运行报告

报告使用 JSON 格式，`schemaVersion` 当前为 `1`，主要字段：

- 场景名称、开始/结束时间、总体状态（`completed` / `failed` / `cancelled`）；
- 每步的原始步骤、执行状态（`completed` / `failed` / `cancelled` / `skipped`）、开始/结束时间和错误消息；
- 结束时的模拟状态及坐标（如有）。

报告是运行时快照：如果在运行结束后通过底部按钮或主地图 Stop & Restore 恢复了真实位置，报告中的“结束时模拟状态”仍表示场景结束当时的快照。

当前版本不会把场景和报告持久化到 App 重启之后：场景文件本身保存在“文件”中；报告请在关闭页面前导出。AppBackup 也暂不包含场景或报告。

## 当前版本不包含

- 场景库/收藏、场景编辑器；
- CLI、Mac 端控制、CI 报告与多设备编排；
- 暂停/恢复、步进执行；
- 摇杆路径步骤、地理围栏断言、对被测 App 状态的自动断言；
- 位置抬升/时间流速或 GPX 海拔/时间调度。

这些属于 [应用场景与改编方向](use-cases.md) 中“团队位置 QA 自动化”的后续工作；当前版本先把场景文件、回放和报告的数据链路打通。

> Apple Watch 地区配对或解锁地区受限健康功能不在 GeoPilot 的能力范围内，见 [Apple Watch 地区配对与健康能力分析](apple-watch-region-features.md)。
