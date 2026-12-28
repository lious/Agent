# 候选规划：D1 媒体导入、真实胶片条、PCM 波形与媒体缓存（P-001、P-002、P-003、P-004）

- **日期**：2026-12-28（Asia/Shanghai）
- **负责助手**：啾啾起草；待字幕导出、音频、跨端、美术设计 4/4 只读审核
- **基线**：`origin/feat/studio-foundation-20261125` = `6c25c604`（本次重新核对，未变）
- **状态**：**待 4/4**。纯文档候选草稿，未送审，未获通过。零 `.dart` 改动，未写入仓库，未提交，未推送。齐 4/4 之前不编码。
- **编号**：不使用 C31、M40、X34。
- **覆盖能力**：P-001、P-002、P-003、P-004
- **双总清单归属**：组 B 第 1 项 PEC（胶片条与波形必须对应片段真实使用的源区间）；组 A 第 4 项后台任务中心（抽帧、峰值、代理属于后台派生任务）；组 B 第 2 项美术设计与商业化 UI 工作台（时间线片段显示）。
- **用户要求**：2026-12-28「持续推进不要停，目前是对齐剪映的能力」「不要停下来问我，持续推进直到完成所有的规划」。

## 一、现状（对照 `6c25c604` 源码）

### P-001 用户视频真实抽帧 Filmstrip — 部分

- `packages/studio_editor_ui/lib/pro_timeline_editor.dart` 在有缓存帧时显示 `real-filmstrip-<id>` 并标「真实抽取帧」，否则画 `FilmstripPainter` 参考瓦片并标「参考帧瓦片（非解码帧）」。
- 请求帧数 `(c.durationUs / 1e6 * pps / 64).ceil().clamp(1, 64)`，随缩放变化，上限 64。
- `packages/studio_media_cache/lib/studio_media_cache_io.dart` 的 `FfmpegFilmstripExtractor` 把第 i 帧取在 `source.durationUs * i / frameCount`，即**整个源文件**均匀取样。片段的 `sourceInUs` 和 `rate` 没有进入请求，也没有进入 `FilmstripRequest.key`（键只含 assetId、sourceHash、durationUs、frameCount、thumbWidth）。裁切过的片段会显示它没有用到的源区间的帧。
- 键不含旋转、色彩参数和解码器版本。
- 抽帧循环没有取消或 generation 检查；时间线用 `_loads` 缓存 Future，超过 128 条整体清空。
- 只有 `apps/studio_demo/lib/main.dart` 注入 `filmstripCache`；`apps/studio_web/lib/main.dart` 没有注入，Web 只显示参考瓦片。

### P-002 真实 PCM 提取、峰值金字塔与缓存 — 部分

- `FfmpegWaveformPeakExtractor` 解码首条音轨为 f32le，超过 60 秒直接抛 `PCM_EXTRACTION_LIMIT`，并加 `-t 60`。长素材没有波形。
- `WaveformPeaks` 只有一个 `bucketFrames = 256` 分辨率，没有多级峰值金字塔。
- `pro_timeline_editor.dart` 把整段源的峰值全部画进片段宽度，没有按 `sourceInUs`、`durationUs * rate` 截取。裁切或变速后波形不对应片段实际区间。
- 无峰值时显示「未生成 PCM 波形」，不伪造。

### P-003 Proxy 创建/切换与离线 Relink — 部分（接近具备）

- `OfflineRelinkService.relink` 校验 hash、类型、时长，不一致抛 `RELINK_IDENTITY_MISMATCH`；候选排序把同 hash 放前面。
- `WorkbenchSession.replaceMedia` 保留素材箱 id 和片段结构，类型不符或替换后变短会拒绝。
- `ProxyPlaybackSwitchController.resolvePathForExport` 始终返回母版；`workbench_session.dart` 的 `exportMasterPath` 调用它。
- 素材箱在没有 probe 时显示「此平台未配置媒体文件适配器；不伪造导入/重连」。
- 剩余：代理生成依赖桌面 FFmpeg，Web 无代理编码；Relink 是路径输入，不是原生文件选择器。这些是平台边界，不是本轮新缺口。

### P-004 Media Cache 生命周期/配额/失效 — 部分

- 帧、峰值、代理分别落在 `media-cache/frames`、`peaks`、`proxies`，派生文件损坏时重建。
- 没有找到针对帧和峰值目录的配额、LRU、清理入口或任务 pin。LRU 只出现在 `TimelinePreRenderPlanner` 的预渲染区段和模型包设置的 LRU 预览。
- 源内容变化后旧键文件不会被主动回收。

## 二、本规划范围

1. **P-001 片段区间胶片条**：`FilmstripRequest` 增加 `sourceInUs`、源区间长度（`durationUs * rate`）和采样参数版本；键包含这些字段。抽取时间改为区间内均匀取样。旧键缓存自然失效，不迁移。
2. **P-001 取消与过期**：抽帧任务带 requestId 和 generation；片段被删除、源 hash 改变或新请求取代旧请求时，旧结果不得覆盖当前显示。取消只停止派生任务，不改原件。
3. **P-002 区间波形**：绘制时按 `sourceInUs` 到 `sourceInUs + durationUs * rate` 截取峰值；变速片段按源区间映射到片段宽度。
4. **P-002 长素材**：超过 60 秒的素材改为分段后台提取并拼接峰值，受并发和内存上限约束；未完成时显示进度或「未生成 PCM 波形」，不画假波形。分段方案需要后台任务中心排程，送审时与组 A 第 4 项核对。
5. **P-002 多级峰值**：在现有单级峰值之上增加至少两级粗分辨率，按缩放选择；文件格式版本升级，旧版本按损坏重建。
6. **P-004 缓存管理**：为帧、峰值、代理目录增加用量统计、配额和 LRU 清理；正在被任务使用的条目 pin，不删除；提供页内清理入口，原件永不删除。
7. **P-003**：本轮只补回归测试口径（Relink 错 hash 拒绝、替换保持结构、导出取母版），不改行为。

## 三、明确不做

- 不把参考瓦片改名为真实帧。
- 不宣称 Web 已能抽帧或生成代理。
- 不下载第三方素材，不上传用户素材。
- 不改 SQLite `user_version = 9`。

## 四、文件边界（审核通过后才改）

1. `packages/studio_media_cache/lib/studio_media_cache.dart`
2. `packages/studio_media_cache/lib/studio_media_cache_io.dart`
3. `packages/studio_editor_ui/lib/pro_timeline_editor.dart`
4. 缓存管理入口所在面板（送审时确定，优先素材箱页内区域）
5. 新增定向测试；本规划文档。

## 五、测试矩阵

- **T1**：`sourceInUs > 0` 的片段，胶片条首帧时间落在片段源区间内，不取源文件开头。
- **T2**：同一源的两个不同 `sourceInUs` 片段，缓存键不同，互不复用错误帧。
- **T3**：源 hash 改变后，旧 generation 的抽帧结果不覆盖新片段显示。
- **T4**：裁切后的音频片段，波形只来自片段源区间；变速片段波形覆盖对应源长度。
- **T5**：超过 60 秒的原创 fixture 能生成分段峰值；提取未完成时不出现假波形。
- **T6**：超过配额时按 LRU 清理，pin 的条目保留，原件仍在。
- **T7**：Web 未注入缓存时仍显示参考瓦片和「未生成 PCM 波形」。
- **T8**：`1280×800`、`390×844`、`844×390` 零溢出、零弹窗。

## 共同不做

- 不启动已暂停的全量测试（组 A 第 5 项）和六端全量可视化交互测试（组 B 第 4 项）。两项保留在索引里，不写成已完成，本轮不编写这两套测试。
- 不改 Agent 时间线路由中仍缺载荷或进入路径的 `timeline.audio.appendAsset`、`timeline.clip.paste`、`timeline.nest.commitWriteback`，不伪造载荷。
- 不新增弹窗；当前页面能完成的在页内完成。
- 不合入 `main`，不提交，不推送。

## 诚实边界

只限云端 Linux 静态源码核对。本文件是待审规划，不是已实现能力。布局尺寸的 Widget 测试不写成 iOS、Android、macOS、Windows 真机通过。不宣称 PEC、HDR 实屏、硬件编解码或六端验收通过。
