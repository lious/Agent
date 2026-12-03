# ADR 0388 — 专业动画曲线、时间重映射与蒙版/调节层契约

- 状态：Accepted（Increment 5.05 / Phase 5C）。
- 基线：`3eb91a3f10f93d5a46daa1d00c55f4dd5bb08e2c`。
- 关联规划：`docs/studio/plan/pro-nle-capability-alignment-v1.md`，P-009 / P-010 / P-011 / P-012；邻接 I-007/008/022/023/025/026/043/044/045、V-004/011/012，不改冻结验收。

## 决策与本笔交付

新增无平台导入的 `studio_motion_fx` 包；不修改并行工作的 studio_nle_ops / studio_color_hdr / studio_interchange。按本次请求，将原计划 5.06 的时间重映射、形状及跟踪**核心契约**提前纳入本次 5.05；不把整个 Phase 5C 的实时媒体/GPU/AI 资格冒记为完成。

- **关键帧**：显式属性 schema 注册（单位、范围），内置位置/锚点/缩放/旋转/不透明度/裁剪/音频增益；特效参数以显式 schema 扩展，未知 schema 路径拒绝。严格递增时间，冻结输入不可变；hold/linear/Bezier、入出归一化控制柄与五种预设、受保护 Newton-Raphson/二分逆解、单位/秒导数、版本化 JSON。x 控制柄在 [0,1] 保持时间单调；允许 y 过冲，受范围约束属性的输出被钳制，其范围外导数为零。hold 跳变点的速度图约定为零，不伪称连续物理速度。
- **变速**：六种曲线预设、显式正速率关键点、按源进度积分 dt=ds/rate，自适应 Simpson 积分及二分反解；reverse 通过源进度反向映射，定格用独立 FreezeFrameSegment（不拿零速率除法假装实现）。定格多对一映射以 afterFreeze 明确进入/离开端；区间外时间线采样钳制，区间外源时间拒绝。preservePitch 仅为后端请求元数据，performsAudioProcessing=false，未实现保调 DSP、反向媒体解码或光流补帧。
- **蒙版**：六种形状，CPU 归一化参考覆盖率、smoothstep 羽化、扩展/反转/透明度及字段关键帧；组合栈 add/subtract/intersect/exclude。ellipse 的羽化采用归一化径向距离近似，不宣称精确椭圆欧氏 SDF 或 GPU 抗锯齿像素等价。
- **跟踪**：点/四角平面观测路径、置信度/遮挡标记、蒙版/贴纸/文字绑定偏移与旋转缩放求值；遮挡或未观测区间不可用。平面角点插值不等于求解单应性。额外提供对调用方真实输入亮度数组运行的有界 CPU SSD patch 匹配参考器，均匀 patch 标为不可跟踪，纹理归一化 SSD 不是校准的识别置信度，遮挡判定仍属启发式。**不解码视频、不运行实时光流、不运行 AI 模型推理/分割**，不下载权重。
- **调节图层**：start-inclusive/end-exclusive，较大轨号在上，仅影响更低的视频轨；相同轨序以 id 确定性排序，拒绝重复 id；本地时间强度关键帧、保序效果参数列表与蒙版限定。未提供采样坐标时返回 requiresMaskSampling，而非把未采样蒙版当作全画面效果。
- **组件**：独立可复用 BezierCurveEditorCard（节点/入出柄拖拽，预设，hold/linear，数值/速度图，键盘数值替代，错误提示），一次拖拽结束一次历史提交，预览/取消不写历史，Undo/Redo 严格恢复快照。MotionFxInspectorPanel 可独立展示/供宿主抽屉挂载，显示变速/定格/蒙版/调节图层及后端边界。使用当前主题颜色，无 chrome 动画。

## 明确未交付的管线与资格

此包不修改 studio_document 现有 schema，不自动将任意自定义属性写回工程，不提供跨版本迁移适配（未知 JSON version 明确拒绝）。本次组件按请求支持**独立展示**，尚未默认挂载 DesktopWorkbenchShell；本地组件历史不是 WorkbenchSession 持久化历史。旧实时预览/导出渲染器的 hold/linear 准入保持原样，没有静默放宽 Bezier/speed/mask 技巧；新 evaluator 可供后续预览/导出共用，但目前尚未形成同值 GPU 媒体渲染管线。AI 分割、实时 GPU/光流/保调、移动设备性能与画质、模型商业许可仍需后续独立证据。

## 红线隔离

台账保持 87 项 0/62/12/13，XD 0/8/1/1，冻结 remainingAcceptance/既有测试未修改；LICENSE.core SHA-256 保持 `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`，SQLite user_version=9。仅新包、组件、workspace/依赖登记、文档及新测试/护栏；无 build/模型权重/其他助手源克隆变更。作者与提交者 `Grok Bot <grok-bot@example.invalid>`。仅本地提交，不推送。

## 验证记录

命令使用 `/workspace/toolchains/flutter/bin` 工具链；不把单元求值覆盖当作实时 GPU/AI 或真机资格。

| 验证项 | 实际结果 |
| --- | --- |
| `dart analyze packages/studio_motion_fx` | 0 issues |
| `dart test packages/studio_motion_fx` | 新增 68/68，通过；含极端速率比解析积分 golden、导数差分、所有蒙版字段动画与 JSON |
| `flutter analyze packages/studio_editor_ui apps/studio_demo apps/studio_web` | 0 issues |
| 新增 `motion_fx_authoring_test.dart` | 9/9，通过（包括被识别拖拽的 PointerCancel 不得提交历史） |
| editor 包目录：`flutter test test/motion_fx_authoring_test.dart test/workbench test/prefab` | 148/148，通过；未修改/跳过任何这些测试的核心断言 |
| studio_demo 包目录默认 `flutter test` | 41/41，通过 |
| studio_web 包目录默认 `flutter test` | 16/16，通过 |
| 新增 motion 护栏 + 既有 5.02/5.01/5.00/4.99/4.97/4.96/4.94/4.93/4.92/4.91 护栏 | 46/46，通过 |
| studio_web：`flutter build web --debug --output /tmp/studio-web-build-5.05` | exit 0，Wasm dry run 通过（不是 Wasm 运行时资格） |
| studio_demo：`flutter build linux --debug` | exit 0，产物不提交 |

新增测试共 **80**：68 个 Dart unit、9 个 Flutter widget、3 个 Python guard。

### 全量未过滤命令：如实保留的历史失败

**未宣称全部全量测试全绿，未为过测放宽资格或改冻结测试。**

- 按请求从 workspace 根目录原样运行 `flutter test packages/studio_editor_ui apps/studio_demo apps/studio_web`：255 通过、12 跳过、119 失败，exit 1。该递归命令还收集 integration_test；根 workspace 的资源打包上下文不同，出现 shader/预制资源及原生资格/真实 GTK/设备前提等历史错误。隔离到未修改基线 `3eb91a3` 运行相同命令：246 通过、12 跳过、**完全相同的 119 个失败用例**；新增 9 个 widget 全过。
- 在 editor 自身包目录运行默认完整 `flutter test`（正确资源上下文）：234 通过、12 跳过、80 失败，exit 1。基线同目录默认完整测试：225 通过、12 跳过、**完全相同的 80 个失败用例**；主要为 `SQLITE_RUNTIME_NOT_APPROVED` 等既有真实媒体/原生资格门禁，不把批准标志强置为真绕过。
- `python3 -m unittest discover -s tools/tests -p 'test_*.py'`：568 个测试，531 通过、37 失败，exit 1。未修改基线全量发现 565 个，**同样 37 个失败用例**，另有一个只在新基线工作树发生的 ASR CMake 编译错误（当前目标树该例通过）。历史失败包括旧 Increment 文本、历史 hash/git-log 不变假设与后续基线不一致；本次不篡改冻结台账/旧测试去掩盖。
- 已程序化逐用例比较上述失败集合：新增失败均为 0。日志与失败身份对比位于 `/workspace/pro-motion-fx-notes/`，隔离基线工作树 `/workspace/pro-motion-fx-baseline` 保留供复核。该工作树只用于基线验证，不是其他助手源克隆，也未改其源码。

以上全量失败是合入复核时必须保留的显式限制，而非全部通过的完成声明。
