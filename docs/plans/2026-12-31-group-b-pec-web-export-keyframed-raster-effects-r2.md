# 组 B #1（PEC）：Web 导出关键帧裁剪与基础调色逐帧对齐（R2）

- 分支：`feat/studio-foundation-20261125`
- 审计基线：`5b042dd8a0e714521378d301a44ee9ad1422b977`；`main`：`5b753f0df4f8fa6b2f4fc940017defd486822ab0`
- 状态：R2（已闭合跨端 R1 必改项 #1 与跨端/字幕导出全部非阻塞建议），待 4/4 复核；获 4/4 同意前不编码。不合入 `main`。
- R1 → R2 修订摘要：①（必改 #1，方案 B）保持纯 Dart 零改 C++/WASM，针对 `sm_export` 每段重建 `Input` 且无 seek 的 `O(N^2)` 解码成本，新增光栅关键帧拆段 Fail-Closed 上限（单段合并后子段 `<= 32`、全配方光栅拆分子段总数 `<= 64`），超限以 `WEB_EXPORT_RASTER_KEYFRAMES_DENSE_UNSUPPORTED` 诚实拒绝而非静默冻结首帧或卡死 WASM，并在 §3.6/§5 如实披露原生 `O(N^2)` 限制及 `4 MiB` `RECIPE_LIMIT`，将原生解码器复用 / `rasterEffectsFrames` 列为后续切片；②更正 §5 关于桌面端 `encodeS1ProgramFrameSequence` 的描述；③T7 回归补入 `group_b_caption_pec_20261228_test.dart`。

## §1 背景与现状审计

### 1.1 要关闭的静默 PEC 缺陷
Web 预览与 Web 导出对带关键帧的 `crop`、`colorBasic`（基础调色）生成不同的 `rasterEffects`，导出过程不报错，用户看到的预览与导出成片不一致。

- 预览：`apps/studio_web/lib/wasm_program_compositor.dart:75-215` 的 `wasmPreviewDocumentAt` 调用 `graph.sampleLayersAt(time)`，把 `point.rasterEffects`（:198）和 `secondary.rasterEffects`（:174-175）写入 `sm_preview` 配方。`timeline_graph.dart:305-329` 先把时间按序列帧率向下对齐到帧，再调用 `sample`；:342-369、:996-1030 用片段局部时间调用 `clipRasterEffects`。
- 导出：同文件 :401 调用 `graph.compileDissolves(byClip)`。`packages/studio_document/lib/timeline_graph.dart:474-503` 的 `node` 只取每个分段起点的 `p.rasterEffects`（:498），主片段和 `secondary` 都如此。分段边界仅来自片段与转场（:379-472），不包含光栅效果关键帧，因此整段冻结在首帧。
- `packages/studio_document/lib/effect_registry.dart:680-727`：`clipHasAnimatedRaster` 判断是否存在启用且带关键帧的 `crop` / `colorBasic`。`clipRasterEffects` 按片段局部时间求值；值为单位值时省略该效果，全部省略时返回 `null`；独立曲线交叉导致非法值时抛出原错误，不钳位、不交换。

### 1.2 `sm_export` 契约（`native/studio_media/src/studio_media.cpp`）
| 项目 | 实际契约 |
| --- | --- |
| 主分段 | :2130-2132 接受 `path`、`startFrame`、`frameCount`、`sourceStart`、`streamIndex`、`opacityQ16` / `opacityFramesQ16`、`transform2d` / `transformFrames`、`rasterEffects` 及转场字段。未知字段会被拒绝。 |
| 次片段 | :2142-2149 `secondary` 可带自己的 `path`、`sourceStart`、`streamIndex`、`rasterEffects`、透明度与变换。 |
| 光栅效果 | 每个分段及每个 `secondary` 只有一份静态 `rasterEffects`，没有逐帧数组。 |
| 转场 | 没有名为 `transition` 的字段。有 `secondary` 时恰好使用一种进度：`mixFramesQ16`，或 `lumaWipe`、`push`、`slide`、`wipe`、`dipToColor`、`irisWipe`、`clockWipe`、`zoom` 的 `progress` 数组（:2150-2211）。 |
| 转场进度 | **修正预设**：原生代码不会在每个分段内自动计算 0 → 1 的进度。`compileDissolves` 预先生成逐帧进度数组（`timeline_graph.dart:531-708`），原生按 `frame - startFrame` 读取（:2367-2376）。因此原生契约本身能表达转场子窗口；原样复制数组会因长度不符报错，在子分段内重新计算进度才会重启转场。本切片为控制范围，转场仍按 §3.5 保守处理。 |
| 源时间 | :2331-2345，静态图保持静止；视频按 `sourceStart` + `(frame - startFrame)` / 输出 fps 读取，转场次片段同理。`sourceStart` 是精确有理数 `Q`，不是取整后的微秒。 |
| 透明度与变换 | 文档中的关键帧是片段局部时间；编译时按 `time - clip.timelineRange.start` 展开为**分段局部**逐帧数组（`timeline_graph.dart:478-497`）。`opacityFramesQ16` 长度必须等于该分段 `frameCount`，且与 `opacityQ16` 互斥（:2136-2139）；`transformFrames` 在 :2213-2214 校验。原生读取索引均为分段内偏移（:2349、:2367、:2377-2379）。 |
| 上限 | 最多 10000 个分段，超出报 `SEGMENT_LIMIT`（:2122-2123）；单次最多 120000 帧（:2120）；重叠或越界报 `SEGMENT_OVERLAP_OR_RANGE`（:2216-2217）。 |

### 1.3 协作边界
`docs/plans/HANDOFF.md` 显示本账号负责组 B #1 PEC 预览与导出一致性；另一账号负责商业化 UI、快捷键与预览画布引导。现有活跃认领不涉及本次两个目标文件，无重叠。

## §2 范围与文件

仅涉及两个 Web 文件，桌面端不变：
1. `apps/studio_web/lib/wasm_program_compositor.dart`：在 `registerWasmEncodeS1Override` 中接入同文件私有辅助函数。
2. 新增 `apps/studio_web/test/group_b_pec_web_export_keyframed_raster_effects_20261231_test.dart`。

不改 `studio_document`、`studio_media`、原生 C++、SDK、桌面导出和音频。零 `pubspec.yaml` 改动、零新增 `dart:io`、零 `rgbaToYuv420:`、零 UI 改动、零既有测试修改，不向原生配方添加新字段。

## §3 详细设计

### 3.1 插入位置
1. 在 :401 `compileDissolves` 之后，记录每个原始分段的编译帧数（补长只可能影响唯一的一段）。
2. 保留 :401-443 的全部既有检查与补长逻辑。补长条件是 `segments.length == 1`，必须在拆分前执行，否则会改变补长行为。
3. 在 :443 之后、:446 监视器合成之前，用私有函数生成新分段列表。全部构建并校验成功后，以新的局部列表作为 :465-473 配方中的 `segments`，不原地依赖原列表可变性。失败时不调用 :455-456，不卸载或写出导出文件。
4. 若轨道上没有任何启用片段满足 `clipHasAnimatedRaster(json, clip)`，直接返回原分段。既有重定时、字幕、调色、遮罩、调节层、嵌套等守卫仍先执行。

### 3.2 逐帧采样
- 从固定导出快照读取序列帧率 `seq0['frameRate']` 的 `n`、`d`，构造公开的 `FrameRate(n, d)`，与 `timeline_graph.dart:133` 一致。按 `time.dart:84`，绝对交付帧 `G` 的时间为 `frameTime(BigInt.from(G))`。
- 对每个分段的每一帧调用与预览完全相同的 `graph.sampleLayersAt(t)`，不复制插值逻辑。
- 普通分段要求恰好一层非背景媒体层，且没有 `secondary`。原编译分段不携带 `clipId`，因此要求该普通分段内所有采样帧的 `clipId` 一致。若采样为空、多层、为背景或结构不一致，抛出 `StudioException('UNSUPPORTED_EDIT_TECHNIQUE', ...)`，消息写明帧号，不静默冻结。
- 效果求值本身抛出的异常直接向上传递，沿用预览错误码。

### 3.3 普通分段拆分与合并
令分段 `startFrame = S`、`frameCount = N`，`f ∈ [0, N)`。
1. 计算 `R[f]`，即该帧采样点的 `rasterEffects`。
2. 相等判定为递归字段相等：两者均为 `null`；或两者均为 Map，外层键集合相同，每个内层 Map 的键集合相同且对应数值完全相等。忽略键插入顺序，不使用容差；`null` 与非 null 不相等。
3. 将连续且值相等的帧合并为最大区间 `[a, b)`。`hold` 和平坦区间只输出最少分段；逐帧变化的 `linear` 斜坡每帧一个分段。可边采样边合并。
4. 若只有一个区间且其值等于原分段的 `rasterEffects`，原样保留该分段。若只有一个区间但值不同，复制原分段并只修正 `rasterEffects`。
5. 每个子分段复制原分段字段，设置 `startFrame = S + a`、`frameCount = b - a`；`R[a]` 非 null 时写入 `rasterEffects`，为 null 时删除该字段，不写显式 null。
6. 子分段首尾相接，完整覆盖原分段。不合并两个原本不同的分段。

### 3.4 源时间、透明度与变换对齐
- **源时间**：`a == 0` 时保留原 `sourceStart`；`a > 0` 时，用送入 `sm_export` 的输出帧率（:469）计算精确偏移：`Q.fromJson(seg['sourceStart']) + FrameRate(fpsNum, fpsDen).frameTime(BigInt.from(a))`，再写回 `toJson()`。原生按输出帧率推进源时间。全程使用有理数，每次都从原分段起点计算，不换算整数微秒、不累加相邻子段。片段源入点已包含在原 `sourceStart` 中。输出帧率等于序列帧率时，结果应等于预览采样的 `sourceTime`。
- Web 导出只接受原速线性映射（:350-359、:375-379），因此按 1 倍速偏移成立。静态图分支不读取该偏移。
- **时长**：子分段帧数之和等于原分段帧数，顶层配方 `frameCount`（`lastEnd`）不变。
- **透明度**：有 `opacityFramesQ16` 时切取新列表 `[a, b)`；只有 `opacityQ16` 或两者都没有时原样复制。切片保持数组形式，长度等于子段帧数，逐帧值完全不变。
- **变换**：有 `transformFrames` 时切取新列表 `[a, b)`；静态 `transform2d` 或无变换字段原样复制。
- 不得把原数组整体复制到子分段，否则原生会报 `OPACITY_SCHEDULE_RANGE` 或变换范围错误。
- **补长**：原单段在 :424-439 补长时，透明度与变换沿用最后一个值。对补长帧（原编译帧数及之后），光栅效果沿用最后一个原始帧的采样值，不再采样补长帧（时间 `>= duration` 时 `_requireTime` 会抛 `TIMELINE_TIME_OUT_OF_RANGE`）。补长帧照常参与合并。转场分段若涉及补长，同样只检查原始帧。
- 音频位于顶层配方，本处理不触碰。

### 3.5 转场分段
- 判定：分段含 `secondary`，或含 `mixFramesQ16`、`lumaWipe`、`push`、`slide`、`wipe`、`dipToColor`、`irisWipe`、`clockWipe`、`zoom` 中任一字段。
- 整个转场分段不拆分。逐帧采样 `point.rasterEffects` 和 `point.secondary.rasterEffects`。两侧都按各自片段的局部时间求值（:726-741），包括转场手柄区。
- 若主片段**或**次片段的采样值在窗口内发生变化，抛出 `StudioException('WEB_EXPORT_TRANSITION_RASTER_KEYFRAMES_UNSUPPORTED', ...)`，消息写明起始帧、结束帧以及发生变化的一侧。审计基线中没有这个错误码，为本切片新增。
- 若采样结果不是单层双侧转场，或同一分段内采样到的两侧 `clipId` 发生变化，沿用 `DISSOLVE_RECIPE_FIELDS` 拒绝。
- 若两侧各自在整个窗口内恒定（动画只发生在转场窗口外，或窗口内保持同一 `hold` 值），导出成功，保留全部转场进度字段。采样值与原分段相同则原样返回；若某侧恒定值不同于原分段冻结值，复制该分段及 `secondary`，仅写入对应侧的采样值，确保与预览一致。
- 不拆分转场是为了控制改动面。将来若支持转场内动画，可在独立规划中同步切取两侧源时间、透明度、变换和进度数组。转场前后的普通分段仍按 §3.3 拆分。

### 3.6 原生解码成本、拆段保护上限与配方限制（R2 必改 #1，方案 B）
- **原生 `sm_export` `O(N^2)` 解码成本披露**：`native/studio_media/src/studio_media.cpp:2272-2285` 在每个分段开始都会新建 `Input` 重新打开/探测文件并重建解码器（静态图 `:2293-2308` 也会重新归一化适配），且 `Input::at`（`:225-243`）无 seek、每段从第 0 帧顺序解码到目标帧；此外 `:2817-2825` 存在 4 MiB 的 `RECIPE_LIMIT`（约 ~8300 个单帧段时会先于 `SEGMENT_LIMIT` 触发）。因此纯 Dart 逐帧拆段对长/密集线性关键帧动画在单线程 WASM 下不可用。
- **纯 Dart 诚实 Fail-Closed 保护上限**：本切片严格保持纯 Dart、零改 C++/WASM。对发生动态光栅拆分的普通段（`runs.length > 1`）施加显式上限：
  - 单分段合并后的子段数上限：`const int _maxWebExportRasterSplitSubSegmentsPerSegment = 32;`
  - 全配方因动态光栅拆分产生的子段总数上限：`const int _maxWebExportRasterSplitTotalSubSegments = 64;`（仅累计 `runs.length > 1` 的被拆分段所产生的子段数，普通静态段不计入）
  - 任一上限超出时，在创建导出宿主之前抛出 `StudioException('WEB_EXPORT_RASTER_KEYFRAMES_DENSE_UNSUPPORTED', ...)`，消息说明已合并子段数与上限；不降采样、不近似合并、不回退冻结首帧、也不让 WASM 陷入 `O(N^2)` 卡死。
- 该上限可完整覆盖全部 `hold` 阶跃裁剪/调色切换（单段多达 32 段阶跃、全片 64 段）及短时 `linear` 渐变（<= 32 个变化帧）；更长/更密集的线性光栅动画将在后续 C++/WASM 原生切片（相邻同源连续子段复用 `Input` 解码器或原生支持 `rasterEffectsFrames`）中放开。
- 改写后的总分段数仍检查 `> 10000` 抛既有 `SEGMENT_LIMIT`。Dart 侧配方生成复杂度为 `O(总帧数)`，原生解码受上述子段上限保护。

## §4 Fail-Closed 与兼容性

| 场景 | 行为 |
| --- | --- |
| 无关键帧、静态效果、禁用效果；关键帧在该段恒定且与原值一致 | 原分段不变 |
| 普通段 `hold` / 短时 `linear` 变化（单段 `<= 32` 子段且全配方光栅拆分子段 `<= 64`） | 精确拆分并合并 |
| 普通段密集 `linear` 变化（单段 `> 32` 子段或全配方光栅拆分子段 `> 64`） | `WEB_EXPORT_RASTER_KEYFRAMES_DENSE_UNSUPPORTED`，不发布导出文件 |
| 转场任一侧光栅效果变化 | `WEB_EXPORT_TRANSITION_RASTER_KEYFRAMES_UNSUPPORTED`，不发布导出文件 |
| 转场两侧在窗口内恒定 | 成功，保留转场进度 |
| 效果求值非法（如裁剪边界交叉） | 透传原错误码 |
| 拆分后分段数 > 10000 | `SEGMENT_LIMIT` |
| 既有守卫：字幕烧录、多视频轨、嵌套、隐藏轨、变速、片段调色、遮罩、调节层、媒体缺失、时间线空洞 | 原错误码与触发顺序不变，包括 `CAPTION_BURN_WEB_EXPORT_UNSUPPORTED` |

## §5 诚实边界
本机没有 `studio_media.wasm`，也没有 `emcc`。验证只能通过 Chrome 假宿主逐帧比较 `sm_preview` 与 `sm_export` 的配方一致性，**不代表**真实 WASM 渲染像素达到 0-LSB 一致，也不代表真实 MP4 编码已验证。由于原生 `sm_export` 每段都会重建 `Input` 且无 seek（`O(N^2)` 解码）并受 4 MiB `RECIPE_LIMIT` 约束，本纯 Dart 切片对密集线性光栅动画（单段 `> 32` 或全片光栅拆分 `> 64` 子段）采取诚实 Fail-Closed（`WEB_EXPORT_RASTER_KEYFRAMES_DENSE_UNSUPPORTED`），长时密集线性动画待后续原生解码器复用 / `rasterEffectsFrames` 切片放开。桌面产品导出实际走逐帧 `encodeS1ProgramFrameSequence`（`studio_sdk.dart:6283-6287, 6386`；`compileDissolves` 仅在已停用分支 `:6425-6441`），本规划不触碰桌面导出。

## §6 测试计划
新增 Chrome 测试，参考现有 `apps/studio_web/test/group_b_pec_web_export_transition_segment_parity_20261231_test.dart` 与 `wasm_program_compositor_wiring_test.dart` 的假宿主构造方式，不修改这些既有文件。测试展开导出分段：对每个交付帧找到所属分段，按分段内偏移读取光栅效果、源时间、透明度和变换，再与同一时间调用 `wasmPreviewDocumentAt` 捕获的预览配方比较。

- **T1 基础兼容**：无效果、静态 `crop` / `colorBasic`、禁用效果、恒定关键帧，导出分段与预期原配方完全一致。
- **T2 hold 与 linear**：单独测试 `crop`、单独测试 `colorBasic`、两者叠加；覆盖单位值 → 非单位值 → 单位值（导出字段出现和消失）、关键帧之间的平坦平台、首个关键帧之前和末个关键帧之后。断言逐帧相等，且分段数等于采样值的连续区间数。
- **T3 时间对齐**：24 fps、30000/1001 fps；非零 `sourceRange.start`；前置一个片段使目标片段不从时间线 0 开始；叠加透明度和 `transform2d` 关键帧。逐帧比较源时间、透明度、变换，并断言数组长度等于子段 `frameCount`、分段连续无空洞。
- **T4 转场**：覆盖 dissolve、lumaWipe、push、slide、wipe、dipToColor、irisWipe、clockWipe、zoom。窗口内变化分别位于主片段、次片段、两侧，均断言新错误码且未调用 `exportProgram`。窗口外变化和窗口内恒定 `hold` 断言成功，转场进度数组不变，转场前后普通段仍逐帧对齐。
- **T5 补长与上限**：单片段补长到标尺长度时，先补长再拆分，总帧数和补长值正确；单段动态光栅拆分恰好 32 子段成功、33 子段报 `WEB_EXPORT_RASTER_KEYFRAMES_DENSE_UNSUPPORTED` 且未调用 `exportProgram`；多片段累计动态光栅拆分超过 64 子段同样报 `WEB_EXPORT_RASTER_KEYFRAMES_DENSE_UNSUPPORTED`；总分段超过 10000 段时报 `SEGMENT_LIMIT`。
- **T6 非法效果**：裁剪独立曲线交叉时透传原错误，不生成导出文件。
- **T7 回归**：在 Chrome 运行新测试及 `group_b_pec_web_export_transition_segment_parity_20261231_test.dart`、`wasm_program_compositor_wiring_test.dart`、`clip_retime_web_export_guard_20261231_test.dart`、`clip_adjustment_layer_web_export_guard_20261231_test.dart`、`native_transition_grade_motion_web_guard_20261231_test.dart`，并在仓库根目录运行 `apps/studio_web/test/group_b_caption_pec_20261228_test.dart`。对两个文件运行 `dart analyze`，检查 diff 仅含这两个文件。

## §7 实施与交付
1. 4/4 同意后，先 `git fetch` 检查 `feat/studio-foundation-20261125` 的最新提交和 `docs/plans/HANDOFF.md`；若目标文件已被并发修改，先合并并重新核对。
2. 按本规划编码并运行 §6 全部测试。
3. 验证通过后，仅推送到 `feat/studio-foundation-20261125`，推送前再次检查远端并合并并发提交，推送后逐字节核对远端文件。不合入 `main`。
4. 回滚方式：还原这两个 Web 文件即可，无数据格式迁移。
