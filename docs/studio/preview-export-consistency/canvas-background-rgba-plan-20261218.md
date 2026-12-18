# PEC G15 纯文档规划：非纯黑不透明画布底色（sequence.backgroundRGBA）预览↔导出一致性（2026-12-18 Asia/Shanghai）

> **阶段**：规划设计（`brainstorming` + `writing-plans`，**本提交仅含纯规划文档，零产品代码修改，不推送**）。待 `Studio开发` 群四位助手（字幕导出、音频、跨端、美术设计）互审 4/4 通过后，再基于最新 `origin/feat/studio-foundation-20261125` 启动 TDD 编码与 Linux 本地核验。
> **基线**：`origin/feat/studio-foundation-20261125` = `75af86e1`（已含 PEC G1–G13 全部合入）。
> **工作区 / 分支**：`/workspace/studio-pec-g15-plan-20261218` · `jiujiu/pec-g15-canvas-background-rgba-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：**预览与导出整体仍然不一致。** 本批仅覆盖云端 Linux 本地 CPU 验证下的不透明 `sequence.backgroundRGBA`（`[r, g, b, 1]`）在空白间隙帧、缩放/裁剪/画中画露底区域及半透明图层的预览↔导出一致；不宣称透明通道导出（`a < 1` 仍 fail-closed 拒绝）、不宣称六端真机或商店发行验收。

---

## 1. 背景与当前缺口（对照 `75af86e1` 实码）

1. **Schema v9 已定义，但产品链硬编码仅允许纯黑**：
   - `schemas/project.schema.json` 已在每条 `Sequence` 中定义 `backgroundRGBA`（4 元数组 `[r, g, b, a]`，区间 `[0, 1]`）；
   - 当前 `packages/studio_document/lib/timeline_graph.dart:70–76` 与 `packages/studio_sdk/lib/studio_sdk.dart:3465` 硬编码仅接受 `[0, 0, 0, 1]`，任意非纯黑不透明底色（如 `[1, 0, 0, 1]` 或白底 `[1, 1, 1, 1]`）在预览与导出均被拒绝（`TIMELINE_BACKGROUND_UNSUPPORTED` / `CANVAS_RENDER_POLICY_NOT_IMPLEMENTED`）；
   - `packages/studio_document/lib/s5_video_track_stack.dart:50` 同样假设底层画布恒为不透明纯黑 `[0, 0, 0, 255]`。
2. **本批目标**：
   - 对齐剪映/Adobe 序列画布底色能力：允许任意有限且不透明的 `backgroundRGBA = [r, g, b, 1]`（`0 <= r, g, b <= 1`，`a == 1`）；
   - 空白间隙帧、画面缩放/旋转/裁剪/信箱露底区、单轨半透明（`opacity < 1`）与 G12 多视频轨 PiP 叠放全部在**同一条 Rec.709 线性光 source-over 合成数学**上以 `backgroundRGBA` 作为最底不透明底布，确保预览与 `encodeS1` 导出逐像素一致；
   - 透明底色（`a != 1`）或越界/非有限值在预览与导出双端继续 fail-closed 拒绝 `TIMELINE_BACKGROUND_UNSUPPORTED` / `CANVAS_RENDER_POLICY_NOT_IMPLEMENTED`。

---

## 2. 数学契约与渲染路由

### 2.1 准入规则（双端一致）
- 新增纯 Dart 校验与量化辅助（`parseOpaqueSequenceBackgroundRgba(List raw)`）：
  - 长度必须为 4，元素均为有限 `num`；
  - `0 <= r, g, b <= 1` 且 `a == 1`（严格等于 1，不接受透明画布）；
  - 量化为 8-bit sRGB/Rec.709 通道：`u8(c) = (c * 255.0).round().clamp(0, 255)`，alpha 固定 `255`；
  - 不满足时，`TimelineVideoGraph` 拒绝 `TIMELINE_BACKGROUND_UNSUPPORTED`，`exportVideo` 拒绝 `CANVAS_RENDER_POLICY_NOT_IMPLEMENTED`。

### 2.2 合成契约（复用 G12 线性光 source-over，零 C++ 改动）
- **空白间隙帧（gap）**：直接填充量化后的 `[R, G, B, 255]`；
- **有可见视频层帧**（单轨含 transform/crop/letterbox/opacity<1，或多视频轨 PiP 叠放）：
  - 底层先铺满 `[R, G, B, 255]`（线性光下 `bg_lin = srgbToLinear(c)`，`alpha = 1.0`）；
  - 沿用 G12 `s5_video_track_stack.dart` 的 `composeVideoTrackStack` 线性光预乘 source-over 公式将所有可见层（覆盖率 `C` × `opacity`）自底向上叠在底布之上；
  - 当 `backgroundRGBA == [0, 0, 0, 1]` 时，所有数学退化为现行纯黑结果，**零回归**。
- **导出路由强制约束**：
  - 当 `backgroundRGBA != [0, 0, 0, 1]` 时，`exportVideo` 强制走逐帧 `encodeS1` 合成路径（不走直通 remux），保证底色在导出视频中被真实烘焙进编码帧。

---

## 3. 拟改动文件清单与送审透明点

1. `packages/studio_document/lib/timeline_graph.dart`：引入 `parseOpaqueSequenceBackgroundRgba`，放行不透明 `[r, g, b, 1]`，暴露 `backgroundRgba8`（4 字节只读列表），透明 `a != 1` 仍拒 `TIMELINE_BACKGROUND_UNSUPPORTED`。
2. `packages/studio_document/lib/s5_video_track_stack.dart`：`composeVideoTrackStack` 支持可选 `backgroundRgba8`（默认 `[0, 0, 0, 255]`），以线性光底布替代硬编码纯黑底。
3. `packages/studio_sdk/lib/studio_sdk.dart`：
   - `exportVideo` 放行不透明 `backgroundRGBA`（透明 `a != 1` 仍拒 `CANVAS_RENDER_POLICY_NOT_IMPLEMENTED`），非纯黑时强制走 `encodeS1`；
   - 预览帧源与 `encodeS1` 共用同一份 `backgroundRgba8` 填充空白帧与层叠底布。
4. **请四家重点确认的非冻结测试调整**：`packages/studio_document/test/timeline_graph_test.dart:92–96` 原测试用 `backgroundRGBA = [1, 0, 0, 1]` 断言抛错（该文件不在 `docs/implementation/` 冻结测试清单中）；G15 编码时需将该断言改为验证不透明 `[1, 0, 0, 1]` 放行并正确产出 `backgroundRgba8 == [255, 0, 0, 255]`，同时新增透明 `[1, 0, 0, 0.5]` 仍拒绝 `TIMELINE_BACKGROUND_UNSUPPORTED` 的负向断言。
5. **新增 TDD 测试**：
   - `packages/studio_document/test/preview_export_consistency/g15_canvas_background_rgba_math_20261218_test.dart`（纯 Dart 准入、量化、透明拒接与线性光叠底数学）；
   - `packages/studio_sdk/test/preview_export_consistency/g15_canvas_background_rgba_preview_export_20261218_test.dart`（Linux 本地预览 vs `encodeS1` 实导出：空白间隙帧、缩放/裁剪露底、50% opacity、G12 多轨 PiP 露底、透明 `a = 0.5` 双端同拒，以及节目音频 PCM 不变性）。

---

## 4. 全局红线与边界

- **零 C++ / 零 Schema 改动**：零改动 `native/studio_media/`、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`studio_editor_ui`、`studio_peer_*`、`studio_audio_dsp`、字幕导出及任何冻结测试；
- **纯 Dart 约束**：`packages/studio_document/` 改动保持零 `dart:io`/`dart:ffi`/`package:flutter/`；
- **不含编辑命令与 UI**：本批聚焦预览↔导出合成一致性；后续如需 `SetSequenceBackground` 编辑命令与检查器颜色选择器，另起切片规划。

---

## 5. 自审与修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `canvas-background-rgba-plan-20261218.md` | 全文新增 | `timeline_graph.dart`、`studio_sdk.dart` 与 `s5_video_track_stack.dart` 硬编码仅接受 `[0,0,0,1]`，任意非纯黑画布底色在预览与导出均被拒绝 | 起草 PEC G15 纯文档规划（不透明 `sequence.backgroundRGBA` 预览↔导出一致，复用 G12 线性光底布，零 C++/schema v9 改动，透明底色继续 fail-closed 拒绝），送四家互审（零产品代码、未推送） | 啾啾接续 PEC G15 规划推进 |
