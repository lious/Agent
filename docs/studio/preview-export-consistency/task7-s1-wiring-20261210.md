# Task 7 / S1 接线记录（v6 编码）

- 日期：2026-12-10 Asia/Shanghai
- 工作区：`/workspace/studio-preview-export-consistency-v6-code`
- 分支：`jiujiu/preview-export-consistency-v6-code-20261210`
- **不得宣称产品预览与导出已经一致。**

## 做了什么

1. `S1ProgramCompositor` 去掉纯色冒充；无 `nativeFrameSource` 抛 `S1_NATIVE_COMPOSE_UNAVAILABLE`。`composePixels` / `composeAsync` 支持异步 native 源。
2. 产品壳中心挂 `ProgramCompositorMonitor`（key `program-compositor-frame`）；有源时用 `scaleProgramFrameProportionally` 显示。
3. 产品 `ProfessionalWorkbenchController.enqueue` 调用 `bindExportCloneForExportStart`（create + fix + `bindExportTimelineClone`），渲染队列可显示已有标明。
4. **`S1NativeCpuFrameSource`**：读 `ProgramCompositorInput.snapshot.fixedProjectJson`；有冻结工程 JSON 时采样该文档，否则采样 live。`previewTimelineDocumentAt` 对非 live 文档不因后续 live 修改抛 `PREVIEW_PROJECT_CHANGED`。
5. **默认导出**：有 native 源时走 `encodeS1ProgramFrameSequence`；快照带导出开始时冻结的 `fixedProjectJson`；帧率用 `sequenceFrameRate`（序列帧率），不再写死 30。
6. **产品 Linux 桌面**（`apps/studio_demo`）：能加载 `libstudio_media.so` 时默认注入 `S1NativeCpuFrameSource` + `liveProgramDocument`。Web（`apps/studio_web`）不注入，不以色块冒充。
7. **`encodeS1ProgramFrameSequence`**：`dart:io` 经条件导出隔离；`studio_document` 公共 barrel 不再直接拉 `dart:io`。

## 诚实缺口

- **本机无法重建 native**（无可用的 gcc/cc1plus）。现成 `libstudio_media.so` 的 `preview_pixels` **仍把 RGBA 长边封顶在 128**。画布长边 >128 时，产品预览与导出仍不能算一致。
- S1 仍不含字幕、节目声音、多轨、变速。
- 不要把测试 double 写成产品一致。

## 测试（实跑）

见本轮提交说明。
