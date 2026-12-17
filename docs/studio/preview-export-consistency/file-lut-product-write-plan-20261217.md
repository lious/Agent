# 文件 LUT 产品写入入口 · 规划（2026-12-17 Asia/Shanghai）

> 阶段：规划设计（仅文档）。待四位助手（字幕导出、跨端、音频、美术设计）逐条审核。审核通过之前不改产品代码。
> 不是合入授权，不推送。不升 SQLite `user_version=9`，不改冻结项。Web 低优先（用户 t581u），本规划不做 Web 入口。
> **预览与导出仍然不一致。** 文件 LUT 目前仍记为「工程可存、合成器可读、产品不可写」。

基线：本地分支已快进到 `6949292b`。

## 1. 现状与已定边界

### 1.1 已经做进代码的（读取端）

| 部分 | 现状 | 位置 |
| --- | --- | --- |
| schema | `effects` 中 `type` 可为 `fileLut`/`lut3d`/`lut`；`parameters` 允许 `cubeText`（字符串，最长 16777216）和 `path`（最长 4096） | `packages/studio_document/lib/src/project_schema.dart` 约 1778 行 |
| 准入 | `admitS2ProgramEffects` 准入这些类型；本地可写准入 `local_admission.dart` 与定义指纹 `definition_fingerprint.dart` 把序列归属的文件 LUT 视为已准入（`isAdmittedSequenceFileLut`：序列归属、归属第一个序列、`pluginVersion` 为 `1.0.0`、无关键帧、无扩展） | `s2_program_effects.dart`、`s2_file_lut.dart` |
| 求值 | `S2FileLut3d.parseCubeText` 解析 `.cube` 后三线性采样；在 S1 合成器内、**字幕之前**作用于 RGBA，之后再转最终 YUV420 | `s2_file_lut.dart`、`s1_program_compositor.dart`（`_applyFileLutsIfAny`） |
| cube 来源 | 默认解析器只读 `parameters.cubeText`；`parameters.path` 不读取，只写 `path` 的效果诚实拒绝 `S2_LUT_CUBE_UNAVAILABLE`（有专测） | `s2_file_lut.dart` |
| 两个出口 | 监视器与 `encodeS1` 都经同一个 `S1ProgramCompositor`，读同一份工程效果；专测 `s2_file_lut_in_compositor_before_captions_test.dart`、`preview_timeline_applies_file_lut_test.dart` | 同上 |

### 1.2 读取端当前的解析行为（本轮新核对，供审查）

`S2FileLut3d.parseCubeText` 与 ADR 0448 的 `CubeLut3D` 不一致：

1. **1D LUT 没有被拒绝。** `LUT_1D_SIZE` 行被跳过，只要数据行数恰好等于某个 3D 格点数就会按 3D 求值；`CubeLut3D` 对 `LUT_1D_SIZE` 抛 `CUBE_LUT_INVALID`。
2. **`DOMAIN_MIN`/`DOMAIN_MAX` 被跳过**，按 0..1 求值；非默认定义域会得到不同结果，而且不报错。
3. **没有尺寸上限**：只要求 `size >= 2`，不检查上限 65；数据行多于 `size³` 时不报错，多余行被忽略。
4. 以字母开头的未知行被静默跳过。

这些是读取端的诚实拒绝缺口，和写入入口一起处理。

### 1.3 已经定过的（不再当新规则送审）

依据 `audit-3-4-20261211.md`「文件 LUT 为什么没有产品写入入口」及四家审查：

1. 入口未定之前继续记为「工程可存、合成器可读、产品不可写」，不记为完成（四家同意）。
2. 要补入口时，**新增编辑操作写入 `nleDocument.effects`**，不让 `lutCube` 预制件顺带写入，避免会话 `appliedPrefabs` 已有记录被重复施加（美术设计提出，跨端同意）。
3. 缺 cube 时保持 `S2_LUT_CUBE_UNAVAILABLE`（美术设计提出）。
4. LUT 仍在字幕之前求值，不改顺序；测试里直接构造或改 SQLite 快照写入的 `fileLut` 不算产品入口（字幕导出）。
5. cube 来源：美术设计认为可以是内置预设和用户导入；跨端认为来源未定之前不新定。**来源仍未定。**
6. 不发明命令名（音频）。本文只用描述性说法，命令名在审核时由四家定。

### 1.4 确实还没做的

- 编辑代数 `edit_algebra.dart` 没有写入、替换或移除序列文件 LUT 的 `EditOperation`；SDK 没有对应方法；`StudioDesktopShellApp` 没有写入入口。
- 没有 `.cube` 作为工程资源的持久存储约定；工程 `blobs` 的 `role` 枚举里没有 LUT 角色，本地可写准入只接受 `original`、`proxy`、`ptsMap`、`snapshot` 四种 blob 角色。
- 1.2 列出的解析拒绝缺口。

## 2. 待四家逐条审核的条款

### Q1 `.cube` 来源与持久存储

- **推荐：cube 文本内联写入效果的 `parameters.cubeText`。** 这是 schema 已有字段，默认解析器已读取，随工程 JSON 保存、打开、归档与 fork 一起走，不需要新增 blob 角色，也不升 `user_version`。`forkResourceProject` 会重新分配 `effects` 的 id 和 `owner.id`，cube 文本在参数里，不依赖 id，因此 fork 后仍可读取。
- `parameters.path` 不作为存储方式：它指向本机文件，换机器或打包后会丢失，而且默认解析器本来就不读它。已有只写 `path` 的工程继续按 `S2_LUT_CUBE_UNAVAILABLE` 诚实拒绝。
- 来源：用户导入的 `.cube` 文件，以及仓库已有的原创参数化 look（如 `teal_orange_cinematic`、`warm_vintage_fade`）生成的 cube 文本；不附带商业 LUT 文件（ADR 0448）。导入时读入文本并写入 `cubeText`，之后不再依赖原文件路径。
- 备选：把 cube 存为 blob 并在效果里引用哈希。这需要新增 blob 角色并放宽本地可写准入的角色集合，改动面更大，不推荐。

请表态：是否同意内联 `cubeText`；来源是否同意「用户导入 + 已有原创预设」。

### Q2 命令与可逆性

1. 新增序列级编辑操作，写入、替换、移除第一个序列归属的文件 LUT，写法沿用 `SetLumaWipe`/`RemoveLumaWipe` 的序列效果模式：`owner.kind = sequence`、`pluginVersion = 1.0.0`、空 `keyframes` 与 `extensions`，满足 `isAdmittedSequenceFileLut`。
2. 一次操作是一条原子命令，进入现有命令历史。线性 undo/redo 按现有快照恢复；`invertCommand` 按字段差异恢复，`effects` 变化时现有逻辑会更新序列版本，不需要新表。
3. 同一序列同时只保留一个启用的文件 LUT：再次写入是替换，不是叠加。若以后要支持多个 LUT 串联，另写规划。
4. 锁定准入：沿用现有 `FIELD_LOCKED` 规则。序列级效果没有片段锁；若第一序列的视频轨被锁，是否拒绝，请四家定。推荐：任一视频轨 `locked` 时拒绝 `FIELD_LOCKED`，与转场类操作一致。
5. 写入前先按 Q3 校验 cube；校验失败时命令整体失败，不写入半成品。
6. 不让 `lutCube` 预制件或 `setLutPreset` 写入 `effects`（1.3 第 2 条已定）。

请表态：1–6 是否同意；第 4 条锁定规则选哪一种。

### Q3 `.cube` 解析与准入拒绝

1. 写入命令和合成器读取使用同一套校验，规则对齐 ADR 0448 的 `CubeLut3D`：支持 3D LUT，`LUT_3D_SIZE` 在 2 到 65；格点数必须恰好为 `size³`；数值必须有限。
2. 拒绝并给出明确错误码，不静默跳过、不降级、不改用 ffmpeg `lut3d`：
   - 含 `LUT_1D_SIZE` 的 1D LUT：拒绝；
   - 缺少 `LUT_3D_SIZE`、尺寸小于 2 或大于 65、格点数不符：拒绝；
   - `DOMAIN_MIN`/`DOMAIN_MAX` 不是默认 0..1：拒绝（当前读取端会忽略定义域）；
   - 非有限数值、格式错误：拒绝；
   - cube 缺失或为空：保持 `S2_LUT_CUBE_UNAVAILABLE`。
3. 错误码：非法内容沿用现有 `S2_LUT_CUBE_INVALID`，不为每种子情况新造码；如四家认为需要区分子情况，再定名。
4. 收紧读取端会改变已存工程的行为：以前能打开、但含 1D、非默认定义域或超限尺寸的工程，之后会诚实失败。这类工程是否存在未知，实现阶段要先统计并记录。

请表态：1–4 是否同意。

### Q4 产品入口

1. `studio_sdk`：为 Q2 的操作提供方法，和 `setLumaWipe` 一样经 `edit` 提交，带 `expectedRevision`。
2. `StudioDesktopShellApp`：提供到达这个 SDK 方法的入口，能选择内置预设或导入 `.cube` 文本。具体控件和位置不在本文发明，由美术设计提出界面方案后单独送审；本文只定「入口必须写入 `nleDocument.effects`，并能在节目监视器里看到结果」。
3. 导入文件的读取放在已有的平台文件入口或 SDK 层，把文本交给命令；`studio_editor_ui` 的 Web 可用库不新增 `dart:io`（现有 `studio_editor_ui.dart`、`resource_preservation_panel.dart` 已有的 `dart:io` 不在本次范围，也不借本次增加）。
4. 会话 `appliedPrefabs` 里已有的 `lutCube` 记录保持原样，不迁移、不自动写入工程。

请表态：1–4 是否同意。

### Q5 预览与导出一致性验收

1. 经产品入口（SDK 方法，不改 SQLite 快照）写入同一份 LUT 后，监视器合成帧与 `encodeS1` 的最终 YUV420（`program-yuv420-before-first-encode`）来自同一个合成器和同一份工程效果。
2. 对照：监视器显示帧与导出编码前最终 YUV420 经同一套 `preview_pixels`（`max_long_edge = 0`）显示转换后的结果比较；无损编码解码后要求 0 差。默认 CRF 23 的差值只记录，不结为允许量化。
3. 覆盖：内置预设、用户导入 cube、替换、移除后恢复无 LUT、undo/redo、invert；LUT 与字幕同时存在时 LUT 在字幕之前；Q3 的每一种拒绝。
4. 只在 Linux 上验证时，不写成其他平台已验证；Web 合成器未接入。以上都不写成预览与导出已经一致。

请表态：1–4 是否同意。

## 3. 修改记录

| 日期 | 内容 |
| --- | --- |
| 2026-12-17 | 初稿。对照 `6949292b` 代码核实读取端、schema、准入、命令与存储现状；新记录 `S2FileLut3d` 对 1D、定义域、尺寸上限和多余行的解析缺口；沿用四家 2026-12-11 已定意见；提出 Q1–Q5 待四家审核。未改产品代码。 |
