# 组 B 规划：桌面宿主启动清理 `program-audio` 历史临时目录（R1）

- **日期**：2026-12-30（Asia/Shanghai，UTC+8）
- **状态**：**R1，待四方审核（字幕导出、音频、跨端、美术设计 4/4 同意后方可编码；不合入 main）**。本稿只写规划，未修改产品代码。
- **源码基线**：`/tmp/agent-repo` 检出 `0324637146e19377dedea72df4992d4c367fed01`（`feat/studio-foundation-20261125` 顶端，监视器临时目录隔离台账提交；`main` 仍为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`）。下文行号均按该基线只读核对。
- **路径缩写**：`APP = apps/studio_demo/lib`，`APPTEST = apps/studio_demo/test`。
- **台账承接**：`docs/plans/HANDOFF.md:58, 89` 已记录诚实边界——「`apps/studio_demo/lib/main.dart` 当前尚未自动清理历史 `monitor-r*` 子目录，留待后续宿主清理切片」。

---

## 一、现状核查（只读核对 `03246371`）

1. **桌面宿主路径注入**：`APP/main.dart:120-123` 初始化数据根目录 `root`（`STUDIO_DEMO_DATA_DIR` 或 `${Directory.systemTemp.path}/studio-foundation-demo`），`:393` 固定将 `programAudioScratchDirectory: '$root/program-audio'` 传给桌面壳。
2. **磁盘堆积现状**：
   - 监视器每次播放或播放中实时调音频参数重算都会在 `$root/program-audio/` 下新建 `monitor-r<epochUs>-p<seq>/mix.f32`（`packages/studio_editor_ui/lib/program_compositor_monitor.dart`）；
   - 渲染队列每次导出准备会新建 `g<gen>/mix.f32`、`g<gen>-p<k>/mix.f32` 或 `g<gen>-s<serial>-p<k>/mix.f32`（`packages/studio_editor_ui/lib/professional_workbench_controller.dart:953-962`）；
   - 旧版本升级前还可能在根目录遗留 `mix.f32` 与 `region-<n>.f32`（`packages/studio_media/lib/audio_pipeline.dart:305, 331`）。
   - 48 kHz 双声道 float32 PCM 约 23 MB/分钟，当前宿主启动/退出均未清理，长期运行会在 `$root/program-audio` 持续累积磁盘占用。
3. **跨端与 Web 约束**：`packages/studio_editor_ui` 严禁引入 `dart:io`；本切片全部放在桌面原生宿主包 `apps/studio_demo`（该包本来就是桌面原生入口，已使用 `dart:io`），零触碰 `packages/studio_editor_ui`、`apps/studio_web` 及 `u3` 守卫写入点。

---

## 二、问题定义

桌面宿主 `studio_demo` 重启后，前次进程留在 `$root/program-audio` 下的所有 `monitor-r*`、`g*` 临时子目录与旧版根目录 `mix.f32` / `region-*.f32` 永久残留，持续消耗用户磁盘空间。

---

## 三、设计（仅 `apps/studio_demo`）

### 3.1 新增白名单启动清理工具 `APP/program_audio_scratch_cleanup.dart`
- 定义结果值对象 `ProgramAudioScratchCleanupReport`：
  - `int removedSubdirectories`
  - `int removedRootFiles`
  - `int skippedEntries`
  - `int failedEntries`
- 定义同步启动清理函数（在 `runApp` 之前执行，此时本进程尚未启动任何监视器播放或导出任务）：
  ```dart
  ProgramAudioScratchCleanupReport cleanupStaleProgramAudioScratchDirectory(
    String scratchRoot,
  )
  ```
- **严格安全边界（绝不误删用户文件或越界跟随符号链接）**：
  1. 若 `scratchRoot.trim().isEmpty`、路径不存在，或 `FileSystemEntity.typeSync(scratchRoot, followLinks: false) != FileSystemEntityType.directory`（例如不存在、普通文件或**符号链接**），直接返回全 0 报告，不做任何删除。
  2. 以 `Directory(scratchRoot).listSync(followLinks: false)` 仅枚举顶层条目；若 `listSync` 抛出 `FileSystemException`，捕获后返回 `failedEntries: 1`（绝不阻断宿主启动）。
  3. 对每个顶层条目用 `FileSystemEntity.typeSync(entity.path, followLinks: false)` 判类型，并取末段名称 `basename`（同时按 `/` 与 `\` 分割，兼容 POSIX 与 Windows）：
     - **`FileSystemEntityType.link`（符号链接）**：一律跳过（`skippedEntries++`），绝不删除或跟随。
     - **`FileSystemEntityType.directory`（普通子目录）**：仅当名称**精确匹配**以下两类白名单正则时才 `Directory(entity.path).deleteSync(recursive: true)`：
       - 监视器临时子目录：`RegExp(r'^monitor-r\d+-p\d+$')`
       - 导出临时子目录：`RegExp(r'^g\d+(?:-s\d+)?(?:-p\d+)?$')`
       - 其他任意目录名称一律跳过（`skippedEntries++`）。
     - **`FileSystemEntityType.file`（普通文件）**：仅当名称**精确匹配**旧版根目录遗留音频临时文件 `RegExp(r'^(?:mix|region-\d+)\.f32$')` 时才 `File(entity.path).deleteSync()`；其他任意文件一律跳过（`skippedEntries++`）。
     - 删除单个条目时若抛出 `FileSystemException`（权限不足、文件占用等），捕获后 `failedEntries++` 并继续清理其余条目，绝不抛出未捕获异常影响启动。

### 3.2 接入 `APP/main.dart`
- 在 `APP/main.dart` 提取常量/局部变量 `final programAudioScratchDirectory = '$root/program-audio';`（紧随 `:123 Directory(root).createSync(recursive: true);` 之后），在 `runApp` 之前调用 `cleanupStaleProgramAudioScratchDirectory(programAudioScratchDirectory);`，并将 `:393` 的 `programAudioScratchDirectory:` 复用该变量。
- 不改动 `APP/main.dart` 中任何既有 `S1NativeCpuFrameSource` / `NativeProductShellProgramAudioEvaluator` / `resolveBlobFile` / `exportMediaSnapshotCopier` / `rgbaToYuv420` 接线。

### 3.3 不做的事
- 不改 `packages/studio_editor_ui`（保持零 `dart:io`）、不改 `apps/studio_web`、不改 `audio_pipeline.dart`。
- 不做运行中后台定时清理（避免误删当前正在回放或导出中的 `mix.f32`）。
- 不增加多进程文件锁（单实例桌面宿主约定，多进程共享同一 `STUDIO_DEMO_DATA_DIR` 边界在 §六 如实说明）。

---

## 四、文件边界

| 文件 | 改动 |
| --- | --- |
| `APP/program_audio_scratch_cleanup.dart`（新增） | `ProgramAudioScratchCleanupReport` 与 `cleanupStaleProgramAudioScratchDirectory` 白名单清理实现 |
| `APP/main.dart` | 导入 `program_audio_scratch_cleanup.dart`，在启动阶段 `Directory(root).createSync(recursive: true)` 后清理 `'$root/program-audio'` 并复用于 `:393` |
| `APPTEST/program_audio_scratch_cleanup_20261230_test.dart`（新增） | T1–T5 专项用例 |

---

## 五、测试计划（T1–T6）

- **T1 白名单清理命中**：在临时 `program-audio` 目录创建 `monitor-r1735560000000000-p1/mix.f32`、`monitor-r1735560000000000-p2/region-0.f32`、`g0/mix.f32`、`g1-p3/mix.f32`、`g2-s4-p5/mix.f32`、根目录 `mix.f32` 与 `region-0.f32`。执行清理后全部删除，报告 `removedSubdirectories == 5`、`removedRootFiles == 2`、`skippedEntries == 0`、`failedEntries == 0`。
- **T2 非白名单安全保留**：同目录下创建无关子目录（`user-notes/`、`monitor-custom/`、`g-bad/`、`g0-extra/`）与无关文件（`keep.txt`、`mix.f32.bak`、`notes.json`）。执行清理后全部完好保留，`skippedEntries == 7`。
- **T3 符号链接安全边界**：
  1. 顶层符号链接目录（名为 `monitor-r1-p1` 指向外部真实目录）与顶层符号链接文件（名为 `mix.f32` 指向外部真实文件）：均被跳过，外部目标目录/文件完好无损。
  2. `scratchRoot` 本身是指向外部目录的符号链接：直接返回全 0 报告，外部目标内任何匹配名称均不被删除。
- **T4 空路径 / 不存在路径 / 普通文件根路径**：传入 `''`、不存在目录、普通文件路径均安全返回全 0 报告且不抛错。
- **T5 `main.dart` 接线源码校验**：断言 `apps/studio_demo/lib/main.dart` 引入并调用 `cleanupStaleProgramAudioScratchDirectory`，且调用位于 `runApp(` 之前。
- **T6 回归与守卫**：
  - `APPTEST/program_audio_scratch_cleanup_20261230_test.dart` 全通过；
  - `APPTEST/program_compositor_product_wiring_test.dart` 全通过；
  - `APPTEST/workspace_layouts_file_storage_test.dart` 全通过；
  - `flutter analyze` 改动与新增 3 个文件 0 问题（不推送 `apps/studio_demo/analysis_options.yaml`）。

---

## 六、非目标与已知边界

1. **多实例并发共享同一 `STUDIO_DEMO_DATA_DIR`**：若用户同时开启两个指向同一 `STUDIO_DEMO_DATA_DIR` 的 `studio_demo` 进程，后启动进程的启动清理会删掉前一个进程仍在使用的 `monitor-r*` / `g*` 目录；当前桌面宿主按单实例设计，不引入跨进程锁。
2. **单次长会话内累积**：本次仅做启动清理，不清理单次进程运行期间不断产生的历史 `monitor-r*` 子目录；单次会话内播放/重算频率极高时的运行中 LRU 回收留待后续切片按需处理。
3. **只覆盖 `studio_demo` 宿主**：其他未开平台宿主（I-016–I-020）暂不改动。
