# 组 B 规划：D7 运行中渲染任务暂停 / 取消后的执行收尾状态安全（R3）

- **日期**：2026-12-30（Asia/Shanghai，UTC+8）
- **状态**：**R3，待四方复核（字幕导出、音频、跨端、美术设计 4/4 同意后方可编码；不合入 main）**。本稿只写规划，未修改产品代码。
- **源码基线**：`/tmp/agent-repo` 检出 `31aacd2024eb76ff1cde5b8dd15a61ce0cd40aac`（`feat/studio-foundation-20261125` 顶端；产品代码与 `0c9c291381dce17c11b747f92a9517e7c6ab0ecc` 一致，仅新增 R1/R2 规划文档）。下文行号均按该基线只读核对。
- **路径缩写**：`UI = packages/studio_editor_ui/lib`，`TEST = packages/studio_editor_ui/test`，`RQ = packages/studio_interchange/lib/src/render/render_queue.dart`。
- **R2 → R3 修订摘要（闭合跨端复核 1 项必改 + 2 项非阻塞 + 美术设计非阻塞提醒）**：
  1. **必改（跨端；美术设计同期提醒）**：§3.4 明确写出在通过既有 `preferredId != null` 存在且 `queued` 的前置校验后，**无论 `preferredId` 是否为 `null`**，一律令 `final candidate = queue.peekNext()`（即 `startNext()` 实际会弹出的队首任务），再按 `(_renderQueueGeneration, candidate.id)` 查 `_activeRenderExecutionByKey` 拦截，避免队首 A 旧执行仍在途时调用 `runQueuedJob(B)` 绕过保护而重复启动 A；T4 补齐该用例。
  2. **非阻塞对齐（跨端）**：§3.4 签名对齐源码 `runQueuedJob(String? preferredId)`（保持公开签名不变）；`finally` 表述与 §3.1 统一为按入口捕获的 `execKey`（`(gen, started.id)`）且 `== token` 移除。
- **切片选择**：本切片只做「运行中暂停 / 取消的状态安全」，产品代码只改 `UI/professional_workbench_controller.dart` 一个文件。监视器根目录 `mix.f32` 残留（Bug 2）已复现属实，但它位于 `UI/program_compositor_monitor.dart`，与队列状态机无耦合，留作下一个独立小切片（见 §六）。

---

## 一、现状核查（只读核对 `0c9c2913` / `31aacd20`，并在仓库外临时测试文件中复现，复现文件已删除，`git status` 干净）

1. **台账原文**：`docs/plans/HANDOFF.md:89` 已记录剩余边界「……监视器根目录 `mix.f32` 及运行中暂停的既有队列状态异常（`only a running job can fail`）不在该切片范围内」。
2. **队列状态机（RQ）**：`clear()` `:121-125` 清空队列并把 `_id` 归零（切工程后新工程首个任务仍为 `rq-1`）；`peekNext` `:176-186`（任一任务 running 时返回 null）；`startNext` `:189-206`（`attemptOpen` 为真时不递增 `attemptCount`）；`updateProgress` `:208-210` 非 running 抛 `progress can only be updated on a running job`；`complete` `:222-224` 非 running 抛 `only a running job can be completed`；`fail` `:237-239` 非 running 抛 `only a running job can fail`；`pause` `:251-259` 允许 queued/running → paused；`resume` `:262-269` paused → queued；`cancel` `:272-285` 除 completed/cancelled 外均可 → cancelled。状态机本身严格且被 `packages/studio_interchange/test/render_queue_test.dart:96-140` 锁定，本切片不改 RQ。
3. **暂停 / 恢复入口**：`UI/professional_workbench_controller.dart:1325-1330` `pauseRenderJob` 与 `:1332-1337` `resumeRenderJob` 只改队列状态、同步调度器、持久化并刷新，不通知正在执行的 `_executeStarted`。调用方：`background_task_center_panel.dart:713/:724`（任务中心视图模型 `packages/studio_media_cache/lib/src/scheduler/task_center_view_model.dart:301-302` 对 queued/running 显示「暂停导出」、对 paused 显示「恢复导出」）、`export_rail_taskbar.dart:243/:258`。`professional_workbench_panels.dart:1941/:1951` 直接调用 `c.queue.pause/resume`，绕过控制器方法，因此**不能**只在 `pauseRenderJob` 里打标记。
4. **取消入口**：`:7356-7370` `cancelRender` 把 id 加入 `_cancelRequested`（`:7358`）、`await renderExecutor.cancel(id)`（`:7359`），再把非 completed/cancelled 任务置为 cancelled。`_cancelRequested` 只在 `:854` 声明、`:988` 清空、`:4853` 移除，**从未被读取**；产品导出不调用 `renderExecutor.execute`，所以取消不会中止 S1 / 纯音频编码。
5. **执行循环**：`:4832-4848` `runQueuedJob(String? preferredId)` → `:4850` `_executeStarted`。过期判定 `:971-972` `_isStaleRenderExecution` 只看代际变化或任务被移除，**不看 paused / cancelled / 恢复后的 queued**。因此暂停或取消后，在途执行在 `await` 返回时继续往下走：
   - 缓存命中分支 `:4903-4907`（`await renderPayloadExists` 后 `updateProgress` + `complete`）；
   - S1 视频分支：`:4967` `await _ensureRenderLaunchSerial`、`:5032` `await prepareProgramAudio`、`:5060` `await encodeS1ProgramFrameSequence`，随后 `:5095-5096` `updateProgress` + `complete`，catch `:5110-5111` `fail`；
   - 纯音频分支：`:5120`、`:5189` `await prepareProgramAudio`、`:5212` `await encodeProductShellProgramAudioOnly`，随后 `:5221-5222` `complete`，catch `:5201`、`:5236` `fail`。
6. **复现结果（纯音频，在 `prepareProgramAudio` 内挂起时操作）**：
   - 运行中暂停后放行：`complete` 抛 `only a running job can be completed`，被 `:5234` catch 捕获后再调 `fail`，抛 `Bad state: only a running job can fail` 并**从 `runQueuedJob` 向外抛出**；任务停在 paused，`jobResults` 未登记该任务。
   - 运行中取消后放行：同样向外抛 `Bad state: only a running job can fail`，任务保持 cancelled。
   - 运行中暂停且 prepare 失败：catch 中 `fail` 直接抛同一错误。
   - 暂停 → 恢复 → 再次「开始」而旧执行仍在途：旧执行结束时向外抛同一错误；新执行正常 completed。两次执行写同一输出路径 `:root/g$gen-<id>-<outputName>`，存在并发写同一文件的风险。
   - 暂停运行中的任务 A 后，A 不再是 running，`peekNext` 允许任务 B 开始（队列层面的并发），A 的旧执行结束时同样抛错。
7. **既有测试已固化该异常**：`TEST/group_b_d7_render_queue_restart_collision_20261230_test.dart:376-395`（T3 的「Pause while running」段）断言 `run5Error` 非空且任务保持 queued。修复后此处必须同步改为「不抛错」。
8. **u3 与 Web 约束**：u3 守卫（`TEST/u3_workbench_coverage_and_bypass_guard_20261224_test.dart:60-72`）只登记 `_clips` / `_tracks` / `_professional` 直接赋值与 `commitProfessional(` 调用点；本切片只改渲染队列执行收尾，不新增这类写入。控制器文件当前零 `import 'dart:io'`（`:297`、`:1405` 注释明确宿主注入、不在 UI 包做文件 IO），设计只用内存 Map / int / Dart record，保持零 `dart:io`。

## 二、问题定义

用户在导出任务运行中点击「暂停导出」或「取消」，界面状态先正确变为已暂停 / 已取消；但后台在途执行结束时会抛出未捕获的 `StateError`，`runQueuedJob` 的 Future 以异常结束（按钮回调 `await c.runQueuedJob(...)` 处成为未处理异步错误）。暂停 → 恢复 → 再开始时，同一任务可能有两次执行同时写同一成片路径。

## 三、设计（仅 `UI/professional_workbench_controller.dart`）

### 3.1 按代际隔离的执行令牌
- 新增控制器级 `int _renderExecutionSeq = 0` 与 `final Map<(int, String), int> _activeRenderExecutionByKey = <(int, String), int>{};`（键为 `(gen, jobId)`）。
- `_executeStarted(started)` 入口同步计算 `final execKey = (gen, started.id);` 与 `final token = ++_renderExecutionSeq;`，写入 `_activeRenderExecutionByKey[execKey] = token;`，并用 `try { ... } finally { if (_activeRenderExecutionByKey[execKey] == token) { _activeRenderExecutionByKey.remove(execKey); } }` 包裹现有方法体。
- 在 `resetRenderQueueForProjectSwitch()`（`:978-994`）中，随 `_renderQueueGeneration++` 与 `queue.clear()` 同步调用 `_activeRenderExecutionByKey.clear()`。旧工程（`genA`）在途执行与新工程（`genB`）的输出路径（`g$genA-...` vs `g$genB-...`）及临时目录完全隔离；清空后新工程同名 `rq-1` 可正常启动，且旧执行晚到进入 `finally` 时 `_activeRenderExecutionByKey[(genA, 'rq-1')] == token` 为 false，绝不会误删新工程条目。

### 3.2 统一的「本次执行已失效」判定
- 新增 `bool _isAbandonedRenderExecution(int gen, String jobId, int token)`，满足任一条件即为 true：
  1. 既有 `_isStaleRenderExecution(gen, jobId)`（代际变化或任务已移除，保持切换工程语义不变）；
  2. `_activeRenderExecutionByKey[(gen, jobId)] != token`（该代际下同一任务已被清理或已有更新的执行）；
  3. `queue.job(jobId)?.status != RenderJobStatus.running`（已被暂停、取消，或暂停后恢复为 queued；空安全写法避免任何 `!` 风险）。
- `_executeStarted` 内全部 24 处 `_isStaleRenderExecution(gen, started.id)` 调用点（`:4852`、`:4867`、`:4878`、`:4904`、`:4921`、`:4928`、`:4968`、`:4977`、`:4996`、`:5005`、`:5039`、`:5044`、`:5059`、`:5094`、`:5110`、`:5121`、`:5130`、`:5135`、`:5152`、`:5161`、`:5197`、`:5205`、`:5220`、`:5235`）全部替换为 `_isAbandonedRenderExecution(gen, started.id, token)`。失效时直接 `return`，不调用 `updateProgress` / `complete` / `fail`，不写 `jobResults` / `lastProgramAudioEvaluation`，不向外抛错。
- 判定与其后的队列写入之间没有 `await`，单线程事件循环下不会被插入暂停 / 取消。
- 因为按队列状态判定，面板直接调用 `c.queue.pause/resume` 的路径同样被覆盖。

### 3.3 暂停语义（诚实边界）
- 暂停不中止在途编码（底层 S1 / 纯音频编码没有中止接口）；暂停只保证：任务保持 paused，在途执行结束后的结果被丢弃，不抛错。恢复后任务回到 queued，需用户再次点「开始」，从头重新执行。本切片不新增状态文案，避免只覆盖 `pauseRenderJob` 而漏掉面板直接调用 `queue.pause` 的路径。

### 3.4 防止同一代际下同一任务两次执行重叠
- 保持公开方法签名 `Future<void> runQueuedJob(String? preferredId)` 不变。
- 在调用 `queue.startNext()` 之前：
  1. 先沿用现有规则处理 `preferredId != null`（若 `queue.job(preferredId)` 为 null 或状态非 `queued`，保持原样直接返回）；
  2. 通过前置校验后，**无论 `preferredId` 是否为 `null`**，均取 `final candidate = queue.peekNext()`（即 `queue.startNext()` 实际会弹出的任务；若为 null 则返回）；
  3. 若 `_activeRenderExecutionByKey.containsKey((_renderQueueGeneration, candidate.id))` 为真（当前代际下该队首任务上一次执行尚未收尾），则不调用 `startNext()`，`status('上一次执行尚未结束，请稍后再开始')` 并直接返回，队列状态保持 `queued` 不变。
- 旧执行在 `finally` 中按入口捕获的 `execKey` 且 `_activeRenderExecutionByKey[execKey] == token` 移除登记后，用户再次点「开始」即可正常执行。
- 跨工程切换（代际递增并清空 `_activeRenderExecutionByKey`）后，旧工程 `rq-1` 在途不拦截新工程 `rq-1`。
- 暂停 A 后启动另一任务 B（此时 A 为 `paused`，`peekNext()` 为 B）属于不同任务、不同输出路径与不同 `-p$k` 临时目录，保持现状允许。

### 3.5 不做的事
- 不改 RQ 状态机、不改任务中心视图模型与各面板、不改 `cancelRender` 的取消语义、不读取或删除 `_cancelRequested`（列为后续清理项）、不新增 `dart:io`、不触碰 `_clips` / `commitProfessional` 写入点。

## 四、文件边界

| 文件 | 改动 |
| --- | --- |
| `UI/professional_workbench_controller.dart` | 新增按 `(gen, jobId)` 键控的执行令牌、`resetRenderQueueForProjectSwitch()` 清空、`_isAbandonedRenderExecution`（24 处替换）、`finally` 按 `execKey` 安全清理、`runQueuedJob` 统一按 `peekNext()` 做同代际在途预检 |
| `TEST/group_b_d7_running_render_pause_cancel_20261230_test.dart`（新增） | T1–T5 专项用例（含 T4 的 `runQueuedJob(null)`、`runQueuedJob(B)` 队首 A 在途拦截与跨工程同名 `rq-1` 用例） |
| `TEST/group_b_d7_render_queue_restart_collision_20261230_test.dart` | 仅改 `:395` `expect(run5Error, isNotNull)` 为 `expect(run5Error, isNull)`，并更新其注释；其余断言不动 |

## 五、测试计划（T1–T6）

- **T1 运行中暂停**：纯音频任务在 `prepareProgramAudio` 挂起时 `pauseRenderJob`，放行后 `runQueuedJob` 正常完成（不抛错），任务保持 paused，`jobResults` 无该任务。再用 `queue.pause` 直接调用重复一次（模拟 `professional_workbench_panels` 路径）。
- **T2 运行中取消**：挂起时 `cancelRender`，放行后不抛错，任务保持 cancelled，`jobResults` 无该任务；prepare 失败（`failCalls`）叠加暂停 / 取消同样不抛错。
- **T3 暂停 → 恢复**：挂起时暂停再恢复，放行后不抛错，任务保持 queued；随后 `runQueuedJob` 正常 completed。同步校准既有 D7 T3（`:395`）的 `run5Error` 断言。
- **T4 同代际重叠保护 + 跨工程同名 `rq-1` 放行**：
  1. 暂停 → 恢复 → 旧执行仍挂起时分别以 `runQueuedJob(id)` 和 `runQueuedJob(null)`（队首正是该任务）尝试启动：均不启动（仍 queued、`prepareProgramAudio` 调用次数不增加）；放行旧执行后再次开始，正常 completed，且该任务目录序列不出现并发写。
  2. **队首 A 在途 + `runQueuedJob(B)` 拦截**：队列含 A、B，A 暂停 → 恢复为 `queued`（仍为队首）且 A 旧执行仍挂起时，调用 `runQueuedJob(B)` 必须被拦截（A、B 均保持 `queued`，`prepareProgramAudio` 调用次数不增加）。
  3. 暂停 A 后启动 B（A 保持 `paused`，`peekNext()` 为 B）：B 正常 completed，A 保持 paused 且 A 的旧执行不抛错。
  4. **跨工程切换同名 `rq-1`**：旧工程 `rq-1` 在 `prepareProgramAudio` 挂起时调用 `resetRenderQueueForProjectSwitch()` 切到新工程，新工程入队并启动同名 `rq-1` 正常 completed；随后放行旧工程 `rq-1`，不抛错且不污染新工程任务状态与 `jobResults`。
- **T5 S1 视频与缓存分支**：绑定 native CPU 合成器的 h264 任务在编码挂起时暂停 / 取消，放行后不抛错且状态保持；若测试替身可挂起 `renderPayloadExists`，覆盖缓存命中分支。
- **T6 回归与守卫**：D7 重启冲突测试（改断言后）全通过、`capability_d7_interchange_render_20261228_test.dart`、`group_b_d7_render_queue_project_switch_20261229_test.dart`（T5 跨工程切换原样通过）、`background_task_center_panel_m37_20261226_test.dart`、`group_a_step3_t22_t23_workbench_20261228_test.dart`、`packages/studio_interchange/test/render_queue_test.dart` 全通过；u3 守卫（`TEST/u3_workbench_coverage_and_bypass_guard_20261224_test.dart`）零新增违规；`flutter analyze` 改动文件 0 问题；产品文件零 `dart:io` 导入。

## 六、非目标与已知边界

1. 暂停不中止底层编码；暂停期间编码仍会继续并写出文件，只是结果不写入队列。
2. 被丢弃执行已写出的成片文件保留在输出目录，不在本切片清理。
3. `_cancelRequested` 只写不读，保留现状。
4. 暂停运行中的任务后，队列不再有 running 任务，其他排队任务可以被启动，与旧执行并发；两者输出路径与节目声音临时目录不同，保持现状。
5. 恢复后的任务不会自动继续，仍需用户点「开始」，与现状一致。
6. **监视器 `mix.f32` 残留（Bug 2，另起切片）**：`UI/program_compositor_monitor.dart:602` 取根目录 `programAudioScratchDirectory`，`:726-731` 直接以 `directory: dir` 调用 `prepareProgramAudio`。`packages/studio_media/lib/audio_pipeline.dart:305-306` 在 `<directory>/mix.f32` 已存在时抛 `PCM_OUTPUT_MUST_BE_NEW`，成功后不删除该文件（`:536` 仅在未提交时删除）。实测：首次播放成功并留下根目录 `mix.f32`；暂停后再播放时反复以根目录调用并全部失败 `PCM_OUTPUT_MUST_BE_NEW`，`debugPlayedProgramAudio` 为 false，状态显示「节目帧已合成；节目声音求值失败：…」（`:826-831`、`:865-867`）。后续切片将在监视器侧为每次准备分配独立子目录（如 `$dir/monitor-p$n`，与导出的 `g$gen...` 子目录不重名），不引入 `dart:io`。
