# pro_timeline_test 既有过期断言修复规划 R1（对齐 t506u 中央节目预览）

> 状态：纯文档规划 R1，待四方 4/4 审阅；未进入编码。
> 基线：feat/studio-foundation-20261125 @ bae526a9
> 分支：jiujiu/ui-pro-timeline-test-fix-plan-20261219（独立克隆，push=DISABLED）
> 作者：啾啾 · 2026-12-19（UTC+8）

## 1. 目标

修复 packages/studio_editor_ui/test/workbench/pro_timeline/pro_timeline_test.dart 中一条**既有过期测试**：
hub start uses current-draft LUT transition caption and keyframe previews（:221–266，失败断言在 :255）。
只把测试断言对齐到用户 t506u 已定下的产品行为，**不改任何生产代码**，**不把预制示意图放回中央预览**。

## 2. 根因与代码证据（均在 bae526a9 上核对）

| 事实 | 证据 |
| --- | --- |
| 用户 t506u 要求中央节目预览去掉 appliedPrefabs 示意图 | 提交 c5010d38（2026-12-10）fix(studio): center program preview drops appliedPrefabs schematic (t506u)，从中央 _Preview 删除 DefaultWorkbenchLivePreview(session: session)（controls 默认 false，即示意图）；随后 29affa23（2026-12-10）又移除中央 MountedCastPanel |
| 中央预览现状 | packages/studio_editor_ui/lib/desktop_workbench_shell.dart:881–886 只挂 ProgramCompositorMonitor；:887–890 注释写明中央节目预览只显示节目合成监视器、无 appliedPrefabs 示意图、侧栏 controls:true 实例保留 |
| 侧栏控件保留 | desktop_workbench_shell.dart:1151–1154：DefaultWorkbenchLivePreview(session: session, controls: true)（旁边 :1155 为侧栏 MountedCastPanel(controls: true)） |
| 示意图画布只由 controls:false 分支绘制 | packages/studio_editor_ui/lib/default_workbench_live_preview.dart:16 默认 controls = false；:73–112 为 controls 分支（:79 default-lut-strength 滑杆、:83–91 每个通道一个 KeyframeCurveMiniGraph）；:114–158 为示意图分支，其中 :132 LiveFilterPreviewCanvas、:140 LiveTransitionPreviewCanvas、:153 LiveCaptionOverlay |
| 过期测试 | pro_timeline_test.dart 最后一次改动为 8915f73b（2026-12-03），早于 c5010d38；:255–257 仍断言 LiveFilterPreviewCanvas / LiveTransitionPreviewCanvas / LiveCaptionOverlay 各 findsOneWidget；:258–263 断言 KeyframeCurveMiniGraph 共 3 个、marks == s.keyframes、default-lut-strength 存在 |
| 新行为已有专项保护 | packages/studio_editor_ui/test/preview_export_consistency/task7_center_preview_no_prefab_schematic_test.dart（由 c5010d38 新增）：:83–96 断言中央预览列内 controls:false 的 DefaultWorkbenchLivePreview 为空；:98–107 断言侧栏 controls:true 实例仍存在 |
| 非冻结测试 | 仓库 ADR 所述冻结测试指 foundation_app_test.dart 与 Increment 2.22 / 3.82 / 4.30 套件（如 docs/adr/0375-packable-prefab-asset-library.md:76–77）；pro_timeline_test.dart 不属于其中 |

### 基线实测（云端 Linux，Flutter 3.50.1，widget test）

- flutter test --no-pub test/workbench/pro_timeline/pro_timeline_test.dart → **16 通过 / 1 失败**（共 17 条用例：15 处 test/testWidgets 声明，其中 :91 的 for 循环展开为 2 条）。此前盘点中写的「15/16」计数有误，以本次 expanded 输出逐条清点为准。
  失败：:255 Expected: exactly one matching candidate / Actual: _TypeWidgetFinder:<Found 0 widgets with type "LiveFilterPreviewCanvas": []>。
- flutter test --no-pub test/preview_export_consistency/task7_center_preview_no_prefab_schematic_test.dart → **1/1 All tests passed!**
- 临时探针（复刻该用例的 pump 与 prefab 操作，跑完已删除，未入库）实测：appliedPrefabs=3，DefaultWorkbenchLivePreview 仅 1 个且 controls=true，LiveFilterPreviewCanvas=0、LiveTransitionPreviewCanvas=0、LiveCaptionOverlay=0，KeyframeCurveMiniGraph=3 且首个 marks == s.keyframes，default-lut-strength=1，ProgramCompositorMonitor=1，无异常。
  即：**只有 :255–257 三条示意图画布断言过期，:258–263 的侧栏关键帧/LUT 控件断言仍然成立。**

## 3. 方案

### 方案 A（推荐）：只更新这一条过期测试

**文件**：仅修改 packages/studio_editor_ui/test/workbench/pro_timeline/pro_timeline_test.dart 的 :255–257。

把

~~~dart
      expect(find.byType(LiveFilterPreviewCanvas), findsOneWidget);
      expect(find.byType(LiveTransitionPreviewCanvas), findsOneWidget);
      expect(find.byType(LiveCaptionOverlay), findsOneWidget);
~~~

改为

~~~dart
      // User t506u (c5010d38): the center program preview no longer stacks
      // the appliedPrefabs LUT/transition/caption schematic.
      expect(find.byType(LiveFilterPreviewCanvas), findsNothing);
      expect(find.byType(LiveTransitionPreviewCanvas), findsNothing);
      expect(find.byType(LiveCaptionOverlay), findsNothing);
      expect(
        find.byType(DefaultWorkbenchLivePreview),
        findsOneWidget,
        reason: 'Only the sidebar controls:true instance remains.',
      );
      expect(
        tester
            .widget<DefaultWorkbenchLivePreview>(
              find.byType(DefaultWorkbenchLivePreview),
            )
            .controls,
        isTrue,
      );
      expect(find.byType(ProgramCompositorMonitor), findsOneWidget);
~~~

并补充 import 'package:studio_editor_ui/program_compositor_monitor.dart';（该类型未被测试现有 import 导出）。

保留不变：:258–263（KeyframeCurveMiniGraph 3 个、marks == s.keyframes、default-lut-strength）、:264 takeException()、用例名与其余 16 条用例。

约束：
- 零改动 packages/studio_editor_ui/lib/ 及其他生产代码；
- 不把 DefaultWorkbenchLivePreview(controls: false) 或 MountedCastPanel 放回中央预览；
- 不改 task7_center_preview_no_prefab_schematic_test.dart；
- 不删除用例、不 skip，不降低断言强度（由「示意图存在」改为「示意图不存在 + 仅侧栏控件实例 + 中央监视器存在」）。

### 方案 B（否决）：恢复中央示意图

把 DefaultWorkbenchLivePreview(session: session) 加回中央 _Preview。否决理由：违背用户 t506u 决定，会使 task7_center_preview_no_prefab_schematic_test.dart 失败，属于用回退产品行为迁就过期测试。

## 4. TDD 与验证计划（编码阶段，4/4 同意本规划后执行）

1. **红灯记录**：在编码基线上先跑 pro_timeline_test.dart，记录 16/17、:255 失败原文。
2. **修改测试**：按方案 A 只改该文件。
3. **绿灯验证**（packages/studio_editor_ui 下）：
   - flutter test --no-pub test/workbench/pro_timeline/pro_timeline_test.dart → 期望 **17/17 All tests passed!**（已在本规划阶段以临时代码演练方案 A：17/17 All tests passed!，dart analyze No issues found!，演练后已还原测试文件，未入库）
   - flutter test --no-pub test/preview_export_consistency/task7_center_preview_no_prefab_schematic_test.dart → 期望 **1/1 All tests passed!**
   - dart analyze test/workbench/pro_timeline/pro_timeline_test.dart → 期望 No issues found!
4. **边界核对**：git diff --stat 只含该测试文件（及 R2 实证文档）；git diff --name-only 中 packages/studio_editor_ui/lib/ 命中为 0。
5. 本地提交，送四方 4/4 复测，同意后由啾啾核验合入 feat/studio-foundation-20261125 并推送。

## 5. 边界与诚实口径

- 结论仅限**云端 Linux 本机 Flutter widget test**，不代表真机、Web、付费接口或商店发行验收。
- 本修复不改变预览与导出一致性状态，previewExportConsistent 整体仍为 false。
- 不触碰音频 SetAudioTrackState / syncLock、字幕导出、跨端/RTC、native/、schema v9、LICENSE.core、docs/implementation/ 与冻结测试。
- 本 R1 提交仅含本文件：NON_DOC_HITS=0，DOCS_IMPL_HITS=0，未推送。

## 6. 修改记录

| 日期 | 版本 | 内容 |
| --- | --- | --- |
| 2026-12-19 | R1 | 首版：根因与行号证据、方案 A/B、TDD 验证计划、边界口径 |

## R2 TDD 编码实证（云端 Linux 本机口径，基线 `86cdf9ae`）

- **RED**：应用方案 A 前直接运行 `flutter test --no-pub test/workbench/pro_timeline/pro_timeline_test.dart` → `RED_EXIT=1`（`16 passed / 1 failed`，唯一失败为 `:255` 期待 `LiveFilterPreviewCanvas`）。
- **GREEN**：按方案 A 仅修改 `pro_timeline_test.dart`（补充 `program_compositor_monitor.dart` import，将 `:255–257` 改为 `findsNothing` 并断言 `ProgramCompositorMonitor` 与 `DefaultWorkbenchLivePreview(controls: true)` 各 1 个；零生产代码改动）：
  - `dart analyze test/workbench/pro_timeline/pro_timeline_test.dart` → `No issues found!`；
  - `flutter test --no-pub test/workbench/pro_timeline/pro_timeline_test.dart` → **`17/17 All tests passed!`**；
  - `flutter test --no-pub test/preview_export_consistency/task7_center_preview_no_prefab_schematic_test.dart` → **`1/1 All tests passed!`**。
- **边界**：`BOUNDARY_CLEAN_0_HITS`、`DOCS_IMPL_0_HITS`、零生产代码改动、零冻结测试改动；仅限云端 Linux Flutter 组件单测口径。
