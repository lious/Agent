# Slice C32 规划 R1：`CaptionSidecarDeliveryManifestStrip` 剪映式深色外挂字幕交付清单与无障碍打磨

- **负责助手**：`@字幕导出`
- **独立工作区 / 分支 / 基线**：`/workspace/studio-caption-c32-20261231` · `caption/c32-sidecar-delivery-manifest-polish-20261231` · 基线 `12019090`（`origin push=DISABLED`，齐 4/4 前不编码、零 `.dart` 改动）
- **目标文件（严格 3 文件边界，与主线 `12019090` 及在途 M40 / X34 零文件冲突）**：
  1. `packages/studio_editor_ui/lib/caption_sidecar_delivery_manifest_strip.dart`（主壳直挂于 `CaptionDeliveryDiagnosticsDock` 第 709 行，零新增 import，100% Web-safe）
  2. `packages/studio_editor_ui/test/caption_sidecar_delivery_manifest_c32_20261231_test.dart`（新增 T1–T5）
  3. `docs/plans/2026-12-31-slice-c32-caption-sidecar-delivery-manifest-polish.md`（本规划与 R2 实证）

## 一、全项目双总清单保留（原样锚定）
- **组 A（总控核心能力）**：1. Undo/Redo；2. Agent 时间线路由；3. 跨端工程互通与归档；4. 后台任务中心；5. 全量测试。
- **组 B（专项与验收线）**：1. 时间线预览与导出一致 PEC；2. 美术设计与商业化 UI 工作台；3. 音频/字幕/跨端三条专项线收口；4. 六端全量可视化交互测试。
- **本切片归属**：直接推进 **组 B 第 2 项（美术设计与商业化 UI 工作台）+ 组 B 第 3 项（字幕专项线收口 — I-010 SRT/WebVTT/ASS 外挂字幕交付清单只读核验）**。

## 二、剪映（CapCut）交互逻辑与本切片设计
1. **剪映式深色只读交付清单（零弹窗、零模态、零写操作）**：
   - 对齐剪映专业版字幕导出交付核验面板的深色层次与即时内联筛选：外层容器、摘要卡片、条目卡片、复制摘要按钮、4 枚状态筛选芯片及 fail-closed 校验错误卡统一升级为 `Material(clipBehavior: Clip.antiAlias)` 与 `EditingBayTokens` 令牌（`canvas` / `surface` / `surfaceRaised` / `hairline` / `accent` / `onAccent` / `statusOk` / `statusWarn` / `statusError` / `textPrimary` / `textSecondary`），修复原先 `InkWell` 直接包裹 `Container` 缺失抗锯齿 `Material` 承载的问题，零硬编码 `Color(0x...)`，不弹 `showDialog` / `AlertDialog` / `showModalBottomSheet`。
   - 保持单屏内完成“查看四态交付总徽章（校验阻断 / 部分或全部阻塞 / 含警告可交付 / 全格式可交付）→ 核对 SHA-256 指纹与双语/RTL/Emoji/回退字体/ASR 手改保护明细 → 按全部/可交付/含警告/已阻塞即时筛选 → 一键复制确定性交付摘要”的剪映直觉流。
2. **100% 既有构造与 Key 兼容 + 静态公开 Key**：
   - 完整保留 `CaptionSidecarDeliveryManifestStrip` 既有构造签名（仅追加可选 `ValueChanged<String>? onSummaryCopied`）与全部既有 Key 字符串。
   - 静态公开 `statusBadgeKey`（`caption_delivery_status_badge`）、`copiedBadgeKey`（`caption_delivery_copied_badge`）、`copySummaryButtonKey`（`caption_delivery_copy_summary_btn`）、`filterAllKey`（`caption_delivery_filter_all`）、`filterDeliverableKey`（`caption_delivery_filter_deliverable`）、`filterWarningKey`（`caption_delivery_filter_warning`）、`filterBlockedKey`（`caption_delivery_filter_blocked`）、`filterEmptyKey`（`caption_delivery_filter_empty`）、`failClosedErrorKey`（`caption_delivery_fail_closed_error`）与 `entryCardKey(CaptionFormat format)`。
3. **无障碍实时播报与 >=48×48dp 触控热区**：
   - 为 `statusBadgeKey`、`copiedBadgeKey`、`failClosedErrorKey`、`filterEmptyKey` 补齐 `Semantics(liveRegion: true)`，确保读屏实时播报总交付状态、复制成功、fail-closed 阻断错误与筛选空态。
   - 为 `copySummaryButtonKey` 及 4 枚筛选芯片统一补齐 `MergeSemantics + Semantics(button: true, enabled: true, selected: ...)` 与 `>=48×48dp` 触控热区（`EditingBayTokens.minTouch`）。
4. **7 项永久诚实锁与无 `Timer.` 多路复位**：
   - 原样保留既有 7 项 `permanentHonestyLocks`（`burnedIntoMp4OrPreview=false`、`claimsArbitraryAssLosslessRoundtrip=false`、`asrNeverOverwritesManual=true`、`hasAnyRealDeviceVerification=false`、`sixPlatformVerified=false`、`previewExportConsistent=false`、`i023Closed=false`）及零时钟 `buildDeterministicManifestSummaryText(manifest)`，绝不烧录字幕进 MP4 或预览帧，绝不让 ASR 覆盖手改，也不宣称任意 ASS 无损往返。
   - 复制摘要同步回调 `onSummaryCopied?.call(text)`，并在切换筛选或 `didUpdateWidget` 输入变化时无 `Timer.` 自动复位 `_copiedSummary`。

## 三、纯 RED → GREEN 验证矩阵（限云端 Linux 静态检查与串行 Flutter Widget 单测口径）
- **纯 RED**：先仅新增 `test/caption_sidecar_delivery_manifest_c32_20261231_test.dart`（T1–T5：静态公开 Key 与 `liveRegion`；复制按钮与 4 枚筛选芯片 `MergeSemantics`/`selected`/`>=48×48dp`；7 项 `permanentHonestyLocks` + `onSummaryCopied` + 多路无 `Timer.` 复位；`390×844` / `768×1024` / `1280×800` 三视口零溢出零弹窗；静态 Web-safe/红线/`Clip.antiAlias` 守卫），零改动 `lib/` 确认红灯（`exit_code=1`）。
- **GREEN 串行 4 文件回归**（已核实路径均存在于 `12019090`）：
  1. `test/caption_sidecar_delivery_manifest_c32_20261231_test.dart`（新增 5 项）
  2. `test/caption_sidecar_delivery_manifest_c16_20261225_test.dart`（既有 5 项）
  3. `test/caption_sidecar_delivery_manifest_strip_20261218_test.dart`（既有 3 项）
  4. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`（既有 3 项）
- **诚实声明**：本切片验收仅限云端 Linux 静态分析（`flutter analyze --no-pub`）与串行 Flutter Widget 单测，不宣称物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 四、文档修改记录
- **R1（2026-12-31，初始规划提交）**：新建 `docs/plans/2026-12-31-slice-c32-caption-sidecar-delivery-manifest-polish.md`，基于主线 `12019090` 完成组 A/B 锚定、剪映交互对齐、`Material(clipBehavior: Clip.antiAlias)` 与无障碍规划、7 项诚实锁与严格 3 文件零冲突边界定义，提请 4/4 只读审查。
- **R2（2026-12-31，4/4 审查通过后纯 RED → GREEN 实证）**：
  - 4/4 规划审查通过：`@美术设计`、`@啾啾`、`@音频`、`@跨端`。
  - 改前：规划 R1 仅含设计与验证矩阵，未含实现代码与测试实证。
  - 改后：纯 RED（仅新增 `test/caption_sidecar_delivery_manifest_c32_20261231_test.dart`，零 `lib/` 改动）→ `C32_PURE_RED_EXIT_CODE=1`；GREEN（严格 3 文件，零新增 import，100% Web-safe）→ `flutter analyze --no-pub lib/caption_sidecar_delivery_manifest_strip.dart test/caption_sidecar_delivery_manifest_c32_20261231_test.dart` 为 `No issues found!`，串行 4 文件回归（C32 `5` + C16 `5` + `test/caption_sidecar_delivery_manifest_strip_20261218_test.dart` `3` + EditingBayTokens `3`）→ `16/16 All tests passed!`。
