# 候选规划：D3 关键帧曲线、变速曲线、蒙版与跟踪（P-009、P-010、P-011、P-012）

- **日期**：2026-12-28（Asia/Shanghai）
- **负责助手**：啾啾起草；待字幕导出、音频、跨端、美术设计 4/4 只读审核
- **基线**：`origin/feat/studio-foundation-20261125` = `6c25c604`（本次重新核对，未变）
- **状态**：**待 4/4**。纯文档候选草稿，未送审，未获通过。零 `.dart` 改动，未写入仓库，未提交，未推送。齐 4/4 之前不编码。
- **编号**：不使用 C31、M40、X34。
- **覆盖能力**：P-009、P-010、P-011、P-012
- **双总清单归属**：组 B 第 1 项 PEC（动效、变速、蒙版须在节目预览与导出同值）；组 A 第 1 项 Undo/Redo；组 B 第 2 项美术设计与商业化 UI 工作台。
- **用户要求**：2026-12-28「持续推进不要停，目前是对齐剪映的能力」「不要停下来问我，持续推进直到完成所有的规划」。

## 一、现状（对照 `6c25c604` 源码）

### P-009 Bezier Ease 曲线编辑器 — 部分

- 右侧「动效」页挂载 `MotionFxInspectorPanel`，其中包含 `BezierCurveEditorCard`；改动经 `onTrackChanged: (v) => c.set('curve', v.toJson())` 写入该片段的 professional 配置。`motionTrack` 默认是 opacity 曲线。
- Phase 13「关键帧贝塞尔缓动求值」只在固定的 `transform.opacity` 演示轨（0→1，1 秒）上按预设求值，不是用户片段的关键帧。
- 会话预览关键帧通道 `AdmittedKeyframeChannel` 仍只有 opacity、transform2d、gain。曲线编辑结果是否进入节目合成器，源码中没有接线证据。

### P-010 全可动画属性的统一关键帧模型 — 部分

- `studio_motion_fx` 有属性 schema 注册（位置、锚点、缩放、旋转、不透明度、裁剪、音频增益），未知路径拒绝。
- 默认工作台可动画通道仍是上述三个准入通道。没有逐属性开放到节目预览与导出的证据。

### P-011 Speed Ramp 曲线与音频处理 — 部分

- 「动效」页有 `InspectorSpeedCurveEditor`，通过 `SetSpeedCurve` / `RemoveSpeedCurve` 写文档效果 `studio.fx/speedCurve@1.0.0`。
- `studio_document/lib/retime.dart` 的 `clipSourceOffsetAt` 在有 admitted speedCurve 时使用曲线映射；`timeline_graph.dart` 调用它。节目音频 `audio_pipeline.dart` 读取 `speedCurvePoints` 并映射 PCM。
- 「倒放」「定格 1 秒」开关被禁用，注释写明不能打开、不实现。
- 「保调请求（需 DSP 后端）」只是开关；ADR 0388 写明 preservePitch 只是元数据，未实现保调 DSP。
- Phase 14「变速与光流补帧」固定 `sourceDurationSec = 2.0`，文案写「演示规划器，不在工作台内启动 FFmpeg」。
- 速度曲线在节目预览与导出中的一致性属于 PEC 既有规划 `speed-curve-preview-export-consistency-plan-20261217.md`，本规划不重复宣称。

### P-012 形状/羽化/AI 蒙版与画面跟踪 — 部分

- 「动效」页有形状蒙版选择、羽化滑条、反转、调节图层开关，写入 professional 配置并交给 `MotionFxInspectorPanel` 求值。
- `InspectorClipMaskControls` 注释写明：没有 role:'mask' 资源时注册的是占位元数据，「no mask raster is claimed to be rendered here」。
- Phase 13「矢量蒙版与跟踪遮罩」使用 `_demoPrimaryMask()` 演示蒙版。
- AI 分割、实时跟踪没有授权权重证据；`/workspace/models` 不存在。

## 二、本规划范围

1. **P-009**：曲线编辑器绑定当前片段、当前属性的真实关键帧；Phase 13 演示轨改为显示所选属性的真实曲线，没有关键帧时显示空态。
2. **P-010**：列出 motion_fx 已注册属性，逐项标明是否已接入节目预览与导出；未接入的属性在界面标明「仅参数，未进入节目画面」，不显示为已生效。
3. **P-011**：倒放、定格保持禁用并写明原因；保调开关保持「需 DSP 后端」提示。Phase 14 演示规划器标明为演示，或改为读取所选片段时长。速度曲线的 PEC 以既有 PEC 规划为准。
4. **P-012**：形状蒙版参数与 `InspectorClipMaskControls` 的文档蒙版关系写清；占位蒙版资源不得显示为已渲染。Phase 13 演示蒙版标明演示。AI 蒙版和自动跟踪在没有授权权重前只保留拒绝和人工关键帧路径。

## 三、明确不做

- 不实现倒放解码、光流补帧、保调 DSP。
- 不下载模型权重，不宣称 AI 分割或跟踪质量。
- 不宣称动效已进入节目预览或导出。

## 四、文件边界（审核通过后才改）

1. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`
2. `packages/studio_editor_ui/lib/professional_workbench_controller.dart`
3. `packages/studio_editor_ui/lib/phase6_workbench_panels.dart`（Phase 13、14 区域）
4. `packages/studio_editor_ui/lib/motion_fx_inspector_panel.dart`
5. 新增定向测试；本规划文档。

## 五、测试矩阵

- **T1**：曲线编辑器修改所选片段的所选属性关键帧，保存重开后仍在，撤销恢复。
- **T2**：Phase 13 区域不再显示固定演示轨的数值；无关键帧时显示空态。
- **T3**：未接入节目画面的属性显示「仅参数，未进入节目画面」。
- **T4**：倒放、定格保持禁用；保调开关不改变输出音频。
- **T5**：占位蒙版不显示为已渲染；Phase 13 演示蒙版有演示标识。
- **T6**：无授权模型时 AI 蒙版入口显示不可用原因。

## 共同不做

- 不启动已暂停的全量测试（组 A 第 5 项）和六端全量可视化交互测试（组 B 第 4 项）。两项保留在索引里，不写成已完成，本轮不编写这两套测试。
- 不改 Agent 时间线路由中仍缺载荷或进入路径的 `timeline.audio.appendAsset`、`timeline.clip.paste`、`timeline.nest.commitWriteback`，不伪造载荷。
- 不新增弹窗；当前页面能完成的在页内完成。
- 不合入 `main`，不提交，不推送。

## 诚实边界

只限云端 Linux 静态源码核对。本文件是待审规划，不是已实现能力。布局尺寸的 Widget 测试不写成 iOS、Android、macOS、Windows 真机通过。不宣称 PEC、HDR 实屏、硬件编解码或六端验收通过。
