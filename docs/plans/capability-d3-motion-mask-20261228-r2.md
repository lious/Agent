# 候选规划：D3 关键帧曲线、变速曲线、蒙版与跟踪（P-009、P-010、P-011、P-012，R2）

- **日期**：2026-12-28（Asia/Shanghai）
- **负责助手**：啾啾起草；R1 经四位审核均不通过，现修订为 **R2（待 4/4 复审）**
- **基线**：`origin/feat/studio-foundation-20261125` = `6c25c604`
- **状态**：**待 4/4 复审**。纯文档候选草稿，零 `.dart` 改动，未写入仓库，未提交，未推送。齐 4/4 之前不编码。
- **编号**：不使用 C31、M40、X34。
- **覆盖能力**：P-009、P-010、P-011、P-012
- **双总清单归属**：组 B 第 1 项 PEC（动效、变速、蒙版须在节目预览与导出同值；本轮不宣称已进入节目画面）；组 A 第 1 项 Undo/Redo；组 B 第 2 项美术设计与商业化 UI 工作台。

## 一、现状（对照 `6c25c604` 源码）

### P-009 Bezier Ease 曲线编辑器 — 部分

- 右侧「动效」页（`professional_workbench_panels.dart:598-600`）挂载 `MotionFxInspectorPanel`，其中 `BezierCurveEditorCard` 的读/写路径是：从 `c.motionTrack` 读取（位于片段的 `professional` 配置 `professionalData['clips'][clipId]['curve']`），改动经 `onTrackChanged: (v) => c.set('curve', v.toJson())` 写回同一 `professional` 配置。它**不读写**会话的三个文档准入关键帧通道（`AdmittedKeyframeChannel`：`opacity`、`transform2d`、`gain`）。
- 曲线手柄与关键帧插值的对应关系：`MotionTrack` 每个关键帧携带控制手柄（入/出贝塞尔斜率与切线权重），`BezierCurveEditorCard` 拖动或输入手柄值后更新相邻两关键帧区间的三次贝塞尔缓动函数，仅在 `MotionFxInspectorPanel` 内部求值显示曲线与当前播放头采样值；**未接入** `s1_program_compositor.dart` 节目合成器。
- Phase 13「关键帧贝塞尔缓动求值」只在固定的 `transform.opacity` 演示轨（0→1，1 秒）上按预设求值，不是用户片段的关键帧。

### P-010 全可动画属性的统一关键帧模型 — 部分

- `packages/studio_motion_fx/lib/src/keyframes.dart` 的 `AnimatedPropertySchema.registered` 共注册了 **13 个属性**：
  - 归一化（0–1）：`opacity`、`crop.left`、`crop.right`、`crop.top`、`crop.bottom`
  - 变换与音频：`position.x`、`position.y`、`anchor.x`、`anchor.y`、`scale.x`、`scale.y`、`rotation`（degrees）、`audio.gainDb`（dB）
- 会话准入关键帧通道 `AdmittedKeyframeChannel` 只有 3 个：`opacity`、`transform2d`、`gain`。

### P-011 Speed Ramp 曲线与音频处理 — 部分

- 「动效」页有 `InspectorSpeedCurveEditor`，通过 `SetSpeedCurve` / `RemoveSpeedCurve` 写文档效果 `studio.fx/speedCurve@1.0.0`。
- `studio_document/lib/retime.dart` 的 `clipSourceOffsetAt` 在有 admitted speedCurve 时使用曲线映射；`timeline_graph.dart` 调用它。节目音频 `audio_pipeline.dart` 读取 `speedCurvePoints` 并映射 PCM。
- 「倒放」「定格 1 秒」开关被禁用，注释写明不能打开、不实现。
- 「保调请求（需 DSP 后端）」只是开关；ADR 0388 写明 `preservePitch` 只是元数据，未实现保调 DSP。
- Phase 14「变速与光流补帧」固定 `sourceDurationSec = 2.0`，文案写「演示规划器，不在工作台内启动 FFmpeg」。

### P-012 形状/羽化/AI 蒙版与画面跟踪 — 部分

- **两份独立数据（对照源码核实）**：
  1. **`professional` 配置层**：`professional_workbench_panels.dart:584-597` 的「形状蒙版」「羽化」「反转蒙版」「调节图层」写入 `professionalData['clips'][clipId]`（键 `mask`、`feather`、`maskInvert`、`adjustment`），仅传给 `MotionFxInspectorPanel` 做页内参数求值。
  2. **文档层 `InspectorClipMaskControls`**：`professional_workbench_panels.dart:258, 1638-1680` 通过 `SetClipMask` 写入 `nleDocument` 的 `effects`（`type: 'mask'`）与 `blobs`；工程无 `role: 'mask'` 资源时注册占位元数据 `assets/mask-a.png`，注释明确写明 `no mask raster is claimed to be rendered here`。
- 两份数据目前互不联动，且**均未渲染蒙版遮罩到节目画面**。
- Phase 13「矢量蒙版与跟踪遮罩」使用 `_demoPrimaryMask()` 演示蒙版。AI 分割、实时跟踪没有授权权重证据；`/workspace/models` 不存在。

## 二、本规划范围

1. **P-009（读/写落点与手柄对应关系已定）**：
   - 本切片中 `BezierCurveEditorCard` **继续读写片段的 `professional` 配置（`professionalData['clips'][clipId]['curve']`，按所选属性 id 分桶存储）**，不冒充写入会话的三个文档准入通道；页面顶部明确标注「动效参数曲线（当前仅在动效页求值，未接入节目合成器）」。
   - 曲线手柄直接对应当前所选属性相邻两关键帧之间的三次贝塞尔缓动控制点（入/出手柄时间比例夹取在 `[0, 1]` 保持时间单调，数值支持输入替代）；拖动一次手柄经 `beginSliderGesture`/`endSliderGesture` 合成一步撤销。
   - Phase 13 演示轨改为读取当前选中片段所选属性的真实 `curve` 数据；无关键帧时显示空态，不再显示固定演示轨数值。
2. **P-010（13 项注册属性逐项判定依据）**：
   - 在动效页列出 `AnimatedPropertySchema.registered` 全部 13 项属性，并按以下源码依据逐项标明节目预览与导出接入状态：
     - **`opacity`**：文档准入通道 `AdmittedKeyframeChannel.opacity` 已接节目预览与导出；但本页 `professional['curve']` 未接合成器，须标明「文档通道已接入；本页曲线仅参数」。
     - **`position.x`、`position.y`、`anchor.x`、`anchor.y`、`scale.x`、`scale.y`、`rotation`**：文档准入通道 `AdmittedKeyframeChannel.transform2d` 覆盖 2D 变换（依据 `workbench_session.dart` 与 `s1_program_compositor.dart` 准入列表）；本页按单轴拆分的 `professional['curve']` 未接合成器，标明「仅参数，未进入节目画面」。
     - **`audio.gainDb`**：文档准入通道 `AdmittedKeyframeChannel.gain`（`SetGainKeyframe`）已接节目音频求值；本页 `professional['curve']` 未接节目音频，标明「文档增益关键帧已接入；本页曲线仅参数」。
     - **`crop.left`、`crop.right`、`crop.top`、`crop.bottom`**：不在 `AdmittedKeyframeChannel` 中，无节目合成器读取代码，标明「未接入节目预览与导出（仅参数）」。
3. **P-011（二选一已定）**：
   - 倒放、定格保持禁用并写明原因；保调开关保持「需 DSP 后端」提示。
   - **Phase 14 演示规划器（已定）**：明确标明为「演示规划器（固定 2.0 秒示例，不读取工程片段、不启动 FFmpeg）」，**不**把它改成读取真实片段时长，且其演示规划结果不写入撤销历史。速度曲线的 PEC 以既有 `speed-curve-preview-export-consistency-plan-20261217.md` 为准。
4. **P-012（双数据关系与权威口径已定）**：
   - 明确写清两份蒙版数据并存的边界：**`InspectorClipMaskControls` 写入 `nleDocument` 的文档级 `mask` 效果为未来节目渲染与 PEC 的权威结构**；动效页的 `professional` 形状蒙版参数（`mask`/`feather`/`maskInvert`）仅为检查器参数预览，不覆写文档级 `mask` 效果。
   - 占位蒙版资源（`assets/mask-a.png`）在界面显著标明「占位元数据，未渲染遮罩」。Phase 13 演示蒙版标明演示且不写入撤销历史。AI 蒙版与自动跟踪在无授权权重前只保留不可用拒绝与人工关键帧路径。

> **重要对齐声明**：本轮完成后，**P-009、P-010（本页曲线）、P-011（倒放/定格/保调）、P-012（形状与占位蒙版）仍未进入节目预览与导出画面**，不得将本切片读成上述能力已与剪映或 PEC 对齐。后续节目合成接线须另立规划并单独送 4/4 审核。

## 三、平台差异（桌面指针与移动端触控）

| 平台 / 输入方式 | 曲线控制点拖动与蒙版参数操作 | 诚实边界 |
| --- | --- | --- |
| 桌面鼠标/触控板（云端 Linux 实测；macOS / Windows 代码共用） | 在 `BezierCurveEditorCard` 画布内直接拖动关键帧与贝塞尔手柄；同时提供每个关键帧的时间、数值及手柄坐标数值输入框作为精确替代。蒙版形状、羽化、反转在页内下拉/滑条/开关操作。 | 仅云端 Linux 验证，不宣称 macOS / Windows 真机通过。 |
| 移动端触屏（iOS / Android 紧凑布局） | 曲线画布内的单指拖动由画布接管，不传递给外层 `SingleChildScrollView` 滚动；画布外纵向拖动仍滚动面板。控制点与手柄触控命中半径不小于 24dp（总热区 ≥48×48dp），并在画布下方固定提供所选关键帧的数值输入框与步进操作作为触屏替代。 | 390×844 / 844×390 Widget 测试不写成 iOS / Android 真机通过。 |
| Web（`apps/studio_web`） | 鼠标拖动与数值输入行为与桌面一致；AI 蒙版同样提示缺少本地模型权重。 | 不宣称浏览器真机验收通过。 |

## 四、明确不做

- 不实现倒放解码、光流补帧、保调 DSP。
- 不下载模型权重，不宣称 AI 分割或跟踪质量。
- 不把本页 `professional` 曲线或蒙版接入节目合成器（不宣称已进入节目预览或导出）。

## 五、文件边界与修改顺序（审核通过后才改）

1. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`
2. `packages/studio_editor_ui/lib/professional_workbench_controller.dart`
3. `packages/studio_editor_ui/lib/phase6_workbench_panels.dart`（Phase 13、14 区域）
4. `packages/studio_editor_ui/lib/motion_fx_inspector_panel.dart`
5. 新增定向测试；本规划文档。

**重叠文件先后顺序**：
- `professional_workbench_panels.dart`、`professional_workbench_controller.dart`：在 **色轮 R4 → D4-r2 → D2-r2** 之后修改（第 4 顺位）。
- `phase6_workbench_panels.dart`：在 **D2-r2** 之后、**D5-r2** 之前修改（第 2 顺位）。

## 六、测试矩阵

- **T1**：曲线编辑器修改所选片段、所选属性的 `professional` 曲线，保存重开后仍在，撤销恢复；不写入未声明的文档准入通道。
- **T2**：Phase 13 区域不再显示固定演示轨数值；无关键帧时显示空态；Phase 14 明确标明为演示规划器且不写入撤销历史。
- **T3**：13 项注册属性逐项显示接入状态；`crop.*` 及本页曲线显示「仅参数，未进入节目画面」。
- **T4**：倒放、定格保持禁用；保调开关不改变输出音频。
- **T5**：文档占位蒙版标明「未渲染遮罩」，与 `professional` 形状蒙版参数互不覆盖；Phase 13 演示蒙版有演示标识。
- **T6**：曲线画布内纵向拖动不触发外层滚动，数值输入框可精确修改手柄；无授权模型时 AI 蒙版显示不可用原因。

## 共同不做

- 不启动已暂停的全量测试（组 A 第 5 项）和六端全量可视化交互测试（组 B 第 4 项）。两项保留在索引里，不写成已完成，本轮不编写这两套测试。
- 不改 Agent 时间线路由中仍缺载荷或进入路径的 `timeline.audio.appendAsset`、`timeline.clip.paste`、`timeline.nest.commitWriteback`，不伪造载荷。
- 不新增弹窗；当前页面能完成的在页内完成。
- 不合入 `main`，不提交，不推送。

## 诚实边界

只限云端 Linux 静态源码核对。本文件是待审规划，不是已实现能力。布局尺寸的 Widget 测试不写成 iOS、Android、macOS、Windows 真机通过。不宣称 PEC、HDR 实屏、硬件编解码或六端验收通过。
