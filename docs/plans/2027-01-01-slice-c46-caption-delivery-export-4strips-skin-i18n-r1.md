# Slice C46 纯规划 R1：4 块字幕侧车交付/导出诊断条（Delivery Package / Delivery Manifest / Bundle Export / Export Readiness Gate）M47 动态皮肤 39 处静态色清零 + 5 语种 RTL

- **日期**：2027-01-01
- **负责助手**：`@字幕导出`
- **工作区 / 分支 / 基线**：`/workspace/studio-caption-c46-20270101` · `caption/c46-delivery-export-4strips-skin-i18n-20270101` · 基线 `df3e49c3`
- **关联主线目标**：完成字幕线 4 块核心侧车交付与导出门禁诊断条共 **39 处**静态 `EditingBayTokens` 颜色清零（直映 `EditingBayPalette.of(context)`）并同步接入 `WorkbenchLocaleScope` 5 语种（`zh-CN`/`en`/`ja`/`es`/`ar`）与阿拉伯语 RTL + 技术指标（SHA-256 / 格式代码 / 诚实锁定）LTR 护栏；绝不触碰已关闭的 `caption_source_range_crop_panel.dart`、共享 barrel、`CaptionStore` 或 MP4/预览烧录路径。

---

## 一、总清单保留（按 2026-12-18 与 2026-12-31 商业化要求逐项原样保留，只增不丢）

### 组 A（2026-12-18 五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试（按 2026-12-08 要求，暂停至其他功能与 UI 工作完成后统一恢复）

### 组 B（其余总清单）
1. 时间线预览与导出一致（PEC）
2. 美术设计与商业化 UI 工作台
3. 音频 / 字幕 / 跨端三条专项线收口
4. 六端全量可视化交互测试（按 2026-12-08 要求，暂停至其他功能工作完成后继续）

### 2026-12-31 新增两项商业化总清单
1. **全站多语言接入**：将 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）分切片接入核心界面，逐步消除硬编码文案。
2. **多皮肤动态令牌系统**：兼容既有 `EditingBayTokens`，接入 `EditingBayPalette.of(context)` 支持深色专业版 / 浅色版 / 高对比度 + 强调色预设。

---

## 二、方案对比与选型

| 维度 | 方案 A（推荐，单切片一次收口 4 块侧车交付/导出条皮肤 + 5 语种 RTL） | 方案 B（拆成皮肤与多语言两个切片） |
| --- | --- | --- |
| 改动范围 | 严格 7 文件：新增 `caption_delivery_export_strips_i18n.dart` + 修改 4 块条（共 39 处静态色）+ 新增 `c46` 测试 + 本规划文档 | 同一批 4 个文件连续两次大改、两次 4/4 审查与回归 |
| 冲突风险 | 零冲突：不碰 C45、A43/A44、M55、X45、PEC ②-a、组 A #4、共享 barrel、`workbench_editing_bay_theme.dart`、已关闭的 `caption_source_range_crop_panel.dart` | 同左，但多占一轮合入窗口 |
| 回归保障 | 一次验证 4 皮肤 × 4 强调色 × 5 语种 × RTL 叠加矩阵及全部既有条单测 | 叠加态延后闭环 |

**结论**：采用 **方案 A**。剩余 5 块字幕导入/往返/双语/ASR 诊断条（53 处静态色）留待下一独立切片 **C47** 收口，彻底完成字幕线全部活跃 UI 面板与诊断条 100% 动态皮肤 + 5 语种 RTL。

---

## 三、严格 7 文件清单与零冲突边界

1. `packages/studio_editor_ui/lib/caption_delivery_export_strips_i18n.dart`（新增）：5 语种（`zh-CN`/`en`/`ja`/`es`/`ar`）显示层字典，复用 `WorkbenchLocaleScope.maybeOf(context)`；无 Scope 时默认 `zh-CN` 100% 保持既有中文文案。
2. `packages/studio_editor_ui/lib/caption_sidecar_delivery_package_strip.dart`：清零全部 **9 处**静态 `EditingBayTokens` 颜色引用至 `EditingBayPalette.of(context)`，接入 5 语种与阿拉伯语 RTL + 技术指标 LTR 护栏（`c46-package-technical-ltr`）。
3. `packages/studio_editor_ui/lib/caption_sidecar_delivery_manifest_strip.dart`：清零全部 **10 处**静态颜色引用至 `EditingBayPalette.of(context)`，接入 5 语种与阿拉伯语 RTL + 技术指标 LTR 护栏（`c46-manifest-technical-ltr`）。
4. `packages/studio_editor_ui/lib/caption_sidecar_bundle_export_strip.dart`：清零全部 **11 处**静态颜色引用至 `EditingBayPalette.of(context)`，接入 5 语种与阿拉伯语 RTL + 技术指标 LTR 护栏（`c46-bundle-technical-ltr`）。
5. `packages/studio_editor_ui/lib/caption_export_readiness_gate_strip.dart`：清零全部 **9 处**静态颜色引用至 `EditingBayPalette.of(context)`，接入 5 语种与阿拉伯语 RTL + 技术指标 LTR 护栏（`c46-gate-technical-ltr`）。
6. `packages/studio_editor_ui/test/caption_delivery_export_4strips_skin_i18n_c46_20270101_test.dart`（新增，T1–T5 严格纯 RED → GREEN）：
   - **T1**：默认无 Scope 与 `zh-CN` 下 100% 保留既有中文文案、公开 Key 与 `permanentHonestyLocks`（零烧录 `styleEffectId: null`、不宣称任意 ASS 无损往返）。
   - **T2**：4 皮肤（`darkPro`/`lightStudio`/`highContrastDark`/`highContrastLight`）× 4 强调色（`iceBlue`/`emerald`/`amber`/`coral`）实渲颜色切换与浅色 AA（≥4.5:1）/ 高对比浅色 AAA（≥7.0:1）对比度验证。
   - **T3**：5 语种热切换覆盖全部 4 块诊断条，英文显示层零残留中文汉字。
   - **T4**：阿拉伯语 `ar` RTL × `lightStudio`/`highContrastLight` 在 `1440×900`、`1024×768`、`390×844` 三视口下零 `RenderFlex` 溢出、零弹窗、`>=48×48dp` 触控区，且 4 块技术指标 LTR 护栏强制 `TextDirection.ltr`。
   - **T5**：静态红线（零 `EditingBayTokens` 静态色残留、零 `Color(0x`、零 `dart:io`、零 `showDialog`、零 `DateTime.now`、零「`剪映式`」用户文案）与 5 语种完整性守卫。
7. `docs/plans/2027-01-01-slice-c46-caption-delivery-export-4strips-skin-i18n-r1.md`（本文件）。

- **硬红线**：不碰共享 barrel、`workbench_editing_bay_theme.dart`、`CaptionStore`、已关闭的 `caption_source_range_crop_panel.dart`、任何音频/跨端/美术/PEC 文件，零 MP4/预览烧录。

---

## 四、自审与回归计划

- [x] 纯规划 1 文件、零 `.dart` 改动，未齐 4/4 前绝不编码。
- [x] 4 份目标源码已核验零 `Color(0x`、零「`剪映式`」残留；既有测试在默认 `darkPro` 下零破坏。
- [x] 编码后严格执行纯 RED → GREEN，串行运行 `flutter analyze --no-pub`（6 文件）+ 全部关联既有测试与 `c46` 新测试（`--concurrency=1`）。
- [x] 诚实口径：限云端 Linux 静态检查与串行 Flutter Widget 测试口径，不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 五、修改记录

| 轮次 | 文档 | 章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- | --- |
| R1 | `docs/plans/2027-01-01-slice-c46-caption-delivery-export-4strips-skin-i18n-r1.md` | 全文（一至五节） | 无（基于 `df3e49c3` 新建 Slice C46 纯规划文档） | 明确 4 块侧车交付/导出条 39 处静态色清零 + 5 语种 RTL 方案、严格 7 文件边界、完整总清单保留、T1–T5 纯 RED → GREEN 计划与诚实口径，提请 4/4 独立只读审查 | 初稿送审 |

## 六、R2 实现与实跑验证记录（2027-01-01）

- **修改记录**：文档 `docs/plans/2027-01-01-slice-c46-caption-delivery-export-4strips-skin-i18n-r1.md` 第六节，改前：R1 纯规划待齐 4/4 后编码；改后：已获 `@啾啾` `@美术设计` `@跨端` `@音频` 4/4 审查放行，按严格纯 RED → GREEN TDD 完成严格 7 文件实现并通过全量 15 文件串行回归；对应审核意见：4/4 放行后代码实证补录要求。
- **纯 RED 实证**：未改动任何 `lib/` 前，仅新增 `test/caption_delivery_export_4strips_skin_i18n_c46_20270101_test.dart` 并实跑 → **`C46_PURE_RED_EXIT_CODE=1`**（`+1 -4`，T2/T3/T4/T5 真实运行期与静态色断言失败）。
- **GREEN 实现亮点**：
  - 新增 `caption_delivery_export_strips_i18n.dart`（5 语种 `zh-CN`/`en`/`ja`/`es`/`ar` 全量字典，含 `localizePreflightWarning` 显示层告警映射，并统一导出 `workbench_editing_bay_theme.dart` 使 `caption_sidecar_delivery_package_strip.dart` 维持既有 C33 7-import 守卫不破）；
  - 4 块诊断条一次性清零全部 **39/39 处**静态 `EditingBayTokens` 颜色引用（含 `statusInfo` 直映 `palette.statusInfo`），补齐 4 块技术指标 LTR 护栏（`c46-package-technical-ltr`、`c46-manifest-technical-ltr`、`c46-bundle-technical-ltr`、`c46-gate-technical-ltr`），并将 `CaptionExportReadinessGateStrip._buildSemanticBadge` 内部 `Row` 升级为 `Wrap` 消除阿拉伯语 RTL 在 `390×844` 窄视口的 `83px` 溢出；
  - 零 `Color(0x`、零「`剪映式`」用户文案、零弹窗、零时钟/定时器、零烧录（`sidecarOnlyNoBurnIn=true`、`burnInToMp4OrPreview=false`）。
- **静态分析与 15 文件严格串行回归（`--concurrency=1`）**：
  - `flutter analyze --no-pub` 6 文件 → **`No issues found!`**；
  - 15 份测试文件串行全回归（`c46` `5/5` + `c13` `5/5` + `c28` `5/5` + `gate_strip_20261218` `3/3` + `gate_strip_compact` `2/2` + `c14` `5/5` + `c29` `5/5` + `c16` `5/5` + `c32` `5/5` + `manifest_strip_20261218` `3/3` + `c17` `5/5` + `c33` `5/5` + `package_strip_20261219` `3/3` + `strip_editing_bay_tokens_conformance` `3/3` + `workbench/bundle_export_strip_20261218` `3/3`）→ **`62/62 All tests passed!`**。
- **诚实边界**：仅限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、付费接口、商店发行、六端全量完成、PEC 整体达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。
