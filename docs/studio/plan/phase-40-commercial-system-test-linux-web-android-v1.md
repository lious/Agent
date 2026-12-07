# Phase 40 · 商业上线标准系统测试（Linux / Web / Android）v1

日期：2026-12-07（Asia/Shanghai）  
基线：`feat/studio-foundation-20261125` @ `bbceeb69f37c4dce37f3fb74cfdd3f4a43448644`（Phase 39 / ADR 0560）  
English theme: *Commercial-launch system test program — shared matrix first, honest platform blockers, no fake acceptance*

用户（t400u）：先 Linux、Web、Android；跨平台共性问题必须按商业上线标准全面、系统测试。iOS / 用户 Mac / Windows / macOS 全量系统测不在范围。

父助手已说明：真机、商店、付费接口**不会**因云端或模拟器结果标成通过；I-010 / I-023 正式验收保持开放。

## 1. 为什么是现在

功能增量（导出烘焙、多输入诚实失败、字幕手改锁）已推到 tip，工作台 311 / Web 16 / 调试构建已绿。但这些仍是**阶段契约与组装回归**，不是商业上线口径的**系统测试程序**：

- 缺一条跨端共用的「导入 → 编辑 → 预览 → 导出 → 重开」矩阵
- Web 仍绑定 `UnavailableRenderExecutor`（已知上线阻塞，本阶段**不**实现完整 Web 编码执行器）
- Android 有同机 harness + AVD，但未作为商业系统测批次收口
- I-023 Pulse 欠载、I-010 真机字体版式仍须诚实记录，不得虚标

## 2. 已有覆盖盘点（回归基线，不灌水）

| 层 | 现状（Phase 39 tip） | 本阶段用法 |
| --- | --- | --- |
| `studio_document` | **870**（含 caption ASR reapply） | 回归基线一次 |
| Directed workbench（自 `packages/studio_editor_ui`：`test/workbench` / `professional` / `prefab` / `phase10_workflow_workbench_test.dart` / phase11–37 / proxy / qa_erase / ai_workbench） | **311** | 回归基线一次；**禁止**在仓库根跑导致 prefab 资源失败 |
| `apps/studio_web` | **16** | 回归 + 诚实断言「本地编码不可用」 |
| `studio_interchange` / `studio_media_cache` | 472 / 96（Phase 38 tip 备忘） | 需要时抽回归；bake E2E 脚本已在 `tools/local_render_ai/` |
| pytest s10 guardrails | **44** | 每轮硬门槛，不改套件 |
| Caption goldens / ASS 告警 / 手改锁 | Phase 39 + 既有 formats | 纳入**共享矩阵**断言，不重写 golden |
| `tools/3platform/` | Linux analyze/test + Web chrome 子集 + Android APK；模拟器可选 | **收编为商业系统测执行入口的一部分**，报告 fail-closed |
| Linux / Web debug build | exit 0 @ 39.02 | 回归基线 |

**不**为凑数重写已通过的 golden / directed 用例。

## 3. 跨平台共享矩阵（用户强调）

每条标明 **Shared** / Linux-only / Web-only / Android-only。Shared 用例必须在可跑平台用**同一验收语义**（同一错误码 / 同一状态机），不得一端静默吞、一端硬拒。

| ID | 路径 | Shared? | 最低证据 |
| --- | --- | --- | --- |
| CST-01 | 冷启动 → 打开 demo/空项目 → 无崩溃 | Shared | widget / harness smoke；进程 exit 0 |
| CST-02 | 导入 sidecar 字幕（合法 SRT）→ 列表可见 | Shared* | *Web/Android 以各宿主能力为准；Linux demo / editor_ui |
| CST-03 | 重叠字幕导入 → `CAPTION_OVERLAP`，不脏写 | Shared | 既有 official sidecar + UI；系统测复跑 |
| CST-04 | 手改 cue → 自动 ASR 写回不覆盖；纯重叠 → `AI_WRITEBACK_MANUAL_CAPTION_PROTECTED` | Shared（逻辑） | Phase 39 单测 + writeback；系统测引用 |
| CST-05 | 缝隙可追加 ASR；列表标 `hand-edited` | Shared（逻辑）/ Linux UI | 39.02 |
| CST-06 | ASS 不支持样式 → 告警列表；缺字体 → 替代 + layout may change，不写回原字体名 | Shared（逻辑） | formats + UI |
| CST-07 | 导出队列：空 bake 不挂 filter；非法 bake fail-closed | Linux（真 FFmpeg） | media_cache + E2E；Web 见 CST-W1 |
| CST-08 | 多输入异质 + bake → `EXPORT_BAKE_MULTI_INPUT_INHOMOGENEOUS`，不静默裁第一段 | Linux | Phase 38 |
| CST-09 | 预览/时间线基础操作不丢文档 CAS | Shared | directed + document |
| CST-10 | 崩溃/拒识错误码稳定（无「成功」假文件） | Shared | RenderExecutionException / StudioException |
| CST-11 | 资源边界（字幕文件过大等）拒收 | Shared | sdk import limits |
| CST-A1 | 音频预览时钟 / underrun | Linux-only 测量 | **记录**；I-023 **不**标 complete |
| CST-W1 | Web `supportsLocalEncode == false`；`execute` → `RENDER_EXECUTOR_UNAVAILABLE` | Web-only | 证据测试；**上线阻塞** |
| CST-D1 | Android debug APK 可构建 | Android-only | `flutter build apk --debug` |
| CST-D2 | 模拟器 boot 后 harness integration（若可） | Android-only | fail-closed 若 KVM nested 崩 |

## 4. 平台切片

### 4.1 Linux
- 宿主：`apps/studio_demo` debug build + directed workbench + bake E2E 抽检（至少：空 bake 位级 / 非法 bake / 异质多输入拒）
- I-023：跑既有 clock/downmix probe；报告 `underrunResolvedClaimed == false` 等诚实字段；**不**宣称 20ms/60s 真机通过

### 4.2 Web
- `apps/studio_web` 全量 16 + debug build
- **明确阻塞**：`main.dart` 注入 `UnavailableRenderExecutor`；本阶段**不**实现 Web FFmpeg/WASM 编码执行器
- 零新增 `dart:io` 于 `apps/studio_web/lib/`

### 4.3 Android
- 构建：`apps/studio_android_harness`（及文档所述 APK 路径）
- 模拟器：`tools/3platform/start_emulator.sh`；盒内已知 nested KVM 可能 `kvm_spurious_fault` → 超时停进程并记 **blocked**，不伪造通过
- 模拟器 ≠ 真机验收

## 5. 明确不做

| 排除 | 原因 |
| --- | --- |
| iOS / 用户 Mac / Windows / macOS 全量系统测 | 用户与红线 |
| 实现 Web 完整 `RenderJobExecutor` | 范围膨胀；本阶段只举证阻塞 |
| 虚标 I-010 / I-023 / 真机 / 付费 / 商店 complete | 红线 |
| 改 frozen remainingAcceptance、公开计数、LICENSE.core、SQLite 9、pytest 套件 | 红线 |
| 合入 main、force-push、动 p21–p38 克隆、派队友 | 红线 |
| 占用 ADR **0561** | 仍预留给可选 LockedCue 桥（未建文件）；本阶段从 **0562** 起 |

## 6. 增量结构

| Increment | 主题 | 落点 | ADR |
| --- | --- | --- | --- |
| **40.01** | 本规划入仓 + 回归基线跑通记录 | `docs/studio/plan/...` + ADR 程序说明 | **0562** |
| **40.02** | 共享矩阵可自动化部分落地（Web 编码不可用证据测；系统测报告脚手架） | `apps/studio_web/test/…` 与/或 `tools/3platform/` 报告字段；不改产品执行器 | **0563** |
| **40.03** | Linux 系统抽检（demo build + 选定 bake E2E + I-023 诚实探针结果入库） | 脚本/报告；必要时极小产品修 | **0564**（仅当合同变化才写实现 ADR） |
| **40.04** | Android APK 构建 + 模拟器尝试（cap 时间） | harness + `tools/3platform` 报告 | 并入 0563/0564 报告或 **0565** |

父助手在 dest **自研执行**；不派队友。发现有证据的跨端共病且属本范围，可紧增量修复并推送；禁止弱化测试洗绿。

## 7. 核验红线

```
PATH=/workspace/toolchains/flutter/bin:$PATH
source tools/3platform/env.sh   # 批准 SQLite 3.54.1 LD_LIBRARY_PATH
flutter analyze <touched> → 0
directed FROM packages/studio_editor_ui → 报告实际 N（基线 311）
apps/studio_web test → ≥16 不降
pytest s10 guardrails → 44/44
Web/Linux debug build → exit 0（若本轮触及 UI/demo）
```

提交仅环境变量身份；`git -c credential.helper='!gh auth git-credential' push origin feat/studio-foundation-20261125`。

## 8. 完成定义（本阶段可部分完成）

- 规划已推 origin；共享矩阵与阻塞清单书面化
- 回归基线实跑数字入库（ADR / 报告）
- Web 编码不可用有自动化证据；Android 构建结果与模拟器能否 boot 如实记录
- **不**把 I-010 / I-023 / 真机 / 商店标 complete
