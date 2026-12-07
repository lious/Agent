# Phase 39 · 字幕手改锁 + 重新 ASR 合入规划 v1

日期：2026-12-07（Asia/Shanghai）  
基线：`feat/studio-foundation-20261125` @ `ae40d97125085bb09a68cd84a9cce336336be1f4`（Phase 38 / ADR 0558）  
English theme: *Caption hand-edit locks + honest re-ASR merge — cloud-verifiable I-010 leftovers only*

用户（t395u）确认字幕可在云端做。父助手已说明：**正式 I-010 验收不标通过**（尤其真机字形/版式）；云端可落地并单测的是格式往返、不支持样式告警、手改锁、重叠策略、缺字体回退，以及「重新 ASR 不覆盖手改 cue」的**可复现合入契约**。

## 1. 盘点：已落地 vs 仍开着

### 1.1 已落地（本阶段不重做 golden / 不改冻结文案）

| 能力 | 证据 |
| --- | --- |
| cue 模型 split / trim / mapSource + `manualFields` | `packages/studio_document/lib/caption.dart`；`caption_test.dart` → `MANUAL_FIELD_LOCKED` |
| 重叠策略：半开区间相接允许，真重叠 `CAPTION_OVERLAP` | `CaptionStore` 构造；`official_sidecar_acceptance_test.dart`；import UI |
| SRT/VTT/ASS 子集往返（emoji / RTL / 换行 / 非整帧时码） | `test/captions/formats/goldens/emoji-rtl-newline.{srt,vtt,ass}` + official sidecar 测试 |
| 不支持 ASS 样式/事件/override → 告警列表，不静默丢 | `ASS_STYLE_*` / `ASS_EVENT_*` / `ASS_OVERRIDE_*` |
| 缺字体：列替代 + `ASS_LAYOUT_MAY_CHANGE`，不写回原字体名 | `AssFontLayoutPolicy`；`font_coverage_fallback_test.dart`；ASS export UI |
| `SetCaptions(automatic: true)` 拒绝改/删带 `manualFields` 的 cue | `edit_algebra.dart`；`studio_store` caption 事务回滚测试 |
| I-046 提案层 `LockedCue` 时间窗跳过（**不写** caption 表） | `transcription_job.dart`；`i046_asr_proposal_test.dart` |
| 工作台 sidecar 导入/导出、ASS 字体策略入口 | `studio_editor_ui` caption controls + `caption_official_sidecar_path_ui_test.dart` |
| 文本整形 / FreeType / WASM 等 C.4–C.6 代码路径 | `studio_text_shaper` 等（**非**本阶段重做；真机栅格仍开） |

### 1.2 云端仍缺（本阶段要补）

| 缺口 | 现状 | 风险 |
| --- | --- | --- |
| **时间线域「重新 ASR 合入」帮助器** | 有 cue 锁与 `SetCaptions(automatic)`，有样本域 `LockedCue`，但**没有**「已有 CaptionStore + 自动提案 → 合并后的 store + coverage」的纯 Dart 契约 | 调用方只能整表替换或整段拒绝，难证明「只保住手改、可更新未锁自动 cue」 |
| **写回路径过粗** | `EditorAiWritebackController` 对**任意**与已有 cue 时间重叠的 ASR 一律 `AI_WRITEBACK_MANUAL_CAPTION_PROTECTED` | 无法在手改旁边的空隙写入新 ASR；也无法用同一契约更新未锁自动 cue |
| **UI 未标明手改** | cue 列表只显示 anchor，不显示 `manualFields` | 用户看不出哪些 cue 会被重新 ASR 跳过 |
| **LockedCue ← CaptionCue 桥**（可选薄片） | ASR 要手填 sample 窗；文档层是 `Q` | 易漏传手改窗；桥放在 `studio_audio_tools`（不把 sample 语义拖进 document） |

### 1.3 明确仍官方开放（禁止标 complete）

- **I-010** 保持 `planned`；不改 `work-items.json` / frozen `remainingAcceptance` / 公开计数 0/62/12/13（XD 0/8/1/1）
- 真机字形栅格、HarfBuzz/FreeType/WASM 版式像素、未授权正文字体文件
- **I-023** / **I-060** / **V-024** 不动；音频间歇问题另线
- 不宣称任意 ASS 特效无损往返；不 MP4 burn-in；不云端 ASR

## 2. 明确不做

| 排除 | 原因 |
| --- | --- |
| 重写 / 改动已有 emoji-rtl-newline golden | 已合格；只加新测 |
| 新页签 / 改 `desktop_workbench_shell.dart` / 预制 overflow | 红线；只在现有 Plain captions 区加一行手改标记 |
| 改 `ai_pipeline_render_compiler` / freeze_hold / Phase 35–38 bake | 无关 |
| 派队友、动 p21–p38 克隆、合入 main、force-push、改 LICENSE.core / SQLite 9 | 红线 |
| 把 I-046 whisper 权重或真机 ASR 质量标过 | 本阶段只合入契约 |

## 3. 增量结构（诚实小结构：2–3 片，父助手自研）

| Increment | 主题 | 落点 | ADR（实现时写） | 验收 |
| --- | --- | --- | --- | --- |
| **39.01** | 时间线域 re-ASR 合入契约 | `studio_document`：`lib/src/caption_asr_reapply.dart`（+ barrel）；单测 `test/caption_asr_reapply_test.dart` | **0559** | 见 §4；`dart analyze` 0；document 测试只增不减 |
| **39.02** | 写回使用合入契约 + cue 列表标手改 | `studio_editor_ui`：`ai_project_writeback.dart` + `_plainCaptionControls` ListTile；更新 writeback / 可选 directed UI 测 | **0560** | 手改重叠提案可跳过并（在有可落间隙时）仍写入；纯重叠且无可写 → 稳定拒绝；ListTile 显示 hand-edited；analyze 0；若动 editor_ui：directed + web 16/16 + Web/Linux debug build 0 |
| **39.03**（可选薄片） | `LockedCue` 从手改 cue + sampleRate 派生 | `studio_audio_tools` 帮助器 + 单测；**不**改 whisper 推理 | **0561** | 手改 text/timing → LockedCue 窗；空 manualFields 不进锁表 |

预留 ADR：**0559–0561**（仅本文；文件在对应增量落地时写）。若 39.03 无真实调用方需求可并入 39.01 文档说明并跳过实现，但不得空占 ADR 文件。

## 4. 39.01 契约（默认）

Schema 名：`studio.captionAsrReapply.v1`（JSON 键排序；安全 int 上限 `(1 << 53) - 1`；无 `dart:io`；无 `1 << 63`）。

**输入**

- `existing: CaptionStore`（或 cue 列表；构造时已满足非重叠）
- `proposed: List<CaptionCue>`（视为自动层；若带 `manualFields` 非空 → issue，不把提案当手改写入）
- `mode`:
  - `replaceUnlocked`（默认，面向「重新 ASR」）：结果 = 全部「锁」cue（`manualFields.isNotEmpty`，与 `SetCaptions(automatic)` 删锁语义对齐）∪ 与锁**不重叠**的提案；未锁旧 cue 丢弃
  - `appendNonOverlapping`（写回友好）：结果 = 全部已有 ∪ 与**任何**已有均不重叠的提案；重叠提案跳过

**输出 `CaptionAsrReapplyPlan`**

- `ok` / `issues`（失败时 `merged == null`，不把半截当成功）
- `merged: CaptionStore?`
- `coverageNotes`（稳定 id）：`preservedLocked` / `replacedUnlocked` / `appendedProposed` / `skippedOverlappingLocked` / `skippedOverlappingExisting` / `droppedUnlocked` / `rejectedProposedManualFields` 等
- `preservedLockedCueIds` / `appendedCueIds` / `skippedProposedCueIds`
- `toSetCaptions()` → `SetCaptions(merged!, automatic: true)`（仅 `ok`）

**拒绝 / 失败（不夹紧、不重排时码）**

- 提案自重叠或与锁合并后仍重叠 → `CAPTION_OVERLAP`（或 plan `ok=false` + issue id `proposedSelfOverlap` / `mergedOverlap`）
- 提案 id 与锁 id 冲突且文本/时码不一致 → `rejectedProposedIdCollision`
- 提案带非空 `manualFields` → 该条拒绝，不污染锁表
- `replaceUnlocked` 结果必须仍能通过 `SetCaptions(automatic: true)`：锁 cue 原样保留

**单测要点（最低）**

1. 手改 + 邻缝提案：`appendNonOverlapping` 写入缝；手改文本不变  
2. `replaceUnlocked`：未锁旧 cue 被提案替换；手改保留；coverage 含 `droppedUnlocked` / `preservedLocked`  
3. 提案压在手改上：跳过；手改不变  
4. `toSetCaptions()` 后在内存 `ProjectDocument`/`change` 路径上 `automatic: true` 不抛 `MANUAL_FIELD_LOCKED`  
5. 失败路径不返回半截 store  

## 5. 核验红线（每片提交前）

```
PATH=/workspace/toolchains/flutter/bin:$PATH
dart analyze <touched packages>   # 0 issues
dart test <touched packages>      # 只增不减
# 基线备忘（Phase 38 tip）：interchange 472；media_cache 96；document 863；pytest 44
/workspace/phase6-ui-609-notes/.pyguards/bin/pytest tools/tests/test_s10_*guardrail*.py -q  # 44/44
# 若动 editor_ui：directed（含 phase10_workflow_workbench_test.dart）+ flutter analyze 0 + web 16/16 + Web/Linux debug build exit 0
```

- LICENSE.core sha256 仍为 `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`
- SQLite `user_version` 仍为 9  
- `packages/studio_editor_ui/lib/` 与 `apps/studio_web/lib/` 零新增 `dart:io`  
- 不提交 `build/`、成片、权重、未授权字体  

## 6. 提交与推送

仅环境变量身份（永不 `git config`）：

```
GIT_AUTHOR_NAME='Grok Bot' GIT_AUTHOR_EMAIL='grok-bot@example.invalid'
GIT_COMMITTER_NAME='Grok Bot' GIT_COMMITTER_EMAIL='grok-bot@example.invalid'
```

`git -c credential.helper='!gh auth git-credential' push origin feat/studio-foundation-20261125`  
禁止 force-push、amend 已发布历史、合入 main。

## 7. 完成定义（本阶段）

- 规划已推 origin；0559+ 在对应增量提交中落地  
- 云端可证明：重新 ASR 合入**不**改手改 cue；格式/告警/重叠/字体回退既有测试仍绿  
- **I-010 仍为 planned**；报告写明真机版式仍开  
