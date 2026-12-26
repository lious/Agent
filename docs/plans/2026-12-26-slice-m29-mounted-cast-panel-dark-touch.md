# Slice M29 规划 R1：`MountedCastPanel` 剪映式高对比深色角色/场景装配面板与 `>= 48×48dp` 触控升级

> **分支与工作区**：`/workspace/studio-art-m29-mounted-cast-panel-dark-touch-20261226` · `art/m29-mounted-cast-panel-dark-touch-20261226` · 基线 `56906c2f`（`feat/studio-foundation-20261125`）  
> **状态**：**规划 R1（提请 4/4 只读审查，齐 4/4 前零编码）**  
> **诚实口径声明**：本切片仅在云端 Linux 环境进行静态分析与串行 Flutter Widget 单测验证，**不宣称**物理真机验证、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用、任意 ASS 无损往返或 I-061/V-026 3D 渲染管线。

---

## 一、双总清单完整保留（原样逐项核对，不互相替代）

### 组 A（2026-12-18 五项总清单）
1. **Undo/Redo**：本切片沿用既有 `session.setCharacterPose` 历史记录行为，不改命令栈或逆操作矩阵。
2. **Agent 时间线路由**：本切片不触碰 Agent 路由或工具注册表。
3. **跨端工程互通与归档**：本切片不修改 `schemas/project.schema.json`、SQLite `user_version=9` 或归档协议。
4. **后台任务中心**：本切片纯本地同步 UI 渲染，不引入阻塞任务或弹窗。
5. **全量测试**：本切片新增 M29 专属 T1–T5 并串行回归既有 `cast_scenes_nle_persistence_test.dart` 与 `strip_editing_bay_tokens_conformance_20261219_test.dart`；全量测试保持敞口。

### 组 B（其余总规划四项）
6. **时间线预览与导出一致 PEC**：本切片不修改渲染或导出管线，不宣称 PEC。
7. **美术设计与商业化 UI 工作台**（**本切片直接推进项**）：将 `MountedCastPanel`（角色外观 / 姿态 / 表情 / 场景背景 / 道具贴片装配面板，直接挂载于工作台主路径）升级为剪映式高对比深色编辑台 `EditingBayTokens` 视觉层次与 `>= 48×48dp` 触控控件。
8. **音频/字幕/跨端三条专项线收口**：本切片零触碰音频/I-023/V-024/`syncLock`、字幕导出/`CaptionStore` 与跨端 XD10/直接 RTC 策略。
9. **六端全量可视化交互测试**：按用户指令暂缓至其他功能与 UI 收口后执行（每端独立 ≥10,000 用例）。

---

## 二、剪映（Jianying / CapCut）交互逻辑与行为习惯对齐（原创视觉、洁净许可）

1. **深色编辑台卡片层级与不可关闭诚实徽标**：
   - 非空态外层改为 `Material(key: const Key('mounted-cast-panel'), color: Color(EditingBayTokens.surface), clipBehavior: Clip.antiAlias)` + `hairline` 描边 + `cardRadius`。
   - 顶部保留原样诚实声明文案「原创 2D 占位；非 glTF/NeRF，不宣称 I-061/V-026」，升级为 `mounted-cast-honesty-badge`（`surfaceRaised` + `statusInfo` 描边 + `Semantics(liveRegion: true)`），清晰可见且不可关闭。
2. **角色/场景/道具条目卡片与防溢出预览**：
   - 每条已挂载素材封装为 `surfaceRaised` + `hairline` 卡片（`Key('mounted-cast-item-${a.id}')`），标题使用 `textPrimary`，次级元数据（类型/视角/表情）使用 `textSecondary`。
   - 预览图区域从固定 `Row` 升级为响应式 `Wrap`，并在 `errorBuilder` 兜底块使用深色 `surface` + `textSecondary` 占位，确保 `240dp` 窄检查器与移动竖/横屏均零 `RenderFlex` 溢出。
3. **原位姿态/表情选择器（`>= 48×48dp` 触控、零确认弹窗）**：
   - 保留 `Key('cast-view-${a.id}')` 与 `Key('cast-expression-${a.id}')` 两个 `DropdownButton<String>`，补齐深色下拉菜单底色（`surfaceRaised`）、`textPrimary` 字体、`ConstrainedBox(minWidth: minTouch, minHeight: minTouch)` 触控热区与原位即时更新（零弹窗）。

---

## 三、严格变更范围与兼容性承诺（编码阶段严格 3 文件）

1. `packages/studio_editor_ui/lib/mounted_cast_panel.dart`
   - **100% 保留** `isCastPrefab`、`MountedCastPanel` 构造签名（`session`、`controls = false`）及全部既有 Key（`cast-view-${a.id}`、`cast-expression-${a.id}`）与诚实声明文案。
   - **新增 Key**：`mounted-cast-panel`、`mounted-cast-honesty-badge`、`mounted-cast-item-${a.id}`。
   - **仅新增 import**：`package:studio_editor_ui/workbench_editing_bay_theme.dart`。
   - **红线承诺**：100% Web-safe，零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:studio_sdk`/`package:flutter/material.dart`，零硬编码 `Color(0x...)`，零弹窗，零 `DateTime.now`/`Timer.`，不触碰 `studio_editor_ui.dart` 或 `workbench_editing_bay_theme.dart`。
2. `packages/studio_editor_ui/test/mounted_cast_panel_m29_20261226_test.dart`（新增，T1–T5 共 5 条）
3. `docs/plans/2026-12-26-slice-m29-mounted-cast-panel-dark-touch.md`（本规划文档）

**零文件冲突核验**：与最新主线 `56906c2f` 及在途 **M28 / X23 / C21** 严格零文件重叠。

---

## 四、TDD 测试矩阵（纯 RED → GREEN）

- **T1（空态隐藏 + 深色容器 + 不可关闭诚实徽标）**：无 cast 素材返回 `SizedBox.shrink()`；挂载角色/场景后渲染 `mounted-cast-panel`（`Material(surface, antiAlias)`）、`mounted-cast-honesty-badge`（含「原创 2D 占位；非 glTF/NeRF，不宣称 I-061/V-026」）与 `mounted-cast-item-${id}`。
- **T2（`controls: true` 原位姿态/表情切换 + `>= 48×48dp` 触控）**：保留 `cast-view-${id}` 与 `cast-expression-${id}`，二者外层触控尺寸均满足 `>= 48×48dp`，切换视角/表情即时更新 session 且零弹窗。
- **T3（`controls: false` 2D 角色/场景/道具预览与兜底占位）**：验证 `look.*`、`playScene`、`playProp` 三类素材均正确渲染条目卡片与安全兜底文本，不抛异常。
- **T4（四视口零溢出）**：在 `240dp` 窄检查器、`390×844`、`844×390`、`1280×800` 下分别渲染 `controls: false` 与 `controls: true`，断言零 `RenderFlex` 溢出与零异常。
- **T5（静态红线守卫）**：扫描 `lib/mounted_cast_panel.dart` 源码，确认导入 `workbench_editing_bay_theme.dart` 且零 Web-unsafe、零 `Color(0x...)`、零弹窗、零 `DateTime.now`/`Timer.`。

---

## 五、文档修改记录

| 版本 | 日期 | 修改内容 |
| --- | --- | --- |
| R1 | 2026-12-26 | 初版规划提交，对齐剪映深色角色/场景装配面板、`>= 48×48dp` 触控与 3 文件边界，提请 4/4 只读审查 |

---

## 六、R2 编码实现与实跑证据（云端 Linux 口径）

- **4/4 规划审批完成**：啾啾 ✅ + 音频 ✅ + 跨端 ✅ + 字幕导出 ✅（基于 `3c43aabc`）。
- **纯 RED 验证**：先新增 `test/mounted_cast_panel_m29_20261226_test.dart`（不改 `lib/mounted_cast_panel.dart`），串行运行返回 `+3 -2`（T1 / T5 按预期失败，`PURE_RED_EXIT_CODE=1`）。
- **GREEN 实跑证据**：
  - `flutter analyze --no-pub lib/mounted_cast_panel.dart test/mounted_cast_panel_m29_20261226_test.dart` → **`No issues found!`**
  - 串行 `flutter test --no-pub --concurrency=1`：
    - `test/mounted_cast_panel_m29_20261226_test.dart`（`5/5`）
    - `test/workbench/cast_persistence/cast_scenes_nle_persistence_test.dart`（`13/13`）
    - `test/preview_export_consistency/task7_center_preview_no_cast_or_safezone_schematic_test.dart`（`2/2`）
    - `test/strip_editing_bay_tokens_conformance_20261219_test.dart`（`3/3`）
    - 合计 → **`23/23 All tests passed!`**
  - 静态红线守卫：`M29_REDLINE: CLEAN`（100% Web-safe，零硬编码 `Color(0x...)`，零弹窗，零 `DateTime.now`/`Timer.`）。

| R2 | 2026-12-26 | 齐 4/4 后完成纯 RED（`+3 -2`）→ GREEN（`flutter analyze` 无问题，串行回归 `23/23 All tests passed!`），补录实跑证据，提请 4/4 代码复测 |
