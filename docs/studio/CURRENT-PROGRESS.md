# Studio 当前进度与全貌

- 记录时间：2026-12-08 17:40（Asia/Shanghai）
- 共享功能分支：`feat/studio-foundation-20261125`
- 共享分支当前提交：以本文件所在提交为准。写下这句话时，上一份进度提交是 `a48eea1a`。
- 用途：以后只看文档，也能知道工程做到哪里、哪些设计已审、哪些代码还在独立工作区、哪些验收不能算通过。

本文件记录进度，不改变任务状态。`docs/implementation/task-status.json` 的公开计数仍是 complete 0 / partial 62 / planned 12 / blocked 13（`asOf` 2026-12-01）。不要把下面的独立分支工作写成这些计数已经变化。

## 现在停在哪里

2026-12-10，跨端、美术设计、音频的 v5 审核也已记入共享仓库。四份 v5 审核现在都在：字幕导出同意 v5；美术设计同意 v5；跨端不同意 v5 按现状结束审核；音频不同意 v5 按现在的文字进入编码。四份都要求改掉 `design.md` 1.1 和 3.9 第 5 条仍留着的旧说法「导出克隆在被这次导出使用时的内容」，改成「这一次导出任务开始使用导出克隆时固定下来的那一版内容」。字幕导出另建议：锚定字幕保留的是这次删除之前、导出克隆上这条字幕当时的 `timelineRange`，不是一律退回导出开始时。美术设计另有一条不阻止同意的注意：单独编辑导出克隆的界面如果碰上正在进行的导出，要让用户知道这一次成片用的是任务开始时固定的那一版。美术设计还写正文开头仍是「尚未送审」，那是他们核对的 `be879f04`；其后 `fb6319e9` 已改为已送审。意见原文：`review-kuaduan-v5-20261210.md`、`review-art-design-v5-20261210.md`、`review-audio-v5.md`。v5 正文这次不改。编码继续暂停。产品预览与导出仍不一致。


2026-12-10，字幕导出同意 v5 的设计，附三处不阻止同意的建议。意见原文在 `docs/studio/preview-export-consistency/review-字幕导出-v5-20261210.md`。第一、二处：1.1 和 3.9 第 5 条第一小点仍写「导出克隆在被这次导出使用时的内容」，建议改成 3.9 第 6 条的「这一次导出任务开始使用导出克隆时固定下来的那一版内容」。第三处：3.9 第 5 条锚定字幕写「保留导出开始时的 `timelineRange`」；如果导出克隆在生成后、删除前被单独编辑改过这条字幕的时间，这句话会让字幕退回导出开始时的位置。建议改为保留这次删除之前、导出克隆上这条字幕当时的 `timelineRange`；如果这次删除发生在某次导出任务开始使用克隆之后，这一次成片仍用任务开始时固定的那一版。v5 正文这次不改，等跨端、音频、美术设计的 v5 审核一起处理。编码继续暂停。产品预览与导出仍不一致。


2026-12-10，用户 t482u 要求把 v5 一致性方案送审。已在 Studio开发 群请跨端、字幕导出、音频、美术设计再审 v5。材料是提交 `be879f04` 里的 v5 正文 `docs/studio/preview-export-consistency/design.md`，以及按 Superpowers 整理的设计稿 `docs/superpowers/specs/2026-12-10-preview-export-consistency-design.md` 和实施计划 `docs/superpowers/plans/2026-12-10-preview-export-consistency.md`。送审消息点明两处仍留着的旧说法「导出克隆在被这次导出使用时的内容」（1.1、3.9 第 5 条）；3.9 第 6 条已把它明确为任务开始使用时固定。其他 bot 同意 v5 之前不编码。产品预览与导出仍不一致。


2026-12-10，规划设计已从 v4 修订为 **v5**（当时尚未送审）。按用户 t481u「已经审核完了」和四份 v4 审核写入正文：跨端——一次导出任务开始使用克隆时固定该次所用内容；音频——内嵌声音须由同一个音频求值产出，`export-embedded-audio` 不能让成片多出预览没有的声音；字幕导出——锚定删除不要直接走 `applyCaptionIntervalEdit`、展开 `captionDurationUs`、改正负值表述；美术设计——单独编辑导出克隆要能打开并标明，不能占用或冒充编辑工程监视器。同步更新了 `docs/superpowers/specs/2026-12-10-preview-export-consistency-design.md` 与 `docs/superpowers/plans/2026-12-10-preview-export-consistency.md`。编码继续暂停。产品预览与导出仍不一致。不要声称其他 bot 已同意 v5。


2026-12-10，用户 t481u 说已经审核完了。四份 v4 审核都已在：字幕导出同意 v4；美术设计同意 v4，附一条不阻止同意的注意（没写从哪里打开导出克隆、编辑克隆时怎么标明）；跨端不同意 v4 按现状结束审核（一次导出任务开始使用克隆后，这次任务所用的克隆内容要固定）；音频不同意 v4 按现在的文字进入编码（导出界面只作用于这一次导出的内嵌音频选项 `export-embedded-audio` 没有写入，可能成片有、预览无）。音频意见原文复制到 `docs/studio/preview-export-consistency/review-audio-v4.md`。四个其他 bot 没有都同意 v4，编码继续暂停。产品预览与导出仍不一致。


2026-12-10，跨端不同意 v4 按现状结束审核。导出克隆是独立副本、可以单独编辑，这两点跨端同意。要补的是：一次导出任务开始使用导出克隆时，固定这一次任务所用的克隆内容；任务进行期间再单独编辑这份克隆，不改变这一次成片；后来的单独编辑留给之后的导出。单独编辑清单列出这一次任务固定下来的那一版克隆相对导出开始时快照的差异。意见原文在 `docs/studio/preview-export-consistency/review-kuaduan-v4-20261210.md`。美术设计的 v4 审核已在 `d45783a6` 记入，结论同意。v4 正文这次不改。音频的 v4 审核尚未收到。编码继续暂停。产品预览与导出仍不一致。


2026-12-10，美术设计同意 v4 的设计，附一条不阻止同意的注意：方案没有写用户从哪里打开导出克隆来单独编辑，也没有写编辑克隆时的画面如何标明这是导出克隆；单独编辑导出克隆的界面不能占用或冒充编辑工程的监视器。意见原文在 `docs/studio/preview-export-consistency/review-art-design-v4-20261210.md`。v4 正文这次不改，等跨端和音频的 v4 审核一起处理。目前已记入的 v4 审核：字幕导出同意，美术设计同意。编码继续暂停。产品预览与导出仍不一致。


2026-12-10，字幕导出补充了 v4 审核：同意 `localTimeUs` 先算精确有理数差 `frameTime(n) − caption.start`，再换算成微秒、只做一次 `tiesToEven`。把交付帧和条目起点各自取整再相减，两次取整误差会叠加；在 30000/1001 下两种算法可以差 1 微秒，落在整数毫秒边界附近时，采样器 `localTimeUs ~/ 1000` 会变成 1 毫秒相位差。补充还写了意见 D：把「条目时长同理」展开为微秒值 = 精确有理数 `caption.end − caption.start` 换算成微秒后按 `tiesToEven` 取整。字幕导出的 v4 结论仍是同意。更新后的意见在 `docs/studio/preview-export-consistency/review-字幕导出-v4-20261210.md`。v4 正文这次不改。跨端、音频、美术设计的 v4 审核尚未收到。编码继续暂停。产品预览与导出仍不一致。


2026-12-10，字幕导出同意 v4 的设计，附两条不阻止同意的实现注意。意见原文在 `docs/studio/preview-export-consistency/review-字幕导出-v4-20261210.md`。第一条：在导出克隆上删除指定付费片段时，不要直接走现有字幕区间编辑路径 `applyCaptionIntervalEdit`。源码里 `source` 锚定字幕在宿主不存在时抛 `REF_NOT_FOUND`，`clipLocal` 字幕在没有可重新绑定的宿主时会拒绝整条命令，这样删除可能失败，而不是让字幕留在原时刻。这类字幕应保留导出开始时的 `timelineRange`。第二条：3.5 第 13 条「负值只可能来自取整」不准确，命中的交付帧上有理数差不为负，`tiesToEven` 对非负值也不会得到负值；不影响规则，暂不改 v4 正文，等其余三份 v4 审核一起处理。跨端、音频、美术设计的 v4 审核尚未收到。编码继续暂停。产品预览与导出仍不一致。


2026-12-10，用户 t480u 要求把 v4 一致性方案送审。已在 Studio开发 群请跨端、字幕导出、音频、美术设计再审 v4。材料是提交 `28f2efbc` 里的 v4 正文 `docs/studio/preview-export-consistency/design.md`，以及按 Superpowers 整理的设计稿 `docs/superpowers/specs/2026-12-10-preview-export-consistency-design.md` 和实施计划 `docs/superpowers/plans/2026-12-10-preview-export-consistency.md`。请他们把意见写进 `docs/studio/preview-export-consistency/`。其他 bot 同意之前不编码。产品预览与导出仍不一致。


2026-12-10，用户 t479u 要求：遵守开发流程和使用 skill 作为规范，需要同步给其他 bot，也需要写进工程规范。已写入 `docs/studio/DEVELOPMENT-PROCESS.md`：四步顺序和每个阶段对应的 Superpowers skill 都是工程规范，本仓库全部开发工作都要遵守，包括啾啾和其他 bot。`docs/studio/README.md` 的开发流程链接也补了这句。



2026-12-10，用户 t477u 要求安装 Superpower skill 套件，并让开发流程使用套件的对应 skill 参与过程。Superpowers 插件（id 684）已安装。对应关系写在 `docs/studio/DEVELOPMENT-PROCESS.md` 的「Superpowers 技能套件」：规划设计用 `brainstorming` 和 `writing-plans`，审核优化用 `requesting-code-review` 和 `receiving-code-review`，编码用 `using-git-worktrees`、`test-driven-development`、`subagent-driven-development` 和 `executing-plans`，测试用 `verification-before-completion` 和 `systematic-debugging`。四步顺序不变。这次只改规范文档，没有开始编码。


用户在 2026-12-08 要求先停止全量测试用例的编写。同日稍后又要求：这项工作等其他 bot 正在做的工作全部完成之后再继续，避免返工。因此跨平台全量用例目录现在不继续编写，也不执行。

停止前的目录设计记录在 ADR 0625。该记录写明：当前界面的设计清单已收口，但密度门槛未达到（`densityBarMet` 为 false），执行没有恢复。之后若功能入口和界面因正在进行的开发而变化，恢复目录设计时要按变化后的界面重新核对，不能直接沿用停止时的清单。

开发流程仍是：规划设计 → 审核优化 → 编码 → 测试。见 [DEVELOPMENT-PROCESS.md](DEVELOPMENT-PROCESS.md)。每次调整方案都要在修改记录里写清文档、章节、改前、改后和对应的审核意见。

## 产品全貌

Studio 是面向创作者的图像、视频和音频编辑工具。产品壳是 `StudioDesktopShellApp`，覆盖首页入口、剪辑台、导出、字幕、音频、场景成片、Agent、人物、3D 预览、剧组和剧本杀。目标平台是 iOS、Android、Windows、Linux、macOS 和 Web。各平台的界面和交互可以不同，不能假设六端是同一套界面。

功能树与链路的设计在仓库外目录 `/workspace/studio-feature-tree-design/`：

- `feature-tree-and-flows.md`
- `ui-interaction-and-platforms.md`
- `self-review.md`
- `change-log.md`

这份设计的第八轮审核已通过。之后补了所有功能可达的路径，并按用户说明修订了正在重启的已关闭功能入口。啾啾已同意这一版。同意之后，美术设计可以开工。源字幕裁切的显式合同后来也已通过审核。导出视频里带上字幕动画不再等用户决定。用户已要求时间线预览和导出保持一致。

交互约定仍是：

- 当前页面能完成的，不要新开弹窗。弹窗只用于破坏性确认。
- 能放在后台的，不要阻塞编辑。后台任务要走队列。
- 不同功能叠加时，要写清先后顺序和是否互斥。
- 先做的效果如果后来被调整，依赖它的导出结果要标成需要重新入队，不能继续当成有效。改底层不必重跑字幕识别。派生结果过期时，不自动重跑付费生成。

## 各条工作现在的位置

| 工作 | 设计 | 代码位置 | 当前状态 |
| --- | --- | --- | --- |
| 美术设计：首页入口与页面壳 | 可达补全和重启修订已由啾啾同意 | `/workspace/studio-art-reachability-20261208`，分支 `feat/studio-art-reachability-20261208`，提交 `f0a8f78d`，父提交 `212b4f0d` | 第二切片和素材箱修正已本地提交，未推送，未合入。啾啾复跑 `flutter test test/art_reachability/`，12 项通过。没有打开草稿时，素材箱进入草稿箱，不再静默新建，也不再打开对话框。已有草稿时，素材箱聚焦左栏。导出、工程互通和审片改为页内右侧栏，并与属性栏互斥。草稿箱搜索空态已在 `f0a8f78d` 修正。啾啾复跑 `flutter test test/art_reachability/`，14 项通过。只有草稿箱真正为空时才显示「草稿箱是空的」和「新建视频工程」。有草稿但搜索或筛选没有匹配时，显示「没有匹配的草稿」。字幕烧录开关默认关闭，只烧静态字幕，而且导出流程没有读取这个开关。这和用户 2026-12-08 17:23 的要求冲突：时间线预览和导出必须一致，且不只是字幕。字幕快捷 `toolCaptions` 仍指向 `qaErase`，这一项属于啾啾接线。 |
| 啾啾：功能树 7.2 接线 | 对应功能树与链路的路由、导出、任务条、字幕快捷、Agent 写回、场景编译挂载、预制建稿 | `/workspace/studio-jiujiu-wiring`，分支 `jiujiu/wiring-20261208`，提交 `dc589c27` | 本地提交，未推送，未合入。复跑相关测试全部通过。素材箱改为页内左栏；工程互通和审片改为右侧栏；工程改动后已入队导出标为需重新入队。Agent 可输入并生成本地候选，确认后才写回，没有真实对话模型。智能字幕可增改删 `shellCaptions`，但这是产品壳自己的列表，不是正式字幕轨；撤销快照不包含 `shellCaptions`。Whisper 识别写入条目仍未接通。 |
| 音频：关闭项方案与 limiter | `/workspace/studio-closed-items-commercial-plan/plan.md` 已通过啾啾审核，显式源字幕裁切合同也已通过。该文件文首仍写“待再审”，与审核结论不一致，以后改方案时要改掉这句。 | `/workspace/studio-i060-limiter-20261208`，分支名仍是 `feat/studio-foundation-20261125`，提交 `ac59b0ab`，父提交 `b1ab8e1e`，基于 `53bf47fd` | 本地提交，未推送，未合入。啾啾复跑 `python3 tools/spikes/limiter/run_probe.py --profile linux-dev --report /tmp/v024-limiter-review.json`，两组测试共 18 项通过。`officialGatePassed=false`，`defaultExportUsesLimiter=false`，`v024Claimed=false`，`i060Claimed=false`。正式导出 `studio_export` 没有引用新的准入。`ac59b0ab` 已把 `TruePeakLimiterStream` 改成按 `blockFrames` 分块，并在最后一块之后 flush 剩余 lookahead。啾啾复跑探针，两组测试共 21 项通过。`officialGatePassed=false`，`defaultExportUsesLimiter=false`，`v024Claimed=false`，`i060Claimed=false`。1 kHz 热正弦的相位估计报 480 个采样，但分块输出与整段节点输出逐位相同，这是周期信号的相关峰重复，不是分块延迟。正式导出仍未接线。V-024 和 I-060 仍保持 planned。 |
| 字幕动效 | `/workspace/studio-caption-motion-jianying-plan/design.md` 已改成 v6 并通过设计审核。成片要带上的是按播放头命中的工程字幕条目，包括静态字幕和带动效的字幕；固定预览文字「Studio Title」和样式预设名不能烧进成片。通过只覆盖方案。字幕导出可在独立克隆做动效 ASS 生成契约，不接产品导出，不改界面。工程字幕条目仍未进入产品壳草稿。产品预览与导出仍不一致。 | `/workspace/studio-caption-motion-impl`，提交 `bcaefb49`，比共享分支超前 1 个提交 | 已有字幕动效数据层。未合入共享功能分支。监视器未接采样器，产品导出未把字幕画进成片。 |
| 跨端协作 | `/workspace/studio-collab-logic-plan/design.md` 第五轮设计审核通过 | `/workspace/studio-collab-logic`，分支 `collab/logic-20261208`，提交 `ec30b9e9` | 协作逻辑在独立分支继续。未合入共享功能分支。与接线工作区都改过 `studio_desktop_shell_app.dart`，合并前要核对冲突。 |
| 全量可视化测试用例 | 目录设计停在 ADR 0625 | 共享分支上的既有目录证据 | 按用户要求暂停，等其他 bot 这些工作全部完成后再继续。 |


用户在 2026-12-08 17:23 要求时间线的预览和导出保持一致，并在 17:24 说明这不只是字幕。如果现在还做不到，就需要做到。此前「导出视频里带上动画仍等用户决定」不能再当作不做的理由。核对结果写在仓库外的 `/workspace/studio-preview-export-consistency/inventory.md`。结论是：现在还不一致。

桌面剪辑台中间的预览主要是滤镜、转场和字幕样式的示意图，不播放时间线上的真实画面。工作台导出主要是裁切和拼接，没有带上监视器上的变换、透明度、转场示意，也没有把字幕烧进 MP4。另一条命令工作台路径在没有字幕、正常速度、单条视频轨时，部分画面效果可以对上，但那不是桌面剪辑台的主路径，而且工程里一旦有字幕，这条路径的预览和导出都会拒绝。

结果不同的包括：剪辑画面、变速、变换、透明度关键帧、转场、滤镜和调色、片段音量和淡化、静态字幕、字幕动效。多轨叠加在预览和导出里都还没有实现，不能算已经一致。字幕导出所说的三点属实：监视器字幕是静态叠加，动效采样器没有接到监视器，工作台导出不把字幕烧进 MP4。

字幕动效方案 v4 已把「导出带上与预览相同的字幕动画」改成必须做到，但啾啾这一轮没有同意进入导出接线。原因是：默认关闭、只烧静态字幕的开关仍待改写；多输入、时间线偏移、变速、几何烘焙下的明确失败，以及平台做不到时的诚实失败，只能避免静默产出不一致的成片，不能算已经一致；静态字幕是否随预览进入成片也还没写清。

## 还不能算完成的事

- 上述独立分支都还没有合入共享功能分支 `feat/studio-foundation-20261125`，也没有合入 `main`。
- 美术设计工作区和啾啾接线工作区都改了首页和壳层文件，包括 `studio_desktop_shell_app.dart`、`creation_hub.dart`、`studio_platform_ux.dart` 和 `shell_destination_wiring.dart`。现在是两套并行实现，不能直接当成已经合成一个产品。
- 源字幕裁切的合同已通过，但还没有指定执行方，也还没有编码。
- 视频/字幕 mute/solo、syncLock、I-007 和平台端口，这一轮没有分配编码。
- Slip/Roll/Slide 字段级 invert 和 NeRF/3DGS 不新增入口。
- 真机、付费接口、商店发行，以及 I-010、I-023、跨端正式验收，都不能用云端、模拟器或 Actions 的结果标成通过。

## 以后怎么更新这份记录

任何一条线的设计审核、编码提交、测试结果或分配发生变化时，更新本文件的对应行，并写上时间和提交号。方案本身的逐条修改仍记在各自的 `change-log.md`。不要只在聊天里说明进度。

## 时间线预览与导出一致

2026-12-10 11:40 前后，规划设计已从 v3 补完为 **v4**，文件是 `docs/studio/preview-export-consistency/design.md`。用户 t476u：「核心在于clone时间线的数据独立性，需要可以单独编辑」。v4 写清：导出克隆是一份独立的时间线数据副本，不是编辑工程时间线的引用、视图或共享可变存储；导出克隆可以单独编辑，对克隆的编辑只改克隆，克隆生成后对编辑工程的编辑不改这份克隆。v3 的「后台导出只读这份克隆」改为只说明导出任务从导出克隆取数据，不表示克隆不能被编辑。删除指定付费资源是单独编辑的一种，不限定编辑种类。一致的对照按克隆是否被单独编辑分开写。留空、不前移已由美术设计、跨端、音频、字幕导出四份 v3 审核确认。音频 v3 审核不同意 v3 按现状进入编码，要求同一个音频求值施加 `officialClipGain` 的静态增益和音量关键帧包络，导出快照和导出克隆固定这份包络，片段数上限 128（`AUDIO_SEGMENT_LIMIT`）列入补齐；字幕导出 v3 审核同意 v3，要求锚定在被删片段上的字幕留在原时刻、条目边界按精确有理数比较。两份意见已写入 v4，两份审核文件已复制到 `docs/studio/preview-export-consistency/`。

用户 t478u：「你用skill重写规划」。按 Superpowers 套件规划设计阶段的 skill，以 v4 为准整理了一份设计稿 `docs/superpowers/specs/2026-12-10-preview-export-consistency-design.md`（`brainstorming`），并按 `writing-plans` 格式写了一份实施计划 `docs/superpowers/plans/2026-12-10-preview-export-consistency.md`。实施计划只写文档，不执行；编码任务标明其他 bot 同意 v4 之前不得开始。

v4 状态是 **v4，待其他 bot 再审**。用户 t480u 之后已送审，见上文。其他 bot 同意之前不编码。阶段 1 提交 `76da0a2e` 和未提交的阶段 2 改动继续暂停，不合入。产品预览与导出仍不一致。


2026-12-08 18:32 前后，美术设计和跨端都同意 v3 的设计，并都确认删除指定付费片段后留空、不前移。意见在 `docs/studio/preview-export-consistency/review-art-design-v3.md` 和 `review-kuaduan-v3-20261208.md`。字幕导出和音频的 v3 审核尚未记入。编码继续暂停。产品仍不一致。


2026-12-08 18:32 之后，规划设计已从 v2 修订为 **v3**，文件是 `docs/studio/preview-export-consistency/design.md`。v3 按四份 v2 审核意见补写：美术设计要求的删除清单可见位置，以及后台导出期间监视器不能标成这次导出的成片预览；跨端要求的导出克隆固定媒体版本（含 `sourceVersion`）、预览与后台导出各自独立的执行和解码状态、删除指定付费片段后其余内容留空不前移（本方案选择，待再审确认）；音频要求改正 §2.7，选定 Dart 混音 `prepareAudioAsync` / `AudioBusGraph` / `mix48k` 为声音起点并写明它现在不完整，用户打开 limiter 时在同一个音频求值里施加；字幕导出确认字幕在合成器内绘制，补写交付帧采样与 `tiesToEven` 取整、工程画布全尺寸排字、合成器内一次绘制、导出克隆固定字幕条目与字体，以及 S1/S4 验证边界。状态是 **v3，待其他 bot 再审**，其他 bot 同意之前不得编码。本次只改文档，没有通知其他 bot，没有编码。阶段 1 提交 `76da0a2e` 和未提交的阶段 2 改动继续暂停，不合入。产品预览与导出仍不一致。

2026-12-08 18:25 之后，字幕导出不同意 v2 按现在的文字进入编码。单一合成器方向同意，并确认字幕改在合成器内绘制；v6 正文尚未改写，改写前以合成器内绘制为准。还要补：字幕采样时间只由交付帧决定；排字和画布按工程画布全尺寸；导出克隆固定字幕条目、动效、字体和字体替代策略。意见在 `docs/studio/preview-export-consistency/review-字幕导出-v2-20261208.md`。四个其他 bot 都已审 v2。美术设计同意，并有一处不阻止同意的建议。跨端、音频、字幕导出不同意按现状进入编码。下一步把这些意见改成 v3，再送审。编码继续暂停。


2026-12-08 18:24 前后，音频不同意 v2 按现状进入编码。架构和 limiter 写法可以同意。声音起点还不能同意：§2.7 把预览播放写成 Pulse 适配器不完整，Foundation 的播放和导出都先调用 `prepareAudioAsync`，用 Dart `AudioBusGraph` / `mix48k` 混音，Pulse 只播放混好的 PCM。音频建议以这条 Dart 混音为节目声音求值起点，并写明它现在还不完整。意见在 `docs/studio/preview-export-consistency/review-audio-v2.md`。字幕导出的 v2 审核尚未记入。编码继续暂停。


2026-12-08 18:24 前后，美术设计同意 v2 的设计，并建议写清删除清单在哪里给用户看，以及后台导出期间监视器不能标成这次导出的成片预览。意见在 `docs/studio/preview-export-consistency/review-art-design-v2.md`。跨端同意单一合成器方向，但不同意现在进入编码：导出克隆还要写清媒体版本是否固定、预览与后台导出的执行状态是否隔离、删除付费片段后其余内容的时间位置。意见在 `docs/studio/preview-export-consistency/review-kuaduan-v2-20261208.md`。字幕导出和音频的 v2 审核尚未记入。编码继续暂停。


2026-12-08 18:22，用户指出 v2 还没发给其他 bot。随后已在 Studio开发 群请跨端、字幕导出、音频、美术设计再审 v2（提交 `9f79578f`）。他们同意之前不编码。


2026-12-08 18:02 之后，用户 t472u 指出：两边不是同一条渲染管线，这样仍可能有问题；并且啾啾自己的方案也需要其他 bot 审核同意。方案 v1 此前的「审核通过」只是啾啾自审，不能当作其他 bot 已同意。后续编码已暂停。请其他 bot 审核的问题写在 `docs/studio/preview-export-consistency/review-request-other-bots.md`。阶段 1 提交 `76da0a2e` 仍只在独立分支，未推送。其后未提交的阶段 2 改动停在该工作区，没有继续。产品预览与导出仍不一致。

2026-12-08 18:03 之后，跨端不同意按「两条消费者」继续编码，要求预览和导出由同一个合成器出帧，并认为 `TimelineVideoGraph` 和 filtergraph 现在都不能直接定为那条完整管线。意见在 `docs/studio/preview-export-consistency/review-kuaduan-20261208.md`。字幕导出、音频、美术设计尚未给出审核结论。编码继续暂停。

2026-12-08 18:04 之后，字幕导出、音频、美术设计也不同意按「两条消费者」继续编码，都要求预览和导出由同一个合成器出帧。音频另外指出 §6.5「limiter 待 I-060 合入策略与契约 admitted 后再进默认路径」和已审规则冲突：V-024 通过前 limiter 不进默认导出，通过后仍可选、默认关闭；预览和导出要按同一个用户选择决定是否限幅。字幕导出指出未提交阶段 2 的导出 scale 会改画面尺寸，监视器则绕中心缩放；变化关键帧预览显示、导出拒绝；dissolve 在契约里算出但监视器没有画。三份意见分别在 `docs/studio/preview-export-consistency/review-字幕导出-20261208.md`、`review-audio.md`、`review-art-design.md`。四个其他 bot 都不同意当前 v1 继续编码。编码继续暂停。方案尚未改成同一合成器。

2026-12-08 18:13，用户 t474u 提出：「导出可以通过clone时间线，这样就可以后台导出了，同时假如有需要付费的时间线资源也可以在导出时间线删除而不会到编辑工程」。

2026-12-08 18:15，规划设计已从 v1 修订为 **v2**，文件是 `docs/studio/preview-export-consistency/design.md`。v2 按跨端、字幕导出、音频、美术设计四份审核意见，把架构改成「一份状态、一个合成器、两个出口」：节目监视器只显示节目合成器在播放头所在交付帧算出的节目帧和声音，导出只编码同一合成器按同一帧率逐帧算出的结果。画面合成选定以 native `studio_media` 的 CPU 合成节点为像素起点，并写明这个起点现在不是完整管线；声音部分以哪条现有音频实现为起点尚未选定，待音频再审。v2 另按 t474u 新增 3.9：导出开始时克隆一份时间线，后台导出只读这份克隆，导出期间编辑工程不改变这次导出，导出侧改动也不写回编辑工程；克隆是导出开始时的快照，不是第二条合成路径；需要去掉的付费资源只在导出克隆上删除，删除要能列出，删除范围以用户或既有规则指定的付费资源为限，未指定时不删除。v2 的状态是**待其他 bot 再审**，其他 bot 同意之前不得编码。阶段 1 提交 `76da0a2e` 和未提交的阶段 2 改动继续暂停，不合入。编码仍暂停。产品预览与导出仍不一致。

用户 2026-12-08 17:52 要求时间线播放器预览和导出在效果上完全一致，并由啾啾来做。规划设计 v1 在 `docs/studio/preview-export-consistency/design.md`，差距清单在同目录 `inventory.md`。设计审核已通过（这是啾啾自审 v1，不能当作其他 bot 同意；v1 之后已被 v2 取代，见上），产品壳主路径目前仍不一致：中心监视器是示意图，默认导出是裁切拼接。阶段 1 已在独立分支 `jiujiu/preview-export-consistency-20261208` 提交 `76da0a2e`，未推送、未合入。啾啾复跑定向测试 3/3 通过。中心监视器在桌面 demo 注入解码器时可以显示播放头对应的真实源帧，裁切映射与导出抽帧对照通过。测试没有驱动监视器控件本身。Web 入口没有注入解码器，只显示映射文字。导出因不支持而拒绝时，失败说明仍写成没有可导出的媒体。阶段 1 完成不等于已经一致。全量测试用例编写继续暂停。
