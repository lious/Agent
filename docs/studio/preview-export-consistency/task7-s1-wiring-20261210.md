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

## 导出合成改读任务固定的导出克隆（2026-12-10 15:08 之后，Asia/Shanghai）

- `bindExportCloneForExportStart` 在 `fixExportCloneForTask` 之前，把工作台 `nleDocument` 的 JSON 放进导出克隆载荷的 `projectDocument`。
- 任务固定之后，`_exportFixedProjectJson` 和 `_exportComposeSnapshot` 都从这份克隆的 `taskFixedContent` 读取 `projectDocument`，不再在固定之后另从工作台复制一份并列的工程文档。
- 新增测试 `export compose reads ProjectDocument stored in the task-fixed clone`：任务固定后改克隆的工作副本、再改工作台，导出合成快照仍是任务固定那一版。
- 实跑：`packages/studio_editor_ui/test/preview_export_consistency/` 与 `packages/studio_document/test/export_timeline_clone_test.dart` 共 19 项通过。`studio_sdk` 的两个 native 帧来源测试因本机缺少 `libsqlite3.so` 未能加载，不是这次改动的断言失败。
- 仍未一致：native `preview_pixels` 与 Dart `previewWidth` 长边仍封顶 128，本机没有 C++ 编译器，不能重建 native。克隆工作副本上的片段删除不会同步改写其中的 `projectDocument`；产品里也还没有单独编辑导出克隆的入口。S1 仍不含字幕、节目声音、多轨、变速。
- **不得宣称产品预览与导出已经一致。** 未推送，未合入 main。
