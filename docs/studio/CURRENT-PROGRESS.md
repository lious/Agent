# Studio 当前进度与全貌

- 记录时间：2026-12-08 17:40（Asia/Shanghai）
- 共享功能分支：`feat/studio-foundation-20261125`
- 共享分支当前提交：以本文件所在提交为准。写下这句话时，上一份进度提交是 `a48eea1a`。
- 用途：以后只看文档，也能知道工程做到哪里、哪些设计已审、哪些代码还在独立工作区、哪些验收不能算通过。

本文件记录进度，不改变任务状态。`docs/implementation/task-status.json` 的公开计数仍是 complete 0 / partial 62 / planned 12 / blocked 13（`asOf` 2026-12-01）。不要把下面的独立分支工作写成这些计数已经变化。

## 现在停在哪里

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

用户 2026-12-08 17:52 要求时间线播放器预览和导出在效果上完全一致，并由啾啾来做。规划设计 v1 在 `docs/studio/preview-export-consistency/design.md`，差距清单在同目录 `inventory.md`。设计审核已通过，产品壳主路径目前仍不一致：中心监视器是示意图，默认导出是裁切拼接。阶段 1 开始编码，阶段 1 完成不等于已经一致。全量测试用例编写继续暂停。
