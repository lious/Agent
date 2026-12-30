# 组 B 规划：D7 渲染队列进程重启后输出名与 mix.f32 临时目录冲突消除（R2）

- **日期**：2026-12-30（Asia/Shanghai，UTC+8）
- **状态**：**R2，待四方复审（字幕导出、音频、跨端、美术设计 4/4 同意后方可编码；不合入 main）**。本稿只写规划，未修改产品代码。
- **源码基线**：远端 feat/studio-foundation-20261125 顶端 cb7e61eedc20b5faba1d08db9c70322cd17f625a（R1 规划提交，父提交 7be8b0bfe4e2913be312b7d14f0f7a77de320a94）。main 仍为 5b753f0df4f8fa6b2f4fc940017defd486822ab0。下文行号均按该基线核对。
- **路径缩写**：UI = packages/studio_editor_ui/lib，TEST = packages/studio_editor_ui/test，DEMO = apps/studio_demo/lib，WEB = apps/studio_web/lib。
- **相对 R1 修订**：闭合跨端 R1 必改项（在 §二 与 §六 如实写明：为兼容既有 T5 精确断言，从旧版本升级后的首次启动在保留键尚未建立前仍可能撞上旧版本残留成片或 `g0/mix.f32`，自落盘保留键后的第二次启动起彻底消除）；采纳四方全部非阻塞建议（`renderQueueStorage == null` 固定 `serial = 1` 不走时间戳回退、`serial <= 0` 或非整型视为字段非法回退微秒时间戳、按代际跟踪首次准备且在调用 `prepareProgramAudio` 前同步递增 `k`、定死 `serial > 1` 统一使用 `g$gen-s$serial-p$k`、说明分配 Future 为控制器级并统一 §四/§五 编号）。

---

## 一、现状核查（按 7be8b0bf / cb7e61ee 只读核对，未改 /tmp/agent-repo）

1. **台账原文**：docs/plans/HANDOFF.md:88：「D7：切换工程时清除渲染队列已按 R3 接入，代码推到 `0c713755`。代际计数只在内存中，进程重启后从 0 再起，跨启动的同名成片仍可能互相覆盖，这与改动前按任务编号命名的情况相同。同一代际内重复准备节目声音仍可能遇到留下的 `mix.f32`。」
2. **代际计数只在内存**：UI/professional_workbench_controller.dart:864 `int _renderQueueGeneration = 0;`，仅在 `resetRenderQueueForProjectSwitch()`（:883-884）递增；进程重启、重新打开草稿都不会递增。
3. **成片路径**：S1 视频分支 :4872 与纯音频分支 :5017 均为 `'$root/g$gen-${started.id}-${started.outputName}'`，其中 `root = renderOutputDirectory`（:4831）。DEMO/main.dart:383 为应用级共享目录 `'$root/media-cache/renders'`；WEB/main.dart:170 为共享虚拟根 `'web-export:/studio-renders'`，由 WEB/wasm_program_compositor.dart:418-422 以该路径作字节暂存键。
4. **任务编号会回到 rq-1**：`enqueue`（:4680-4734）的 `outputName` 固定为 `'export-${preset.id.name}.${preset.container}'`（:4715）。当恢复出的可见队列为空且内存 `_clearedJobIds` 为空时，新任务回到 `rq-1`、代际回到 0，直接静默覆盖上次进程成片。
5. **mix.f32 临时目录**：节目声音准备目录为 `'$dir/g$gen'`（:4934、:5083）。packages/studio_media/lib/audio_pipeline.dart:305-306 写入 `<directory>/mix.f32`，已存在即抛 `PCM_OUTPUT_MUST_BE_NEW`；成功提交后不删除，导致同代际第二次准备（连续导出、重试、暂停恢复）或重启后 `g0` 均撞上残留文件。监视器播放直接用 `programAudioScratchDirectory` 根目录（UI/program_compositor_monitor.dart:602、:731）。
6. **持久化与既有测试约束**：全部 `RenderQueueStoragePort` 实现（DEMO 文件、WEB localStorage、内存与测试替身）在 `projectRoot: ''` + `draftId: 'studio-render-launch-serial'` 下均落入应用级共享空间，不被 `restoreRenderQueue` 恢复或 `migrateUnsavedToProject` 迁移。既有 T5（TEST/group_b_d7_render_queue_project_switch_20261229_test.dart:718、735-737、760、769）精确断言首次启动的 `g$gen-rq-1-<outputName>` 与 `['$scratch/g$genA', '$scratch/g$genB']`。

---

## 二、范围与非目标

### 本切片范围
1. 引入跨进程、跨工程、跨草稿的全局「启动序号」，使首次启动建立保留键后的每一次后续启动，其成片路径与节目声音临时目录均不再与以往启动重合。
2. 同一进程同一代际内，每次准备节目声音使用独立临时子目录，消除残留 `mix.f32` 导致的 `PCM_OUTPUT_MUST_BE_NEW`。
3. 覆盖重试、暂停后恢复再执行、取消后再导出、恢复为 interrupted 后再执行等再次执行路径。
4. 新增定向测试，原样回归既有 D7 测试。

### 非目标
- 不修改 `RenderQueueStoragePort` 接口、DEMO/WEB 宿主、render_queue.dart、audio_pipeline.dart、schema、u3 白名单与任何既有测试文件。
- 不改变任务编号规则、`outputName`、队列持久化格式与恢复语义；不删除任何历史成片或临时文件。
- 为保持既有 T5 精确断言零改动通过，**从旧版本升级到本版本的首次启动**（保留键尚未建立）仍沿用 `g$gen-<id>-<outputName>` 与 `g$gen`，不保证避开旧版本升级前残留的成片或 `program-audio/g0/mix.f32`；自首次启动落盘保留键后的第二次启动起彻底消除。
- 不处理监视器根目录 `mix.f32`、多进程并发共享同一渲染目录，不翻转诚实门。

---

## 三、目标设计

### 3.1 启动序号（持久化、全局、控制器级单次分配）
- 在控制器内新增进程内字段 `int? _renderLaunchSerial` 与控制器级分配 `Future<int>? _renderLaunchSerialFuture`，保证同一控制器内只分配一次（适用于常规同进程单控制器）。
- 当 `renderQueueStorage == null` 时，固定返回 `serial = 1`（不走时间戳回退），保证未注入存储端口的既有测试与行为不变，同时同进程同代际多次准备仍生效 `-p$k` 隔离。
- 当 `renderQueueStorage != null` 时，读取保留草稿键 `studio-render-launch-serial`（`readQueueJson(draftId: 'studio-render-launch-serial', projectRoot: '')`）：
  - 不存在视为上次序号 `0`，本次序号 = `1`；
  - 解析 `{"schema":1,"kind":"renderLaunchSerial","serial":N}`，其中 `N` 必须为整型且 `N > 0`，本次序号 = `N + 1`；
  - JSON 损坏、字段非法（含非整型或 `N <= 0`）或读取抛错时，本次序号改用 `DateTime.now().microsecondsSinceEpoch`（必然大于 1）。
- 先执行 `writeQueueJson(draftId: 'studio-render-launch-serial', projectRoot: '', jsonText: ...)`；写入成功后再用该序号命名；若写入抛错，不得使用未落盘的递增序号，改用 `DateTime.now().microsecondsSinceEpoch` 作为本次序号（避免下次启动读到旧值后重复）。

### 3.2 路径与节目声音目录规则（确定唯一且兼容 T5）
- **成片路径**：
  - `serial == 1`：`'$root/g$gen-${started.id}-${started.outputName}'`；
  - `serial > 1`：`'$root/g$gen-s$serial-${started.id}-${started.outputName}'`（扩展名仍在末尾，字幕旁挂/烧录与 `.m4a`/`.mp4` 断言不受影响）。
- **节目声音临时目录**：
  - 控制器维护 `final Set<int> _programAudioPreparedGenerations = <int>{};` 与进程内单调计数 `int _programAudioPrepSeq = 0;`；每次在调用 `prepareProgramAudio` **之前同步递增** `final int k = ++_programAudioPrepSeq;`（防止切工程新旧执行重叠拿到同一 `k`）：
  - `serial == 1` 且 `_programAudioPreparedGenerations.add(gen)` 为 `true`（该代际首次准备）：`'$dir/g$gen'`（精确通过 T5 的 `['$scratch/g$genA', '$scratch/g$genB']`）；
  - `serial == 1` 且该代际非首次准备：`'$dir/g$gen-p$k'`；
  - `serial > 1`（无论是否该代际首次准备）：统一 `'$dir/g$gen-s$serial-p$k'`。

### 3.3 重试、恢复、取消语义
- `retryRenderJob`（:1206-1210）与 `pauseRenderJob` / `resumeRenderJob`（:1230-1242）再次执行时重新计算路径：同一启动内重试/恢复沿用本启动序号，节目声音目录同步取新 `k`；跨启动重试使用新的启动序号。
- 取消（:7245-7259）不删除已写出文件；已完成任务恢复后保留持久化的 `outputPath`，不改写历史结果。

### 3.4 Web 兼容、Undo/Redo 与 u3 边界
- 纯 Dart 字符串、`DateTime` 与注入端口，零 `dart:io`，不依赖 `renderPayloadExists`。
- 不写 `_clips`、不压撤销栈，`u3` 零新增违规。
- 序号读写 `await` 之后必须再次调用 `_isStaleRenderExecution(gen, started.id)`（:876-877），切工程后不得继续写入。

---

## 四、修改文件清单（仅编码阶段修改，最小集合）

1. `packages/studio_editor_ui/lib/professional_workbench_controller.dart`：控制器级启动序号分配、:4872 与 :5017 成片路径、:4934 与 :5083 节目声音目录与按代际/同步递增准备计数。
2. 新增 `packages/studio_editor_ui/test/group_b_d7_render_queue_restart_collision_20261230_test.dart`（承载 §五 中的 T1–T5；T6 为原样回归既有测试与静态检查）。

---

## 五、测试与验收矩阵（T1–T6）

- **T1（重启后同名不覆盖）**：共享 `InMemoryRenderQueueStoragePort` 与同一输出目录；控制器 A 导出得到 `g0-rq-1-...` 并记录字节；模拟重启新建会话与控制器 B 复用同一端口，队列为空下导出，断言新路径含 `-s2-`、旧文件字节不变、新文件存在；第三次启动断言 `-s3-`。
- **T2（跨工程与 Web 存储）**：重启后打开另一草稿导出路径不重合；`InMemoryRenderQueueStoragePort(isWeb: true)` 下重复 T1，断言保留键写入 `studio.renderQueue.studio-render-launch-serial`。
- **T3（mix.f32 残留）**：用会在目录内创建 `mix.f32` 且已存在即抛 `PCM_OUTPUT_MUST_BE_NEW` 的假求值器；同进程同代际连续导出两任务、失败后重试、暂停后恢复再执行均成功且目录各不相同（首启依次 `g0`、`g0-p2` 等）；重启后首次准备目录为 `g0-s2-p1`，不命中上次残留；`renderQueueStorage == null` 时按 `serial = 1` 运行且同代际第二次准备仍切到 `g0-p2`。
- **T4（首启零变化与恢复结果）**：全新存储端口首次导出路径与多代际首次目录严格等于 `g$gen-rq-1-<outputName>` 与 `g$gen`；已完成任务恢复后 `jobResults` 的 `outputPath` 与持久化值一致。
- **T5（存储异常与过期执行）**：保留键损坏、`serial <= 0` 或写回抛错时导出仍成功且路径带大于 1 的微秒时间戳序号；序号读取期间切换工程，旧执行经 `_isStaleRenderExecution` 拦下不写结果。
- **T6（回归与静态检查）**：原样重跑 TEST/capability_d7_interchange_render_20261228_test.dart（11 项）、TEST/group_b_d7_render_queue_project_switch_20261229_test.dart（10 项）及 TEST/preview_export_consistency 导出用例；TEST/u3_workbench_coverage_and_bypass_guard_20261224_test.dart 按零新增违规验收；`flutter analyze` 修改与新增文件 0 问题；产品 UI 零 `dart:io`。

---

## 六、诚实边界与流程守则

- 本稿为 R2，只读核查并修订规划；产品代码未修改，/tmp/agent-repo 保持干净。
- **升级首启边界**：为保持既有 T5 精确断言不变，从旧版本升级到本版本的**第一次启动**（保留键尚未建立）仍使用旧命名，可能与升级前旧版本残留成片或 `program-audio/g0/mix.f32` 冲突；自落盘保留键后的第二次启动起彻底消除。
- 未注入 `renderQueueStorage` 时固定按 `serial = 1`（同进程 `-p$k` 生效，但不跨启动记忆）；不宣称多进程并发写同一目录安全，不宣称真实桌面重启或真实浏览器已实测通过。
- 须经字幕导出、音频、跨端、美术设计 4/4 审核同意后方可编码；不合入 `main`。
