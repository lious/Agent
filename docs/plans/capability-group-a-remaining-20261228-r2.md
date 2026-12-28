# 候选规划：组 A 剩余项核对与三份 Agent 载荷合同草案（R2）

- **日期**：2026-12-28（Asia/Shanghai）
- **负责助手**：啾啾起草；R1 经四位审核均不通过，现修订为 **R2（待 4/4 复审）**
- **基线**：`origin/feat/studio-foundation-20261125` = `6c25c604`
- **状态**：**待 4/4 复审**。纯文档合同与核对草案，零 `.dart` 改动，未写入仓库，未提交，未推送。齐 4/4 之前不编码；且本轮三项 Agent 能力**仍不接线，不伪造载荷**。
- **编号**：不使用 C31、M40、X34。
- **覆盖能力**：组 A 五项（A1 Undo/Redo、A2 Agent 时间线路由、A3 跨端工程互通与归档、A4 后台任务中心、A5 全量测试）

## 一、逐项现状（对照 `6c25c604` 源码）

### 组 A 第 1 项 Undo/Redo — 部分

- `docs/plans/2026-12-27-slice-u12-transport-undo-redo-polish.md` 写明 U12 只打磨顶栏撤销/重做入口，「不宣称 Undo/Redo 全部完成」。
- 专业编辑经 `commitProfessional` 写入会话快照，撤销恢复包含 `professional` 字段。
- 发现的问题：部分 Phase 面板把纯演示规划写入 `commitProfessional`（多机位演示、复合片段演示、Phase 14/15 演示、`planLoudnessConform` 演示、崩溃恢复演示），导致未改动时间线的演示操作污染撤销历史。

### 组 A 第 2 项 Agent 时间线路由 — 部分，3 项受载荷或进入路径阻塞

- 对照 `packages/studio_agent/lib/timeline_a3_capabilities.dart`（52 个注册能力）与 `agent_approval_diff_card.dart`，未出现 4 个：`timeline.audio.appendAsset`、`timeline.clip.paste`、`timeline.nest.commitWriteback`、已关闭的 `timeline.caption.explicitSourceCrop`。
- 文档核心已有 `PasteClips`（`packages/studio_document/lib/clipboard.dart:123`）、`AppendAudioAsset`（`packages/studio_document/lib/persistent_audio.dart:740`）、`CommitNestedWriteback`（`packages/studio_document/lib/nest_edit.dart:644`）；但会话层剪贴板仅在 `packages/studio_sdk/lib/clipboard_workspace.dart` 内部存在，默认工作台未开放粘贴入口，且嵌套目前为只读进入。

### 组 A 第 3 项跨端工程互通与归档 — 部分

- 已有归档、交接、Relink 面板；互通文件端口与跨端能力表见 D7-r2、D8-r2。

### 组 A 第 4 项后台任务中心 — 部分

- 已有 `background_task_center_panel.dart`、`background_task_pipeline_panel.dart`；长素材波形分段排程与预渲染诚实状态见 D1-r2、D7-r2。

### 组 A 第 5 项 全量测试 — 暂停

- 继续暂停，等功能与 UI 收口后启动。本轮不编写、不执行，不写成已完成。

## 二、Undo/Redo 演示写入历史处理办法（统一口径，与 D2/D3/D5/D7 对齐）

- **统一规则**：任何不修改工程时间线或真实参数的纯演示规划器、演示预览、演示诊断结果，**一律禁止调用 `commitProfessional` 写入 Undo/Redo 撤销历史**；其状态只保存在控制器内存临时字段中（用于页内展示），不进入快照栈。
- **各域修订稿对应落地（双向对齐）**：
  - **D2-r2**：Phase 12 多机位演示同步/展平预览、复合片段演示打包/步入预览，不再调用 `commitProfessional`；仅真实展平写入时间线与 `CommitNestedWriteback` 写回父序列进入撤销历史。
  - **D3-r2**：Phase 13 演示蒙版与 Phase 14 变速演示规划器标明演示，不写入撤销历史。
  - **D5-r2**：Phase 15 演示闪避与 Phase 21 `planLoudnessConform` 固定 `-9.5 LUFS` 演示预设标明演示，不再调用 `commitProfessional`。
  - **D7-r2**：Phase 11 硬件探测、Phase 12 合成压力审计、Phase 13 崩溃恢复演示记录不再调用 `commitProfessional`；崩溃恢复改为读取真实自动保存记录。

## 三、三份 Agent 载荷合同草案（只写合同，本轮不接线，不伪造载荷）

### 合同 1：`timeline.clip.paste`（对应核心 `PasteClips`）

- **剪贴板来源规定（已定）**：载荷**必须**来自 `packages/studio_sdk/lib/clipboard_workspace.dart` 的 `StudioWorkspace.clipboard`（会话内应用剪贴板，明确**不是**操作系统剪贴板）。注释已声明该剪贴板在工程关闭或打开的工程身份变化时清空；因此工程关闭、切换工程或尚未复制导致 `_clipboard == null` 时，直接拒绝，**禁止**回落读取系统剪贴板或由 Agent 自行拼造片段载荷。
- **字段表**：

| 字段名 | 类型 | 必填 | 约束说明 |
| --- | --- | --- | --- |
| `clipboardSessionToken` | `string` | 必填 | 标识当前打开工程会话的 `StudioWorkspace.clipboard` 快照令牌，须与当前会话一致 |
| `at` | `object { num: int, den: int }` | 必填 | 粘贴目标时间点有理数 `Q`，`den > 0` 且 `num >= 0` |
| `targetTrackMap` | `map<string, string>` | 可选 | 源轨道 id 到目标同类型轨道 id 的映射；缺省时按剪贴板源轨道 id 原轨粘贴 |
| `mode` | `string`（枚举） | 可选 | 碰撞策略，仅允许 `"reject"`（默认）、`"overwrite"`、`"insert"`（对应 `PasteClips` 源码注释） |
| `rippleTrackIds` | `array<string>` | 条件必填 | 当 `mode == "insert"` 时指定参与波纹推移的轨道 id 列表；其他模式可为空数组 |
| `expectedRevision` | `string`（BigInt 十进制串） | 必填 | 并发乐观锁版本号，须匹配当前文档 revision |

- **拒绝码与触发条件**：
  - `PROJECT_NOT_OPEN`：当前无已打开可写工程（对齐 `clipboard_workspace.dart:11`）。
  - `CLIPBOARD_EMPTY`：会话内 `StudioWorkspace.clipboard == null`，含从未复制、工程已关闭或切换工程身份后剪贴板已清空（对齐 `clipboard_workspace.dart:38`）。
  - `CLIPBOARD_SESSION_MISMATCH`：`clipboardSessionToken` 与当前打开工程会话不匹配（防止跨工程串用）。
  - `INVALID_PAYLOAD_FIELD`：缺少必填字段、`at.den <= 0`、`at.num < 0` 或 `mode` 不在 `["reject", "overwrite", "insert"]`。
  - `TRACK_KIND_MISMATCH` / `TRACK_NOT_FOUND`：`targetTrackMap` 指向不存在的轨道或跨类型轨道（如视频贴到音轨）。
  - `PASTE_COLLISION_REJECTED`：`mode == "reject"` 且目标区间存在重叠片段。
  - `REVISION_MISMATCH`：`expectedRevision` 与当前文档版本不一致。
- **示例载荷**：

```json
{
  "clipboardSessionToken": "ws-proj-01-rev-14-cb-2",
  "at": { "num": 150, "den": 30 },
  "targetTrackMap": { "v1": "v1", "a1": "a1" },
  "mode": "reject",
  "rippleTrackIds": [],
  "expectedRevision": "14"
}
```

### 合同 2：`timeline.audio.appendAsset`（对应核心 `AppendAudioAsset`）

- **来源规定**：对应 `packages/studio_document/lib/persistent_audio.dart:740` 的 `AppendAudioAsset`，所引用的 `asset`、`blob`、`rights` 必须指向当前工程素材箱中已登记且校验通过的独立 `kind == "audio"` 资产，禁止 Agent 凭空伪造路径或哈希。
- **字段表**：

| 字段名 | 类型 | 必填 | 约束说明 |
| --- | --- | --- | --- |
| `clipId` | `string` | 必填 | 新建音频片段的唯一 id，非空且不得与现有片段冲突 |
| `targetTrackId` | `string` | 必填 | 已存在的目标音频轨 id（`kind == "audio"`，不自动建轨） |
| `asset` | `object` | 必填 | 须含 `id: string`、`kind: "audio"`、`durationUs: int (>0)`、`sampleRate: int (>0)`、`channels: int (1..8)` |
| `blob` | `object` | 必填 | 须含 `hash: string`（`sha256:` + 64 位小写十六进制）、`bytes: int (>0)`、`mime: string`、`packagePath: string` |
| `rights` | `object` | 必填 | 须含 `license: string`、`attributionRequired: bool`、`commercialAllowed: bool` |
| `expectedRevision` | `string`（BigInt 十进制串） | 必填 | 乐观锁文档版本 |

- **拒绝码与触发条件**：
  - `INVALID_PAYLOAD_FIELD`：缺少必填字段、`asset.kind != "audio"`、`durationUs <= 0`、`sampleRate <= 0`、`channels` 越界或 `blob.hash` 格式非法。
  - `ASSET_NOT_IN_MEDIA_BIN`：`asset.id` 未在当前工程素材箱中登记。
  - `ASSET_HASH_MISMATCH`：`blob.hash` 与素材箱已登记哈希不一致。
  - `TARGET_TRACK_NOT_FOUND` / `TRACK_KIND_MISMATCH`：`targetTrackId` 不存在或不是音频轨。
  - `DUPLICATE_CLIP_ID`：`clipId` 已存在于当前序列。
  - `TRACK_LOCKED`：目标音轨处于锁定状态。
  - `REVISION_MISMATCH`：`expectedRevision` 不匹配。
- **示例载荷**：

```json
{
  "clipId": "clip-bgm-003",
  "targetTrackId": "a1",
  "asset": {
    "id": "asset-audio-01",
    "kind": "audio",
    "durationUs": 12000000,
    "sampleRate": 48000,
    "channels": 2
  },
  "blob": {
    "hash": "sha256:0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef",
    "bytes": 2304000,
    "mime": "audio/wav",
    "packagePath": "media/bgm-01.wav"
  },
  "rights": {
    "license": "user-owned",
    "attributionRequired": false,
    "commercialAllowed": true
  },
  "expectedRevision": "14"
}
```

### 合同 3：`timeline.nest.commitWriteback`（对应核心 `CommitNestedWriteback`）

- **前置依赖**：依赖 D2-r2 中定义的会话进入路径栈 `nestedEntryStack`（对应 `packages/studio_document/lib/nest_edit.dart:614-649` 的 `NestPathStep` 与 `NestLayerPolicy`）。在工作台未具备可编辑嵌套进入路径栈前，**不接线、不伪造 `entryPath`**。
- **字段表**：

| 字段名 | 类型 | 必填 | 约束说明 |
| --- | --- | --- | --- |
| `entryPath` | `array<{ nestClipId: string, pinnedVersion: string }>` | 必填 | 非空数组，按根到子顺序对应 `NestPathStep` |
| `editedChildSequence` | `object` | 必填 | 符合文档序列 schema 的完整子序列 JSON 对象 |
| `layerPolicies` | `array<{ nestClipId: string, lengthPolicy: string \| null }>` | 必填 | 与 `entryPath` 等长逐层对应 `NestLayerPolicy`；子序列时长未变时 `lengthPolicy` 必须为 `null`，时长变化时仅允许 `"clamp"`、`"extend"`、`"ripple"` |
| `rippleTrackIds` | `array<string>` | 可选 | 当某层 `lengthPolicy == "ripple"` 时参与推移的父序列轨道 id 列表 |
| `expectedRevision` | `string`（BigInt 十进制串） | 必填 | 乐观锁文档版本 |

- **拒绝码与触发条件**：
  - `EMPTY_SELECTION`：`entryPath` 为空（对齐 `nest_edit.dart:657`）。
  - `NEST_NOT_ENTERED`：当前工作台 `nestedEntryStack` 为空，或与载荷 `entryPath` 不一致。
  - `NEST_PINNED_VERSION_STALE`：路径上任一层的 `pinnedVersion` 与当前文档中复合片段版本不匹配。
  - `NEST_CYCLE_DETECTED`：`editedChildSequence` 引入了循环嵌套（经 `NestResolver.validate` 检出）。
  - `INVALID_LAYER_POLICY`：`layerPolicies` 长度与 `entryPath` 不符，或时长未变时提供了非 `null` 策略，或策略值非法。
  - `INVALID_CHILD_SEQUENCE`：`editedChildSequence` 未通过序列 schema 校验。
  - `REVISION_MISMATCH`：`expectedRevision` 不匹配。
- **示例载荷**：

```json
{
  "entryPath": [
    { "nestClipId": "nest-clip-01", "pinnedVersion": "rev-14-seq-child-1" }
  ],
  "editedChildSequence": {
    "id": "seq-child-1",
    "fps": { "num": 30, "den": 1 },
    "tracks": []
  },
  "layerPolicies": [
    { "nestClipId": "nest-clip-01", "lengthPolicy": null }
  ],
  "rippleTrackIds": [],
  "expectedRevision": "14"
}
```

## 四、不能规划为可实现的部分

- 上述三项 Agent 能力的实际接线：本轮只写合同草案，不接线，不伪造载荷。
- 已关闭项 `timeline.caption.explicitSourceCrop`：保持关闭。
- 全量测试：暂停。

## 五、文件边界（审核通过后才改）

本规划不指定代码文件。合同 4/4 通过且前置依赖（工作台剪贴板入口、D2-r2 嵌套路径栈）落地后，接线文件预计为 `packages/studio_editor_ui/lib/agent_approval_diff_card.dart`，须另行送审。

## 共同不做

- 不启动已暂停的全量测试（组 A 第 5 项）和六端全量可视化交互测试（组 B 第 4 项）。两项保留在索引里，不写成已完成，本轮不编写这两套测试。
- 不改 Agent 时间线路由中仍缺载荷或进入路径的 `timeline.audio.appendAsset`、`timeline.clip.paste`、`timeline.nest.commitWriteback`，不伪造载荷。
- 不新增弹窗；当前页面能完成的在页内完成。
- 不合入 `main`，不提交，不推送。

## 诚实边界

只限云端 Linux 静态源码核对。本文件是待审规划，不是已实现能力。布局尺寸的 Widget 测试不写成 iOS、Android、macOS、Windows 真机通过。不宣称 PEC、HDR 实屏、硬件编解码或六端验收通过。
