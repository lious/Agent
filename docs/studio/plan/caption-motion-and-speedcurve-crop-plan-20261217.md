# 字幕导出 · 下一批规划：G3 变速曲线显式源裁切对齐 / 字幕动效命令与 UI / 动效 ASS 边车导出（2026-12-17 Asia/Shanghai）

> 阶段：规划设计（**仅文档**，不改产品代码、不编码、不推送、不合入 `main`）。
> 基线：`origin/feat/studio-foundation-20261125` = `67b5960e`；独立工作区 `/workspace/studio-caption-plans-20261217`；分支 `caption/motion-and-speedcurve-crop-plan-20261217`（push URL `DISABLED`）。
> **预览与导出整体仍然不一致。四家审核全票通过前不进入编码；后续实测仅以 Linux 本地验证口径报告，不代表六端真机验收。**

## 1. 基线只读核对（`67b5960e`）

| 符号 / 路径 | 基线现状 | 缺口 |
| --- | --- | --- |
| `packages/studio_document/lib/explicit_source_caption_crop.dart`（L103、L131） | `_sourceCropLinearRate(host)` 只查 `clip['timeMap']` 线性正速率；L131 调 `projectSourceCaptionTimeline(host, local)` **未传 `project: d`** | G3（`89af1ba3`）的 `studio.fx/speedCurve` 保持 `clip['timeMap']` 为 `linear 1/1`，导致显式源字幕裁切与预览会静默绕过变速曲线并按 `1/1` 误投影 |
| `packages/studio_sdk/lib/explicit_source_caption_crop_preview.dart`（L74–87） | `_codedRefusalMessage` 处理 `REF_NOT_FOUND` / `TIME_MAP_MISMATCH` / `INVALID_TIME_RANGE` / `FIELD_LOCKED` | 尚未映射 `SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE` 诚实提示 |
| `packages/studio_document/lib/caption_motion.dart` + `caption_s1_compose.dart` | 已有 `studio.captionMotion.v2`、`writeCaptionMotion` / `readCaptionMotion` / `CaptionMotionSampler`，且 S4 节目帧已消费 | `edit_algebra.dart` 无对应 `EditOperation`，`studio_sdk.dart` 无读写入口，`studio_editor_ui.dart` `_captionControls()` 无动效配置/清除 UI 与撤销历史 |
| `packages/studio_document/lib/caption.dart`（`exportAss`） | 仅导出静态 ASS 边车，受 `AssFontPolicy`、`ASS_EXPORT_FONT_POLICY_REQUIRED` 与重叠/时码约束保护 | 无 `studio.captionMotion.v2` 到 ASS override tags 的显式边车导出契约与降级警告 |

## 2. 三个可独立送审编码的切片设计

### Slice 1 — `ExplicitSourceCaptionCrop` 与 G3 变速曲线对齐

**Q1（请四方确认）**：当源锚定字幕的宿主片段挂有有效 G3 `studio.fx/speedCurve`（`speedCurveMapForClip(d, host) != null`）时，`applyExplicitSourceCaptionCrop` 应如何处理？

- **推荐方案（本规划默认）**：与 `89af1ba3`（`SplitClip`/`TrimClip`）及 `74e36d50`（`TrimPlanner._hasSpeedCurve`）保持同一硬口径——在 `_sourceCropLinearRate(host)` 之后立即检查 `speedCurveMapForClip(d, host) != null`，若命中则整组拒绝并抛出既有错误码 `SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE`（文档不变、不记命令历史）。同步在 `explicit_source_caption_crop_preview.dart` 的 `_codedRefusalMessage` 补充该码的中文说明。
- **备选方案（仅列作对比）**：改传 `projectSourceCaptionTimeline(host, local, project: d)` 用 `curve.invert` 投影。但关闭项 §4.1 合同原本即规定「非线性速率拒绝」，且 `TrimPlanner` 刚在 `74e36d50` 统一为 `SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE`；因此默认走推荐方案更保守、避免两套标准。

**约束**：
- 不改非显式路径（普通区间编辑揭开/裁掉源锚定字幕仍整组拒绝 `ANCHOR_OUT_OF_RANGE`）。
- 不改无交集 / 非源锚定 / 未确认三种无码拒绝语义。
- 不改 `field_invert` 或编辑器命令逆操作矩阵。

---

### Slice 2 — `studio.captionMotion.v2` 命令历史（`SetCaptionMotion`）+ SDK + NLE 字幕面板内联编辑

1. **文档层 `packages/studio_document/lib/edit_algebra.dart`**
   - 新增 `SetCaptionMotion extends EditOperation`：字段 `captionId`、`CaptionMotionSpec? spec`（`null` 表示清除该条字幕的动效配置）。
   - 在 `applyEdit` 中置于 `CAPTION_SYNC_EDIT_NOT_IMPLEMENTED` 之前分派（与 `SetCaptions` / `ExplicitSourceCaptionCrop` 同级）。
   - 准入检查：
     - 目标字幕不存在 → 抛 `REF_NOT_FOUND`。
     - 目标字幕所在字幕轨 `locked == true` → 抛 `FIELD_LOCKED`。
     - `spec` 字段非法 → 由 `CaptionMotionSpec` 校验抛既有 `CAPTION_MOTION_INVALID`。
   - 写入：调用既有 `writeCaptionMotion` 更新 `extensions['studio.captionMotion.v2']`（当 `spec == null` 时仅移除该 `captionId` 键；若结果与原文档等价则不产生多余脏写）。
   - 撤销/重做：直接走仓库 `commandHistory` 的 `before_ref` / `after_ref` 快照恢复，**不改** `field_invert` 与编辑器命令逆操作矩阵。
   - **Q2（清理语义，请确认）**：当某条字幕通过 `ExplicitSourceCaptionCrop` 被裁空删除或中间拆分时，Slice 2 先只管 `SetCaptionMotion` 本身（孤儿键仍由既有 `readCaptionMotion` 产 `captionMotionOrphanCaption:<id>` 警告，不跨切面修改 Slice 1）；拆分后右段如需动效由用户显式配置，避免隐式复制。
2. **SDK 层 `packages/studio_sdk/lib/studio_sdk.dart`**
   - 新增 `CaptionMotionSpec? captionMotionFor(String captionId)`（只读包装 `readCaptionMotion`）。
   - 新增 `void setCaptionMotion({required String captionId, CaptionMotionSpec? spec, int? expectedRevision})`（提交 `SetCaptionMotion` 进入 `commandHistory`）。
3. **UI 层 `packages/studio_editor_ui/lib/studio_editor_ui.dart`**
   - 在既有 `_captionControls()` 中（仅针对工程 `captions`，**绝不触碰 `shellCaptions`**）为当前选中字幕增加内联「字幕动效」区块：
     - 入场预设（`kEnterPresets`）、时长（ms）、方向（仅 `slideIn` 可选 `kDirections`）、缓动（`kEasings`）。
     - 出场预设（`kExitPresets`）、时长（ms）。
     - 循环预设（`kLoopPresets`）、周期（ms）、幅度（permille）。
     - 「应用动效」/「清除动效」按钮（稳定 Widget Key：`caption-motion-enter-preset` / `caption-motion-exit-preset` / `caption-motion-loop-preset` / `caption-motion-apply` / `caption-motion-clear`）。
     - 锁定字幕轨时显示 `FIELD_LOCKED` 提示且不写文档；应用/清除后可通过现有撤销/重做恢复。
   - **零新增 `import 'dart:io'`**；不新建弹窗轰炸；不改 S4 合成器绘制代码。

---

### Slice 3 — 动效 ASS 边车导出（`exportAnimatedAss` 契约与显式降级警告）

1. **纯 Dart 导出函数**（建议落 `packages/studio_document/lib/caption_motion_ass.dart` 并由 `studio_document.dart` 导出，零 `dart:io`）：
   - 保持静态 `exportAss` 签名、输出与既有金样测试**零改动**。
   - 新增 `SubtitleExport exportAnimatedAss(ProjectDocument project, {required AssFontPolicy fontPolicy, required CaptionCanvas canvas, String styleName = 'Default'})`：
     - 严格沿用既有 `AssFontPolicy`（缺策略仍拒 `ASS_EXPORT_FONT_POLICY_REQUIRED`）、字体替代/覆盖检查、重叠校验（`CAPTION_OVERLAP`）、非整帧时码量化检查、emoji/RTL/换行转义，以及**边车不走 `visibleOnly: true` 过滤**的既有口径。
     - 读取 `readCaptionMotion(project)`：若某条字幕无动效或全为 `none`，输出等价于静态 ASS `Dialogue` 行；若 `enter + exit > captionDurationMs`，沿用 `CaptionMotionSampler` 同一按比例缩放时长规则并记录 `captionMotionDurationScaled` 警告。
     - **受支持的安全 override tag 子集**：
       - `fadeIn` / `fadeOut` → `\fad(inMs,outMs)`
       - `slideIn` / `slideOut`（单端，无与另一端冲突的独立位移时）→ `\move(x1,y1,x2,y2,t1,t2)`（基于 `canvas` 整数像素坐标）
       - `scaleIn` → `\fscx80\fscy80\t(0,inMs,\fscx100\fscy100)`（纯整数参数）
     - **不可无损映射项的诚实降级**：
       - `bounceIn`、`typewriter`、`sway`、`blink`、`breathe`、`perCharPulse`，以及入场 `slideIn` 与出场 `slideOut` 同时存在导致单行 `\move` 无法表达两段独立轨迹时，**不伪造无损**；保留可表达的主效果或退回静态 `Dialogue`，并在 `warnings` 中显式追加 `ASS_MOTION_DEGRADED:<captionId>:<preset>`。
2. **红线声明**：
   - 不宣称「任意 ASS 效果往返无损」或「跨播放器/libass 像素一致」。
   - **严禁**把导出的 `.ass` 边车接入 `subtitles=` / `libass` 去烧录 MP4 或预览；MP4 与监视器字幕合成仍唯一走 S4 节目帧合成器。

## 3. 非目标（硬边界）

- 不改 SQLite `user_version = 9`、`schemas/project.schema.json`、`LICENSE.core`、`docs/implementation/`、冻结测试、`remainingAcceptance` 与公开计数。
- 不改 `field_invert` 或编辑器命令逆操作矩阵。
- 不改 `shellCaptions`、音频 `prepare/poll/dispatch` / `SetAudioTrackState` / Limiter、跨端协议 / XD10、或 S4 `libstudio_media` 合成器绘制代码。
- 不改 `pubspec.yaml`、不新增第三方依赖、零新增 `dart:io`。
- 不修改共享检出 `/workspace/agent-foundation-20261125` 或其他助手工作区，不自动推送、不合入 `main`。

## 4. 验证矩阵（Linux 本地口径）

| 切片 | Linux 实测范围 | 非宣称边界 |
| --- | --- | --- |
| Slice 1 | `studio_document` + `studio_sdk` 单测：宿主挂 `SetSpeedCurve` 时 `applyExplicitSourceCaptionCrop` 拒 `SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE`（文档与命令历史不变）、预览返回诚实文案；无曲线宿主回归通过 | 仅限 Linux 本地验证，不代表六端真机 |
| Slice 2 | `studio_document`（`SetCaptionMotion` 准入/锁定/非法拒/快照撤销重做）+ `studio_sdk` + `studio_editor_ui` Widget 测（内联配置/应用/清除/撤销/锁轨） | 同上；不代表产品壳 `shellCaptions` |
| Slice 3 | `studio_document` 单测：静态等价、`\fad`/`\move`/`\t(\fscx\fscy)` 输出、emoji/RTL/换行/非整帧时码、`AssFontPolicy` 拒绝与替代警告、`ASS_MOTION_DEGRADED:*` 降级警告、静默字幕轨仍进边车 | 不宣称任意 ASS 往返无损；预览与导出仍不一致 |

## 5. §自审记录

| 检查项 | 结果 |
| --- | --- |
| 是否核对 `67b5960e` 真实符号与行号？ | 是（`explicit_source_caption_crop.dart` L103/L131、`explicit_source_caption_crop_preview.dart` L74–87、`caption_motion.dart`、`edit_algebra.dart`、`studio_editor_ui.dart`） |
| 是否触碰逆操作矩阵 / `user_version=9` / 冻结测试 / `shellCaptions` / S4 / 音频 / 跨端？ | 否 |
| 是否新增 `dart:io` 或第三方依赖？ | 否 |
| 是否把 ASS 边车偷偷接进 MP4/预览烧录？ | 明确禁止 |
| 是否夸大六端真机或预览=导出一致？ | 否 |

---

## 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-17 | `caption-motion-and-speedcurve-crop-plan-20261217.md` | 全文新增 | 字幕 Slice 2 合入（`1ddcc540`）且 G3 变速曲线（`89af1ba3`）与 `TrimPlanner` 对齐（`67b5960e`）落地后，尚无下一批字幕规划 | 基于 `67b5960e` 只读核对，起草三切片规划（Slice 1 G3 源裁切对齐、Slice 2 `SetCaptionMotion` 命令与 NLE 内联 UI、Slice 3 `exportAnimatedAss` 契约与降级警告），送四家审核；纯文档、未编码、未推送 | 字幕导出下一批规划起草 |
