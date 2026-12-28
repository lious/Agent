# 候选规划：组 A 剩余项核对（Undo/Redo、Agent 时间线路由、跨端工程互通与归档、后台任务中心、全量测试）

- **日期**：2026-12-28（Asia/Shanghai）
- **负责助手**：啾啾起草；待字幕导出、音频、跨端、美术设计 4/4 只读审核
- **基线**：`origin/feat/studio-foundation-20261125` = `6c25c604`（本次重新核对，未变）
- **状态**：**待 4/4**。纯文档候选草稿，未送审，未获通过。零 `.dart` 改动，未写入仓库，未提交，未推送。齐 4/4 之前不编码。
- **编号**：不使用 C31、M40、X34。
- **覆盖能力**：组 A 五项的当前状态与可规划部分；不替代各能力域草稿
- **双总清单归属**：组 A 第 1–5 项全部列出。
- **用户要求**：2026-12-28「持续推进不要停，目前是对齐剪映的能力」「不要停下来问我，持续推进直到完成所有的规划」。

## 一、逐项现状

### 组 A 第 1 项 Undo/Redo — 部分

- `docs/plans/2026-12-27-slice-u12-transport-undo-redo-polish.md` 写明 U12 只打磨顶栏撤销/重做入口，不改历史栈语义，「不宣称 Undo/Redo 全部完成」。
- 专业编辑经 `commitProfessional` 写入会话快照，撤销恢复包括 `professional` 字段。
- 本轮发现的新问题：部分 Phase 面板把演示规划结果也写入 `commitProfessional`（例如多机位演示同步、复合片段演示打包、崩溃恢复演示），这些会进入撤销历史，但没有改变时间线。后续接线真实数据时应一并处理，避免演示记录污染历史。

### 组 A 第 2 项 Agent 时间线路由 — 部分，3 项受载荷或进入路径阻塞

- 对照 `packages/studio_agent/lib/timeline_a3_capabilities.dart` 注册的 52 个 `timeline.*` 能力，`agent_approval_diff_card.dart` 中没有出现的有 4 个：`timeline.audio.appendAsset`、`timeline.clip.paste`、`timeline.nest.commitWriteback`、`timeline.caption.explicitSourceCrop`。
- U12 文档写明 AG20 之后仍余 11 项未接入，其中 3 项只读查询、4 项豁免/硬件/代理边界、已关闭项 `timeline.caption.explicitSourceCrop`，以及仍缺载荷或进入路径的上述 3 项。
- 文档核心已有 `PasteClips`、`AppendAudioAsset`、`CommitNestedWriteback` 操作，但默认工作台没有片段剪贴板粘贴入口；时间线菜单「复制」调用 `duplicateSelected`。
- `timeline.clip.paste` 的 `payload` 和 `timeline.audio.appendAsset` 的 `asset` 在 schema 中是空属性对象，载荷结构未定义。`timeline.nest.commitWriteback` 需要 `entryPath`，默认工作台只能只读进入嵌套。

### 组 A 第 3 项跨端工程互通与归档 — 部分

- 已有 `streaming_archive_panel.dart`、交接向导、`offline_media_relink_panel.dart`。X33 是流式归档面板打磨。
- 工程互通导出是文本显示，导入是粘贴文本（见 D7 草稿 P-027）。

### 组 A 第 4 项后台任务中心 — 部分

- 已有 `background_task_center_panel.dart`、`background_task_pipeline_panel.dart`，B5、B6 为打磨切片。
- 本轮发现：长素材波形超过 60 秒直接失败，没有进入后台分段任务；预渲染在不可用时本地标记为已缓存（见 D1、D7 草稿）。

### 组 A 第 5 项 全量测试 — 暂停

- 按用户 2026-12-08 要求暂停，等功能与 UI 收口后再启动。本轮不编写、不执行，不写成已完成。

## 二、可诚实规划的部分

1. **Agent 粘贴载荷合同（只写合同，不接线）**：定义 `timeline.clip.paste` 载荷至少包含片段列表、源轨道、目标时间、目标轨道映射、碰撞策略；定义缺失字段的拒绝码。载荷来源必须是应用内剪贴板记录，不读取系统剪贴板内容冒充。接线要等合同审核通过，并且默认工作台先有剪贴板记录。
2. **Agent 追加音频素材载荷合同（只写合同）**：定义 `asset` 至少包含 assetId、sourceHash、时长、采样率、声道、权利标识；素材箱中不存在或 hash 不符时拒绝。
3. **Agent 嵌套写回**：依赖 D2 草稿中的嵌套编辑进入路径栈。进入路径不存在前不接线。
4. **Undo/Redo**：演示规划写入历史的问题列入 D2、D7 草稿的审核点。

## 三、不能规划为可实现的部分

- 三项 Agent 能力的实际接线：缺载荷定义或进入路径，本轮只写合同草案。
- 已关闭项 `timeline.caption.explicitSourceCrop`：保持关闭。
- 全量测试：暂停。

## 四、文件边界（审核通过后才改）

本规划不指定代码文件。合同通过后，接线文件预计为 `packages/studio_editor_ui/lib/agent_approval_diff_card.dart`，须另行送审。

## 共同不做

- 不启动已暂停的全量测试（组 A 第 5 项）和六端全量可视化交互测试（组 B 第 4 项）。两项保留在索引里，不写成已完成，本轮不编写这两套测试。
- 不改 Agent 时间线路由中仍缺载荷或进入路径的 `timeline.audio.appendAsset`、`timeline.clip.paste`、`timeline.nest.commitWriteback`，不伪造载荷。
- 不新增弹窗；当前页面能完成的在页内完成。
- 不合入 `main`，不提交，不推送。

## 诚实边界

只限云端 Linux 静态源码核对。本文件是待审规划，不是已实现能力。布局尺寸的 Widget 测试不写成 iOS、Android、macOS、Windows 真机通过。不宣称 PEC、HDR 实屏、硬件编解码或六端验收通过。
