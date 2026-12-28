# 候选规划：D7 工程互通、渲染队列与预渲染缓存（P-025、P-026、P-027、P-028，R3）

- **日期**：2026-12-28（Asia/Shanghai）
- **负责助手**：啾啾起草；R2 复审中字幕导出、跨端、美术设计不通过，现修订为 **R3（待 4/4 复审）**。R2 已被 R3 取代。
- **基线**：`origin/feat/studio-foundation-20261125` = `6c25c604`
- **状态**：**待 4/4 复审**。纯文档候选草稿，零 `.dart` 改动，未写入仓库，未提交，未推送。齐 4/4 之前不编码。
- **编号**：不使用 C31、M40、X34。
- **覆盖能力**：P-025、P-026、P-027、P-028
- **双总清单归属**：组 A 第 3 项跨端工程互通与归档；组 A 第 4 项后台任务中心；组 A 第 1 项 Undo/Redo（崩溃恢复演示记录不再污染撤销历史）；组 B 第 3 项跨端专项线收口；组 B 第 1 项 PEC。

## 一、现状（对照 `6c25c604` 源码）

### P-025 Render Queue 批量导出与预设 — 部分

- 渲染队列挂在导出侧栏，支持入队、开始、暂停、恢复、取消、重试；`queue` 仅在内存中，未持久化恢复。
- `apps/studio_demo/lib/main.dart` 注入 `FfmpegRenderExecutor`；Web 注入浏览器执行器，不支持本地编码时任务失败并显示能力说明。
- **Web 存储现状（源码核实）**：`apps/studio_web/lib/browser_store.dart:18` 使用浏览器 `indexedDB` 存草稿，`apps/studio_web/lib/main.dart:148-151` 与 `web_sidecars.dart` 使用 `localStorage` 做自动保存与 sidecar；Web 没有工程旁的本地文件系统路径。

### P-026 Smart Render Cache — 部分

- `syncPreRenderSegmentsFromTimeline` 指纹不含 `professional` 调色、动效、字幕配置。
- `runDirtyPreRenders` 在执行器不可用或缺少源时把脏区标为 `valid` 并写 `mem://<id>`、大小 `2048`；空区段调用 `seedDemoPreRenderSegments()`。

### P-027 OTIO / FCPXML / EDL — 部分

- `export_rail_taskbar.dart` 的「工程互通」右侧栏导出为可选中文本，导入为粘贴文本；**目前没有注入桌面文件保存/打开回调端口**（`studio_editor_ui` 包内不引入 `dart:io`）。
- Phase 12 往返审计用 `RoundtripStressRunner` 生成 24 片段合成压力数据，非当前工程。

### P-028 硬件编解码与队列崩溃恢复 — 部分，设备资格受阻

- `FfmpegRenderExecutor` 使用 `libx264` 软件编码；Phase 11 为「Linux 目录演示探测」。
- Phase 13 崩溃恢复 `runCrashRecoveryPlan` 使用写死的 `snap-ok` / `snap-1` 演示日志，且写入 `commitProfessional` 撤销历史，不恢复真实队列。

## 二、本规划范围

1. **P-025 队列持久化（按平台与未保存状态分别定清）**：
   - 队列任务、状态、固定参数与输出路径按工程/草稿持久化；重开后所有未完成（排队中/运行中/暂停）任务恢复为「中断」状态，由用户决定重试或清除，不自动重复发布已完成输出。
   - **存放位置分情形定义**：
     - **原生桌面·已保存工程**：写入工程根目录旁的 `render_queue.json`（路径来自宿主注入的 `projectRootForDraft(draftId)`）。
     - **原生桌面·工程尚未保存（无工程路径）**：写入应用本地数据目录的临时队列记录（如 `<appRoot>/unsaved-queues/<draftId>.json`），待工程首次保存后迁移到工程目录旁；若宿主未注入本地队列存储端口，则仅保留内存态并在队列顶部提示「工程未保存且未配置本地队列存储，重开后队列不会恢复」。
     - **Web（`apps/studio_web`）**：Web 没有本地文件路径，队列记录写入浏览器 `localStorage`，键为 `studio.renderQueue.<draftId>`。不写入 `indexedDB`，并在队列顶部明示「Web 端无本地文件导出路径，队列记录保存在浏览器存储中（可能被浏览器清理）；不支持本地编码时任务按能力说明失败」。
2. **P-026 诚实状态与指纹**：
   - 执行器不可用或缺少源时，脏区保持 `stale` 或 `failed` 并显示原因；删除 `mem://` 和固定 `2048` 的虚假缓存标记；空区段不填充演示区段，显示空态。
   - 预渲染区段指纹加入影响画面的 `professional` 配置与序列 `fileLut`，变更后对应区段变脏。
3. **P-027 文件互通（宿主注入端口与未注入表现已定）**：
   - 沿用包内不引入 `dart:io` 的架构（同 `fileLutCubeTextPicker` 模式），在 `StudioDesktopShellApp` → `DesktopWorkbenchShell` → `ExportRailTaskbar` 新增可选宿主注入端口：
     - `interchangeFileSaver: Future<String?> Function({required String suggestedFileName, required String content})?`
     - `interchangeFileOpener: Future<String?> Function({required List<String> allowedExtensions})?`
   - 原生桌面由宿主（`apps/studio_demo/lib/main.dart`）注入基于 `dart:io` 的实现；**macOS、Windows、Linux 在代码层共用同一组宿主注入端口接口**，但本轮仅在云端 Linux 验证，不宣称 macOS / Windows 真机通过。
   - **宿主未注入端口时（含 Web 或未配置的桌面宿主）**：页内「保存互通文件」「打开互通文件」按钮禁用，并显示「此平台未配置本地文件读写端口，请使用下方文本复制/粘贴互通」，原有文本导出与粘贴导入保持完全可用。导入前显示损失报告。
4. **P-028 与演示写入撤销历史的处理（联动组 A 第 1 项）**：
   - 硬件编码保持未启用，界面显示软件编码（`libx264`）。
   - 崩溃恢复面板改为读取当前工程的真实自动保存记录（无记录时显示空态，不再出现 `snap-ok` 演示日志）；队列恢复并入第 1 项。
   - **演示记录不再写入撤销历史**：Phase 11 硬件探测演示、Phase 12 合成压力往返审计演示、以及原 Phase 13 崩溃恢复演示记录均**不得再调用 `commitProfessional` 写入 Undo/Redo 历史**；真实崩溃恢复只读取并展示自动保存快照列表，用户主动选择恢复某快照时才按正常工程加载流程切换。

## 三、平台差异（按端分别列明）

| 平台 | 队列持久化 | 工程互通文件端口 | 诚实边界 |
| --- | --- | --- | --- |
| 原生桌面（云端 Linux 实测；macOS / Windows 代码共用） | 已保存工程写工程旁 `render_queue.json`；未保存写应用临时队列目录。 | 共用宿主注入的 `interchangeFileSaver` / `interchangeFileOpener` 接口。 | 仅云端 Linux 验证，不宣称 macOS / Windows 真机通过，不宣称硬件编码。 |
| Web（`apps/studio_web`） | 无工程旁路径；队列记录存浏览器 `localStorage`，键为 `studio.renderQueue.<draftId>`，提示可能被清理。 | 不注入本地文件端口；文件按钮禁用并提示原因，保持页内文本复制/粘贴互通。 | 本地编码不可用时保持失败与能力说明，不伪造导出成功。 |
| iOS / Android（移动端） | 未配置本地编码执行器与沙盒队列文件实测。 | 未注入桌面文件端口，回退页内文本互通。 | 布局尺寸测试不写成真机通过。 |

## 四、明确不做

- 不宣称硬件编解码、驱动或设备资格。
- 不宣称与外部商业软件无损互通。
- 不默认上传或使用云渲染。

## 五、文件边界与修改顺序（审核通过后才改）

1. `packages/studio_editor_ui/lib/professional_workbench_controller.dart`
2. `packages/studio_editor_ui/lib/workbench_session.dart`
3. `packages/studio_editor_ui/lib/export_rail_taskbar.dart`
4. `packages/studio_editor_ui/lib/proxy_prerender_workbench_bar.dart`
5. `packages/studio_editor_ui/lib/phase6_workbench_panels.dart`（Phase 11、12、13 区域）
6. `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`、`packages/studio_editor_ui/lib/desktop_workbench_shell.dart`（仅透传新增的 `interchangeFileSaver` / `interchangeFileOpener` 可选参数）
7. 新增定向测试；本规划文档。

**重叠文件先后顺序**：
- `professional_workbench_controller.dart`：在 **色轮 R4 → D4-r2 → D2-r2 → D3-r2 → D5-r2 → D6-r2** 之后修改（第 7 顺位），严禁与色轮 R4 并行。
- `phase6_workbench_panels.dart`：在 **D2-r2 → D3-r2 → D5-r2 → D6-r2** 之后修改（第 5 顺位）。
- `workbench_session.dart`：D2-r2 已明确本轮不改标记结构、不触碰该文件，故无并行冲突；若后续另立标记结构规划，须在 D7 之后进行。
- `studio_desktop_shell_app.dart`：先核对快捷键 R5 的本地改动，再由本稿透传互通文件端口。不得覆盖 `onKey` 里的冲突和抑制处理。
- `desktop_workbench_shell.dart`：先由 D8-r3 修改布局与工作区，再由本稿透传互通文件端口。两者不得并行。

## 六、测试矩阵

- **T1**：已保存工程入队重开后，未完成任务恢复为「中断」并可重试，已完成任务不重复发布；未保存工程与 Web 路径分别走对应存储并显示诚实提示。
- **T2**：预渲染执行器不可用时，脏区不变为 `valid`，不出现 `mem://` 或固定 `2048`；空区段显示空态。
- **T3**：修改片段调色或序列 `fileLut` 后，对应预渲染区段变脏。
- **T4**：注入 `interchangeFileSaver` / `interchangeFileOpener` 时可读写互通文件并展示损失报告；未注入时（含 Web）文件按钮禁用并提示原因，文本互通仍可用。
- **T5**：崩溃恢复面板读取真实自动保存记录（无 `snap-ok` 演示项），且崩溃恢复/硬件探测/压力审计操作不增加 Undo/Redo 撤销步数。
- **T6**：硬件编码显示未启用，输出编码器为软件编码。

## 共同不做

- 不启动已暂停的全量测试（组 A 第 5 项）和六端全量可视化交互测试（组 B 第 4 项）。两项保留在索引里，不写成已完成，本轮不编写这两套测试。
- 不改 Agent 时间线路由中仍缺载荷或进入路径的 `timeline.audio.appendAsset`、`timeline.clip.paste`、`timeline.nest.commitWriteback`，不伪造载荷。
- 不新增弹窗；当前页面能完成的在页内完成。
- 不合入 `main`，不提交，不推送。

## 诚实边界

只限云端 Linux 静态源码核对。本文件是待审规划，不是已实现能力。布局尺寸的 Widget 测试不写成 iOS、Android、macOS、Windows 真机通过。不宣称 PEC、HDR 实屏、硬件编解码或六端验收通过。
