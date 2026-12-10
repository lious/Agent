# Task 7 / S1 接线记录（v6 编码）

- 日期：2026-12-10 Asia/Shanghai
- 工作区：`/workspace/studio-preview-export-consistency-v6-code`
- 分支：`jiujiu/preview-export-consistency-v6-code-20261210`
- **不得宣称产品预览与导出已经一致。**

## 做了什么

1. `S1ProgramCompositor` 去掉纯色冒充；无 `nativeFrameSource` 抛 `S1_NATIVE_COMPOSE_UNAVAILABLE`。
2. 产品壳中心挂 `ProgramCompositorMonitor`（key `program-compositor-frame`）；有源时用 `scaleProgramFrameProportionally` 显示。
3. 产品 `ProfessionalWorkbenchController.enqueue` 调用 `bindExportCloneForExportStart`（create + fix + `bindExportTimelineClone`），渲染队列可显示已有标明。
4. 定向测试：监视器 key、enqueue 绑定、注入源后等比缩小、无源拒绝色块。

## 诚实缺口

- **监视器 / 默认导出都尚未取到 native CPU 对真实媒体的合成节目帧。** 产品壳没有 `ProjectDocument` + `NativeMedia`/`TimelineVideoGraph`/`sm_preview`/`sm_export` 桥。注入测试 double 只验证接线，不是真实合成。
- 默认导出仍是 trim/concat（± finisher），不是 `OfflineRenderOutlet` 编码合成器帧序列。`programCompositorExportNote` 会写明缺口。
- S1 完成仍不表示字幕或节目声音一致。

## 测试（实跑）

```bash
export PATH="/workspace/toolchains/flutter/bin:$PATH"
cd packages/studio_document && dart test test/s1_native_compose_required_test.dart test/s1_program_compositor_test.dart test/program_frame_pixels_test.dart
cd packages/studio_editor_ui && flutter test \
  test/preview_export_consistency/task7_monitor_uses_compositor_test.dart \
  test/preview_export_consistency/task7_export_binds_clone_on_enqueue_test.dart \
  test/preview_export_consistency/task7_monitor_post_compose_scale_test.dart \
  test/preview_export_consistency/task7_export_compositor_gap_test.dart \
  test/professional/export_clone_queue_marks_test.dart
```
