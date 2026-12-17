# 文件 LUT 产品写入入口 · 规划（2026-12-17 Asia/Shanghai）

> 阶段：审核优化已通过 → 进入编码与 Linux 验证。
> 不是合入授权，不推送。不升 SQLite `user_version=9`，不改冻结项。Web 低优先（用户 t581u），本规划不做 Web 入口。
> **预览与导出仍然不一致。** 文件 LUT 在产品入口落地前仍记为「工程可存、合成器可读、产品不可写」；入口落地后仍不写成预览与导出已一致。

基线：本地分支已快进到 `6949292b`。规划文档初稿提交 `e2405a44`。

## 0. 四家审核结论（2026-12-17 Asia/Shanghai）

四家（美术设计、音频、字幕导出、跨端）对 `e2405a44` 文档 B **一致同意 Q1–Q5**：

| 条款 | 结论 |
| --- | --- |
| **Q1** | 同意内联写入已有 `parameters.cubeText`（不新增 blob 角色、不升 `user_version=9`、`parameters.path` 不作存储且只写 path 继续拒 `S2_LUT_CUBE_UNAVAILABLE`）；来源同意「用户导入 + 仓库已有原创参数化预设」，不附带商业 LUT。 |
| **Q2** | **1–6 同意**；第 4 条锁定规则：第一序列任一**视频轨** `locked` 时拒 `FIELD_LOCKED`；**音频轨锁定不拦截**。命令名定为 **`SetFileLut` / `RemoveFileLut`**（沿用 `SetLumaWipe` / `RemoveLumaWipe` 风格）。走 `command_history.dart` 既有 `effects` 逆操作路径，**不改逆操作主路径**。不让 `lutCube` 预制件或 `setLutPreset` 写入 `effects`。 |
| **Q3** | **1–4 同意**；读写统一对齐 `CubeLut3D`；非法统一拒 `S2_LUT_CUBE_INVALID`；缺失/为空保持 `S2_LUT_CUBE_UNAVAILABLE`；实现前先统计既有工程影响。 |
| **Q4** | **1–4 同意**；SDK 经 `edit` 提交；`StudioDesktopShellApp` 最小可达接线，具体视觉控件由美术设计另送审；Web 可用 `studio_editor_ui` 库**零新增** `dart:io`；不迁移旧 `appliedPrefabs`。 |
| **Q5** | **1–4 同意**；经产品入口写入（不改 SQLite 快照）；监视器与 `encodeS1` 经同一套 `preview_pixels`（`max_long_edge = 0`）对照；无损 0 差；CRF 23 只记录；仅 Linux。 |

### 跨端对文档 1.2 第 3 条的事实更正（采纳）

`s2_file_lut.dart` 第 43–45 行**已经**检查 `table.length != size³ * 3` 并抛 `S2_LUT_CUBE_INVALID`；多余数值行目前会报错。真正静默放过的是：

1. 单行多于 3 列的多余 token（只查 `parts.length < 3`）；
2. 未知字母开头关键字行；
3. 未拒绝 `NaN` / `Infinity`；
4. 以及 1D、非默认定义域、尺寸无上限等缺口。

### 字幕导出 / 跨端对 Q3 的补正（采纳）

写入与读取统一把以下一并纳入 `S2_LUT_CUBE_INVALID`：

- 未知关键字行（字母开头且非 `TITLE` / `LUT_3D_SIZE` / `DOMAIN_MIN` / `DOMAIN_MAX`；`LUT_1D_SIZE` 亦拒）；
- 单行多于 3 列；
- `NaN` / `Infinity`；
- 写入时 schema `cubeText` 长度上限（`maxLength` 16777216）超限。

默认 `DOMAIN_MIN`/`DOMAIN_MAX` 为 `0..1` 时允许（`CubeLut3D.toCubeString` 会写出默认域）；非默认定义域拒绝。

### 字幕导出对 Q5 的补正（采纳）

验收明确核对：**LUT 在字幕之前**——LUT 与字幕同时存在时，字幕颜色不被 LUT 改写；无字体仍诚实拒 `S1_CAPTIONS_UNSUPPORTED`。

## 1. 现状与已定边界

### 1.1 已经做进代码的（读取端）

| 部分 | 现状 | 位置 |
| --- | --- | --- |
| schema | `effects` 中 `type` 可为 `fileLut`/`lut3d`/`lut`；`parameters` 允许 `cubeText`（字符串，最长 16777216）和 `path`（最长 4096） | `project_schema.dart` |
| 准入 | `admitS2ProgramEffects`；`isAdmittedSequenceFileLut`（序列归属、归属第一个序列、`pluginVersion` 为 `1.0.0`、无关键帧、无扩展） | `s2_program_effects.dart`、`s2_file_lut.dart` |
| 求值 | `S2FileLut3d.parseCubeText` 三线性采样；在 S1 合成器内、**字幕之前**作用于 RGBA | `s2_file_lut.dart`、`s1_program_compositor.dart` |
| cube 来源 | 默认只读 `parameters.cubeText`；只写 `path` → `S2_LUT_CUBE_UNAVAILABLE` | `s2_file_lut.dart` |
| 两个出口 | 监视器与 `encodeS1` 都经同一个 `S1ProgramCompositor` | 同上 |

### 1.2 读取端解析行为（已按跨端更正）

`S2FileLut3d.parseCubeText` 与 ADR 0448 `CubeLut3D` 的缺口（编码阶段收紧）：

1. **1D LUT 没有被拒绝。** `LUT_1D_SIZE` 行被跳过。
2. **`DOMAIN_MIN`/`DOMAIN_MAX` 被跳过**，非默认定义域不报错。
3. **尺寸无上限 65**；但格点数 `table.length != size³ * 3` **已会**抛 `S2_LUT_CUBE_INVALID`（第 43–45 行）。
4. 以字母开头的未知行被静默跳过；单行多于 3 列的多余 token 被忽略；`NaN`/`Infinity` 未拒绝。

### 1.3 已经定过的（不再当新规则送审）

1. 入口未定之前继续记为「工程可存、合成器可读、产品不可写」。
2. 新增编辑操作写入 `nleDocument.effects`，不让 `lutCube` 预制件/`setLutPreset` 写入。
3. 缺 cube 保持 `S2_LUT_CUBE_UNAVAILABLE`。
4. LUT 仍在字幕之前；测试里直接构造或改 SQLite 快照写入不算产品入口。
5. 命令名：**`SetFileLut` / `RemoveFileLut`**（已定）。

### 1.4 确实还没做的 → 本轮编码

- `SetFileLut` / `RemoveFileLut` 编辑代数与 SDK 方法、桌面最小接线。
- 读取端按 Q3 收紧。
- 经产品入口的 Linux 一致性验收。

### 1.5 既有工程 / fixture 影响统计（实现前）

- 仓库内 `.cube` 文件：**48** 个，按收紧规则盘点 **OK 48 / ISSUES 0**（无 1D、无非默认定义域、无超限尺寸、无多余列、无 NaN）。
- 测试内嵌合法 2³ green cube 与 `CubeLut3D` 预设 `toCubeString()`（含默认 DOMAIN）应继续可用。
- 收紧后会新拒绝的是此前静默放过的非法构造（未知关键字、多余列、NaN/Inf、1D、非默认域、size>65）；仓库当前无此类生产 fixture。

## 2. 已定条款

### Q1 存储 — 已定

内联 `parameters.cubeText`；`parameters.path` 不作存储；来源 = 用户导入 + 原创参数化预设（`teal_orange_cinematic` / `warm_vintage_fade` 等）。

### Q2 命令 — 已定

- `SetFileLut(cubeText)` / `RemoveFileLut(effectId?)`
- 序列级、`owner.kind=sequence`、`pluginVersion=1.0.0`、空 keyframes/extensions、`type=fileLut`
- 同序列只保留一个启用文件 LUT；再写即替换
- 第一序列任一**视频轨** locked → `FIELD_LOCKED`；音频轨锁不拦截
- 写入前按 Q3 校验；失败不写半成品
- 不改 `command_history` 逆操作主路径

### Q3 解析 — 已定（含补正）

读写同一套校验，对齐 `CubeLut3D` 并额外：未知关键字、多余列、NaN/Inf、写入 `cubeText` 上限 → `S2_LUT_CUBE_INVALID`；缺/空 → `S2_LUT_CUBE_UNAVAILABLE`。

### Q4 入口 — 已定

SDK `setFileLut` / `removeFileLut` 经 `edit`；桌面最小接线；美术设计另出控件方案；Web 库零新增 `dart:io`。

### Q5 验收 — 已定（含补正）

经 SDK 写入；`preview_pixels` max_long_edge=0；无损 0 差；CRF 23 只记录；**字幕颜色不被 LUT 改写**；无字体 `S1_CAPTIONS_UNSUPPORTED`；仅 Linux；不写成预览与导出已一致。

## 3. 修改记录

| 日期（Asia/Shanghai） | 内容 |
| --- | --- |
| 2026-12-17 | 初稿。提出 Q1–Q5 待四家审核。未改产品代码。 |
| 2026-12-17 | 四家一致同意 Q1–Q5；命令名定为 SetFileLut/RemoveFileLut；按跨端更正 1.2 第 3 条事实；Q3 纳入未知关键字/多余列/NaN/Inf/cubeText 上限；Q5 明确字幕不被 LUT 改写；实现前 cube fixture 统计 48/48 OK；进入编码。 |
