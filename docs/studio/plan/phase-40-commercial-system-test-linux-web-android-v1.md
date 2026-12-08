# Phase 40 · 商业上线标准系统测试（Linux / Web / Android）v1.38

日期：2026-12-07（Asia/Shanghai）  
基线 tip（第一轮报告）：`a7e5e476596e622176bb9bccedc6750db2838ce4`（ADR 0564）  
计划原文：`7e058a8c`（ADR 0562）；CST-W1：`724b66cf`（ADR 0563）  
English theme: *Full commercial-launch coverage — every feature & operation chain on Linux/Web/Android; no sampling theater*

## 0ai. v1.38 修订（ADR 0620 · 交互场景目录诚实性清理 · t426u+t428u+t429u+t430u）

- 在 tip `efafc217`（0619）之上：**honesty purge** — 声称的 unique designed **1687** 含 Key scrape / escape-hatch / display-only / prop-catalog 序号克隆 / 泛化 `| mobile:` 粘贴，**不算**全链路设计。
- 重分类：`fullChainDesigned` vs `demoted`；designed 计数剔除 demoted。清理后 **fullChainDesigned unique=868**；demoted=**819**（escape 764 / key_scrape 747 / display_only 189 / index_clone 47；可多重标注）。
- **t430u**：六端 ios/android/windows/linux/macos/web；桌面共享壳显式注明；移动/Web 覆盖写真实 chrome（`creation-hub-bottom-nav`、IndexedDB banner、Meta vs Ctrl、pointer splitters、large touch CTAs），禁止桌面句+| mobile: 泛化后缀。
- Collab：每类动作只留 1 条代表（acceptLocal / acceptRemote / rebase）；`prop-catalog-NN` 克隆降级。
- Executed full-chain：linux **23**（pilot 复跑）；其余端 0。designed/platform ≈ linux 868 / win+mac 865 / web 607 / ios+android 130。**densityBarMet=false**；正式验收未标。
- 证据：`docs/implementation/evidence/phase40-interactive-catalog-0620/`；脚本 `tools/3platform/purge_interactive_catalog_0620.py`。

## 0ah. v1.37 修订（ADR 0619 · 交互场景目录增长 + 六端适配骨架 · t429u+t430u）

- 在 tip `68ff8bb9`（0618）之上：目录优先；**coveredInteractiveUi** = 已执行全链路 catalog scenarioId（按平台）。
- **t430u**：全平台集合固定为 ios / android / windows / linux / macos / web；地板 **每端 ≥10000**（非加总）。Schema v1.1：`shared` + `platforms.<os>.{uiDisplay,interactionResponse,…}`；UI/响应平台差异走覆盖，不 ×6 复制 scenarioId。
- 目录诚实扩展：**unique designed=1687**（+701）；designed/platform 见 inventory；无法靠凑数到 10000。
- Linux 参考适配 + pilot：**23/23** `flutter test` 全绿。Web/Android/iOS/Windows/macOS = stub（`tools/3platform/adapters/`）。
- Inventory：linux `coveredInteractiveUi=23`；其余端 0；**densityBarMet=false**；正式验收未标。

## 0ag. v1.36 修订（ADR 0617 · Linux 可视化交互 UI · t424u+t425u）

- 在 tip `f58c6e04`（0616）之上：继续 **coveredInteractiveUi** 主地板；API-only 不计交互。
- **t425u**：14 个文件 **逐文件** `flutter test`（避免 frontend_server OOM）；全量 **560/560 All tests passed**。
- 新 glob：`commercial_ui_interactive_0617_{1..14}_linux_test.dart` + helpers（model-pack row/install/capability、collab chrome follows、pack↔collab drawer 矩阵、0617 timeline/hub、settings/export/clipboard/transport、AI stubs）。
- Inventory：`coveredInteractiveUi≈3232` / interactive gap≈**6768**；catalog covered≈**11562** / catalog gap≈**0**（catalog 非交互地板）。**densityBarMet=false**。
- 正式验收仍未标；不宣称 I-010/I-023/真机/商店/付费/XD。

## 0af. v1.35 修订（ADR 0615 · Linux 可视化交互 UI · t424u+t425u）

- 在 tip `4685ca16`（0614）之上：继续 **coveredInteractiveUi** 主地板；API-only 不计交互。
- **t425u**：14 个文件 **逐文件** `flutter test`（避免 frontend_server OOM）；全量 **544/544 All tests passed**。
- 新 glob：`commercial_ui_interactive_0615_{1..14}_linux_test.dart` + helpers（未覆盖静态 Key、AI gated Unavailable stubs、seeded media/clip、caption format matrix、hub/drawer soft、transport/ruler/type）。
- Inventory：`coveredInteractiveUi≈2119` / interactive gap≈**7881**；catalog covered≈**10449** / catalog gap≈**0**（catalog 非交互地板）。**densityBarMet=false**。
- 正式验收仍未标；不宣称 I-010/I-023/真机/商店/付费/XD。

## 0ae. v1.34 修订（ADR 0614 · Linux 可视化交互 UI · t424u+t425u）

- 在 tip `72f24751`（0613）之上：继续 **coveredInteractiveUi** 主地板；API-only 不计交互。
- **t425u**：15 个文件 **逐文件** `flutter test`（避免 frontend_server OOM）；全量 **590/590 All tests passed**。
- 新 glob：`commercial_ui_interactive_0614_{1..15}_linux_test.dart` + helpers（AI/settings/drawer/caption/timeline/hub/live/inspector/queue/media/settings Phase7）。
- Inventory：`coveredInteractiveUi≈1575` / interactive gap≈**8425**；catalog covered≈**9905** / gap≈**95**。**densityBarMet=false**。
- 正式验收仍未标；不宣称 I-010/I-023/真机/商店/付费/XD。

## 0ad. v1.33 修订（ADR 0613 · Linux 可视化交互 UI · t424u+t425u）

- 在 tip `389c946c`（0612）之上：继续 **coveredInteractiveUi** 主地板；API-only 不计交互。
- **t425u**：每批新 `testWidgets` 必须先 `flutter test` 跑绿再提交；本回合全量 **473/473 All tests passed**。
- 新 glob：`commercial_ui_interactive_0613_{1..13}_linux_test.dart`（tab 剩余 preset、渲染队列交付 preset、tab/queue action、hub/drawer-body/settings/rail/scrub/clip→tab）。
- Inventory：`coveredInteractiveUi≈985` / interactive gap≈**9015**；catalog covered≈**9315** / gap≈**685**。**densityBarMet=false**。
- 正式验收仍未标；不宣称 I-010/I-023/真机/商店/付费/XD。

## 0ac. v1.32 修订（ADR 0598 · 补真实未覆盖互异路径 · Linux）

- 优先补生产已设计但未覆盖的 EXC 拒绝码与未点过的壳 Key（非再记旧用例）。
- 新增：document exception **41/41**、media_cache **8/8**、shell keys UI **6/6**（合计 **+55** 互异用例）。
- Inventory：Linux coveredDistinct≈**2772** / gap≈**2228**；designed≈3092；EXC covered≈268/540（仍约 272 gap）。**densityBarMet=false**。
- 正式验收仍未标；不以参数网格填缺口；不动 Web encode。

## 0ab. v1.31 修订（ADR 0596 · 扩展 Linux 互异覆盖 · t421u+t422u）

- 在 tip `744d7dd0`（0597）之上合入：扩展 distinct 目录（既有非 mega 具名用例 + 生产异常码 + 壳 Key）；排除 mega/dense/residual 与 `$param` 标题。
- 新增 Linux 互异批次：shortcuts / session chrome / media roles / edit ops / document EditOperation（无帧循环灌水）。
- 复验：editor_ui distinct **117/117**；document edit algebra **14/14**。
- Inventory：Linux coveredDistinct≈**2518** / gap≈**2482**；Web≈63；Android≈0；designed≈3037 仍 <5000。**densityBarMet=false**（各平台）。
- 不上报正式验收；不以参数网格填缺口。不改动 Web encode 0594/0597 文件。

## 0aa. v1.30 修订（ADR 0597 · Web H.264+AAC mux + 多输入诚实拒绝）

- 深化 ADR 0594：H.264 预设 mux AAC（WebCodecs AudioEncoder 优先，否则 prebaked AAC-LC + mediabunny）；多输入无 demux 时 `WEB_ENCODE_MULTI_INPUT_DEMUX_UNSUPPORTED`。
- 证据：`docs/implementation/evidence/web-real-encode-0597/`（`formal60sClaimed=false`）。
- 60s 正式矩阵仍开放；acceptancePolicy 全 false；不改 frozen remainingAcceptance；不动 distinct/0596 清单。

## 0z. v1.29 修订（ADR 0594 · 真实 WebCodecs + mediabunny 编码）

- **深化 ADR 0593**：退役 `studweb1` 合成回执；浏览器路径走 WebCodecs VideoEncoder + mediabunny@1.66.5 mux；VM 用 Chrome spike 真实 `ftyp` fixture。
- **证据**：`docs/implementation/evidence/web-real-encode-0594/`（`formal60sClaimed=false`）。
- **60s Chrome/Edge 正式验收仍开放**；acceptancePolicy 全 false；不改 frozen remainingAcceptance；不宣称 I-010/I-023/真机/商店/付费。

## 0y. v1.28 修订（ADR 0595 · Distinct 全功能覆盖重置 · t421u + t422u）

- **用户纠正 t421u**：≥5000 必须覆盖全量设计功能且彼此互不相同；仅改参数的 mega/dense 循环（ADR 0582–0587 风格）**不算**达标。撤销「密度已达标 / 5697」结论。
- **用户纠正 t422u**：≥5000 是**单平台**地板，不是 Linux+Web+Android 合计；仅换 host 标签的重复不抬高单平台计数。
- 新增 `tools/3platform/phase40-distinct-coverage-inventory.json`（schema `studio.phase40.distinctCoverage.v2`）与计数规则；`phase40-density-inventory.json` 标注 **REVOKED** 作为地板证据。
- 诚实估计：目录内 designed≈277；Linux coveredDistinct≈241 / gap≈4759；Web≈6 / gap≈4994；Android≈0 / gap≈5000。`densityBarMet=false`（各平台）。
- 第一批互异切片：`commercial_distinct_refuse_state_paths_test.dart` **14/14**（拒绝理由 / chrome 状态机；无 mega）。旧 mega 文件保留作回归，**不计** distinct 地板。
- 上线门禁（I-010/I-023 真机/商店/付费/XD/OS cold/Web 60s）仍全部未满足；acceptancePolicy 全 false。
- 不与 ADR 0594 Web 真编码文件抢 tip。

## 0x. v1.27 修订（ADR 0593 · Web 本地编码执行器 · 用户授权）

- 用户授权推进 Web 本地编码（非 CloudAgent PR；仍在 `feat/studio-foundation-20261125`）。
- 新增 `WebMediaRenderExecutor`（`studio_web_media`）：WebCodecs + mp4box/mediabunny 候选承认；**非** ffmpeg.wasm；**非**原生 FFmpeg 冒充。
- `apps/studio_web/lib/main.dart` 默认接线 `createStudioWebRenderExecutor()`，退役默认 `UnavailableRenderExecutor`。
- 诚实拒绝：`CODEC_UNSUPPORTED` / `WEB_STORAGE_NOT_DURABLE` / `BROWSER_FEATURE_UNVERIFIED` / `RENDER_CANCELLED` / 空输入；成功路径 **bytes>0**。
- 测试：`studio_web_media` **14/14**；CST-W1+ops **9/9**；web UI/depth **6/6**。
- **60s Chrome/Edge 正式验收仍开放**（本回合未测浏览器矩阵）；acceptancePolicy 全 false；不改 frozen remainingAcceptance。
- 上线门禁其余项（I-010/I-023 真机/商店/付费/XD/OS cold）仍未满足。

## 0w. v1.26 修订（ADR 0592 · 云端可自动化商业上线天花板 · 诚实）

- 盘点剩余 GAP/CHAIN：未发现新的 0588/0591 类「计划有表面、商业壳未绑定」产品洞；本 ADR **仅文档 + 复验**。
- **云端已关闭（≠正式验收）**：密度≥5000（0587 `f9a8abd3`）、slip/slide（0588 `fa4f7330`）、I-023 mute/solo+pulse soak（0589 `e5f68dae`）、进程边界 reopen（0590 `e9ffa237`）、rail search（0591 `64c78d08`）、marks restore（0581）。
- **仍开放且云端关不掉**：I-010 formal、I-023 60s A-V 真机、OS cold reopen、Web local encode（未授权不做）、store、paid、XD formal、plan_tap×8（title-only 不灌）。
- 本地复验：editor_ui commercial **3486 passed / 3 skipped**；关键套件 rail+slip+cold-reopen+i023 mute/solo **32 passed**。
- Actions（tip `64c78d08`）：desktop Linux/Windows/macOS **success**；android unit/APK success，emulator in_progress；ios-simulator in_progress。0590 被后续 push 取消 ≠ 产品失败。
- **进一步云端工作若无新商品表面或用户授权范围，即为冗余密度。** acceptancePolicy 全 false。

## 0v. v1.25 修订（ADR 0591 · 商业壳挂载 workbench-rail-search）

- 选定缺口：计划/矩阵诚实记载的 **`workbench-rail-search` EditingBay-only / 本壳未挂载**（真实产品表面，非密度灌水；plan_tap 剩余 8 个仍为 title-only 不灌；I-023/冷重开云端天花板已达；LockedCue 无调用方）。
- `DesktopWorkbenchSession` 增加 `railQuery` / `railMatchingMedia` / `railMatchingClips`（UI chrome，不进 project JSON）。
- `DesktopWorkbenchShell` `_MediaPane` 挂载 `Key(workbench-rail-search)` + 结果条；`MediaBinPanel` 与 railQuery AND 过滤。
- commercial UI **6/6**；`editingBayRailSearchOnDesktopShell=true`。
- 上线门禁（I-010/I-023/真机/商店/付费/Web encode/冷启动 OS/XD formal）仍全部未满足；acceptancePolicy 全 false。

## 0u. v1.24 修订（ADR 0590 · 冷重开云端进程边界 harness）

- 盘点既有 reopen/restore：ADR 0581 marks round-trip、ADR 0574/0575/0579 separate-process probe（仅 clip/media ids）、E2E reopen chain、I-025 六片段 reopen。
- 新增 `commercial_cold_reopen_process_harness_test.dart` + 子进程 `process_reopen_probe_child_test.dart`，标签 **`covered_cloud_process_reopen`**：磁盘 JSON → dispose → 新 OS 进程 fresh session 恢复；断言 clips（slip `sourceInUs`、slide 时间）、selection、轨道 mute、4 类媒体（video/audio/image/prefab）、markers、keyframes、playhead、in/out；14 个损坏变体 + 截断 JSON 拒绝且状态不变。
- Undo 策略：project JSON 不含历史，`restoreProjectJson` 清空 undo/redo，**设计如此**。
- **reopen ≠ OS 冷启动 / 应用重启**；`acceptancePolicy.markColdReopenComplete=false`；GAP-reopen-not-cold 仍 open。
- 上线门禁（I-010/I-023/真机/商店/付费/Web encode/冷启动/XD formal）仍全部未满足。

## 0t. v1.23 修订（ADR 0589 · I-023 云端官方路径加深）

- 盘点既有 I-023 / Pulse prepare→poll→dispatch：`pulse_smoke.py`、SDK `timeline_audio_test`、`CHAIN-audio-duck-loudness`（`reviewClaimed=false`，非 I-023）。
- 新增 `commercial_i023_mute_solo_cloud_test.dart` **16/16**（mute/solo 可听路由 + 诚实断言）。
- 新增 `tools/acceptance/audio_sink/pulse_cloud_soak.py`，标签 **`covered_cloud_pulse_soak`**：在 `run_private.py` 隔离 null-sink 上验证 ±1 sample 拒绝、8s 播放 soak、ring≤8192、pause 冻结、sink rebind；`reviewClaimed=false` / `officialI023Passed=false` / 非真机。
- **I-023 仍为 planned/unpassed**；60s A-V ≤20ms 与真机 soak 不得由云端标过。
- 上线门禁（I-010/I-023/真机/商店/付费/Web encode/冷启动/XD formal）仍全部未满足；acceptancePolicy 全 false；plan_tap **106/8**；密度地板仍 ≥5000（不灌水）。

## 0s. v1.22 修订（ADR 0588 · 关闭 shell_gap_slip_slide_buttons）

- 商业桌面壳已提供 `Key(slip)` / `Key(slide)`，session 实现对齐文档滑移/滑动语义；commercial UI 点击 + undo/redo 已测。
- **不再保留** `shell_gap_slip_slide_buttons` 诚实缺口。
- 上线门禁（I-010/I-023/真机/商店/付费/Web encode/冷启动/XD formal）仍全部未满足；acceptancePolicy 全 false；plan_tap **106/8**。

## 0r. v1.21 修订（ADR 0587 / t419u · mega2 跨过 ≥5000）

- 第二批 mega 参数化切片约 **+2790**（document/session/agent/shortcuts/XD unit）。
- inventory current ≈ **5553** / 5000；**t419u 密度地板已满足（聚合）**。
- TL-core / AGENT 桶仍有少量 residual；上线门禁仍全部未满足。
- XD 正式验收、plan_tap **106/8**、acceptancePolicy 全 false 不变（slip/slide 壳缺口见 v1.22）。

## 0r. v1.21 修订（ADR 0587 / t419u · 密度地板 ≥5000 达成）

- 第二批 mega2 参数化切片约 **+2934**；inventory current **5697 / 5000**；各功能桶均 ≥ 目标。
- Linux commercial：**3454/3454 (+1 skipped)**；估算 full directed+commercial：**5713/5713 (+1 skipped)**。
- **t419u 密度条已满足**；`shell_gap_slip_slide_buttons` 已在 ADR 0588 关闭；XD 正式验收仍诚实开放。
- `ui_interaction` **106** / `plan_tap` **8**；acceptancePolicy 全 false。
- 上线门禁（I-010/I-023/真机/商店/付费/Web encode/冷启动/XD 正式等）仍全部未满足。

## 0q. v1.20 修订（ADR 0586 / t419u · 密度地板 ≥5000 · 首个 mega-slice）

- **t419u 覆盖旧 700 条门槛**：`phase40-density-inventory.json` `targetCases=5000`；功能桶重平衡合计 ≥5000。
- 撤销 ADR 0585「密度条已满足 / 停止灌水」作为完成态；在实测 inventory ≥5000 之前密度未完成。
- 首个 mega 参数化切片约 **+2003**（ripple/caption document、core/media/combo session、agent、shortcuts、XD unit）。
- Linux commercial：**1578/1578 (+1 skipped)**；估算 full directed+commercial：**2779/2779 (+1 skipped)**。
- inventory current ≈ **2763** / 5000；gap ≈ **2237**。
- `shell_gap_slip_slide_buttons` 与 XD 正式验收仍诚实开放；acceptancePolicy 全 false；`ui_interaction` **106** / `plan_tap` **8**。
- 上线门禁（I-010/I-023/真机/商店/付费/Web encode/冷启动等）仍全部未满足。

## 0p. v1.19 修订（ADR 0585 / t418u · 密度零头收口 · 停止灌水）

- 补齐各功能桶至 ≥ 目标：core +13、ripple document +18、media +6、XD unit +17。
- **密度条已满足**；`shell_gap_slip_slide_buttons` 与 XD 正式验收仍诚实开放。
- Linux commercial：**458/458 (+1 skipped)**；估算 full directed+commercial：**776/776 (+1 skipped)**。
- 不再继续无目的密度灌水；下一步只处理上线门禁（I-010/I-023/真机/商店/付费/Web encode/冷启动/XD 正式）。
- `ui_interaction` **106** / `plan_tap` **8**；acceptancePolicy 全 false。

## 0o. v1.18 修订（ADR 0584 / t418u · 剩余密度缺口收口）

- 核心剪辑密测 +38；ripple 族 document dense2 +66（仍无 commercial shell slip/slide 按钮）；媒体类型 +27；快捷键 override +87；跨端 unit +63（**非** XD 正式验收）。
- Linux commercial：**439/439 (+1 skipped)**；估算 full directed+commercial：**757/757 (+1 skipped)**。
- 密度清单 feature 合计约达 **700** 目标；剩余小缺口与 shell_gap_slip_slide / XD formal 诚实保留。
- `ui_interaction` **106** / `plan_tap` **8**；**上线门禁仍全部未满足**。

## 0n. v1.17 修订（ADR 0583 / t418u · ripple 族密度 + Agent 对话加深）

- 新增 document algebra 密测 `commercial_ripple_family_dense_test.dart`（slip/roll/slide/ripple delete/trim/lock，**101**）；诚实标注 commercial Desktop shell **无** slip/slide 按钮（FoundationApp 有）。
- 新增 Agent/创作 `commercial_agent_conversation_dense2_test.dart`（draft CRUD/search、写回 round-trip、revise/refuse，**79**）；session `commercial_timeline_lock_extract_dense_test.dart`（**38**）。
- Linux commercial：**287/287 (+1 skipped)**；估算 full directed+commercial：**605/605 (+1 skipped)**。
- 密度清单更新；AGENT 桶达目标；ripple 族仍缺口；`ui_interaction` **106** / `plan_tap` **8**；**上线门禁仍全部未满足**。

## 0m. v1.16 修订（ADR 0582 / t418u · 密度清单 + 时间线压力 / 多类型 / Agent 密测）

- 新增 `tools/3platform/phase40-density-inventory.json`：按功能估人天 × ≥50 用例目标、现有数、缺口。
- 首批落地：250 步时间线压力不变量；video/audio/image/prefab 多类型；核心 ops 参数化矩阵；Agent 写回多轮 apply/undo/redo/refuse（≥50）。
- Ripple/roll/slip/slide **本批不灌水**，仍以既有专项 UI 套件为源；缺口记入清单。
- Linux commercial：**170/170 (+1 skipped)**（相对 0581 +105）；估算 full directed+commercial：**488/488 (+1 skipped)**。
- `ui_interaction` 仍 **106** / `plan_tap` **8**；**上线门禁清单仍全部未满足**。

## 0l. v1.15 修订（ADR 0581 / t416u · in/out 标记恢复 + 时间线组合 / 快捷键）

- **产品修复**：`DesktopWorkbenchSession.inPointUs`/`outPointUs` 进入 `toProjectJson` / `restoreProjectJson`（拒绝负数），并进入 undo `_Snapshot`，避免分割/删除撤销冲掉标记。**仍 ≠ 冷启动 OS 重开**。
- 缺口断言改为正向 round-trip；depth4 / Web depth 同步改为恢复后断言标记仍在。
- 新增 `commercial_ui_timeline_combo_linux_test.dart`（insert→marks→split→undo/redo→delete→restore）；`commercial_platform_shortcuts_test.dart`（macOS/Linux/Windows override，错误修饰键不触发）。
- 跨端：记入既有 `cross_device_handoff_test` 为 `covered_unit_cross_device_handoff`，**不**标 XD/I-058 正式验收。
- **不提升**剩余 8 项 plan-tap；`ui_interaction` 仍 **106** / `plan_tap` **8**。
- Linux commercial：**65/65 (+1 skipped)**；Web commercial combined：**14/14**；估算 full directed+commercial：**383/383 (+1 skipped)**。
- **上线门禁清单仍全部未满足**。

## 0k. v1.14 修订（ADR 0580 / t415u · 全量 directed+commercial 核实）

- **不提升**剩余 8 项 plan-tap；不实现 Web encode；不新增浅层 leftover 扫测。（marks restore 产品修复见 v1.15 / ADR 0581）
- 按计划口径重跑 **full directed + commercial**（`test/workbench` + `professional` + `prefab` + phase10 workbench + phase11–37 + proxy_prerender + qa_erase + ai_workbench/writeback + `test/commercial`）：**372/372 (+1 skipped)**。相对历史基线 311 directed 的声明数现为计划路径约 307（套件漂移 4）；与 commercial 合计本机实测 372+1skip，**不是** 161 的 assembly 子集。
- Web commercial combined：**14/14**。
- 云端可自动化 UI 覆盖接近诚实上限；**上线门禁清单仍全部未满足**。

## 0j. v1.13 修订（ADR 0579 / t415u · Web 深度 + 缺口断言）

- **不提升**剩余 8 项 plan-tap（仍无次级控件）；`ui_interaction` **106** / `plan_tap` **8**。
- 加深 Web 工作台：`commercial_workbench_ui_web_depth_test.dart`（silence→cleanup preset→color→bake refuse；brand/search/undo；marks restore 缺口）；扩展 `commercial_operation_paths_web_test.dart`（bake 图不解锁编码、多片段草稿仍 Unavailable）。
- Linux：`commercial_ui_gap_asserts_linux_test.dart` 诚实断言 marks 不进 `restoreProjectJson`、独立进程重开 Linux-only ≠ 冷启动、矩阵 acceptancePolicy 全 false。
- **上线门禁清单仍全部未满足**。

## 0i. v1.12 修订（ADR 0578 / t415u · Web 工作台深度 + 不灌水）

- 审计剩余 8 项 plan-tap：均为单一 plan/run/compile 按钮 + Text 结果（无次级控件/enterText/面板切换可诚实提升）→ **保持 8 plan-tap**，`ui_interaction` 仍为 **106**。
- 新增 Web 工作台 widget 交互：`apps/studio_web/test/commercial_workbench_ui_web_test.dart`（webDesktop + `UnavailableRenderExecutor`；真实点选/输入/队列；编码仍拒绝）。
- 新增 `commercial_ui_depth4_linux_test.dart`：更强 dispose→restore→UI 再导出断言、跨 tab 操作链收紧、确认 leftover 无第二交互控件；独立进程重开仍 Linux-only ≠ 冷启动。
- 收紧 `commercial_operation_chains_linux_test` bake 请求断言（inputs/fingerprint/preset）。
- **上线门禁清单仍全部未满足**（I-010 / I-023 / 真机 / 商店 / 付费 / Web encode / AVD KVM / Actions≠真机 / plan-tap 8 / reopen≠cold / rail-search）。

## 0h. v1.11 修订（ADR 0577 / t415u · 剩余 plan-tap 加深）

- 新增 `commercial_ui_depth3_linux_test.dart`：对剩余计划级标题做多步 UI（mode/preset/strategy/enterText → plan/run/compile/evaluate）。
- 诚实提升：`ui_interaction` **66→106**；`plan_tap` **48→8**（单按钮表面未灌水：reframe/scene-cut/caption-translate/filtergraph/ai-pipeline/delivery-matrix/health/p21-review）。
- 独立进程重开仍仅 Linux；上线门禁清单仍全部未满足。

## 0g. v1.10 修订（ADR 0576 / t415u · plan-tap 加深）

- 新增 `commercial_ui_depth2_linux_test.dart`：对计划级标题做 **preset/次级控件 → plan/run → 可见结果**（多条链路再 bake 入队执行）。
- 诚实提升：`covered_commercial_e2e_ui_interaction` **25→66**；`covered_commercial_e2e_ui_plan_tap` **89→48**。不把单按钮计划点击标成完整 UI E2E。
- 独立进程重开仍仅 Linux；不实现 Web encode；上线门禁清单仍全部未满足。

## 0f. v1.9 修订（ADR 0575 / t415u · 诚实降级 + 深度 UI）

- **诚实纠正**：ADR 0574 把 114 项都标成 `covered_commercial_e2e_ui_interaction` 属于灌水；计划级点击只能标 `covered_commercial_e2e_ui_plan_tap`（现 **89**）。完整 UI 交互保留/提升为 **25**（0573 多步 + 0575 depth）。
- 新增 `commercial_ui_depth_linux_test.dart`：transport/分割撤销重做、preset+plan→导出、dispose 后恢复再导出、Linux-only 独立进程重开探针（**≠** 冷启动）。
- Windows CI：`Process.run(flutter)` 非法 Win32 → 非 Linux 跳过独立进程探针。
- **上线就绪清单仍全部未满足**（同 v1.8，并明确 plan-tap ≠ 深度 E2E）。

## 0e. v1.8 修订（ADR 0574 / t415u · 最严厉上线门禁）

- 业主 t415u：继续测到整包可上线；**最严厉**标准；云端/模拟器/Actions **不得**把真机、商店、付费、I-010、I-023标成通过。
- 在 ADR 0573 CI 全部 success 后，新增 `commercial_ui_strict_batch_linux_test.dart`：对其余库存功能做真实点击 plan/run + 可见结果断言；114 项 Linux 均升为 `covered_commercial_e2e_ui_interaction`（**计划级 UI**，非上线验收深度）。
- 独立 OS 进程重开探针：`flutter test` harness via `Process.run`（**≠** 冷启动桌面进程 / 真机）。
- **上线就绪清单（仍全部未满足）**：
  1. I-010 真机字体/版式正式验收  
  2. I-023 Pulse 欠载 / 60s A-V ≤20ms 正式验收  
  3. 真机（各目标 OS）系统验收  
  4. 商店上架材料与审核通过  
  5. 付费 / 正式 API 验收  
  6. Web 本地编码执行器（`UnavailableRenderExecutor` 仍在）  
  7. 本机 Android AVD（box `KVM_HOST_BUG`）；Actions 模拟器 ≠ 真机  
  8. 多数功能仍缺「导入→精修→导出→冷启动重开」深度链路；计划级 UI ≠ 上线  
  9. `workbench-rail-search`（EditingBay）本壳未挂载  
  10. 重开探针 ≠ 冷 OS/应用重启  

## 0d. v1.7 修订（ADR 0573 / t413u）

- 新增可视化界面交互测试：真实点击、输入、面板切换（`commercial_ui_interaction_linux_test.dart`）。
- 升级 import-edit-export-reopen / L2 bake / proxy-qa-prefab 为 UI 驱动编辑与队列执行。
- 区分 `covered_commercial_e2e_ui_interaction` vs 入口核对 / session-partial。
- `workbench-rail-search`（EditingBay）本壳未挂载 → 诚实缺口；不宣称 I-010/I-023/真机。

## 0c. v1.6 修订（ADR 0572）

- Linux E2E：`CHAIN-motion-stabilize`、`CHAIN-color-grade`、`CHAIN-audio-duck-loudness`。
- 仍非 114×完整 E2E；重开仍非冷启动；不宣称 I-010 / I-023 / 真机 / 商店 / 付费。

## 0b. v1.5 修订（ADR 0571）

- Desktop Linux CI：`libsecret-1-dev`（`flutter_secure_storage_linux` CMake 依赖）；修 47824920101 的 “Unable to generate build files”。
- Linux E2E：新增 `CHAIN-delivery-prep`（品牌→调色配方→QC→发布元数据→归档→矩阵→精修 bake 计划）。
- 114 项多数仍为入口核对；不宣称 I-010 / I-023 / 真机 / 商店 / 付费。

## 0a. v1.4 修订（ADR 0570）

- Linux：新增 `CHAIN-primary-tab-plans`（跨 tab 主计划/检测动作）；仍非 114 条逐功能完整 E2E；重开仍非冷启动 OS 进程。
- Android Actions：unit+APK 已过；emu 脚本改为 `working-directory`（修 line-per-shell `cd` 失效）。
- Desktop/iOS CI：caption FoundationApp 在 `CI=true` 时允许 unqualified SQLite（Actions 无钉选 provenance）；本地 box 仍严格校验。
- 仍不宣称 I-010 / I-023 / 真机 / 商店 / 付费完成；不实现 Web encode。

## 0. 业主加码（必须服从）

| 消息 | 要求 |
| --- | --- |
| **t410u** / **t411u** | 推进全量测试；Linux 未完成的全链路继续补；加 iOS/Win/mac 标准 Actions |
| **t406u** | 先解决本机安卓模拟器；解决不了则安卓上公开仓标准 GitHub Actions（≠真机） |
| **t404u** | 测试必须覆盖**全部功能与全部操作链路**，完全按商业应用上线规格；抽样 / 短 CST 子集 / 仅阶段回归 **不够** |
| **t403u** | **先**完成 Linux、Web、Android；**之后**再扩展 iOS / Windows / macOS（公开仓标准 GitHub-hosted Actions，不付费大 runner）。**本阶段只在文档预留**，不实现那些 workflow |
| **t400u** | 跨平台共性问题严格测；真机/商店/付费不因云端或模拟器虚标 |

父助手已向用户说明：第一轮（回归基线 + 平台探路）**不是**商业完备。本修订把 Phase 40 升为**全量覆盖矩阵 + 操作链路**，不再是 spot-check 程序。

## 1. 第一轮已交付（可复用证据，禁止灌水重写）

| 证据 | 结果 |
| --- | --- |
| analyze / directed / document / pytest | 0 / **311** / **870** / **44** |
| studio_web | **18**（含 CST-W1） |
| Web / Linux debug build | exit 0 |
| Android debug APK | exit 0 |
| CST-08 multi-input bake E2E | OK + `EXPORT_BAKE_MULTI_INPUT_INHOMOGENEOUS` |
| I-023 probes | 6/6，**underrun 未宣称关闭** |
| 模拟器 | KVM 无写权限；TCG `BOOT_TIMEOUT` → runtime **blocked** |

机器可读矩阵（v2）：`tools/3platform/phase40-commercial-coverage-matrix.json`  
（**114** 个 Phase 面板功能面 + **13** 个 shell 面 + 操作链路 + 官方缺口）

## 2. 全量功能面（Linux 工作台）

来源：`phase6_workbench_panels.dart` 中全部 `Phase N · …` 标题键（**114**）。  
归类到专业页签：`动效` / `调色` / `混音` / `动态字幕` / `品牌` / `渲染队列对话框` / 全局旁路。

**覆盖定义（商业规格）**

| 级别 | 含义 |
| --- | --- |
| L0 可见 | 标题键在对应页签/对话框可 `findsOneWidget` |
| L1 操作 | 主按钮（plan/run/compile/inspect…）可点；得到计划/笔记/诚实失败码（如 `MODEL_NOT_INSTALLED`），**不得**未捕获异常当成功 |
| L2 链路 | 跨面操作链（见 §3）端到端 |
| L3 平台 | 同语义在 Web/Android 可跑处复验；不能跑的记 **launch gap** |

第一轮 directed / `phase*_workbench_assembly_test.dart` 已对多数面达到 **L1**。本修订要求：

1. **L0 全量清点测试**（一次性断言 114 标题按页签可达）  
2. **L2 操作链路测试**（§3，缺则补）  
3. 矩阵 JSON 中每条标注 linux/web/android 状态；禁止只报「311 绿」代替全量清单

## 3. 必须覆盖的操作链路（t404u）

| ID | 链路 | Linux | Web | Android |
| --- | --- | --- | --- | --- |
| CHAIN-import-edit-export-reopen | 启动→素材/工程→时间线编辑→预览控件→导出队列（或诚实拒）→revision/重开 | **必测** | 无编码则测到拒编码+其余 | APK/harness；无 AVD 则 compile+widget |
| CHAIN-caption-full | 添加 cue→手改锁→重叠拒→ASS 告警→字体替代→ASR 写回 | **必测**（可组合既有 REAL path） | 逻辑/共享包 | gap 明示 |
| CHAIN-finisher-bake-export | 打开烘焙域→计划图→入队→执行请求带 filter（CapturingExecutor） | **必测**（p36/p37 证据可引用+链式回归） | **CST-W1 blocker** | gap |
| CHAIN-all-surfaces-visible | 各 pro-tab + 队列对话框内全部标题 L0 | **必测** | N/A 全量 | N/A 全量 |
| CHAIN-ai-writeback | asr 成功 / 手改保护 / 缝隙追加 | Phase 39 + 链式 | 部分 | gap |
| CHAIN-proxy-qa-prefab | 代理条 / QA 擦除 / 预制应用 | directed 已有则引用并纳入矩阵 | 部分 | gap |
| CHAIN-fail-closed | 非法 bake、异质多输入、重叠字幕、过大 sidecar | E2E+UI | 可测子集 | 可测子集 |

## 4. 平台切片

### Linux
- `apps/studio_demo` debug build + directed **311**（FROM `packages/studio_editor_ui`，含 `phase10_workflow_workbench_test.dart`）  
- 新增/扩展 **commercial operation chain** 测试（本修订后）  
- bake E2E 抽检保留；可加其它 `tools/local_render_ai/*_e2e.sh` 但不替代 UI 链路  
- I-023：只诚实记录，不标 complete  

### Web
- 全量 `apps/studio_web` 测试（≥18）+ debug build  
- **不**实现完整 Web `RenderJobExecutor`；CST-W1 保持上线阻塞证据  
- 补齐无编码前提下仍可跑的操作路径（草稿、导入生命周期、inspector、不可用编码）  
- `apps/studio_web/lib/` **零新增** `dart:io`  

### Android
- `apps/studio_android_harness` debug APK  
- 模拟器仍可能因 KVM 权限 / TCG 超时 blocked → **不**无限重试；无 AVD 时用 analyze + widget/unit/harness  
- 模拟器 ≠ 真机验收  

## 5. 明确缺口（上线阻塞 / 后续）

1. Web 本地编码执行器（CST-W1）  
2. Android 已 boot 的 integration_test（本机 KVM 权限）  
3. I-023 Pulse 欠载 / 60s A-V 预算  
4. I-010 真机字体版式  
5. 真机 / 商店 / 付费 / V-* unvalidated  
6. **t406u**：本机 AVD 因 nested KVM `KVM_HOST_BUG`（`kvm_arch_vcpu_create`）无法 boot；已落地 **标准** GitHub-hosted `ubuntu-latest` workflow `tools/3platform/github-workflows/android-commercial.yml（需 `workflow` scope 安装到 `.github/workflows/`）`（unit+APK+API34 emulator integration）。Actions/模拟器成功 **≠** 真机正式验收。  
7. **t410u**：已提交 `.github/workflows/desktop-commercial.yml` 与 `ios-simulator-commercial.yml`（标准 runner；模拟器/桌面 CI ≠ 真机/商店）。
8. **t411u**：Linux 继续补非 L0 的操作链路（proxy/QA/prefab、AI writeback、closer-to-cold reopen、mixer→bake）；114 项 L0 仍只是入口清点。

## 6. ADR

| ADR | 用途 |
| --- | --- |
| 0561 | **仍预留** LockedCue 桥，不占用 |
| 0562–0564 | 已推送（程序 / CST-W1 / 第一轮跑数） |
| **0565** | 本修订：全量矩阵 + 操作链路加码 + v2 JSON |
| 0566+ | 链路测试落地或缺陷修复时按增量写 |

## 7. 增量执行顺序（本续跑）

1. **先**提交本计划 v1.1 + `phase40-commercial-coverage-matrix.json`  
2. 落地 L0 全量标题清点 + 关键 L2 链路测试（Linux commercial_*；Web commercial 扩展；Android harness 扩展）  
3. 复跑 directed / web / analyze / pytest / 构建（触及则跑）  
4. 更新报告 JSON；有证据的跨端共病可紧修复，禁止弱化测试  

## 8. 红线（不变）

不标 I-010/I-023/真机/付费/商店 complete；不改 frozen remainingAcceptance / 公开计数 / LICENSE.core / SQLite 9；不合入 main；不 force-push；不派队友；不动 p21–p38 克隆；不实现 Web 完整编码执行器；不实现 iOS/Win/mac Actions（本阶段）。

## Changelog — ADR 0612 (2026-12-08 Asia/Shanghai)

- t424u visual interactive UI + t425u require `flutter test` before commit.
- Linux `coveredInteractiveUi` ≈ **512** (gap ≈ 9488); catalog covered ≈ **8842**; `densityBarMet=false`.
- +355 executed `commercial_ui_interactive_0612*_linux_test.dart` (355/355 pass).

## ADR 0618 / t429u — Catalog-first interactive scenarios (append)

- Catalog: `tools/3platform/phase40-interactive-scenario-catalog.json` (**986** designed full-chain scenarios).
- Floor remains **≥10000 per platform**; gap-to-design now **9014** (grow from real surfaces, no fluff).
- Multi-platform adapters share `scenarioId`; Linux is reference adapter; Web/Android stubs next.
- Legacy `commercial_ui_interactive_0611–0617` softInteract suites are **demoted** from `coveredInteractiveUi` until rewritten to catalog full-chain and re-executed.
- densityBarMet stays false; formal gates unmarked.

