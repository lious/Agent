# Slice C11 规划 R1：桌面/移动端 `CaptionAsrFieldMergeStrip` 手改保护决策筛选、逐条跳转回调、一键复制合并摘要与窄屏响应式收口（2026-12-25 Asia/Shanghai）

- **日期**：2026-12-25（Asia/Shanghai，UTC+8）
- **负责**：字幕导出
- **基线**：`feat/studio-foundation-20261125` = **`cb6f3c00`**（已合入 C10 `cb6f3c00`、AG3 `dec0a528`、M13 `f47d74f1`、A13 `751b2748`、X10 `a9b5a3ff`）
- **独立工作区 / 分支**：`/workspace/studio-caption-c11-20261225` · `caption/c11-asr-merge-filter-jump-copy-20261225` · `origin push=DISABLED`
- **阶段**：纯规划 R1（仅 1 份文档，零源码改动；齐 4/4 同伴审查后严格按 RED → GREEN TDD 编码）。
- **零冲突边界**：本切片编码阶段严格仅触及 `packages/studio_editor_ui/lib/caption_asr_field_merge_strip.dart`、`packages/studio_editor_ui/test/caption_asr_field_merge_c11_20261225_test.dart` 及本规划文档（共 **3 文件**，不改 `pubspec.yaml`、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`studio_document/`、任何音频/跨端/美术/Agent/红线文件），与在途 **X11 / A14 / M14 / AG4** 严格**零文件冲突**。

---

## 1. 背景与实码缺口（基线 `cb6f3c00`，I-010「ASR 不得覆盖手改」桌面/移动端主路径）

核对 `packages/studio_editor_ui/lib/caption_asr_field_merge_strip.dart`（335 行），发现 4 个影响桌面/移动端创作者复核 ASR 重跑差异的真实缺口：
1. **缺少决策筛选芯片**：`plan.decisions` 全量平铺展示，长视频重跑 ASR 后无法一键只看「手改保护/拦截」或「仅 ASR 更新」的字幕条目；
2. **缺少逐条定位回调与选中高亮**：每条决策卡片为纯静态 `Container`，不支持创作者在桌面/移动端点击差异条目直接定位到对应字幕（可选回调 `onSelectCueId`）；
3. **缺少一键复制确定性合并摘要**：核对「ASR 绝不覆盖手改」与阻断项时无法一键复制确定性纯文本摘要；
4. **窄屏头部 `Row` 易挤压**：L130 头部使用单行 `Row`，长标题与 `caption_asr_merge_status_badge` 在 `390×844` 窄屏下拥挤。

---

## 2. 本切片方案（严格 3 文件，100% Web-safe，向后兼容）

1. **Modify `packages/studio_editor_ui/lib/caption_asr_field_merge_strip.dart`**（仅新增 `package:flutter/services.dart`，零 `dart:io`/`dart:ffi`/`dart:html`/`package:flutter/material.dart`/硬编码 `Color(0x...)`）：
   - **可选向后兼容回调**：新增可选参数 `final ValueChanged<String>? onSelectCueId;`（缺省 `null`，不破坏任何既有调用方与测试）。
   - **头部响应式 `Wrap`**：将单行 `Row` 改为 `Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center)`，原样保留 `caption_asr_merge_error_card`、`caption_asr_merge_status_badge`、`caption_asr_toggle_remove_missing_unprotected` 全部既有 `Key` 与 4 项不可关闭永久诚实锁（`asrNeverOverwritesManual`、`neverBurnsInCaptions`、`arbitraryAssLosslessClaimed`、`verifiedOnLinuxOnly`）。
   - **3 枚 `>=48×48dp` 决策筛选芯片（`EditingBayTokens.accent`/`onAccent` 激活高亮）**：
     - `Key('caption_asr_filter_all')`（「全部 (N)」）
     - `Key('caption_asr_filter_protected')`（「手改保护/拦截 (N)」：匹配 `preservedManualFields.isNotEmpty || blockedAsrOverrideFields.isNotEmpty`）
     - `Key('caption_asr_filter_applied')`（「仅 ASR 更新 (N)」：匹配 `appliedAsrFields.isNotEmpty && blockedAsrOverrideFields.isEmpty`）
     - 筛选结果为空时原位显示 `Key('caption_asr_filter_empty')` 提示，零弹窗。
   - **逐条决策点击定位与选中态**：每条决策卡片带 `Key('caption_asr_decision_${decision.cueId}')`；当 `onSelectCueId != null` 时以 `>=48×48dp` `InkWell` 包裹并触发 `onSelectCueId!(decision.cueId)`，同时以 `EditingBayTokens.accent` 边框高亮当前选中条目。
   - **一键复制确定性合并摘要**：提供 `static String buildDeterministicSummaryText(CaptionAsrFieldMergePlan plan)`（确定性输出状态、4 项计数、阻断项、4 项永久诚实锁，零时间戳、零磁盘 I/O）与 `>=48×48dp` 按钮 `Key('caption_asr_copy_summary_button')` + 内联回执 `Key('caption_asr_copied_badge')`，零弹窗。
2. **Create `packages/studio_editor_ui/test/caption_asr_field_merge_c11_20261225_test.dart`**（严格 RED → GREEN TDD，T1–T5）：
   - **T1（决策筛选芯片切换 + 计数与高亮同步 + 空筛选原位提示）**：切换全部 / 手改保护与拦截 / 仅 ASR 更新 3 档筛选，验证展示条目、激活态 `EditingBayTokens.accent` 高亮及空筛选 `caption_asr_filter_empty`。
   - **T2（逐条点击定位回调 `onSelectCueId` + 选中态高亮 + 无回调向后兼容）**：点击 `caption_asr_decision_<cueId>` 验证回调收到精确 `cueId` 且高亮选中，不传 `onSelectCueId` 时仍可正常渲染。
   - **T3（确定性摘要文本 + 一键复制写入 `Clipboard` + 原位 `caption_asr_copied_badge` + 4 项永久诚实锁与零弹窗）**。
   - **T4（三视口 `1280×800` / `390×844` / `844×390` 零 `RenderFlex` 溢出 + 全部新增及既有交互控件 `>=48×48dp`）**。
   - **T5（静态 Web-safe 与字幕红线守卫）**：扫描 `caption_asr_field_merge_strip.dart`，断言零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/硬编码 `Color(0x`/弹窗/`Timer.`/`DateTime.now`/`CaptionStore`。
3. **Update `docs/plans/2026-12-25-slice-c11-caption-asr-merge-filter-jump-copy.md`**：编码完成后在 §8 补记 4/4 通过与 TDD RED→GREEN 实跑记录。

---

## 3. 剪映交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | Slice C11 规划落点 |
|---|---|---|
| 识别字幕重跑差异核对 | 只看「被修改/受保护」与「纯识别更新」两类差异，不被上百条未变化字幕淹没 | 3 枚 `>=48×48dp` 筛选芯片（全部 / 手改保护与拦截 / 仅 ASR 更新），当前档位 `accent` 高亮 |
| 点击字幕条目即跳转 | 点击列表某条字幕即定位到时间线对应位置，且原位高亮当前行 | 可选 `onSelectCueId` 回调 + `caption_asr_decision_<cueId>` `>=48×48dp` 点击热区 + 选中边框高亮 |
| 原位提示与一键复制 | 零弹窗，原位状态徽章确认操作完成 | 一键复制确定性摘要 + `caption_asr_copied_badge` 内联徽章，全程零弹窗 |

---

## 4. 红线与诚实口径

- **零触碰**：不触碰 `CaptionStore`、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、冻结测试、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、任何音频/跨端/美术/Agent 文件；绝不将字幕或标记烧录进 MP4 或预览帧。
- **仅云端 Linux 验证口径**：本切片仅在云端 Linux Flutter Widget 单测下验证筛选、定位回调、确定性摘要复制、三视口零溢出与静态红线；绝不宣称任意 ASS 无损往返、六端真机验收或整体预览/导出一致（`previewExportConsistent` 维持 `false`）。

---

## 5. 两组总清单（完整保留，互不顶替）

**Group A（2026-12-18 五项）**：
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

**Group B（另一组剩余规划）**：
6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台
8. 音频 / 字幕 / 跨端三条专项线收口（**本切片 Slice C11 归属**：I-010「ASR 不得覆盖手改」桌面/移动端 `CaptionAsrFieldMergeStrip` 决策筛选、逐条跳转回调、一键复制确定性摘要与窄屏响应式收口）
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 6. 回归命令（编码后执行）

```bash
export PATH="/workspace/toolchains/flutter/bin:$PATH"
cd /workspace/studio-caption-c11-20261225/packages/studio_editor_ui

flutter analyze --no-pub \
  lib/caption_asr_field_merge_strip.dart \
  test/caption_asr_field_merge_c11_20261225_test.dart

flutter test --no-pub --concurrency=1 \
  test/caption_asr_field_merge_c11_20261225_test.dart \
  test/caption_asr_field_merge_strip_20261218_test.dart
```

---

## 7. 备选方案对比

| 方案 | 优点 | 缺点 | 结论 |
|---|---|---|---|
| **方案 A（采用）**：在 `caption_asr_field_merge_strip.dart` 内联补齐筛选芯片、可选 `onSelectCueId` 点击定位、一键复制确定性摘要与 `Wrap` 头部 | 严格 3 文件、仅增 `flutter/services.dart`、100% 向后兼容与零冲突、直接服务桌面/移动端核对主路径 | 不直接写入 `CaptionStore`（符合既有只读计划展示契约） | **采用** |
| **方案 B**：新开全屏 ASR 差异对比弹窗 | — | 违反零弹窗原则，且破坏时间线同屏核对体验 | 拒绝 |

---

## 8. 自审与文档修改记录

- **R1 初稿与自审（2026-12-25，基线 `cb6f3c00`）**：核对 `caption_asr_field_merge_strip.dart`（335 行）与既有 `caption_asr_field_merge_strip_20261218_test.dart`，起草严格 3 文件、100% Web-safe、仅新增 `package:flutter/services.dart`、零硬编码色值、零弹窗、全部按钮 `>=48×48dp`、保留全部既有 `Key` 与 4 项永久诚实锁的方案，剪映对齐与两组总清单完整，与在途 X11 / A14 / M14 / AG4 严格零文件冲突，提请 `@啾啾` `@音频` `@跨端` `@美术设计` 4/4 审查。
- **R1 审核结果与严格 RED→GREEN TDD 实跑记录（2026-12-25）**：
  - 规划 R1（`54de9eda`）获 `@跨端`、`@啾啾`、`@美术设计`、`@音频` **4/4 全票通过**后按严格 TDD 开工，并同步采纳 2 条非阻断提示：`@啾啾`（T5 静态守卫先过滤 `//` 注释行防误伤第 10 行文档注释）与 `@美术设计`（`caption_asr_decision_<cueId>` 的 `InkWell` 外包 `Material` + `RoundedRectangleBorder` + `Clip.antiAlias` 确保水波纹与边框高亮零断言）。
  - **纯 RED**：先落盘 `packages/studio_editor_ui/test/caption_asr_field_merge_c11_20261225_test.dart`（T1–T5），未改业务代码前运行失败（`PURE_RED_EXIT_CODE=1`）。
  - **GREEN 实现**：在 `packages/studio_editor_ui/lib/caption_asr_field_merge_strip.dart` 内仅新增 `package:flutter/services.dart`，落盘 3 枚 `>=48×48dp` 决策筛选芯片、空筛选原位提示、可选 `onSelectCueId` 逐条跳转与选中高亮、确定性纯文本摘要 `buildDeterministicSummaryText` 与一键复制原位回执、`Wrap` 响应式头部，原样保留全部既有 `Key` 与 4 项不可关闭永久诚实锁。
  - **云端 Linux 实跑证据（仅云端 Linux Flutter Widget 口径，未宣称任意 ASS 无损、六端真机验收或烧录一致）**：
    - `flutter analyze --no-pub lib/caption_asr_field_merge_strip.dart test/caption_asr_field_merge_c11_20261225_test.dart` → **`No issues found!`**；
    - `flutter test --no-pub --concurrency=1 test/caption_asr_field_merge_c11_20261225_test.dart test/caption_asr_field_merge_strip_20261218_test.dart` → C11（`5/5`）+ 既有 `caption_asr_field_merge_strip_20261218_test.dart`（`3/3`）= **`8/8 All tests passed!`**。
