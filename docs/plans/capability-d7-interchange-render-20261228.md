# 候选规划：D7 工程互通、渲染队列与预渲染缓存（P-025、P-026、P-027、P-028）

- **日期**：2026-12-28（Asia/Shanghai）
- **负责助手**：啾啾起草；待字幕导出、音频、跨端、美术设计 4/4 只读审核
- **基线**：`origin/feat/studio-foundation-20261125` = `6c25c604`（本次重新核对，未变）
- **状态**：**待 4/4**。纯文档候选草稿，未送审，未获通过。零 `.dart` 改动，未写入仓库，未提交，未推送。齐 4/4 之前不编码。
- **编号**：不使用 C31、M40、X34。
- **覆盖能力**：P-025、P-026、P-027、P-028
- **双总清单归属**：组 A 第 3 项跨端工程互通与归档；组 A 第 4 项后台任务中心（渲染队列与预渲染是后台任务）；组 B 第 3 项跨端专项线收口；组 B 第 1 项 PEC（导出须来自节目合成器）。
- **用户要求**：2026-12-28「持续推进不要停，目前是对齐剪映的能力」「不要停下来问我，持续推进直到完成所有的规划」。

## 一、现状（对照 `6c25c604` 源码）

### P-025 Render Queue 批量导出与预设 — 部分

- 渲染队列已挂在导出侧栏，支持入队、开始、暂停、恢复、取消、重试；分辨率、帧率、采样率、CRF 可选。
- `apps/studio_demo/lib/main.dart` 注入 `FfmpegRenderExecutor`；Web 注入自己的执行器，不支持本地编码时任务失败并显示能力说明。
- 视频任务在节目合成器没有 native CPU 帧源时失败：「节目合成器未接 native CPU 合成（真实媒体）。不以 trim/concat 或缓存冒充节目帧。」
- `queue` 是内存中的 `RenderQueueManager()`；没有找到队列任务写入草稿或重开恢复的代码。
- 底层改动后，`staleExportJobIds` 标记过期导出，可一键重新入队。

### P-026 Smart Render Cache — 部分

- `SmartRenderCache` 在导出时查询；注释写明只有 ffmpeg 回退路径填充，节目合成器绑定时或纯音频任务跳过该缓存。
- `syncPreRenderSegmentsFromTimeline` 按片段建立预渲染区段，指纹内容含片段字段、`previewStrength` 和 prefab 列表，没有包含 professional 调色、动效、字幕配置。
- `runDirtyPreRenders` 在执行器不可用、没有演示源路径或输出目录为空时，把脏区直接标为 valid，`cacheUri` 为空时写 `mem://<id>`，大小为 0 时写 2048。这会把没有生成的预渲染显示为已缓存。
- 区段为空时调用 `seedDemoPreRenderSegments()`。

### P-027 OTIO / FCPXML / EDL — 部分

- 「工程互通」右侧栏支持 OTIO / FCPXML / EDL，导出结果显示为可选中文本，导入靠「粘贴工程文本」，没有文件保存或打开。
- 可「往返预览」和「应用导入（可撤销）」。提示「未映射能力可能损失」。
- Phase 12 往返审计用 `RoundtripStressRunner` 生成 24 个片段的合成压力数据，不是当前工程。

### P-028 硬件编解码与队列崩溃恢复 — 部分，设备资格受阻

- `FfmpegRenderExecutor` 选择 `libx264` 软件编码；没有找到硬件编码接线。
- Phase 11「硬件编解码探测」文案写「Linux 目录演示探测」，只生成编码器规划。
- Phase 13 崩溃恢复 `runCrashRecoveryPlan` 使用写死的 `snap-ok`、`snap-1`、截断条目演示日志，不是当前工程的自动保存日志，也不恢复渲染队列。

## 二、本规划范围

1. **P-025 队列持久化**：队列任务、状态、固定参数和输出路径写入工程旁的队列记录；重开后未完成任务显示为「中断」，由用户决定重试，不自动重复发布已完成输出。
2. **P-026 诚实状态**：预渲染执行器不可用或缺少源时，脏区保持 stale 或 failed，并显示原因；删除 `mem://` 和固定 2048 的标记。空区段不填充演示区段，显示空态。
3. **P-026 指纹**：预渲染区段指纹加入影响画面的 professional 配置和序列 fileLut；这些改变后对应区段变脏。
4. **P-027 文件互通**：在桌面端增加页内保存导出文件和选择导入文件的入口，经宿主注入的文件端口；Web 端保持文本方式并说明。导入前显示损失报告。
5. **P-028**：硬件编码保持未启用，界面显示软件编码。崩溃恢复面板改为读取当前工程的真实自动保存记录；没有记录时显示空态。队列恢复并入第 1 项。

## 三、明确不做

- 不宣称硬件编解码、驱动或设备资格。
- 不宣称与外部商业软件无损互通。
- 不默认上传或使用云渲染。

## 四、文件边界（审核通过后才改）

1. `packages/studio_editor_ui/lib/professional_workbench_controller.dart`
2. `packages/studio_editor_ui/lib/workbench_session.dart`
3. `packages/studio_editor_ui/lib/export_rail_taskbar.dart`
4. `packages/studio_editor_ui/lib/proxy_prerender_workbench_bar.dart`
5. `packages/studio_editor_ui/lib/phase6_workbench_panels.dart`（Phase 11、12、13 区域）
6. 新增定向测试；本规划文档。

## 五、测试矩阵

- **T1**：入队后重开工程，任务显示为中断，可重试；已完成任务不重复发布。
- **T2**：预渲染执行器不可用时，脏区不变为 valid，不出现 `mem://`。
- **T3**：修改片段调色或序列 fileLut 后，对应预渲染区段变脏。
- **T4**：桌面导出互通文件后可重新导入，损失报告列出未映射项。
- **T5**：崩溃恢复面板不出现 `snap-ok` 演示记录。
- **T6**：硬件编码显示未启用，输出编码器为软件编码。

## 共同不做

- 不启动已暂停的全量测试（组 A 第 5 项）和六端全量可视化交互测试（组 B 第 4 项）。两项保留在索引里，不写成已完成，本轮不编写这两套测试。
- 不改 Agent 时间线路由中仍缺载荷或进入路径的 `timeline.audio.appendAsset`、`timeline.clip.paste`、`timeline.nest.commitWriteback`，不伪造载荷。
- 不新增弹窗；当前页面能完成的在页内完成。
- 不合入 `main`，不提交，不推送。

## 诚实边界

只限云端 Linux 静态源码核对。本文件是待审规划，不是已实现能力。布局尺寸的 Widget 测试不写成 iOS、Android、macOS、Windows 真机通过。不宣称 PEC、HDR 实屏、硬件编解码或六端验收通过。
