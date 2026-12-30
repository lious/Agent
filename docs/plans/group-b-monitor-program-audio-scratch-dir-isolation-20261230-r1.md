# 组 B 规划：监视器节目声音播放临时目录隔离（R1）

- **日期**：2026-12-30（Asia/Shanghai，UTC+8）
- **状态**：**R1，待四方审核（字幕导出、音频、跨端、美术设计 4/4 同意后方可编码；不合入 main）**。本稿只写规划，未修改产品代码。
- **源码基线**：`/tmp/agent-repo` 检出 `a641138ddd521387d2c2bd60816b1c7d16c1e165`（`feat/studio-foundation-20261125` 顶端，D7 运行中暂停/取消台账提交；`main` 仍为 `5b753f0df4f8fa6b2f4fc940017defd486822ab0`）。下文行号均按该基线只读核对。
- **路径缩写**：`UI = packages/studio_editor_ui/lib`，`TEST = packages/studio_editor_ui/test`，`SDK = packages/studio_sdk/lib`，`MEDIA = packages/studio_media/lib`。
- **台账承接**：`docs/plans/HANDOFF.md:89` 已登记本项为独立小切片——「监视器根目录 `mix.f32` 不在该切片范围内（留作下一独立小切片：`program_compositor_monitor.dart:602, 726-731` 为每次准备分配独立子目录）」。

---

## 一、现状核查（只读核对 `a641138d`）

1. **监视器调用点**：`UI/program_compositor_monitor.dart:602` 读取 `final dir = widget.session.professional.programAudioScratchDirectory;`，`:636` 判空后，`:726-732` 直接把根目录 `dir` 传给 `evaluator.prepareProgramAudio(..., directory: dir)`。
2. **底层严格新建约定**：
   - `SDK/product_shell_program_audio_evaluator.dart:239-241` 在传入的 `directory` 不存在时自动 `dir.createSync(recursive: true)`，再把 `dir.path` 传给 `media.prepareAudioAsync`。
   - `MEDIA/audio_pipeline.dart:304-306` 检查 `File('${dir.path}/mix.f32').existsSync()`，只要已存在就抛出 `StudioException('PCM_OUTPUT_MUST_BE_NEW')`；混音提交成功后不删除 `mix.f32`（`:536` 仅在 `!committed` 时清理）。
3. **四类真实触发路径**：
   - **暂停后再播放**：`:624-632` 显式暂停清空 `_programAudioTransportActive` 与 `_lastProgramAudioPrepareFingerprint`，再次播放时重进 `:726`，根目录已有首次留下的 `mix.f32`，必抛 `PCM_OUTPUT_MUST_BE_NEW`，`:827-834` 与 `:865-867` 将 `_playedProgramAudio` 置 `false` 并在状态栏显示「节目帧已合成；节目声音求值失败：…」。
   - **播放中实时改音频参数（`needsReprepare`）**：`:685-697` 播放中调整片段增益/静音、轨静音/独奏/推子、混音器 DSP/两遍 LUFS、总线拓扑或音频增益曲线时触发重算，重进 `:726` 同样命存量根目录 `mix.f32` 报错。
   - **监视器重建（布局切换 / `dispose` → 重新挂载）**：新 `State` 实例首次播放重用同一 `programAudioScratchDirectory` 时，若序列号仅存在实例字段中会归零撞目录。
   - **进程重启后复用持久化临时目录**：若目录名仅用从 1 起步的纯序号（如 `monitor-p1`），重启后首次播放就会与上次进程留下的 `monitor-p1/mix.f32` 冲突。
4. **导出侧对照**：`UI/professional_workbench_controller.dart:953-962` `_nextProgramAudioScratchDir` 已为渲染队列导出分配 `g$gen` / `g$gen-p$k` / `g$gen-s$serial-p$k` 子目录，均以 `g` 开头；本切片监视器子目录采用 `monitor-` 前缀，与导出侧命名空间完全不相交。
5. **既有测试兼容性核查**：全仓库 `rg` 已核对 `packages/studio_editor_ui/test/` 下所有 `programAudioScratchDirectory` 与 `prepareProgramAudio` 测试，没有任何既有测试对监视器传入的 `directory` 做 `equals(root)` 精确相等断言；`s3_monitor_plays_program_audio_test.dart:220` 断言 `endsWith('mix.f32')`，子目录方案完全兼容。
6. **u3 与 Web 约束**：`UI/program_compositor_monitor.dart:1-31` 当前零 `import 'dart:io'`，不触碰 `_clips` / `_tracks` / `_professional` / `commitProfessional(` 写入点。本切片仅使用纯内存 `int` 与 `DateTime.now().microsecondsSinceEpoch` 拼接路径字符串，保持零 `dart:io`、零 `u3` 变更。

---

## 二、问题定义

监视器每次调用 `prepareProgramAudio` 都直接复用 `programAudioScratchDirectory` 根目录，导致首次播放留下 `<root>/mix.f32` 后，后续任何重算（暂停再播、播放中调音参数、重建监视器、进程重启复用目录）全部被底层 `PCM_OUTPUT_MUST_BE_NEW` 拒绝，节目声音彻底静音并报错。

---

## 三、设计（仅 `UI/program_compositor_monitor.dart`）

### 3.1 进程级单调子目录分配器（纯函数 + 进程静态计数，零 `dart:io`）
- 在 `UI/program_compositor_monitor.dart` 新增纯函数（供运行时与单测共用）：
  ```dart
  /// Formats an isolated scratch subdirectory under [rootDirectory] for a single
  /// monitor `prepareProgramAudio` call so leftover `mix.f32` files never trigger
  /// `PCM_OUTPUT_MUST_BE_NEW`.
  String formatMonitorProgramAudioScratchDirectory(
    String rootDirectory, {
    required int runEpochUs,
    required int sequence,
  })
  ```
  - 规范化 `rootDirectory` 尾部多余路径分隔符（`/` 或 `\`）：当去尾后非空且不是 Windows 盘符根（如 `C:`）时去掉尾部 `/` / `\`，再以 `/` 拼接 `monitor-r$runEpochUs-p$sequence`（若原始路径仅含 `/` 根则生成 `/monitor-r$runEpochUs-p$sequence`；若为 `C:\` 盘符根则生成 `C:\monitor-r$runEpochUs-p$sequence` 或保留分隔符不拼出 `C:monitor-...`）。
  - 命名格式 `monitor-r$runEpochUs-p$sequence` 具备四重隔离：
    1. **与导出侧隔离**：导出子目录前缀为 `g`（`g$gen` / `g$gen-p$k` / `g$gen-s$serial-p$k`），监视器前缀为 `monitor-`，永不重名。
    2. **同实例多次准备隔离**：每次进入 `prepareProgramAudio` 前同步递增静态计数 `++_monitorProgramAudioPrepSeq`（在 `await` 之前完成，并发/重入也不会拿到同一目录）。
    3. **监视器重建 / 多监视器隔离**：`_monitorProgramAudioPrepSeq` 为 `_ProgramCompositorMonitorState` 的 `static int`，`dispose()` → 重新挂载或多监视器共用同一 `programAudioScratchDirectory` 时绝不归零。
    4. **跨进程重启隔离**：`_monitorProgramAudioRunEpochUs` 为 `static final int`（初始化为 `DateTime.now().microsecondsSinceEpoch`），进程重启后复用持久化临时根目录时不会与上次进程的 `monitor-r<old>-p1` 撞车。

### 3.2 调用点接入（`:725-732`）
- 在 `UI/program_compositor_monitor.dart:_syncProgramAudio` 调用 `evaluator.prepareProgramAudio` 前，同步生成：
  ```dart
  final prepDir = formatMonitorProgramAudioScratchDirectory(
    dir,
    runEpochUs: _monitorProgramAudioRunEpochUs,
    sequence: ++_monitorProgramAudioPrepSeq,
  );
  ```
- 将 `:731` 的 `directory: dir` 改为 `directory: prepDir`。
- 其余逻辑（指纹短路、播放/暂停/seek/shuttle 语义、`lastProgramAudioEvaluation` 赋值、错误状态显示）全部保持原样不动。

### 3.3 不做的事
- 不修改 `MEDIA/audio_pipeline.dart` 的 `PCM_OUTPUT_MUST_BE_NEW` 契约，不修改 `SDK/product_shell_program_audio_evaluator.dart`（其 `:239-241` 已递归建目录）。
- 不引入 `dart:io`，不在 UI 层扫描或删除历史临时目录（临时目录清理属于宿主生命周期策略，见 §六）。
- 不修改渲染队列导出路径命名，不触碰诚实门与 `u3` 写入点。

---

## 四、文件边界

| 文件 | 改动 |
| --- | --- |
| `UI/program_compositor_monitor.dart` | 新增 `formatMonitorProgramAudioScratchDirectory` 与进程级静态 `_monitorProgramAudioRunEpochUs` / `_monitorProgramAudioPrepSeq`；`:731` 传入 `prepDir` |
| `TEST/group_b_monitor_program_audio_scratch_dir_20261230_test.dart`（新增） | T1–T5 专项用例 |

---

## 五、测试计划（T1–T6）

- **T1 暂停 → 再播放不撞 `mix.f32`**：构造镜像 `audio_pipeline.dart` 行为的真实落盘替身（在传入 `directory` 自动 `createSync(recursive: true)` 并创建 `mix.f32`，已存在则抛 `PCM_OUTPUT_MUST_BE_NEW` 且成功后不删文件）。挂载 `ProgramCompositorMonitor`，播放（成功，`debugPlayedProgramAudio == true`）→ 暂停 → 再次播放（成功，无 `PCM_OUTPUT_MUST_BE_NEW` 报错，两次目录均位于 `root/monitor-r...-p...` 且互不相同）。
- **T2 播放中实时调音频参数（`needsReprepare`）不撞 `mix.f32`**：播放中修改片段静音 / 增益或轨推子触发重算，验证重算成功、无 `PCM_OUTPUT_MUST_BE_NEW`、新旧 `mix.f32` 落在不同子目录且 `_status == null`。
- **T3 监视器卸载重建（`dispose` → 重新挂载）不撞 `mix.f32`**：同一 `programAudioScratchDirectory` 下先挂载播放并卸载，再挂载新的 `ProgramCompositorMonitor` 播放，验证序列号不归零、不撞目录且成功播放。
- **T4 路径格式化纯单测（跨平台 + 命名隔离）**：覆盖 POSIX 路径（无尾斜杠、带尾斜杠、根目录 `/`）、Windows 路径（`C:\tmp\scratch\`、`C:\`）、不同 `runEpochUs`（模拟跨进程重启）生成互不重名目录，且前缀为 `monitor-` 不与导出 `g$gen` 冲突。
- **T5 与导出共存隔离**：同一 `programAudioScratchDirectory` 下既运行监视器播放又运行控制器导出，两者子目录前缀分离（`monitor-r...` vs `g0...`），互不触发 `PCM_OUTPUT_MUST_BE_NEW`。
- **T6 回归与守卫**：
  - `TEST/preview_export_consistency/s3_monitor_plays_program_audio_test.dart`
  - `TEST/preview_export_consistency/s3_program_audio_applies_clip_static_gain_test.dart`
  - `TEST/preview_export_consistency/s3_program_audio_applies_clip_mute_and_track_solo_test.dart`
  - `TEST/preview_export_consistency/g55_l2_scrub_coalesce_20261224_test.dart`
  - `TEST/preview_export_consistency/g56_l3b_shuttle_audio_mute_20261224_test.dart`
  - `TEST/pec/g54_live_playback_clock_and_stepping_20261224_test.dart`
  - `TEST/u3_workbench_coverage_and_bypass_guard_20261224_test.dart`（0 新增违规）
  - `flutter analyze` 改动与新增 2 个文件 0 问题；`UI/program_compositor_monitor.dart` 零 `dart:io` 导入。

---

## 六、非目标与已知边界

1. **历史临时子目录回收**：每次播放/重算会新增一个 `monitor-r<epoch>-p<seq>/mix.f32` 子目录；UI 层保持零 `dart:io`，不负责定时清理或回收旧子目录，由桌面宿主在启动/退出或临时目录策略中统一清理。
2. **极端时钟回拨**：若主机系统时钟在进程重启前后恰好回拨到同一微秒值，理论上可能生成相同 `runEpochUs`；实际发生概率极低，本切片不为此引入异步磁盘存储。
3. **不宣称真机 PulseAudio 播放验收**：本机缺少 `libstudio_media.so`，测试通过真实落盘 `mix.f32` 替身验证目录隔离与 `PCM_OUTPUT_MUST_BE_NEW` 消除，不宣称 native C++ 音频回放验收。
