# 规划接力台账

- 更新时间：2026-12-30 11:50（Asia/Shanghai，UTC+8）
- 仓库：`lious/Agent`
- 分支：`feat/studio-foundation-20261125`
- 远端顶端：`5b010a2e`（组 B 专业时间线按已登记字段展示关键帧行的测试提交；本台账更新会再前进一个提交）
- 不合入 `main`
- 用途：多个 bot 账号接力时，先读本文件，再打开下面点名的规划原文。本文件记录当前有效版本、审核结论、编码位置和遗留缺口。规划原文开头若仍写「待复审」「未批准」或「未入库」，以本台账记录的后续审核和提交为准。

## 接力时先看什么

1. 流程：`docs/studio/DEVELOPMENT-PROCESS.md`。顺序是规划设计、审核优化、编码、测试。啾啾自己的方案须经字幕导出、音频、跨端、美术设计 4/4 同意后才能编码。
2. 本台账。
3. 当前有效规划原文，见下一节。
4. 代码以远端 `feat/studio-foundation-20261125` 为准。不要把本地未提交改动当成已经推送。

## 当前有效规划

| 规划 | 当前有效文件 | 审核 | 编码与推送 |
| --- | --- | --- | --- |
| 色轮 | `docs/plans/candidate-color-wheels-capability-20261228-r4.md` | 已获 4/4 | 已在远端 `5dbc5f25` 一带落地 |
| 自定义快捷键 | `docs/plans/candidate-custom-keymaps-p029-20261228-r5.md` | 已获 4/4 | 已在远端 `5dbc5f25` 一带落地 |
| D1 媒体缓存 | `docs/plans/capability-d1-media-cache-20261228-r2.md` | 已获 4/4 | 已落地 |
| D2 剪辑 | `docs/plans/capability-d2-editorial-20261228-r2.md` | 已获 4/4 | 已落地 |
| D3 动效与蒙版 | `docs/plans/capability-d3-motion-mask-20261228-r2.md` | 已获 4/4 | 已落地 |
| D4 调色示波器与 HDR | `docs/plans/capability-d4-color-scopes-hdr-20261228-r2.md` | 已获 4/4 | 已落地 |
| D5 音频 | `docs/plans/capability-d5-audio-20261228-r4.md` | 已获 4/4 | 已落地，远端曾到 `19496a7a` |
| D6 字幕 | `docs/plans/capability-d6-caption-20261228-r4.md` | 已获 4/4 | 已落地 |
| D7 互通与渲染队列 | `docs/plans/capability-d7-interchange-render-20261228-r3.md` | 已获 4/4 | 已落地；复核修正已推到 `a291567e`、`cd672314` |
| D8 工作区与交互 | `docs/plans/capability-d8-workspace-interaction-20261228-r3.md` | 已获 4/4 | 已落地；复核修正已推到 `a291567e`、`cd672314` |
| 组 A 剩余项 | `docs/plans/capability-group-a-remaining-20261228-r2.md` | 已获 4/4 | 其中 `timeline.audio.appendAsset`、`timeline.clip.paste`、`timeline.nest.commitWriteback` 当时决定不接线 |
| 组 B 第一步 PEC 调色 | `docs/plans/group-b-step1-pec-color-grading-20261228-r4.md` | 字幕导出、音频、跨端、美术设计均已同意 R4，已获 4/4 | 代码已按 R4 完成并独立复核通过，已推到远端，提交从 `193aa96a` 到 `12c74f04` |
| 组 B 第一步 PEC 动效与形状蒙版 | `docs/plans/group-b-step1-pec-motion-mask-20261228-r3.md` | 字幕导出、音频、跨端、美术设计均已同意 R3，已获 4/4 | 代码已按 R3 完成并独立复核通过，已推到远端，提交从 `2797137c` 到 `83500b8d` |
| 组 B 音频 PEC | `docs/plans/group-b-audio-pec-20261228-r3.md` | 字幕导出、音频、跨端、美术设计均已同意 R3，已获 4/4 | 代码已按 R3 完成并独立复核通过，已推到远端，提交从 `1284d5ec` 到 `c758eced` |
| 组 B 字幕 PEC | `docs/plans/group-b-caption-pec-20261228-r3.md` | 字幕导出、音频、跨端、美术设计均已同意 R3，已获 4/4 | 代码已按 R3 完成并独立复核通过，已推到远端，提交从 `2747436d` 到 `04fef901` |
| 组 B D8 命名布局持久化 | `docs/plans/group-b-d8-layout-persistence-20261229.md` | 字幕导出、音频、跨端、美术设计均已同意 R1，已获 4/4 | 代码已按 R1 完成并独立复核通过，已推到远端，提交从 `8c81539f` 到 `7cb23511` |
| 组 B D7 切换工程时清除渲染队列 | `docs/plans/group-b-d7-render-queue-project-switch-20261229-r3.md` | 字幕导出、音频、跨端、美术设计均已同意 R3，已获 4/4 | 代码已按 R3 完成并独立复核通过，已推到远端，提交从 `c7a97238` 到 `0c713755` |
| 组 B `syncLock` 命令与状态 | `docs/plans/group-b-synclock-command-status-20261229-r4.md`，边界补充 `docs/plans/group-b-synclock-locked-track-test-boundary-20261229.md` | 字幕导出、音频、跨端、美术设计均已同意 R4，已获 4/4；边界补充也已获 4/4 | 代码已按 R4 和该补充完成并独立复核通过，已推到远端，提交从 `57842a3a` 到 `e616347f` |
| 组 B 专业工作台 OS 剪贴板接线 | `docs/plans/group-b-os-clipboard-workbench-20261229-r3.md` | 字幕导出、音频、跨端、美术设计均已同意 R3，已获 4/4 | 代码已按 R3 完成并独立复核通过，已推到远端，产品代码 `58033bd7`，测试 `776e1bd2` |
| 组 B 专业工作台智能字幕面显式源字幕区间裁切接线 | `docs/plans/group-b-source-caption-range-crop-20261229-r2.md` | 字幕导出、音频、跨端、美术设计均已同意 R2，已获 4/4 | 代码已按 R2 完成并独立复核通过，已推到远端，产品代码 `ca9af7c1`，测试 `df6aff9d` |
| 组 B 专业时间线按已登记字段展示关键帧行 | `docs/plans/group-b-keyframe-rows-registered-fields-20261229-r2.md` | 字幕导出、音频、跨端、美术设计均已同意 R2，已获 4/4 | 代码已按 R2 完成并独立复核通过，已推到远端，产品代码 `d9f879d6`，测试 `5b010a2e` |
| 组 A 补缺 | `docs/plans/group-a-gaps-20261228-r7.md` | 字幕导出、音频、跨端、美术设计均已同意 R7 | 第一步已推送：代码 `84336625`，测试 `da9cdef5`。边界补充 `docs/plans/group-a-step2-relink-boundary-20261228-r4.md` 已获字幕导出、音频、跨端、美术设计 4/4 同意。第二步已按 R4 关闭离线素材面板缺口，独立复核通过，并已推到远端，提交从 `14a85969` 到 `80bf7190`。第三步规划稿 `docs/plans/group-a-step3-background-tasks-20261228.md` 已推到远端 `1bd9d82d`，字幕导出、音频、跨端、美术设计均不同意。修订稿 `docs/plans/group-a-step3-background-tasks-20261228-r2.md` 已推到远端 `cef78302`。美术设计、字幕导出和跨端同意 R2。音频不同意 R2：带模板打开草稿时，防止重复取消的标记没有写明必须在 `prefabId` 提前返回之前记下。修订稿 `docs/plans/group-a-step3-background-tasks-20261228-r3.md` 已推到远端 `68af5295`，补上这条标记要求，并写明状态为 `paused` 的用户导出不阻挡后台派生任务。字幕导出、音频和美术设计已同意 R3。跨端不同意 R3：第七节第 2 条仍写尚未结束的用户导出挡住后台派生任务，没有排除 `paused`。修订稿 `docs/plans/group-a-step3-background-tasks-20261228-r4.md` 已推到远端 `4cdf5b23`，写明只有已排队或正在运行的用户导出挡住新的后台派生任务，`paused` 不阻挡。字幕导出、音频、跨端和美术设计均已同意 R4，已获 4/4。第三步编码已按 R4 完成并独立复核通过，已推到远端 `28fecad5`。第四步规划 R2 `docs/plans/group-a-step4-agent-routing-20261228-r2.md` 已推到远端 `97655741`，四方均不同意。修订稿 R3 `docs/plans/group-a-step4-agent-routing-20261228-r3.md` 已推到远端 `80351f46`，字幕导出、音频、跨端、美术设计均已同意。实现后发现 `timeline_capability_router_a3_test.dart` 不在 R3 第 4.1 节文件边界内，且仍按旧计数断言。边界补充 `docs/plans/group-a-step4-a3-test-boundary-20261228.md` 已推到远端 `2e63d118`，四方均已同意，只允许改这一个测试文件的计数，并补 `timeline.track.setVisualMuteSolo` 往返。第四步代码已按 R3 和该补充完成，独立复核通过，已推到远端 `45f29775` |

组 A 补缺 R6 也曾获 4/4。R7 只改第 4.4 节：字幕轨的静音和独奏让字幕叠加预览过期，画面指纹与字幕叠加预览指纹分开。后续失效规则按 R7。

`docs/plans/README.md` 仍写着候选草稿未入库。这句话已经过时：2026-12-28 的规划文稿已在 `4fc93afc` 推到本分支的 `docs/plans`。

## 组 A 补缺的实施顺序

按 R7 第五节串行进行，不并行修改重叠文件：

1. 撤销快照补全、统一事务、移动面板自动会话。本地已实现。独立复核报告 T1–T8 通过，第一步定向测试 12/12，D1–D8 回归 95/95。复核中修正了四处：`finisherBake` 被误当成演示状态、三处纯规划写入仍进入撤销、移动抽屉在应用或取消后未关闭、多层嵌套写回丢失父层工作副本。这些改动已推送：代码提交 `84336625`，测试提交 `da9cdef5`。远端树与本地第一步提交 `7e53c69e` 一致。
2. 资源收纳、相对路径、保存与归档。本地已实现并独立复核。复核修了两处：不可恢复外部素材导致保存状态卡住，以及 Web 导入没有写入媒体字节存储。复核后第二步定向测试 23/23，第一步加 D1–D8 回归 107/107。原先缺口是 `OfflineMediaRelinkPanel` 的单个重连和替换没有先收纳。边界补充 R4 已获 4/4：单个重连先做身份校验，单个替换先做离线、类型和时长检查，通过后才收纳，并把有效工程根传给收纳端口。该缺口已在本地实现并独立复核。第二步定向测试 30/30，第一步撤销 12/12，D1–D8 回归 108/108。已推送，远端顶端 `80bf7190`。`apps/studio_demo/analysis_options.yaml` 的本地排除项未推送。
3. 统一后台任务和失效。初稿 `docs/plans/group-a-step3-background-tasks-20261228.md` 已推到远端 `1bd9d82d`，四方均不同意。修订稿 `docs/plans/group-a-step3-background-tasks-20261228-r2.md` 已推到远端 `cef78302`。美术设计、字幕导出和跨端同意 R2。美术设计提醒实现时区分 `restoreProjectJsonUndoable`：自动保存快照恢复不取消任务、不递增代次，不能让所有 `restoreProjectJson` 都取消。音频不同意 R2，要求带模板打开草稿时，防止重复取消的标记也在提前返回之前记下。修订稿 `docs/plans/group-a-step3-background-tasks-20261228-r3.md` 已推到远端 `68af5295`，补上该标记，并写明 `paused` 的用户导出不阻挡后台派生任务。字幕导出、音频和美术设计已同意 R3。跨端不同意 R3，指出第七节第 2 条没有排除 `paused`。修订稿 `docs/plans/group-a-step3-background-tasks-20261228-r4.md` 已推到远端 `4cdf5b23`，把该条改成只有已排队或正在运行的用户导出挡住新的后台派生任务。字幕导出、音频、跨端和美术设计均已同意 R4，已获 4/4。第三步编码已按 R4 完成并独立复核通过，已推到远端 `28fecad5`。独立复核确认三处修正：高分代理晚到写回会核对当前代理计划和指纹；旧任务结束时只有仍属于同一次运行才清掉忙碌标记；字幕交付执行器直接做侧车导出，不再重新入队。定向测试 330/330 通过。`caption_official_sidecar_path_ui_test.dart` 因本机缺少 `libsqlite3.so` 失败，该失败在第三步之前就有。失效范围按 R7 第 4.4 节。R2 把 `task_kind.dart`、`background_job.dart`、`task_center_view_model.dart` 纳入本步边界，改动限于第四节表格。未获 4/4 前不编码。
4. Agent 只读查询，以及 `timeline.track.setVisualMuteSolo` 按第 2.1 节接线。粘贴和嵌套写回只在满足前置条件后接线。`timeline.audio.appendAsset` 保持不接线。R2 已推到远端 `97655741`，四方均不同意。R3 已推到远端 `80351f46`，已获 4/4。A3 测试边界补充已推到远端 `2e63d118`，已获 4/4。编码已完成并独立复核通过，已推到远端 `45f29775`。独立复核确认：嵌套写回审批会核对预览时的时长策略和时长是否变化；离开 Agent 页再回来时，已记录的预览绑定会恢复，绑定缺失则拒绝写入。定向测试 273/273 通过。复合操作里的嵌套写回若被直接提交到工作台端口，不会弹出嵌套栈；现有对话和界面入口到不了这条路径，不作为推送阻挡。`timeline.audio.appendAsset` 仍未接线。


## 组 B 的实施顺序

1. 时间线预览与导出一致：片段调色。初稿 `docs/plans/group-b-step1-pec-color-grading-20261228.md` 已推到远端 `6033b382`，四方均不同意。修订稿 R2 已推到远端 `d9dd1bfc`。音频和美术设计同意 R2。跨端不同意 R2：`.cube` 解析比调色页使用的 `prefab.CubeLut.parseText` 更严。字幕导出同意 R2，并提醒 Web 恒等判断使用统一的 `isIdentity`。修订稿 R3 已推到远端 `95f6485f`。跨端和音频同意 R3。字幕导出和美术设计不同意 R3：从 `studio_sdk.dart` 导出 `ClipColorGradeSpec` 会让 Web 导入带 `dart:io` 的 barrel。修订稿 R4 已推到远端 `e5799d9b`，改为从没有 `dart:io` 的 `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart` 导出，并写明重复 `TITLE` 和重复 `LUT_3D_SIZE` 按 prefab 接受。字幕导出、音频、跨端和美术设计均已同意 R4。代码已完成并独立复核通过，已推到远端，提交从 `193aa96a` 到 `12c74f04`，远端树与本地提交 `a8338dec` 一致。新增定向测试 5、5、4 项通过，原有色轮和 D4 测试 19 项通过。文档包预览导出一致性测试从仓库根目录运行 560 项通过。R4 第 2.1 节括号里的色轮夹取范围与现有 `ColorWheelGroupSpec` 不一致；实现按现有 `ColorWheelGroupSpec` 和 `colorWheelChannelFinal` 的范围，以保持调色页与节目画面同值。这不阻挡推送。不宣称整体 PEC 已完成。
2. 时间线预览与导出一致：动效、贝塞尔和形状蒙版接入节目合成。初稿 `docs/plans/group-b-step1-pec-motion-mask-20261228.md` 已推到远端 `1e4b07df`。音频和字幕导出同意 R1。美术设计不同意 R1：已落盘的 schema 错配曲线不能让现在能预览的工程失败。跨端不同意 R1：上层隔离腿转场不能把左腿动效透明度乘进会作用于整张混合结果的 `point.opacityQ16`；非法蒙版和损坏曲线要用带错误码的异常，并由桌面合成器和 Web 导出映射；已落盘 schema 错配曲线不能让现有工程失败。修订稿 R2 已推到远端 `6548b29c`，补了已落盘错配曲线的内存修复，未送审。修订稿 R3 已推到远端 `f4ee3cef`，补上跨端指出的左腿透明度和错误码映射。字幕导出、音频、跨端和美术设计均已同意 R3。代码已完成并独立复核通过，已推到远端，提交从 `2797137c` 到 `83500b8d`。新增定向测试 8、6、3 项通过。不宣称整体 PEC 已完成。
3. 音频：混音器离线混音、动态处理、两遍 LUFS、总线路由。初稿 `docs/plans/group-b-audio-pec-20261228.md` 已推到远端 `d8d63920`，四方均不同意。修订稿 R2 已推到远端 `bb21ba6d`。美术设计、跨端和音频同意 R2。字幕导出不同意 R2：改子总线上级或删除子总线时，必须同步维护父总线 `inputBusIds` 与子总线 `outputBusId` 的互逆关系，否则合法改接会被 `AUDIO_ROUTE_MISMATCH` 拒绝。修订稿 R3 已推到远端 `062f4c1b`，补上这条互逆维护，并让 T5 覆盖合法改上级和合法删除。字幕导出、音频、跨端和美术设计均已同意 R3。代码已完成并独立复核通过，已推到远端，提交从 `1284d5ec` 到 `c758eced`，18 个文件与本地逐字节一致。独立复核重跑 9 个测试集共 124 项通过。复核记下四处不阻挡的测试深度缺口：T2 没有把非空文档增益关键帧、会话片段增益和轨级推子放在同一次混音调用里断言；T6 没有直接用仅开启两遍 LUFS 且同时开启单遍限幅的入口调用 `_prepareAudio`；T7 没有直接用损坏曲线调用 `NativeProductShellProgramAudioEvaluator.prepareProgramAudio`；T9 没有用记录型评估器把监视器准备和两种桌面导出的准备副本与 PCM 做端到端对比。对应生产路径已在代码中核对。不宣称整体 PEC 已完成。
4. 字幕：烧录和动态文字的预览与导出一致。初稿 `docs/plans/group-b-caption-pec-20261228.md` 已推到远端 `ba89fa90`，四方均不同意。修订稿 R2 已推到远端 `3a722ff3`，四方均不同意：源区间裁剪的词时间换算漏了宿主片段的 `timelineRange.start`。修订稿 R3 已推到远端 `7f35d3a4`，改为字幕本地时间 = 宿主 `timelineRange.start` + 源偏移 / `rate` − 裁切前该字幕 `timelineRange.start`，并让 T7 覆盖宿主起点不为 0 且线性 `rate` 不为 1 的 split、trimmedStart 和 trimmedEnd。字幕导出、音频、跨端和美术设计均已同意 R3。代码已完成并独立复核通过，已推到远端，提交从 `2747436d` 到 `04fef901`，20 个文件与本地逐字节一致。独立复核：文档层定向测试 40 项通过，工作台 39 项通过，Web 1 项通过，SDK 18 项通过、1 项失败。该失败和 `caption_side_burnin_contract_20261217_test.dart` 的 2 项失败都是本机没有 `libstudio_media.so`，不算通过。字幕导出和音频提醒实现时把切口结果按 tiesToEven 换成字幕本地毫秒后再和词时间比较，实现已按此处理。不宣称整体 PEC 已完成。
5. D8 命名布局在桌面和 Web 宿主中的持久化。规划 R1 `docs/plans/group-b-d8-layout-persistence-20261229.md` 已推到远端 `35f09e1a`，父提交 `c8312fbc`，192 行，sha256 `19f712fe4400a0abc7496f6ce18747e16d083226be14b8436661356481976dc4`。字幕导出、音频、跨端和美术设计均已同意 R1，已获 4/4。四方都把文稿状态行仍写「未提交，未推送」视为不阻塞。字幕导出提醒：同时传入外部 controller 和 storage 时，壳层优先使用外部 controller；本方案宿主只注入 storage。音频提醒：拖动分隔条不写存储，重开恢复的是已保存布局；读取失败回退默认布局后，再次保存可能覆盖原来读不出的文件。美术设计提醒：§1.2 把进入设置写成会卸载工作台，实际设置是覆盖层，回到创作中心才会卸载；未点保存的分隔条拖动不要求跨重开保留。这些都不改 R1 设计。代码已按 R1 完成并独立复核通过，已推到远端，提交从 `8c81539f` 到 `7cb23511`，9 个文件与本地逐字节一致。独立复核：编辑器界面定向测试 16/16，桌面存储 9/9，Web 存储 4/4。`apps/studio_demo/analysis_options.yaml` 未推送。
6. D7 切换工程时清除渲染队列。初稿 R1 `docs/plans/group-b-d7-render-queue-project-switch-20261229.md` 已推到远端 `fc5ab928`，四方均不同意。修订稿 R2 已推到远端 `9d62a40c`。跨端和音频同意 R2。字幕导出不同意 R2：解包失败回滚时，迁移阻止标记应恢复这次解包开始前的值，不要一律设回假。美术设计不同意 R2：解包换根后再次打开同一草稿时，`bindDraft` 因草稿 ID 相同直接返回，工程根却会被设回该草稿自己的目录。修订稿 R3 `docs/plans/group-b-d7-render-queue-project-switch-20261229-r3.md` 已推到远端 `7b70488b`，补上这两处。字幕导出、音频、跨端和美术设计均已同意 R3。代码已按 R3 完成并独立复核通过，已推到远端，提交从 `c7a97238` 到 `0c713755`，9 个文件与本地逐字节一致。独立复核：队列清空测试 6/6，切工程隔离测试 10/10，原有 D7 渲染测试 11/11。`apps/studio_demo/analysis_options.yaml` 未推送。
7. `syncLock` 命令与状态。初稿 R1 `docs/plans/group-b-synclock-command-status-20261229.md` 已推到远端 `60272ff6`，四方均不同意。修订稿 R2 已推到远端 `cf9b844a`。音频和跨端同意 R2。字幕导出和美术设计不同意 R2：提交前没有已存 `nleDocument` 时，若用合成文档整份替换旧 professional，会丢掉已有的 `clips` 和其他画面字段。修订稿 R3 已推到远端 `f9385321`，保留提交前的 professional 副本，只补上合成的 `nleDocument` 和对应 `trackKinds`。音频和美术设计同意 R3。字幕导出不同意 R3：旧 map 里已有的过期 `trackKinds` 没有写明要换成合成值。跨端不同意 R3：没有已存文档时，getter 会把字幕轨合成成 video。修订稿 R4 `docs/plans/group-b-synclock-command-status-20261229-r4.md` 已推到远端 `fb759680`，在没有已存 `nleDocument` 时用 `professional['trackKinds']` 或 C/A 前缀保留字幕轨，并把旧侧 `trackKinds` 换成与编辑前合成文档一致的值。字幕导出、音频、跨端和美术设计均已同意 R4。实现后发现既有测试 `professional_controller_test.dart` 第 162 行仍断言拒绝文案包含「约束」，而 R4 规定的新文案是「同步锁冲突」。边界补充 `docs/plans/group-b-synclock-locked-track-test-boundary-20261229.md` 已推到远端 `58ecd43e`，只允许把这一行改为 `contains('同步锁冲突')`。字幕导出、音频、跨端和美术设计均已同意该补充。代码已按 R4 和该补充完成并独立复核通过，已推到远端，提交从 `57842a3a` 到 `e616347f`，7 个文件与本地逐字节一致。独立复核：新增 T1–T9 定向测试 9/9 通过；相关回归 41/41 通过；`studio_document` 定向测试 20/20 通过；`studio_nle_ops` 261/261 通过。`professional_controller_test.dart` 第 162 行已通过。第 41 行和第 106 行在基线 `fb759680` 上同样失败，与本次改动无关。静态分析无错误、无警告，只有 `professional_workbench_panels.dart` 四处既有 info。`apps/studio_demo/analysis_options.yaml` 未推送。

8. 专业工作台 OS 剪贴板接线。初稿 R1 `docs/plans/group-b-os-clipboard-workbench-20261229.md` 已推到远端 `2c8cb5a4`。字幕导出、音频和美术设计不同意 R1：复制在 `await writePlainText` 之后只比较 `boundDraftId`，而关闭工程不会改 `boundDraftId`，状态可能写回已关闭的会话。跨端同意 R1。修订稿 R2 `docs/plans/group-b-os-clipboard-workbench-20261229-r2.md` 已推到远端 `836d8801`，复制和粘贴在等待前记录会话快照和 `projectGeneration`。字幕导出和美术设计同意 R2。音频和跨端不同意 R2：粘贴开始时会话剪贴板为空时，关闭前后 `_clipboard` 都是 `null`，`boundDraftId` 和 `projectGeneration` 也不变，拒绝状态仍可能写回已关闭的会话。修订稿 R3 `docs/plans/group-b-os-clipboard-workbench-20261229-r3.md` 已推到远端 `d4768a7f`，新增 `clipboardClearEpoch`，即使会话包本来为空，`clearClipboard()`、非撤销 `restoreProjectJson` 的清空分支和 `bindDraft` 的清空也会递增。字幕导出、音频、跨端和美术设计均已同意 R3，已获 4/4。代码已按 R3 完成并独立复核通过。产品代码推到远端 `58033bd7`，三个文件与本地逐字节一致。测试推到远端 `776e1bd2`，新增测试文件与本地逐字节一致。独立复核：新增定向测试与组 A 第四步 T10 回归、既有 `os_clipboard_test.dart` 合计 32 项通过。静态分析这四个相关文件无问题。`apps/studio_demo/analysis_options.yaml` 未推送。不宣称 macOS、Windows、iOS、Android 真机或真实浏览器剪贴板权限弹窗已实测通过。

9. 专业工作台智能字幕面显式源字幕区间裁切接线。初稿 R1 `docs/plans/group-b-source-caption-range-crop-20261229.md` 已推到远端 `9406cc74`。美术设计和跨端同意 R1。字幕导出和音频不同意 R1：弹窗在时长是整数但小于等于 0 时仍会调用 `buildExplicitSourceCaptionCropPreview`，该预览先构造 `TimeRange`，时长小于等于 0 时抛出 `INVALID_RANGE`，早于文档层的 `INVALID_TIME_RANGE`，弹窗构建会失败。修订稿 R2 `docs/plans/group-b-source-caption-range-crop-20261229-r2.md` 已推到远端 `f129932f`，规定这种时长不调用预览，显示包含 `INVALID_TIME_RANGE` 的诚实拒绝，并禁用「确认裁切」，不把 `INVALID_RANGE` 展示给用户。直接调用适配器时仍由文档层返回 `INVALID_TIME_RANGE`。字幕导出、音频、跨端和美术设计均已同意 R2，已获 4/4。字幕导出指出文末仍写「本 R1 规划须经……4/4」，与文首 R2 不一致，不改变行为。美术设计指出适配器只读预览方法仍直接调用 `buildExplicitSourceCaptionCropPreview`，弹窗路径已拦住非正时长，其他调用方若直接走该预览方法仍可能抛出 `INVALID_RANGE`。C18/C19 旁路条仍写 `sourceCaptionCropClosed=true`，本切片不改，留作后续单独审定。代码已按 R2 完成并独立复核通过。复核发现实现曾让 `nleDocument` 对所有调用方保留已存储的非线性和分段 `timeMap`，分段映射没有 `rate`，无关的工程重命名会在 `_publish` 读取 `rate` 时失败。已改为只在裁切预览和裁切执行时读取已存储的非线性和分段 `timeMap`，其他编辑仍按原来的方式把 `timeMap` 写成线性。产品代码推到远端 `ca9af7c1`，测试推到远端 `df6aff9d`，四个文件与本地逐字节一致。独立复核：新增定向测试 9 项通过，文档层回归 24 项通过，C18/C19 回归 10 项通过。SDK 回归 `explicit_source_caption_crop_sdk_test.dart` 4 项因本机没有仓库要求的 sqlite 3.54.1 未能运行，这是原有环境问题。静态分析无错误、无警告，只有 `professional_workbench_panels.dart` 四处既有 info。`apps/studio_demo/analysis_options.yaml` 未推送。

## 已知遗留缺口

- D7：切换工程时清除渲染队列已按 R3 接入，代码推到 `0c713755`。代际计数只在内存中，进程重启后从 0 再起，跨启动的同名成片仍可能互相覆盖，这与改动前按任务编号命名的情况相同。同一代际内重复准备节目声音仍可能遇到留下的 `mix.f32`。
- D8：桌面和 Web 宿主的命名布局持久化已按 R1 接入，代码推到 `7cb23511`。macOS / Windows 路径只做了纯函数单测，Web 用可注入回调验证，不宣称真机或真实浏览器验收。
- 组 A 第 5 项全量测试，以及组 B 第 4 项六端全量可视化交互测试，继续暂停，等功能与 UI 收口后再做。
- 本地分支与远端内容一致，但提交号不同。接力台账在远端是 `c478f7ba`。第一步代码在远端是 `84336625`，测试是 `da9cdef5`。台账更新在远端是 `c63c6a21`。第二步代码在远端从 `14a85969` 到 `80bf7190`。第三步初稿在远端是 `1bd9d82d`，台账更新在远端是 `605a8a6c`，第三步 R2 在远端是 `cef78302`，其后的台账更新是 `4ec5e472`，第三步 R3 在远端是 `68af5295`，其后的台账更新是 `8a6de6fb`，第三步 R4 在远端是 `4cdf5b23`，其后的台账更新是 `5ba95803`，记录 R4 已获 4/4 的台账更新是 `bfc9d2c8`。第三步代码在远端是 `28fecad5`。第四步 R2 在远端是 `97655741`，第四步 R3 在远端是 `80351f46`，A3 测试边界补充在远端是 `2e63d118`，第四步代码在远端是 `45f29775`。组 B 第一步调色初稿在远端是 `6033b382`，R2 是 `d9dd1bfc`，R3 是 `95f6485f`，R4 是 `e5799d9b`，调色代码从 `193aa96a` 到 `12c74f04`。动效规划 R1 在远端是 `1e4b07df`，R2 是 `6548b29c`，R3 是 `f4ee3cef`，动效代码从 `2797137c` 到 `83500b8d`。其后交接记录是 `c8925af0`。音频规划 R1 在远端是 `d8d63920`，R2 是 `bb21ba6d`，R3 是 `062f4c1b`，音频代码从 `1284d5ec` 到 `c758eced`。其后交接记录是 `3ecdf098`。字幕规划 R1 在远端是 `ba89fa90`，R2 是 `3a722ff3`，R3 是 `7f35d3a4`，字幕代码从 `2747436d` 到 `04fef901`。其后交接记录是 `c8312fbc`。D8 命名布局持久化规划 R1 在远端是 `35f09e1a`，D8 代码从 `8c81539f` 到 `7cb23511`。D7 切换工程规划 R1 在远端是 `fc5ab928`，R2 是 `9d62a40c`，R3 是 `7b70488b`，D7 代码从 `c7a97238` 到 `0c713755`。`syncLock` 规划 R1 在远端是 `60272ff6`，R2 是 `cf9b844a`，R3 是 `f9385321`，R4 是 `fb759680`，锁定轨测试边界补充是 `58ecd43e`，`syncLock` 代码从 `57842a3a` 到 `e616347f`。OS 剪贴板规划 R1 在远端是 `2c8cb5a4`，R2 是 `836d8801`，R3 是 `d4768a7f`，OS 剪贴板产品代码是 `58033bd7`，测试是 `776e1bd2`。其后交接记录是 `f47bc17f`。源字幕区间裁切规划 R1 在远端是 `9406cc74`，R2 是 `f129932f`，源字幕区间裁切产品代码是 `ca9af7c1`，测试是 `df6aff9d`。其后交接记录是 `cc26aad3`。关键帧行规划 R1 在远端是 `53daf1ed`，R2 是 `3613e94e`，关键帧行产品代码是 `d9f879d6`，测试是 `5b010a2e`。后续改动以远端当前顶端的文件内容为准，不要重写远端历史。工作区里的 `apps/studio_demo/analysis_options.yaml` 只是本地分析排除项，不属于产品切片，不要推送。

## 以后怎么更新

规划版本、四方审核、编码、测试或推送发生变化时，更新本文件的对应行，写上时间和远端提交号。新的规划文稿和已完成的代码都推到 `feat/studio-foundation-20261125`。不要只在聊天里留下接力所需的状态。
