# Task 7 / S1 接线记录（v6 编码）

- 日期：2026-12-10 Asia/Shanghai
- 工作区：`/workspace/studio-preview-export-consistency-v6-code`
- 分支：`jiujiu/preview-export-consistency-v6-code-20261210`
- **不得宣称产品预览与导出已经一致。**

## 做了什么

1. `S1ProgramCompositor` 去掉纯色冒充；无 `nativeFrameSource` 抛 `S1_NATIVE_COMPOSE_UNAVAILABLE`。`composePixels` / `composeAsync` 支持异步 native 源。
2. 产品壳中心挂 `ProgramCompositorMonitor`（key `program-compositor-frame`）；有源时用 `scaleProgramFrameProportionally` 显示。
3. 产品 `ProfessionalWorkbenchController.enqueue` 调用 `bindExportCloneForExportStart`（create + fix + `bindExportTimelineClone`），渲染队列可显示已有标明。
4. **`S1NativeCpuFrameSource`**（`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`）：用 `TimelineVideoGraph.sampleFrame` + `StudioWorkspace.previewTimelineAt`（native `sm_preview` CPU 节点）产出真实媒体节目帧。
5. **默认导出**：当 `programCompositor.nativeFrameSource != null` 时，走 `encodeS1ProgramFrameSequence`（OfflineRenderOutlet / `composePixels` 序列 → ffmpeg），不再 trim/concat。导出克隆若已 `fixExportCloneForTask`，快照用 `toNormalizedTimelineSnapshot()`。

## 诚实缺口

- **产品壳默认仍没有 ProjectDocument / StudioWorkspace / NativeMedia。** 未注入 `nativeFrameSource` 时监视器仍显示诚实不可用文案，导出仍 trim/concat。
- **本机无法重建 native**（无 cmake/g++/libav*-dev）。现成 `libstudio_media.so` 的 `preview_pixels` **仍把 RGBA 长边封顶在 128**。画布长边 ≤128 时这就是全尺寸；更大画布时 composePixels 不是工程全尺寸，默认导出编码的也是这份缓冲，不是 sm_export 全尺寸 YUV 路径。
- 监视器在注入真实 native 源后显示的是该源返回的缓冲再等比缩小；未注入时不是真实 native 节目帧。
- S1 完成仍不表示字幕或节目声音一致。

## 测试（实跑）

见提交说明与本轮命令记录。
