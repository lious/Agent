# Slice C38 规划 R1：`CaptionBatchDiagnosticsPanel` 播放头新增字幕、删除当前字幕与一键消除时间重叠

> **工作流声明**：本稿仅为 `规划设计 → 审核优化 → 编码 → 测试` 的纯规划 R1（零 `.dart` 改动），须经 `Studio开发` 群 4/4 独立只读审查通过后，方可在独立工作区按纯 RED → GREEN 编码。仅限云端 Linux 静态检查与串行 Flutter Widget 单测口径，不宣称物理真机验收、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 1. 分工防撞车与总清单完整保留
- **基线与防撞车**：基于 `origin/feat/studio-foundation-20261125` @ `99cb5ff2` 核对 `docs/plans/HANDOFF.md`。本切片严格 3 文件边界，仅计划改动既有 `packages/studio_editor_ui/lib/caption_batch_diagnostics_panel.dart`，与另一账号的组 B #1 PEC 轨道、`@啾啾` 组 A #1 滑块合并（`studio_workbench_inspector.dart`）、`@音频` A36（`audio_envelope_loudness_strip.dart`）、`@美术设计` M47（多皮肤动态令牌）及 `@跨端` X38（`compute_live_failover_runner.dart`）零文件冲突。
- **组 A（2026-12-18 五项，完整保留）**：
  1. Undo/Redo（历史面板与局部撤销路由已合入，检视器 6 滑块拖动合并推进中）
  2. Agent 时间线路由（标记编辑已合入，后续持续补齐）
  3. 跨端工程互通与归档（未使用素材排除与递归重连已合入）
  4. 后台任务中心（多效果依赖与级联重跑已合入）
  5. 全量测试（按 2026-12-08 指示继续暂停）
- **组 B（其余总清单，完整保留）**：
  1. 时间线预览与导出一致（PEC，另一账号负责）
  2. 美术设计与商业化 UI 工作台（M46 已合入，M47 推进中）
  3. 音频 / 字幕 / 跨端三条专项线收口（本切片归属字幕专项线 I-010 兼组 B #2）
  4. 六端全量可视化交互测试（按 2026-12-08 指示继续暂停）
- **商业化新增两项（2026-12-31，完整保留，不顶掉任何旧项）**：
  1. 全站多语言接入（`packages/studio_i18n_a11y` 分切片接入核心界面，逐步消除硬编码文案）
  2. 多皮肤动态令牌系统（兼容 `EditingBayTokens`，支持深色专业版 / 浅色版 / 高对比度 + 强调色预设）

## 2. 真实功能缺口与核心设计
当前 `CaptionBatchDiagnosticsPanel` 已支持筛选/搜索、单条手改、批量查找替换、整轨时码偏移、拆分与合并（C2/C20/C36/C37），但仍缺三项高频闭环能力：
1. **在播放头新增字幕（`planInsertCueAtPlayhead` + `insertCueButtonKey`）**：
   - 在当前 `session.playheadUs`（精确有理数 `doc.Q.of(playheadUs, 1000000)`，`< 0` 时钳制至 `0`）插入 2 秒默认时长的新字幕（默认文本 `'新字幕'`，可立即在编辑框中修改），确定性生成不冲突 ID（`cap-1`, `cap-2`, ... 跳过已有 ID），按 `range.start` 升序插入列表，自动写入 `manualFields: {'text', 'timing'}` 防 ASR 覆盖，并保持 `'absolute'` 锚点；即使当前工程为 0 条字幕（空状态卡片）也可直接新增。
2. **删除当前字幕（`planDeleteSelectedCue` + `deleteCueButtonKey`）**：
   - 移除当前选中字幕条目；无选中条目时 fail-closed 返回页内提示、不改文档、不入撤销栈；删除后自动将选中焦点切至相邻条目（若删空则回到空态卡片）。
3. **一键消除时间重叠（`planResolveCaptionOverlaps` + `resolveOverlapsButtonKey`）**：
   - 对按 `range.start` 排序的相邻重叠对（`prev.range.end > next.range.start`），用精确有理数 `doc.Q` 将前一条的 `duration` 裁剪为 `next.range.start - prev.range.start`，使其精确贴合下一条起点（零浮点误差）；
   - **安全 fail-closed 边界**：若存在起点完全相同（`next.range.start <= prev.range.start`）导致裁剪后时长 `<= 0` 的重叠对，拒绝静默丢弃或截断，整批 fail-closed 返回页内错误提示并标明冲突条目 ID，零文档改动、零撤销入栈；
   - 被裁剪条目自动写入 `'timing'` 至 `manualFields` 保护不被 ASR 覆盖；若该条目为 `'clipLocal'`/`'source'` 锚点且 `anchorRange` 有效，同步按比例裁剪 `anchorRange` 并在无法保持正时长时安全回退 `'absolute'`；若当前无重叠则返回页内提示不写撤销栈。
4. **单步可逆、红线与面向用户文案**：
   - 三项操作均经单次 `SetCaptions(automatic: false)` 落盘，天然支持单步 `Undo`/`Redo` 与锁定字幕轨 `FIELD_LOCKED` fail-closed，操作后自动复位 `copiedBadgeKey`；
   - 界面文案面向用户（「字幕条目与重叠修复：」「在播放头新增」「删除当前」「消除重叠」），绝不出现内部代号或竞品名称；
   - 零新增 import、100% Web-safe、零弹窗、`EditingBayTokens`、`MergeSemantics`、`>=48×48dp` 热区、严格零烧录（`styleEffectId == null`），新增按钮置于 Section 3 旁挂导出预览下方（空态卡片内提供新增按钮）以保证既有 C2/C20/C36/C37 布局与测试零回归。

## 3. 严格 3 文件边界与测试计划（T1–T6）
1. `packages/studio_editor_ui/lib/caption_batch_diagnostics_panel.dart`
2. `packages/studio_editor_ui/test/caption_batch_crud_overlap_fix_c38_20261231_test.dart`
   - **T1**：空工程与非空工程下在播放头新增字幕（精确 `Q` 起点、确定性不冲突 ID、按时间排序、`manualFields` 保护、单步 Undo/Redo）。
   - **T2**：删除当前字幕（相邻焦点切换、删空回空态、单步 Undo/Redo、锁定轨 `FIELD_LOCKED` fail-closed）。
   - **T3**：一键消除时间重叠（精确 `Q` 贴合裁剪、`diagnoseCaptionOverlaps` 归零、`'timing'` 写入 `manualFields`、锚点同步裁剪、同起点重叠 fail-closed 不丢条目不入撤销栈、无重叠不入撤销栈、单步 Undo/Redo）。
   - **T4**：三视口（`1280×800`、`390×844`、`844×390`）零溢出、`MergeSemantics`、`button/enabled` 语义、`>=48×48dp` 热区、零弹窗、面向用户文案检查。
   - **T5**：诚实锁、零烧录守卫完整保留，`copiedBadgeKey` 在新增/删除/消除重叠后自动复位。
   - **T6**：静态 Web-safe 与红线守卫扫描。
3. `docs/plans/2026-12-31-slice-c38-caption-insert-delete-and-overlap-fix-r1.md`

## 4. 文档修改记录
| 日期 | 轮次 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
|---|---|---|---|---|---|
| 2026-12-31 | R1 | 本文档全文 | 无（新建） | 基于 `99cb5ff2` 核对 `HANDOFF.md` 新建 Slice C38 纯规划 R1（播放头新增字幕、删除当前字幕、一键无损消除时间重叠，完整保留组 A/B 及两项商业化总清单） | 初版送审（待 4/4 独立只读审查） |
| 2026-12-31 | R2 | 本文档第 2/4 节 + 3 文件实现 | 纯规划 R1（`305b49bf`，零 `.dart` 改动） | 经 4/4 放行后完成纯 RED → GREEN 编码：新增 `planInsertCueAtPlayhead`（补齐播放头落入已有字幕区间的 fail-closed 页内拦截及紧邻后续字幕的间隙时长自动钳制以契合 `CaptionStore` 零重叠准入）、`planDeleteSelectedCue`、`planResolveCaptionOverlaps`（支持 `diagnosticCuesOverride ?? cues` 重叠修复写入 `CaptionStore`），以及空态/非空态按钮与 T1–T6 测试；云端 Linux 实证：`C38_PURE_RED_EXIT_CODE=1`，`flutter analyze --no-pub` 2 文件 `No issues found!`，串行 6 文件回归（C38 `6` + C37 `6` + C36 `6` + C2 `7` + C20 `5` + EditingBayTokens `3`）`33/33 All tests passed!` | 4/4 规划放行后完成实现，提交 R2 代码待 4/4 独立只读复测 |
