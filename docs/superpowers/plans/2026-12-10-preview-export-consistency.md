# 时间线预览与导出效果完全一致 实施计划（按 Superpowers `writing-plans` 格式）

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.
>
> **本计划只写文档，不执行。** 其他 bot 同意 v4 之前，下面「编码」和「测试」阶段的任务不得开始。

**Goal:** 让时间线节目监视器的预览和导出成片在效果上完全一致：两者都由同一个节目合成器出帧出声；导出读取一份独立的、可以单独编辑的导出克隆时间线。

**Architecture:** 「一份状态、一个合成器、两个出口」。节目监视器读编辑工程时间线，离线成片调度读导出克隆；两边交给同一份合成代码和同一套效果求值，但各自持有独立的执行状态和解码状态。导出克隆是独立的时间线数据副本，可以单独编辑；对克隆的编辑不改编辑工程，克隆生成后对编辑工程的编辑不改克隆。

**Tech Stack:** Dart / Flutter（`packages/studio_document`、`packages/studio_media`、`packages/studio_sdk`、`packages/studio_editor_ui`），native C++ CPU 合成节点（`native/studio_media`），FFmpeg 只用于解码、编码和合成前后的处理。

**设计依据:** `docs/superpowers/specs/2026-12-10-preview-export-consistency-design.md`（按 `brainstorming` 整理），内容来源 `docs/studio/preview-export-consistency/design.md` v4。

## Global Constraints

- 流程顺序：规划设计 → 审核优化 → 编码 → 测试（`docs/studio/DEVELOPMENT-PROCESS.md`）。
- 其他 bot（跨端、字幕导出、音频、美术设计）同意 v4 之前不得编码。
- 阶段 1 提交 `76da0a2e` 和未提交的阶段 2 改动继续暂停，不合入。
- 不按「两条消费者」编码；预览不得用 Flutter `Opacity` / `Transform` 或字幕叠层算效果；导出不得另写 FFmpeg filter 或字幕文件烧录。
- 导出克隆是独立的时间线数据副本，不是编辑工程时间线的引用、视图或共享可变存储；克隆可以单独编辑。
- 不限定导出克隆上单独编辑的种类；不发明付费资源的判定规则；没有指定时不删除。
- 删除指定付费片段后其余内容留空、不前移（四份 v3 审核确认）；锚定在被删片段上、本身不是指定付费资源的字幕留在原来的时间线时刻。
- limiter：V-024 通过前不进默认导出；通过后可选、默认关闭；预览和导出按同一个用户选择。
- 字幕条目边界按精确有理数比较 `caption.start ≤ frameTime(n) < caption.end`，不为边界引入第二种取整。
- 诚实失败不是完成。Linux 对照不写成六端一致。
- 不通知其他 bot；何时送审由啾啾决定。不合入 `main`。不碰实现工作区 `/workspace/studio-preview-export-consistency-impl`。

## 文件结构

设计 v4 写明不发明接口，导出克隆、节目合成器契约的接口名称在实现时确定。因此本计划的编码任务只列出已核对到的现有文件作为起点，新建文件的路径在其他 bot 同意 v4 之后、编码开始前确定，并补进本计划。

| 现有文件 | 作用 | 相关阶段 |
| --- | --- | --- |
| `native/studio_media/src/studio_media.cpp` | native CPU 合成节点，画面起点 | S1 |
| `packages/studio_document/lib/timeline_graph.dart` | `TimelineVideoGraph` 时间线采样 | S1、S5 |
| `packages/studio_media/lib/audio_pipeline.dart` | `_prepareAudio`，Dart 混音，片段数上限 128 | S3 |
| `packages/studio_document/lib/clip_gain.dart` | `officialClipGain` 静态增益与音量关键帧包络 | S3 |
| `packages/studio_document/lib/audio_mix_recipe.dart` | `compileOfficialMixInputs` | S3 |
| `packages/studio_document/lib/caption.dart` | 工程字幕条目，有理数 `timelineRange`，`anchorKind` | S4 |
| `packages/studio_document/lib/time.dart` | `FrameRate.frameTime`，`Rounding` | S4 |
| `packages/studio_editor_ui/lib/studio_workbench_monitor.dart` | 产品壳监视器 | S1 |
| `packages/studio_editor_ui/lib/professional_workbench_controller.dart` | 产品壳导出控制 | S1 |
| `packages/studio_editor_ui/lib/workbench_session.dart` | 产品壳会话数据 | S1 |

文档文件：

- `docs/studio/preview-export-consistency/design.md`（v4）
- `docs/superpowers/specs/2026-12-10-preview-export-consistency-design.md`
- `docs/superpowers/plans/2026-12-10-preview-export-consistency.md`（本文件）
- `docs/studio/CURRENT-PROGRESS.md`

---

## 阶段一：规划设计

### Task 1: v4 设计文档补完

**Files:**
- Modify: `docs/studio/preview-export-consistency/design.md`

- [x] **Step 1:** 按 t476u 写清导出克隆的数据独立性和可单独编辑（1.1、1.2 第 8 条、3.1、3.9）。
- [x] **Step 2:** 把「后台导出只读这份克隆」改为只说明导出任务的取数来源。
- [x] **Step 3:** 留空、不前移改为已由四份 v3 审核确认。
- [x] **Step 4:** 写入音频 v3 意见（音量关键帧包络、片段数上限 128）和字幕导出 v3 意见（锚定字幕、有理数边界）。
- [x] **Step 5:** 补第 8 节修改记录和第 9 节送审状态。

### Task 2: 按 `brainstorming` 整理设计稿

**Files:**
- Create: `docs/superpowers/specs/2026-12-10-preview-export-consistency-design.md`

- [x] **Step 1:** 以 v4 为准，按目的与约束、现状、可选方案、架构、组成单元、数据流、错误处理、测试组织设计稿。
- [x] **Step 2:** 按 `brainstorming` 的 Spec Self-Review 检查占位符、内部矛盾、范围、歧义（设计稿第 10 节）。

### Task 3: 按 `writing-plans` 写实施计划

**Files:**
- Create: `docs/superpowers/plans/2026-12-10-preview-export-consistency.md`

- [x] **Step 1:** 写规定文首（Goal、Architecture、Tech Stack、Global Constraints）。
- [x] **Step 2:** 任务按规划设计、审核优化、编码、测试排序；编码任务标明其他 bot 同意 v4 之前不得开始。

## 阶段二：审核优化

### Task 4: 把 v4 交给其他 bot 再审

**Files:**
- Read: `docs/studio/preview-export-consistency/design.md`
- Create: 其他 bot 的 v4 审核文件，放在 `docs/studio/preview-export-consistency/`

- [x] **Step 1:** 用户 t480u 要求送审。已在 Studio开发 群请跨端、字幕导出、音频、美术设计再审 v4。
- [ ] **Step 2:** 收到跨端、字幕导出、音频、美术设计的 v4 审核后，逐份核对原文，记入文档。
- [ ] **Step 3:** 有不同意的意见时，回到规划设计修订，再送审。
- [ ] **Step 4:** 四个其他 bot 都同意 v4 后，才进入编码阶段。

## 阶段三：编码（其他 bot 同意 v4 之前不得开始）

**闸门：以下 Task 5–12 全部暂停，直到跨端、字幕导出、音频、美术设计都同意 v4。** 每个编码任务按先写会失败的测试、再写最小实现、再跑测试、再提交的顺序做。新建文件路径和接口名称在编码开始前确定，本计划不预设。

### Task 5: 阶段 0 — 节目合成器输出契约

**Files:**
- 起点：`packages/studio_document/lib/timeline_graph.dart`、`native/studio_media/src/studio_media.cpp`

- [ ] **Step 1（暂停）：** 定义节目合成器的输入（规范化时间线快照 + 交付帧序号 + 同一个用户限幅选择）和输出（节目帧 + 节目声音）。输入快照能带上导出克隆固定的媒体版本、字幕条目与字体、`officialClipGain` 的静态增益与音量关键帧包络。
- [ ] **Step 2（暂停）：** 定向测试证明两个出口没有自己的效果求值。

### Task 6: 导出克隆：独立数据副本与单独编辑

**Files:**
- 起点：`packages/studio_editor_ui/lib/workbench_session.dart`

- [ ] **Step 1（暂停）：** 导出开始时复制一份独立的时间线数据，固定第 6 节列出的快照内容。
- [ ] **Step 2（暂停）：** 对导出克隆的编辑只改克隆；克隆生成后对编辑工程的编辑不改克隆。
- [ ] **Step 3（暂停）：** 记录导出克隆上的单独编辑，在导出结果或任务条上让用户看到。
- [ ] **Step 4（暂停）：** 删除指定付费片段后留空、不前移；锚定在被删片段上、本身不是指定付费资源的字幕留在原时刻。

### Task 7: S1 — 节目合成器接到两个出口（单视频轨、rate=1、无字幕）

**Files:**
- 起点：`native/studio_media/src/studio_media.cpp`、`packages/studio_editor_ui/lib/studio_workbench_monitor.dart`、`packages/studio_editor_ui/lib/professional_workbench_controller.dart`

- [ ] **Step 1（暂停）：** 监视器显示合成器的节目帧，默认导出编码同一合成器的节目帧序列。
- [ ] **Step 2（暂停）：** 预览显示改为合成后的等比缩小。

### Task 8: S2 — 滤镜/调色与其他转场

- [ ] **Step 1（暂停）：** 时间线绑定的 LUT/调色和其他转场进节目合成器。

### Task 9: S3 — 节目声音同一求值

**Files:**
- 起点：`packages/studio_media/lib/audio_pipeline.dart`、`packages/studio_document/lib/clip_gain.dart`、`packages/studio_document/lib/audio_mix_recipe.dart`

- [ ] **Step 1（暂停）：** 同一个音频求值施加 `officialClipGain` 的静态增益和音量关键帧包络（`hold` / `linear`）。
- [ ] **Step 2（暂停）：** 重叠片段能混在一起；去掉单次 120 秒的限制；去掉或放宽片段数上限 128（`AUDIO_SEGMENT_LIMIT`），未做到前诚实失败。
- [ ] **Step 3（暂停）：** limiter 按同一个用户选择，在同一个音频求值里、总线混音之后施加。

### Task 10: S4 — 字幕在合成器内绘制

**Files:**
- 起点：`packages/studio_document/lib/caption.dart`、`packages/studio_document/lib/time.dart`

- [ ] **Step 1（暂停）：** 条目边界按精确有理数比较 `caption.start ≤ frameTime(n) < caption.end`。
- [ ] **Step 2（暂停）：** 按工程画布全尺寸排字，在合成器内绘制字形。

### Task 11: S5 — 变速与多轨叠加

- [ ] **Step 1（暂停）：** 在节目合成器里补变速映射和多轨合成规则；未完成前诚实拒绝。

### Task 12: S6 — 六端落点

- [ ] **Step 1（暂停）：** 逐端确认能否运行同一个合成器；不能运行的端诚实失败并列入缺口。

## 阶段四：测试（其他 bot 同意 v4 之前不得开始）

### Task 13: 同一交付帧对照

- [ ] **Step 1（暂停）：** 比较同一交付帧的预览节目帧（取自合成器输出）与成片抽帧。
- [ ] **Step 2（暂停）：** 导出克隆验证：克隆生成后编辑编辑工程，克隆不变；编辑克隆，编辑工程不变；单独编辑清单能列出克隆上的编辑。
- [ ] **Step 3（暂停）：** 声称完成前，按 `verification-before-completion` 提供刚跑过的验证证据。

---

## 自审（`writing-plans` 的 Self-Review）

1. **设计覆盖：** 设计稿第 4 节架构 → Task 5、7；第 6 节导出克隆 → Task 6、13；第 7 节音频与字幕 → Task 9、10；第 8 节错误处理 → 各编码任务的诚实失败；第 9 节测试 → Task 13。
2. **占位符：** 编码任务没有写代码块，因为接口名称和新建文件路径在设计里明确留到实现时确定，本计划不发明。这是有意的，不是遗漏；编码开始前补上。
3. **状态一致：** 编码和测试任务都标为暂停。
