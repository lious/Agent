# 阶段 1 实现记录 — 节目监视器真帧 + 裁切一致

- 日期：2026-12-08 Asia/Shanghai
- 工作区：`/workspace/studio-preview-export-consistency-impl`
- 分支：`jiujiu/preview-export-consistency-20261208`
- 设计：同目录 `design.md` 第 6.2 节
- **阶段 1 完成 ≠ 预览与导出已经一致。** 本阶段只让节目监视器开始显示时间线真实画面（限定 rate=1、单视频轨、无工程字幕），并让默认导出裁切与监视器共用同一 clips 快照与 source 映射。

## 做了什么

1. **合成契约** `TimelineCompositionSnapshot`（`packages/studio_editor_ui/lib/timeline_composition_contract.dart`）
   - `sampleVisual(t)`：按 `sourceUs = sourceInUs + (t - startUs) * rate` 采样（与 `TimelineVideoGraph` rate=1 线性映射等价）。
   - `exportVideoInputs()`：同一份 clips 快照生成 `RenderInputClip`。
   - `rejectIfUnsupported()`：变速、多视频轨、工程字幕、把「Studio Title」/样式预设名当烧录 → 诚实拒绝（拒绝不是完成）。
2. **节目监视器** `TimelineProgramMonitor`：中心预览走契约映射 + `SourceFrameAtPort` 解码真帧；示意 `DefaultWorkbenchLivePreview` 降为 `SchematicReferencePreview`（标明非节目监视器）。
3. **默认导出** `ProfessionalWorkbenchController.resolveRenderInputs`：视频路径改用契约；未支持效果不再静默跳过/用整段媒体顶替，而是拒绝并记 `lastCompositionReject`。
4. **解码口** `SourceFrameAtPort` + `FfmpegSourceFrameExtractor`；`studio_demo` 注入 `sourceFramePort`。

## 改动文件

- `packages/studio_editor_ui/lib/timeline_composition_contract.dart`（新）
- `packages/studio_editor_ui/lib/timeline_program_monitor.dart`（新）
- `packages/studio_editor_ui/lib/desktop_workbench_shell.dart`
- `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`
- `packages/studio_editor_ui/lib/professional_workbench_controller.dart`
- `packages/studio_editor_ui/lib/studio_editor_ui.dart`
- `packages/studio_media_cache/lib/studio_media_cache.dart`
- `packages/studio_media_cache/lib/studio_media_cache_io.dart`
- `apps/studio_demo/lib/main.dart`
- `packages/studio_editor_ui/test/preview_export_consistency/stage1_composition_contract_test.dart`（新）

## 测试命令与结果

```bash
export PATH="/workspace/toolchains/flutter/bin:$PATH"
cd packages/studio_editor_ui
flutter test test/preview_export_consistency/stage1_composition_contract_test.dart
```

结果（本机已实跑）：**All tests passed!（3/3）**

- 映射单测：两段 trim clip 在 t1/t2 的 sourceUs 与 export inputs 一致。
- 拒绝单测：rate≠1、占位烧录声称、工程字幕 → 对应拒绝码。
- ffmpeg 对照：红/蓝拼接母带 → 两段裁切 → 监视器映射时刻抽 PNG vs 导出成片对应时刻抽 PNG，平均色同侧且色差 &lt; 40；未把 Studio Title 写入样本。

未执行：已暂停的全量跨平台用例目录。

## 监视器是否显示真实时间线帧

- **是（在注入 `sourceFramePort` 且媒体已绑定、阶段 1 准入时）**：`DesktopWorkbenchShell` 中心为 `TimelineProgramMonitor`，按播放头映射解码源帧。
- 无解码器或未绑定媒体时显示映射/拒绝状态文案，**不以示意帧顶替**。
- 示意 LUT/转场/叠字仍在下方参考区，标签写明非节目监视器。

## 导出对照结果

- 定向 ffmpeg 测试中：监视器源映射帧与导出抽帧在两个播放头时刻颜色一致（见上）。
- 产品默认队列仍走 trim/concat（无变换/字幕烧录等）；与监视器对齐的是**裁切 source 映射**，不是全效果一致。

## 仍未一致 / 阶段 1 不做的缺口

- 变速完成态、多轨叠加、变换/透明度/转场、滤镜调色、音频增益淡化/limiter、工程字幕进草稿与烧录。
- `WorkbenchProgramMonitor`（四区示意监视器）仍为示意路径，未在本阶段整体替换。
- 无 `sourceFramePort` 的 Web/壳仍只有映射文案，无像素。
- FoundationApp `renderTimelineFromAudioClock` 未接到产品壳（本阶段用等价源映射 + ffmpeg 抽帧）。
- **不得宣称产品预览与导出已经完全一致。**
