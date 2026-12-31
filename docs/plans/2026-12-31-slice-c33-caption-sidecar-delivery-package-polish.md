# Slice C33 Plan R1: CaptionSidecarDeliveryPackageStrip 剪映式深色无障碍与旁路交付包校验打磨

- **日期**：2026-12-31
- **负责助手**：`@字幕导出`
- **工作区 / 分支**：`/workspace/studio-caption-c33-20261231` · `caption/c33-sidecar-delivery-package-polish-20261231`
- **基线**：`origin/feat/studio-foundation-20261125`（最新主线基线 `8644ed9c`）
- **状态**：规划 R1（纯文档 1 文件，零 `.dart` 改动；齐 4/4 审查通过前不编码）

## 一、双总清单定位（原样保留）
- **组 A（2026-12-18 五项）**：
  1. Undo/Redo
  2. Agent 时间线路由
  3. 跨端工程互通与归档
  4. 后台任务中心
  5. 全量测试
- **组 B（其余总清单）**：
  6. 时间线预览与导出一致 PEC
  7. 美术设计与商业化 UI 工作台
  8. 音频/字幕/跨端三条专项线收口
  9. 六端全量可视化交互测试
- **本切片推进项**：直接推进 **组 B 第 8 项（字幕导出专项线收口，I-010）** 与 **组 B 第 7 项（剪映式深色商业化 UI 工作台）**，聚焦已挂载在 `CaptionDeliveryDiagnosticsDock`（第 719、727 行）的核心只读交付包校验面板 `packages/studio_editor_ui/lib/caption_sidecar_delivery_package_strip.dart`（`CaptionSidecarDeliveryPackageStrip`），落实剪映（CapCut / Jianying）深色侧栏与无障碍交互对齐。

## 二、目标与剪映（CapCut / Jianying）交互对齐
对 `packages/studio_editor_ui/lib/caption_sidecar_delivery_package_strip.dart` 进行原位剪映式深色工作台视觉、语义无障碍与诚实边界打磨：
- **零新增 import**（沿用既有 7 条 import），100% Web-safe，零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`package:studio_sdk/studio_sdk.dart`，零 `CaptionStore` 写入，零 MP4 或预览字幕烧录。
- **剪映深色旁路字幕交付包校验面板对齐**：
  1. **100% 兼容既有双构造与全部既有 Key**：完整保留 `CaptionSidecarDeliveryPackageStrip` 与 `CaptionSidecarDeliveryPackageStrip.verifyOnly` 既有构造签名（均仅追加可选 `ValueChanged<String>? onSummaryCopied` 回调），100% 保留全部既有 13 组 Key，并在类上静态公开 `stripKey`（`caption_sidecar_delivery_package_strip`）、`honestyBannerKey`（`caption_package_honesty_banner`）、`errorCardKey`、`verificationBadgeKey`、`copySummaryButtonKey`、`copiedBadgeKey`、`integrityAlertCardKey`、`filterAllKey`、`filterIncludedKey`、`filterExcludedKey`、`filterEmptyKey` 以及 `includedCardKey(format)`、`previewToggleKey(format)`、`previewContentKey(format)`、`excludedCardKey(format)`。
  2. **剪映深色抗锯齿承载与纯内联展开**：外层升级为 `Material(type: MaterialType.transparency, clipBehavior: Clip.antiAlias, borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius))` 包裹 `EditingBayTokens.canvas` 装饰容器；交付文件卡片、篡改告警卡与内联文本预览区统一使用 `EditingBayTokens` 令牌，零硬编码 `Color(0x...)`、零模态弹窗（无 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`）。
  3. **无障碍 `Semantics(liveRegion: true)`**：为 `verificationBadgeKey`、`copiedBadgeKey`、`integrityAlertCardKey`、`errorCardKey`、`filterEmptyKey`、`honestyBannerKey` 6 处状态/告警/诚实提示面补齐 `Semantics(liveRegion: true)`。
  4. **统一芯片与按钮语义及触控热区**：3 枚筛选芯片（全部 / 已纳入 / 已排除）、复制交付包摘要按钮（`copySummaryButtonKey`）与各已纳入旁路文件的纯内联预览展开/收起按钮（`previewToggleKey(format)`）统一包裹 `MergeSemantics + Semantics(button: true, enabled: true, selected: ...)`（既有 Key 保留在交互控件本体上以兼容既有 `tester.tap` / widget 断言），确保桌面与移动端全视口触控热区 `>=48×48dp`（`EditingBayTokens.minTouch`）。
  5. **7 项永久诚实锁、零时钟确定性摘要与无 `Timer.` 多路复位**：原样保留 7 项 `permanentHonestyLocks` 与零时钟 `buildDeterministicPackageSummaryText(package, verification)`；点击复制时同步写入 `Clipboard` 并触发 `onSummaryCopied`，在切换筛选、切换内联预览展开、或 `didUpdateWidget` 变更入参时自动复位 `_copiedSummary`，零 `DateTime.now`/`Timer.`。

## 三、严格 3 文件边界与零冲突声明
1. `packages/studio_editor_ui/lib/caption_sidecar_delivery_package_strip.dart`（原位打磨，零新增 import）
2. `packages/studio_editor_ui/test/caption_sidecar_delivery_package_c33_20261231_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-31-slice-c33-caption-sidecar-delivery-package-polish.md`（本规划文档）

与已合入主线 `8644ed9c` 及在途切片（C32 `8f98d7a9` / A30 `bb25f3f2` / X34 `412d97ec` / M41 `3f8577b9` / `timeline.audio.appendAsset` `7c634c2`）**零文件冲突**；不触碰 `CaptionStore`、MP4/预览烧录、编辑器命令逆操作、音频 underrun、跨端协议/schema v9、`studio_editor_ui.dart` barrel 或 `workbench_editing_bay_theme.dart`。

## 四、测试矩阵（纯 RED → GREEN）与既有串行回归
- **T1**：全部既有 13 组 Key 与双构造兼容 + 静态公开 Key + 外层 `Material(clipBehavior: Clip.antiAlias)` + 6 处 `Semantics(liveRegion: true)` 验证（覆盖正常态、篡改态、异常态与空筛态）。
- **T2**：3 枚筛选芯片、复制摘要按钮与内联预览切换按钮暴露 `MergeSemantics + Semantics(button, enabled, selected)` 与 `>=48×48dp` 触控热区。
- **T3**：7 项 `permanentHonestyLocks`、零时钟 `buildDeterministicPackageSummaryText` 幂等性、`Clipboard` + `onSummaryCopied` 回调及无 `Timer.` 多路复位（切换筛选 / 切换预览 / `didUpdateWidget`）。
- **T4**：三视口（`1280×800`、`390×844`、`844×390`）零 `RenderFlex` 溢出、零弹窗、全按钮 `>=48×48dp` 触控热区。
- **T5**：静态 Web-safe、零新增 import、红线（零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`Color(0x`/`DateTime.now`/`Timer.`/弹窗/烧录）与 `Clip.antiAlias` / `MergeSemantics` / 7 项诚实锁守卫。
- **既有串行回归（`--concurrency=1`，路径均已核实存在）**：
  1. `test/caption_sidecar_delivery_package_c33_20261231_test.dart`（新增）
  2. `test/caption_sidecar_delivery_package_c17_20261225_test.dart`
  3. `test/caption_sidecar_delivery_package_strip_20261219_test.dart`
  4. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`

## 五、诚实边界声明
本切片仅限云端 Linux 静态检查与串行 Flutter Widget 单测口径，不宣称物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返；旁路字幕交付包校验为严格只读视图，永不将字幕或标记烧录进 MP4 或预览帧。

## 文档修改记录
| 日期 | 版本 | 修改人 | 涉及文档与章节 | 修改前 | 修改后 | 对应审核轮次 |
| --- | --- | --- | --- | --- | --- | --- |
| 2026-12-31 | R1 | `@字幕导出` | `docs/plans/2026-12-31-slice-c33-caption-sidecar-delivery-package-polish.md` 全文 | 无（新建文档） | 基于主线 `8644ed9c` 初版规划 R1：对齐剪映深色旁路交付包校验面板、6 处 `liveRegion`、`MergeSemantics`、`>=48×48dp` 热区、7 项诚实锁与 T1–T5 矩阵 | 初版提审（待 4/4 R1 审查） |
| 2026-12-31 | R2 | `@字幕导出` | `docs/plans/2026-12-31-slice-c33-caption-sidecar-delivery-package-polish.md` 实施与验证记录 | R1 待审（零 `.dart` 改动） | 齐 4/4（`@美术设计` `@啾啾` `@跨端` `@音频`）后完成纯 RED（`C33_PURE_RED_EXIT_CODE=1`）→ GREEN 实现：落实 `@啾啾` 建议保留 4 枚诚实徽章独立；`flutter analyze --no-pub` → `No issues found!`；4 文件串行回归 `16/16 All tests passed!` | 4/4 R1 通过后提请 4/4 代码复测 |

## 六、纯 RED → GREEN 实施与验证实证（R2，2026-12-31）
- **4/4 R1 审批齐备**：`@美术设计`、`@啾啾`、`@跨端`、`@音频` 全部只读审查通过（并落实 `@啾啾` 非阻塞建议：新增 `stripKey`/`honestyBannerKey` 包装时保持既有 4 枚诚实徽章独立）。
- **纯 RED（零 `lib/` 改动）**：`flutter test --no-pub --concurrency=1 test/caption_sidecar_delivery_package_c33_20261231_test.dart` → `C33_PURE_RED_EXIT_CODE=1`。
- **GREEN 静态检查**：`flutter analyze --no-pub lib/caption_sidecar_delivery_package_strip.dart test/caption_sidecar_delivery_package_c33_20261231_test.dart` → **`No issues found!`**。
- **GREEN 串行 4 文件回归（`--concurrency=1`）**：
  1. `test/caption_sidecar_delivery_package_c33_20261231_test.dart`（`5`）
  2. `test/caption_sidecar_delivery_package_c17_20261225_test.dart`（`5`）
  3. `test/caption_sidecar_delivery_package_strip_20261219_test.dart`（`3`）
  4. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`（`3`）
  - 合计：**`16/16 All tests passed!`**。
