# 组 B 规划：D7 渲染队列进程重启后输出名与 mix.f32 临时目录冲突消除（R1）

- **日期**：2026-12-30（Asia/Shanghai，UTC+8）
- **状态**：**R1，待四方审核（字幕导出、音频、跨端、美术设计 4/4 同意后方可编码；不合入 main）**。本稿只写规划，未修改产品代码。
- **源码基线**：/tmp/agent-repo 检出 7be8b0bfe4e2913be312b7d14f0f7a77de320a94（feat/studio-foundation-20261125 顶端，交接记录提交）。main 仍为 5b753f0df4f8fa6b2f4fc940017defd486822ab0。下文行号均按该基线核对。
- **路径缩写**：UI = packages/studio_editor_ui/lib，TEST = packages/studio_editor_ui/test，DEMO = apps/studio_demo/lib，WEB = apps/studio_web/lib。

---

## 一、现状核查（按 7be8b0bf 只读核对，未改 /tmp/agent-repo）

1. **台账原文**：docs/plans/HANDOFF.md:88：「D7：切换工程时清除渲染队列已按 R3 接入，代码推到 `0c713755`。代际计数只在内存中，进程重启后从 0 再起，跨启动的同名成片仍可能互相覆盖，这与改动前按任务编号命名的情况相同。同一代际内重复准备节目声音仍可能遇到留下的 `mix.f32`。」
2. **代际计数只在内存**：UI/professional_workbench_controller.dart:864 `int _renderQueueGeneration = 0;`，仅在 `resetRenderQueueForProjectSwitch()`（:883-884）递增；进程重启、重新打开草稿都不会递增。
3. **成片路径**：S1 视频分支 :4872 与纯音频分支 :5017 均为 `'$root/g$gen-${started.id}-${started.outputName}'`，其中 `root = renderOutputDirectory`（:4831）。DEMO/main.dart:383 将其设为 `'$root/media-cache/renders'`，是应用级共享目录，所有工程、所有草稿共用；WEB/main.dart:170 为虚拟根 `'web-export:/studio-renders'`，同样共享，并由 WEB/wasm_program_compositor.dart:418-422 以该路径作为字节暂存键。
4. **任务编号会回到 rq-1**：`enqueue`（:4680-4734）的 `outputName` 固定为 `'export-${preset.id.name}.${preset.container}'`（:4715）。仅当队列非空或 `_clearedJobIds` 非空时才显式挑选不冲突编号（:4694-4711）；否则 `nextId = null`，由 packages/studio_interchange/lib/src/render/render_queue.dart:140 生成 `rq-${++_id}`。`_clearedJobIds`（:862）只在内存中，`clear()` 会把 `_id` 归零（render_queue.dart:123-127）。
5. **复现路径**：启动后导出一个 h264 任务得到 `<renders>/g0-rq-1-export-h264.mp4`；退出应用；再次启动并打开同一草稿或另一草稿，若恢复出的可见队列为空（任务已清除，或该草稿从未导出），新任务仍为 `rq-1`、代际仍为 0，路径完全相同，编码直接覆盖上次成片。若上次任务仍在队列中被恢复，新任务编号会顺延，因此该缺陷是条件性的，但一旦发生即静默覆盖。
6. **mix.f32 临时目录**：节目声音准备目录为 `'$dir/g$gen'`（:4934、:5083，`dir = programAudioScratchDirectory`，DEMO/main.dart:393 为 `'$root/program-audio'`）。packages/studio_media/lib/audio_pipeline.dart:305 写入 `<directory>/mix.f32`，已存在即抛 `PCM_OUTPUT_MUST_BE_NEW`（:306）；成功提交后不删除，仅失败时删除（:536）。因此同一进程同一代际内第二次准备节目声音（第二个任务、重试、暂停后恢复再执行）会撞上残留文件；重启后 g0 目录同样残留上次进程的 `mix.f32`。监视器播放直接使用 `programAudioScratchDirectory` 根目录（UI/program_compositor_monitor.dart:602、:731），不带 `g$gen` 子目录。
7. **持久化与恢复**：队列经宿主注入的 `RenderQueueStoragePort`（:297-317）保存，桌面为 `<projectRoot>/render_queue.json` 或 `<appRoot>/unsaved-queues/<draftId>.json`（DEMO/main.dart:492-545），Web 为 localStorage 键 `studio.renderQueue.<draftId>`（WEB/web_sidecars.dart:91）。`serializeRenderQueueJson`（:1008-1041）只写 `schema`、`draftId`、`jobs`；`restoreRenderQueue`（:1060-1184）按草稿恢复，未完成任务恢复为 interrupted，已完成任务保留原 `outputPath`。队列文件按工程/草稿隔离，而成片目录是全局共享的，因此任何按工程保存的计数都不能保证跨工程唯一。
8. **既有测试约束**：TEST/group_b_d7_render_queue_project_switch_20261229_test.dart T5（:646-778）精确断言 `'\${outDir.path}/g$genB-rq-1-$jobBName'`（:718）、`'\${outDir.path}/g$genD-rq-1-$jobDName'`（:760、:769）以及节目声音目录 `['\${scratchDir.path}/g$genA', '\${scratchDir.path}/g$genB']`（:735-737）；:411、:444 的 `/renders/g0-rq-1-a-done.mp4` 是恢复夹具中的字符串。该文件共 10 项，TEST/capability_d7_interchange_render_20261228_test.dart 共 11 项。因此首个进程的命名必须保持 `g$gen-...` 与 `g$gen` 原样。
9. **Web 约束**：UI/professional_workbench_controller.dart 不导入 `dart:io`（:4-7 仅 dart:async、dart:convert、dart:math、dart:typed_data、dart:ui）。`renderPayloadExists`（:857）只在桌面注入（DEMO/main.dart:384-387），且要求文件长度大于 0，Web 未注入，不能作为跨端的存在性探测依据。

---

## 二、范围与非目标

### 本切片范围
1. 引入跨进程、跨工程、跨草稿的全局「启动序号」，使重启后的成片路径与节目声音临时目录不再与以往进程重合。
2. 同一进程同一代际内，每次准备节目声音使用独立临时子目录，消除残留 `mix.f32` 导致的 `PCM_OUTPUT_MUST_BE_NEW`。
3. 覆盖重试、暂停后恢复再执行、取消后再导出、恢复为 interrupted 后再执行等再次执行路径。
4. 新增定向测试，原样回归既有 D7 测试。

### 非目标
- 不修改 `RenderQueueStoragePort` 接口、DEMO/WEB 宿主、render_queue.dart、audio_pipeline.dart、schema、u3 白名单与任何既有测试文件。
- 不改变任务编号规则、`outputName`、队列持久化格式与恢复语义；不删除任何历史成片或临时文件。
- 不处理监视器在 `programAudioScratchDirectory` 根目录留下的 `mix.f32`（与导出子目录不同，另行评估）。
- 不处理两个应用进程同时运行并共享同一渲染目录的并发写入；不翻转诚实门。

---

## 三、目标设计

### 3.1 启动序号（持久化、全局）
- 在控制器内新增进程内字段 `_renderLaunchSerial`（未分配时为 null）与分配用 `Future`，保证同一控制器并发执行只分配一次。
- 首次需要生成成片路径或节目声音目录时，经现有 `renderQueueStorage` 读取保留草稿键 `studio-render-launch-serial`，调用 `readQueueJson(draftId: 'studio-render-launch-serial', projectRoot: '')`：桌面端 `projectRoot` 为空串时落到 `unsaved-queues` 目录（DEMO/main.dart:540-542），与是否打开已保存工程无关；Web 端按 draftId 取 localStorage 键（WEB/web_sidecars.dart:102）；内存端口同理（:346-355）。
- 解析 `{"schema":1,"kind":"renderLaunchSerial","serial":N}`。不存在视为上次序号 0；JSON 损坏、字段非法或读取抛错时，本次启动改用 `DateTime.now().microsecondsSinceEpoch` 作为序号（必然大于 1），并尽力写回，仍失败则只保留内存值。
- 本次序号 = 上次序号 + 1，先 `writeQueueJson(draftId: 'studio-render-launch-serial', projectRoot: '', jsonText: ...)` 成功后再用于命名；写入抛错时不得使用未落盘的序号，改用 `DateTime.now().microsecondsSinceEpoch` 作为本次序号，避免下次启动读到旧值后重复。
- 该保留键不会被 `restoreRenderQueue` 读取（它只读当前草稿），也不会被 `migrateUnsavedToProject` 迁移（只迁移当前草稿）。

### 3.2 路径规则（首个进程保持原样）
- 成片：序号为 1 时 `'$root/g$gen-${started.id}-${started.outputName}'`；序号大于 1 时 `'$root/g$gen-s$serial-${started.id}-${started.outputName}'`。扩展名仍在末尾，`endsWith('.m4a')` 类断言不受影响。
- 节目声音目录：序号为 1 且本进程本代际首次准备时 `'$dir/g$gen'`；否则 `'$dir/g$gen[-s$serial]-p$k'`，其中 `k` 为本进程内节目声音准备的递增序号（从 1 起，仅在需要后缀时附加）。
- 因此：同一启动内不同代际由 `g$gen` 区分（保持切工程隔离）；不同启动由 `-s$serial` 区分；同代际多次准备由 `-p$k` 区分。

### 3.3 重试、恢复、取消语义
- `retryRenderJob`（:1206-1210）只把 failed 任务放回 queued；恢复为 interrupted 的任务同样处于 failed 状态，重试同理。再次执行时重新计算路径：同一启动内重试沿用本启动序号，但节目声音目录取新的 `-p$k`；跨启动重试使用新的启动序号，不覆盖上次进程可能已写出的同名文件。
- `pauseRenderJob` / `resumeRenderJob`（:1230-1242）只改队列状态；恢复后再次执行按上一条处理。
- 取消（:7245-7259）不删除已写出的文件；之后的新任务因任务编号或启动序号不同而不会覆盖它。
- 已完成任务恢复后保留持久化的 `outputPath`，本切片不改写历史结果。

### 3.4 Web 兼容、Undo/Redo 与 u3 边界
- 只通过注入端口与纯 Dart 字符串、`DateTime` 实现，不引入 `dart:io`，不依赖 `renderPayloadExists`。
- 渲染队列执行不写 `_clips`、不压撤销栈；本切片不新增任何工程写入点，`u3` 零新增违规。
- 序号读写是异步的，`await` 之后必须再次调用 `_isStaleRenderExecution(gen, started.id)`（:876-877），切工程后不得继续写入。

---

## 四、修改文件清单（仅编码阶段修改，最小集合）

1. `packages/studio_editor_ui/lib/professional_workbench_controller.dart`：启动序号分配、:4872 与 :5017 成片路径、:4934 与 :5083 节目声音目录、进程内准备计数。
2. 新增 `packages/studio_editor_ui/test/group_b_d7_render_queue_restart_collision_20261230_test.dart`（T1–T5）。

---

## 五、测试与验收矩阵（T1–T6）

- **T1（重启后同名不覆盖）**：共享 `InMemoryRenderQueueStoragePort` 与同一输出目录；控制器 A 导出 audioOnly 得到 `g0-rq-1-...`并记录字节；模拟重启：新建会话与控制器 B，复用同一存储端口，清除或保持队列为空后导出，断言新路径含 `-s2-`、旧文件字节不变、新文件存在。再模拟第三次启动，断言 `-s3-`。
- **T2（跨工程与 Web 存储）**：重启后打开另一草稿导出，路径仍不与前一工程成片重合；`InMemoryRenderQueueStoragePort(isWeb: true)` 下重复 T1，断言序号写入 `studio.renderQueue.studio-render-launch-serial`。
- **T3（mix.f32 残留）**：用会在目录内创建 `mix.f32` 且文件已存在即抛 `PCM_OUTPUT_MUST_BE_NEW` 的假求值器；同一进程同一代际连续导出两个任务、失败后重试、暂停后恢复再执行均成功，且每次目录不同；重启后首次准备目录带 `-s2`，不命中上次残留。
- **T4（首启零变化与恢复结果）**：全新存储端口首次导出路径与目录严格等于 `g$gen-rq-1-<outputName>` 与 `g$gen`；已完成任务恢复后 `jobResults` 的 `outputPath` 与持久化值一致。
- **T5（存储异常与过期执行）**：保留键内容损坏时导出成功且路径带大于 1 的序号；在序号读取期间切换工程，旧执行不写入结果。
- **T6（回归与静态检查）**：原样重跑 TEST/capability_d7_interchange_render_20261228_test.dart（11 项）、TEST/group_b_d7_render_queue_project_switch_20261229_test.dart（10 项）及 TEST/preview_export_consistency 中的导出用例；TEST/u3_workbench_coverage_and_bypass_guard_20261224_test.dart 按零新增违规验收；`flutter analyze` 修改与新增文件 0 问题；`rg "dart:io"` 确认产品 UI 零导入。

---

## 六、诚实边界与流程守则

- 本稿为 R1，只读核查并起草规划；产品代码未修改，/tmp/agent-repo 保持干净。
- 启动序号依赖宿主注入的队列存储端口；未注入端口时无法跨启动记忆，行为与现状相同，不宣称已消除。
- 不宣称多进程并发写同一目录安全，不宣称真实桌面重启或真实浏览器已实测通过。
- 须经字幕导出、音频、跨端、美术设计 4/4 审核同意后方可编码；不合入 `main`。
