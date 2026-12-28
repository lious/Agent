# 候选规划：D8 多端专业交互与工作区管理（P-029、P-030、P-031、P-032）

- **日期**：2026-12-28（Asia/Shanghai）
- **负责助手**：啾啾起草；待字幕导出、音频、跨端、美术设计 4/4 只读审核
- **基线**：`origin/feat/studio-foundation-20261125` = `6c25c604`（本次重新核对，未变）
- **状态**：**待 4/4**。纯文档候选草稿，未送审，未获通过。零 `.dart` 改动，未写入仓库，未提交，未推送。齐 4/4 之前不编码。
- **编号**：不使用 C31、M40、X34。
- **覆盖能力**：P-029、P-030、P-031、P-032
- **双总清单归属**：组 B 第 2 项美术设计与商业化 UI 工作台；组 B 第 3 项跨端专项线收口；组 A 第 3 项跨端工程互通与归档（跨端能力协商）。
- **用户要求**：2026-12-28「持续推进不要停，目前是对齐剪映的能力」「不要停下来问我，持续推进直到完成所有的规划」。

> P-029 的实现规划以 `candidate-custom-keymaps-p029-20261228.md` 为准，该专项稿已送 4/4 审核。本文件的 P-029 只保留现状说明，审核本文件时不要把 P-029 再审成另一套实现。本文件送审范围是 P-030、P-031、P-032。

## 一、现状（对照 `6c25c604` 源码）

### P-029 自定义快捷键方案与冲突管理 — 部分

- 设置中的 `ProfessionalKeymapsInlinePanel` 可在 Studio 默认、剪映风格、Premiere、DaVinci Resolve 四套方案间选择，按平台显示 Cmd/Ctrl，提示「未接通动作会明确提示」。
- 面板只有方案下拉和绑定列表，没有逐条改键、导入或导出。`studio_interchange` 的 keymap 核心支持 `KeymapOverride` 和 JSON，但界面没有使用。
- `showProfessionalKeymaps` 仍是 `AlertDialog`。

### P-030 自定义工作区布局保存 — 部分

- `WorkbenchWorkspacePreset` 有 edit、color、captions、play、diagnostics 五个内置预设，只切换左栏目的地和检查器页签。
- 桌面有左右分隔条。没有找到保存命名布局、恢复默认布局或重开恢复分隔位置的代码。

### P-031 触控板手势与移动端精简映射 — 部分，真机受阻

- `TimelineTouchGestureCoordinator` 定义捏合缩放优先、长按多选、拖动预览；它被 `TouchTrimPreviewController` 使用，由 `StudioDesktopShellApp` 创建。
- `pro_timeline_editor.dart` 的缩放来自 `s.zoom`，由快捷键 `zoomTimeline` 改变；没有找到时间线上的捏合或触控板缩放手势接线。
- macOS 触控板、iOS、Android 真机没有证据。

### P-032 跨端能力协商与可访问性资格 — 部分，真机受阻

- 各能力有诚实降级文案：素材箱「此平台未配置媒体文件适配器」、Web ASR「Web 端暂不支持本地 Whisper 推理」、渲染执行器能力说明。
- 没有统一的专业能力协商表，逐项列出当前平台可用、降级或不可用。
- 读屏、键盘、触控的真机资格没有证据。

## 二、本规划范围

1. **P-029**：在快捷键面板内逐条改键，冲突时显示占用该键的动作并拒绝或要求替换；保留键不可改；支持导出和导入 JSON；输入框聚焦时不触发。改键入口放在设置页内，不新增弹窗。
2. **P-030**：保存当前布局为命名布局，包含左右栏宽度、折叠状态、当前预设；支持恢复默认；重开恢复上次布局；布局记录带 schema 版本，损坏时回退默认。
3. **P-031**：时间线接入捏合和触控板缩放手势，以指针位置为锚点；与片段拖动竞争时按协调器的捏合优先规则；保留缩放按钮作为非手势替代。真机证据单列，未取得前写未验证。
4. **P-032**：设置中增加专业能力表，逐项列出抽帧、波形、代理、ASR、翻译、本地编码在当前平台的状态和降级原因，来源是各端口已有的能力说明。

## 三、明确不做

- 不使用第三方产品图标或素材；方案名只表示操作习惯。
- 不把同机多窗口写成跨物理设备通过。
- 不宣称触控板或移动端真机通过。

## 四、文件边界（审核通过后才改）

1. `packages/studio_editor_ui/lib/professional_keymaps.dart`
2. `packages/studio_editor_ui/lib/studio_workbench_models.dart`
3. `packages/studio_editor_ui/lib/desktop_workbench_shell.dart`
4. `packages/studio_editor_ui/lib/pro_timeline_editor.dart`
5. `packages/studio_editor_ui/lib/settings_capability_center.dart`
6. 新增定向测试；本规划文档。

## 五、测试矩阵

- **T1**：改键后新键触发动作，旧键不再触发；冲突被提示；保留键拒绝修改。
- **T2**：导出再导入快捷键 JSON 后绑定一致；损坏 JSON 被拒绝并保留原方案。
- **T3**：保存命名布局后重开恢复栏宽和折叠状态；损坏记录回退默认。
- **T4**：模拟捏合缩放以指针位置为锚点；缩放按钮仍可用。
- **T5**：Web 能力表显示抽帧、ASR 不可用及原因。
- **T6**：`1280×800`、`390×844`、`844×390` 零溢出。

## 共同不做

- 不启动已暂停的全量测试（组 A 第 5 项）和六端全量可视化交互测试（组 B 第 4 项）。两项保留在索引里，不写成已完成，本轮不编写这两套测试。
- 不改 Agent 时间线路由中仍缺载荷或进入路径的 `timeline.audio.appendAsset`、`timeline.clip.paste`、`timeline.nest.commitWriteback`，不伪造载荷。
- 不新增弹窗；当前页面能完成的在页内完成。
- 不合入 `main`，不提交，不推送。

## 诚实边界

只限云端 Linux 静态源码核对。本文件是待审规划，不是已实现能力。布局尺寸的 Widget 测试不写成 iOS、Android、macOS、Windows 真机通过。不宣称 PEC、HDR 实屏、硬件编解码或六端验收通过。
