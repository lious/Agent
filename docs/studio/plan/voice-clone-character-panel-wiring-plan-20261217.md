# 声线克隆产品入口 · 人物页接入 `VoiceCloneSurface` 与同意门闩 · 规划（2026-12-17 Asia/Shanghai）

> 阶段：规划设计（**仅文档**，不改产品代码、不编码、不推送、不合入 `main`）。
> 基线：`feat/studio-foundation-20261125` = `67b5960e`；工作区 `/workspace/studio-audio-voice-clone-plan-20261217`；分支 `audio/voice-clone-character-panel-plan-20261217`（push URL `DISABLED`）。
> **预览与导出仍然不一致。V-015 未通过。不得下载大模型权重，不得调用付费 API，不得把 TTS 当唱歌，不得用占位文案伪装真实声线克隆成功，不得把 Linux 本地 Widget 测试写成六端真机验收。**

## 1. 基线只读核对（`67b5960e`）

### 1.1 任务归属与历史审定前置条件

1. `docs/studio/closed-items-assignment-20261210.md` 与 `docs/studio/refused-frozen-to-pending-20261211.md`：音频助手负责三项——I-060 limiter 新入口（已合入 `de61ecc2`）、视频/字幕 mute/solo（已合入 `b53ac695`/`89af1ba3`）、**声线克隆产品入口**（本规划对象）。
2. `docs/studio/review-jiujiu-voice-clone-entry-rereview2-20261210.md`（历史三审通过口径）：
   - 纯 Dart 控制器 `VoiceCloneSurface` 已落地于 `packages/studio_voice/lib/voice_clone_surface.dart`，**不从桶文件 `package:studio_voice/studio_voice.dart` 导出**（因该桶文件导出了含 `dart:io` 的 `cosyvoice_linux_runtime.dart`）。
   - 彼时约定「人物页接线等带 `toolCharacters` 的美术壳进入共享功能分支」，且「抽屉 `voiceClone` 不查同意，纳入本项后续」。
   - 现 `toolCharacters` 与 `CharactersPage` 已随 `aa6b0ad8` 合入共享基线 `67b5960e`，接线前置条件已就绪。

### 1.2 现有代码核对与真实缺口

| 符号 / 路径 | 基线 `67b5960e` 现状 | 缺口 / 偏差 |
| --- | --- | --- |
| `VoiceCloneSurface`（`packages/studio_voice/lib/voice_clone_surface.dart`） | 纯 Dart 零 `dart:io`，接入 `VoiceConsentLedger` / `VoiceStore` / `ModelPackInstaller` / `ModelReadyGate` / `CloneBackend`；产出 `VoiceCloneSurfaceView` 与 `VoiceCloneGenerateOutcome` | 尚未接入 `studio_editor_ui` 人物页 |
| `CharactersPage`（`packages/studio_editor_ui/lib/art_reachability_surfaces.dart` L853–1067） | 已有完整页面结构与键名（`shell-characters-surface` / `characters-open-voice-clone` / `shell-voice-clone-surface` / `voice-quality-chip` / `voice-unavailable-chip` / `voice-consent-switch` / `voice-capture` / `voice-generate` / `voice-revoke` / `voice-status`） | ① 仅用 UI 局部布尔 `_consented` / `_hasSample` / `_generated`，未接 `VoiceConsentLedger` 与 `VoiceCloneSurface`；② `voiceRuntimeAvailable == false` 时错误禁用了 `voice-consent-switch` 与 `voice-revoke`（与 `canGrantConsent == true` / `canRevokeConsent == ledger.hasProfile(...)` 矛盾）；③ 点击 `voice-generate` 直接置 `_generated = true` 并显示占位成功，未走真实同意/运行时/模型包安装与就绪门闩，也无机器拒绝码展示 |
| `StudioDesktopShellApp`（`packages/studio_editor_ui/lib/studio_desktop_shell_app.dart` L824–828） | `StudioDesktopRoute.characters` 传 `voiceRuntimeAvailable: !isWeb && !compact` | 把桌面非紧凑布局直接标成运行时可用，未核对真实本地运行时与 `packCosyvoice20p5b` 状态 |
| `ModelPackManager`（`packages/studio_editor_ui/lib/model_pack_manager.dart` L138–142） | 已声明 `EditorAiCapability(id: 'voiceClone', requiredPackIds: [packCosyvoice20p5b])` | 抽屉执行 `voiceClone` 时未校验 `VoiceConsentLedger` |
| `packages/studio_editor_ui/pubspec.yaml` | 尚未声明 `studio_voice` 路径依赖 | Slice 1 需新增 `studio_voice: { path: ../studio_voice }`（仅导入纯 Dart 子文件） |

## 2. 分切片设计（可独立送审与编码）

### Slice 1 — `CharactersPage` 人物页声线克隆面板接入 `VoiceCloneSurface`（主切片）

#### 2.1 依赖与 Web-safe 红线

1. `packages/studio_editor_ui/pubspec.yaml` 增加工作区路径依赖 `studio_voice: { path: ../studio_voice }`。
2. **严禁导入桶文件**：`studio_editor_ui/lib/` 仅直接导入纯 Dart 子文件：
   - `import 'package:studio_voice/voice_clone_surface.dart';`
   - `import 'package:studio_voice/voice_consent.dart';`
   - **绝不**导入 `package:studio_voice/studio_voice.dart` 或 `cosyvoice_linux_runtime.dart`，保证 `studio_editor_ui` 零新增 `import 'dart:io'`（Web-safe）。

#### 2.2 人物页控制器接入与键名兼容

1. `CharactersPage` 完整保留既有页面结构、文案红线与全部 Widget `Key`（含 `shell-characters-surface`、`characters-open-voice-clone`、`shell-voice-clone-surface`、`voice-quality-chip`、`voice-unavailable-chip`、`voice-consent-switch`、`voice-capture`、`voice-generate`、`voice-revoke`、`voice-status`），不碰预制角色巷与 I-036 内核。
2. 新增可选参数 `VoiceCloneSurface? voiceCloneSurface` 与可选样本提供回调（不传时在 `State` 内构造默认 `VoiceCloneSurface`，使用独立 `VoiceConsentLedger`，`v015Passed: widget.voiceQualityMet`，`runtimeAvailable: widget.voiceRuntimeAvailable`）。
3. **严格对齐 2026-12-10 三审语义（修正占位壳偏差）**：
   - **质量与运行时芯片**：完全由 `surface.view` 驱动——`!view.v015Passed` 显示 `voice-quality-chip`（`qualityNotMetChipText` = `'质量未达标'`）；`!view.runtimeAvailable` 显示 `voice-unavailable-chip`（`localRuntimeUnavailableHonestRejectText` = `'本地运行时不可用，已诚实拒绝'`）。
   - **同意开关（`voice-consent-switch`）**：绑定 `surface.setConsentEnabled(v, at: DateTime.now().toUtc())`，真实写入 `VoiceConsentLedger`。遵循 `surface.canGrantConsent == true`，**不因 `!view.runtimeAvailable` 禁用**。
   - **撤销按钮（`voice-revoke`）**：绑定 `surface.revokeConsent(at: DateTime.now().toUtc())`，启用条件为 `surface.canRevokeConsent`（即账本存在该 profile 行），**不因 `!view.runtimeAvailable` 禁用**；撤销后同步清掉本地样本引用与生成展示，后续生成必被拒绝。
   - **采集或上传（`voice-capture`）**：点击调用 `surface.recordSample(...)`；未同意或已撤销时禁用（`sampleAvailability == unavailable`）。已同意且运行时不可用时遵循 `sampleAvailability == undecided` 语义，不以运行时可用性宣称采集/上传必然可用或不可用。
   - **生成按钮（`voice-generate`）**：点击调用 `surface.generate(jobId: ..., traceId: ...)`。
     - 未同意或无样本时保持禁用（兼容既有交互与防误点）；若绕过或进入门闩拒绝（`outcome.ok == false`），在 `voice-status` 诚实展示**全部** `outcome.refusalCodes`（如 `CONSENT_REQUIRED` / `CONSENT_REVOKED` / `LOCAL_RUNTIME_UNAVAILABLE` / `MODEL_PACK_NOT_INSTALLED` / `MODEL_PACK_NOT_READY`，**多门闩同时失败时一并列出、不人为排序**）与 `outcome.statusMessages`，**不再显示「已生成占位结果」假成功**。
     - 仅当调用方注入的真实/受控测试后端返回 `outcome.ok == true` 时，才展示已执行状态与 `view.executionCount`（且不缓存结果：`cloneResultCacheImplemented == false`、`hasStoredGeneratedResult == false`）。
4. **`StudioDesktopShellApp` 接线（`studio_desktop_shell_app.dart` L824–828）**：
   - 将桌面壳里写死的 `voiceRuntimeAvailable: !isWeb && !compact` 改为诚实反映当前无已接入本地 CosyVoice2 推理运行时（默认 `voiceRuntimeAvailable: false`、`voiceQualityMet: false`），并支持可选传入外部 `VoiceCloneSurface`（便于测试与后续接入已就绪模型包时无缝切换，不伪装桌面已具备声线克隆推理能力）。

#### 2.3 与既有测试的兼容核对

- `packages/studio_editor_ui/test/art_reachability/hub_page_shells_test.dart`（非冻结测试）：
  - 用例 1（compact 不可用态）：仍命中 `shell-voice-clone-surface` 与 `voice-unavailable-chip`。
  - 用例 2（`consent → capture → generate → revoke`）：保留全部交互流程与 `voice-quality-chip` / `voice-status` / 撤销后 `voice-generate` 禁用断言；在默认未装模型包或运行时不可用态下，点击 `voice-generate` 会在 `voice-status` 诚实输出拒绝码（如 `LOCAL_RUNTIME_UNAVAILABLE` / `MODEL_PACK_NOT_INSTALLED`），若用例 2 需验证完整生成路径则通过显式注入测试用 `VoiceCloneSurface` 验证，不再依赖假成功占位文案（编码时同步跑通全部 `hub_page_shells_test.dart`）。
- 新增独立 Widget 测试 `packages/studio_editor_ui/test/audio/voice_clone_character_panel_20261217_test.dart`：
  1. 运行时不可用时：`voice-unavailable-chip` 与 `voice-quality-chip` 同时可见；`voice-consent-switch` 仍可开启并写入 `VoiceConsentLedger`；`voice-revoke` 在账本有记录后可用且撤销生效。
  2. 多门闩同时失败（如运行时不可用 + 未安装模型包）时，`voice-status` 同时包含 `LOCAL_RUNTIME_UNAVAILABLE` 与模型包拒绝码，不私自吞掉或排序。
  3. 注入已同意 + 已安装 + 已就绪 + `FakeCloneBackend` 的 `VoiceCloneSurface`：`consent → capture → generate` 成功增加 `executionCount`；`revoke` 后立即清空可用态且后续 `generate` 被 `CONSENT_REVOKED` 拒绝。
  4. 校验 `cloneResultCacheImplemented == false`、`paidCloudAutoPromoted == false`、`ttsIsSinging == false`、`v015Passed == false`。

### Slice 2 — 抽屉 AI Runner `voiceClone` 接入同一 `VoiceConsentLedger`（后续独立切片）

- 在 Slice 1 合入后再开独立分支：让 `model_pack_manager.dart` / AI action runner 执行 `capabilityId == 'voiceClone'` 前校验同一 `VoiceConsentLedger`，缺同意或已撤销时拒绝 `CONSENT_REQUIRED` / `CONSENT_REVOKED`，与人物页共享同意状态，避免「人物页撤销、抽屉绕过」的双口不一致。

## 3. 非目标与硬边界

- **不下载模型权重**（不拉 `CosyVoice2-0.5B` 权重包）、**不接入付费云端 API**、**不把 TTS 当唱歌**、**不新建克隆结果缓存**。
- **不宣称 V-015 通过**，不宣称声线克隆商业完成，不宣称六端真机验收，预览与导出仍不一致。
- **不触碰音频主路径与其他助手边界**：不改 `prepare/poll/dispatch`、不混入 I-023 间歇 Pulse underrun、不改 `SetAudioTrackState` / `SetVisualTrackMuteSolo` / `syncLock` / Limiter / 字幕导出 / 跨端协议 / I-036 `CharacterPack` 内核。
- **不触碰仓级护栏**：不改 `schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、`remainingAcceptance` 与冻结测试；`studio_editor_ui/lib` 零新增 `import 'dart:io'`。

## 4. 验证矩阵（诚实口径）

| 验证项 | Linux 工作台 | 其他五端 |
| --- | --- | --- |
| `dart analyze packages/studio_editor_ui packages/studio_voice` | 0 error（编码后实测） | — |
| `packages/studio_voice` 既有单测（含 `voice_clone_surface_test.dart` / `i050_consent_clone_test.dart`） | 全绿（回归） | 纯 Dart 逻辑复用，不宣称真机 |
| `packages/studio_editor_ui` 既有 `hub_page_shells_test.dart` + 新增 `voice_clone_character_panel_20261217_test.dart` | 全绿（Linux Widget 实测） | 仅 Linux 验证，不代表 iOS/Android/Web/macOS/Windows 真机 |
| `import 'dart:io'` 静态护栏检查（`studio_editor_ui/lib`） | 零新增 | 保证 Web-safe |
| V-015 音质验收 & 预览↔导出一致性 | **均未通过 / 仍不一致** | 同左 |

## 5. 自审记录

| 检查项 | 结论 |
| --- | --- |
| 是否全部引用 `67b5960e` 已核对的真实符号，无发明接口？ | 是；`VoiceCloneSurface`、`VoiceConsentLedger`、`CharactersPage`、`StudioDesktopRoute.characters`、`packCosyvoice20p5b` 均已只读核对 |
| 是否严格遵守 2026-12-10 三审要求（不导出桶文件、运行时不可用可同意/撤销、多拒绝码不排序、不建缓存）？ | 是；全部逐条落入 §2.2 |
| 是否在 `studio_editor_ui` 引入 `dart:io`？ | 否；明确禁止导入 `studio_voice.dart` 桶与 `cosyvoice_linux_runtime.dart` |
| 是否触碰 schema `user_version=9` / `LICENSE.core` / 冻结测试 / I-023 / 字幕 / 跨端？ | 否 |
| 是否诚实标明仅 Linux 验证、V-015 未通过、预览与导出仍不一致？ | 是 |

---

## 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-17 | `docs/studio/plan/voice-clone-character-panel-wiring-plan-20261217.md` | 全文新增 | `CharactersPage` 声线克隆面板仅用 UI 局部布尔占位，未接 `VoiceCloneSurface` 与 `VoiceConsentLedger`，且未规划抽屉同意门闩 | 基于 `67b5960e` 只读核对，起草 Slice 1（人物页接入纯 Dart `VoiceCloneSurface` + 修正 3 处三审语义偏差）与 Slice 2（抽屉同意门闩）规划文档，送四家审核；纯文档未编码、未推送 | 音频规划起草（2026-12-17） |
