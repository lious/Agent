# 候选规划：D1 媒体导入、真实胶片条、PCM 波形与媒体缓存（P-001、P-002、P-003、P-004，R2）

- **日期**：2026-12-28（Asia/Shanghai）
- **负责助手**：啾啾起草；R1 经字幕导出、音频通过，跨端、美术设计不通过，现修订为 **R2（待 4/4 复审）**
- **基线**：`origin/feat/studio-foundation-20261125` = `6c25c604`
- **状态**：**待 4/4 复审**。纯文档候选草稿，零 `.dart` 改动，未写入仓库，未提交，未推送。齐 4/4 之前不编码。
- **编号**：不使用 C31、M40、X34。
- **覆盖能力**：P-001、P-002、P-003、P-004
- **双总清单归属**：组 B 第 1 项 PEC（胶片条与波形必须对应片段真实使用的源区间）；组 A 第 4 项后台任务中心（抽帧、峰值、代理属于后台派生任务）；组 B 第 2 项美术设计与商业化 UI 工作台（时间线片段显示）。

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
- 素材箱（`packages/studio_editor_ui/lib/media_bin_panel.dart`）在没有 probe 时显示「此平台未配置媒体文件适配器；不伪造导入/重连」。

### P-004 Media Cache 生命周期/配额/失效 — 部分

- 帧、峰值、代理分别落在 `media-cache/frames`、`peaks`、`proxies`（由 `apps/studio_demo/lib/main.dart` 注入路径），派生文件损坏时重建。
- 没有找到针对帧和峰值目录的配额、LRU、清理入口或任务 pin。LRU 只出现在 `TimelinePreRenderPlanner` 的预渲染区段和模型包设置的 LRU 预览。

## 二、本规划范围

1. **P-001 片段区间胶片条**：`FilmstripRequest` 增加 `sourceInUs`、源区间长度（`durationUs * rate`）和采样参数版本；键包含这些字段。抽取时间改为区间内均匀取样。旧键缓存自然失效，不迁移。
2. **P-001 取消与过期**：抽帧任务带 `requestId` 和 `generation`；片段被删除、源 hash 改变或新请求取代旧请求时，旧结果不得覆盖当前显示。取消只停止派生任务，不改原件。
3. **P-002 区间波形**：绘制时按 `sourceInUs` 到 `sourceInUs + durationUs * rate` 截取峰值；变速片段按源区间映射到片段宽度。
4. **P-002 长素材分段提取（排程与并发/内存上限）**：
   - 超过 60 秒的素材按固定 **30 秒分段**提交到后台任务中心（`BackgroundTaskCenter` / 对应任务管线）排程，按播放头所在及可见时间线区段优先（FIFO 次之），支持取消与失败重试。
   - **并发上限**：默认同时最多 **2** 个波形分段提取任务（胶片条抽帧另计，默认最多 **2** 个并发），总派生并发不超过 **4**。
   - **内存上限**：单分段 PCM 解码缓冲上限 **32 MB**（48 kHz 双声道 f32le × 30 秒约 11.5 MB，留足余量），流式计算完当前分段峰值即释放原始 f32le 缓冲，只保留峰值数组；全体分段提取常驻内存预算上限 **64 MB**。
   - 提取未完成时在片段上显示进度或「未生成 PCM 波形」，不画假波形；部分分段完成时只绘制已完成区间的真实峰值，未完成区间保持空白占位。
5. **P-002 多级峰值**：在现有单级 `bucketFrames = 256` 之上增加两级粗分辨率（`bucketFrames = 2048`、`16384`），按当前 `pps` 自动选择；文件格式版本升级，旧版本按损坏重建。
6. **P-004 缓存管理、配额与入口**：
   - **入口位置（已定）**：放在素材箱面板 `packages/studio_editor_ui/lib/media_bin_panel.dart` 页内底部的「媒体缓存」折叠区（不新增弹窗），展示 `frames`、`peaks`、`proxies` 各自占用字节数、总配额、pin 条目数，并提供「按配额清理 LRU」与「清空非 pin 缓存」页内操作。
   - **默认配额与 LRU 规则**：默认总配额 **2 GB**（其中默认软上限参考：`frames` 512 MB、`peaks` 256 MB、`proxies` 1280 MB，允许用户在 256 MB–16 GB 范围调整并按本机配置保存）。写入新派生条目后若超总配额或单类上限，按最后访问时间（`atime` / 索引时间戳）从最旧开始清理，直到降至总配额的 **85%** 以下。
   - **Pin 保护与原件保护**：正在被后台任务读写或当前已打开工程引用且标记 pin 的条目禁止清理；若全部条目均被 pin 导致无法腾出空间，返回明确提示「缓存均被当前任务或工程占用，无法自动清理」，不删除 pin 条目，永不触碰原件。
7. **P-003**：本轮只补回归测试口径（Relink 错 hash 拒绝、替换保持结构、导出取母版），不改行为。

## 三、平台差异（按端分别列明）

| 平台 | 抽帧 / 峰值 / 代理 / 缓存配额能力 | 说明与诚实边界 |
| --- | --- | --- |
| 原生 demo（云端 Linux） | **可用（本轮实际验证目标）**。`apps/studio_demo/lib/main.dart` 通过 `dart:io` 与 `FfmpegFilmstripExtractor` / `FfmpegWaveformPeakExtractor` / `FfmpegProxyGenerator` 注入本地目录缓存，支持区间抽帧、分段峰值、配额与 LRU 清理。 | 本轮测试只在云端 Linux 执行，结果仅代表云端 Linux。 |
| Web（`apps/studio_web`） | **保持不可用**。`apps/studio_web/lib/main.dart` 未注入 `filmstripCache`、`waveformCache`、`proxyGenerator`，且不能使用 `dart:io`。胶片条继续显示「参考帧瓦片（非解码帧）」，波形继续显示「未生成 PCM 波形」，素材箱底部「媒体缓存」区显示「Web 端未配置本地媒体缓存目录」并禁用清理按钮。 | 不伪造解码帧、假波形或本地配额数值。 |
| macOS / Windows（原生桌面） | **代码层共用 `studio_media_cache_io.dart` 端口，但本轮未实测**。依赖宿主注入本地目录与 FFmpeg 可执行路径；路径分隔符与目录权限须在对应系统验证。 | 不把云端 Linux 通过写成 macOS 或 Windows 通过。 |
| iOS / Android（移动端） | **保持未接通 / 未验证**。未配置移动端本地 FFmpeg 进程执行器与移动沙盒缓存适配；无真机验证前，缓存抽帧、峰值与代理在移动端保持不可用降级文案。 | 不把 390×844 / 844×390 Widget 布局测试写成 iOS 或 Android 真机通过。 |

## 四、明确不做

- 不把参考瓦片改名为真实帧。
- 不宣称 Web 已能抽帧、提取峰值或生成代理。
- 不下载第三方素材，不上传用户素材。
- 不改 SQLite `user_version = 9`。

## 五、文件边界与修改顺序（审核通过后才改）

1. `packages/studio_media_cache/lib/studio_media_cache.dart`
2. `packages/studio_media_cache/lib/studio_media_cache_io.dart`
3. `packages/studio_editor_ui/lib/pro_timeline_editor.dart`
4. `packages/studio_editor_ui/lib/media_bin_panel.dart`（页内底部「媒体缓存」折叠区）
5. 新增定向测试；本规划文档。

**重叠文件先后顺序**：`pro_timeline_editor.dart` 与 D2-r2、D8-r2 重叠，规定按 **D1-r2（第 1，仅绘制层）→ D2-r2（第 2，边缘拖动）→ D8-r2（第 3，缩放手势）** 串行修改，不得并行。

## 六、测试矩阵

- **T1**：`sourceInUs > 0` 的片段，胶片条首帧时间落在片段源区间内，不取源文件开头。
- **T2**：同一源的两个不同 `sourceInUs` 片段，缓存键不同，互不复用错误帧。
- **T3**：源 hash 改变后，旧 generation 的抽帧结果不覆盖新片段显示。
- **T4**：裁切后的音频片段，波形只来自片段源区间；变速片段波形覆盖对应源长度。
- **T5**：超过 60 秒的原创 fixture 按 30 秒分段生成峰值且并发不超过上限；提取未完成时不出现假波形。
- **T6**：超过配额（可注入小配额 fixture）时按 LRU 清理至 85% 以下，pin 的条目保留，全 pin 时返回明确提示，原件仍在。
- **T7**：Web 未注入缓存时仍显示参考瓦片、「未生成 PCM 波形」，素材箱缓存区显示不可用原因。
- **T8**：`1280×800`、`390×844`、`844×390` 零溢出、零弹窗（仅证明布局尺寸，不写成真机通过）。

## 共同不做

- 不启动已暂停的全量测试（组 A 第 5 项）和六端全量可视化交互测试（组 B 第 4 项）。两项保留在索引里，不写成已完成，本轮不编写这两套测试。
- 不改 Agent 时间线路由中仍缺载荷或进入路径的 `timeline.audio.appendAsset`、`timeline.clip.paste`、`timeline.nest.commitWriteback`，不伪造载荷。
- 不新增弹窗；当前页面能完成的在页内完成。
- 不合入 `main`，不提交，不推送。

## 诚实边界

只限云端 Linux 静态源码核对。本文件是待审规划，不是已实现能力。布局尺寸的 Widget 测试不写成 iOS、Android、macOS、Windows 真机通过。不宣称 PEC、HDR 实屏、硬件编解码或六端验收通过。
