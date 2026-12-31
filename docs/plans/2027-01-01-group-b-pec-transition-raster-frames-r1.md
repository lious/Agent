# 组 B #1（PEC ③-b）：Web 导出转场窗口内主/次轨 `rasterEffectsFrames` 逐帧光栅动画对齐实现规划（R1）

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 在宿主宣告 `linearRasterKeyframesV1 == true` 时，让 Web 导出在转场窗口（叠化 `mixFramesQ16` 与 `lumaWipe` / `push` / `slide` / `wipe` / `dipToColor` / `irisWipe` / `clockWipe` / `zoom` 全部 9 类）内，把主轨（outgoing / primary）与次轨（incoming / secondary）各自随时间变化的 `crop` / `colorBasic` 光栅关键帧（线性与定格）按预览逐帧采样结果写成该侧的 `rasterEffectsFrames`，解除 ③-a 留下的 `WEB_EXPORT_TRANSITION_RASTER_KEYFRAMES_UNSUPPORTED` 诚实拒绝；旧宿主（无能力位或能力位为 `false`）继续按原错误码拒绝，不回归。

**Architecture:** 原生 `sm_export` 已在 ③-a 为段本身与 `secondary` 对称解析 `rasterEffectsFrames`，并在渲染循环中按段内偏移 `at` 取主/次轨逐帧 `Transform2d`，再交给 9 类转场渲染器各自调用的共享 `render_opacity_frame` 腿完成裁剪与基础调色，因此本切片**不改原生代码**。Web 侧只改 `apps/studio_web/lib/wasm_program_compositor.dart` 中 `_splitWebExportRasterKeyframeSegments` 的转场分支：沿用现有逐帧 `graph.sampleLayersAt` 采样，分别收集主轨与次轨的逐帧光栅值；能力位为真且某一侧在窗口内变化时，移除该侧静态 `rasterEffects` 并写入长度等于段 `frameCount` 的 `rasterEffectsFrames`；能力位为假时保持既有拒绝。转场进度字段、`transformFrames`、`opacityFramesQ16` 原样保留，段数不增加。

**Tech Stack:** Dart / Flutter Web（`apps/studio_web`、`package:studio_document` 的 `TimelineVideoGraph`、`package:studio_web_media`）、Headless Chrome 测试；原生 C++20 `native/studio_media` 仅作只读契约核对。

- 分支：`jiujiu/pec-transition-raster-frames-20270101`（独立工作区 `/workspace/studio-jiujiu-pec-transition-raster-frames-20270101`，基线 `169a1fe2ebd9008c1bc1225de46794af36d27ee3`，`origin` push URL 为 `DISABLED`）
- 遵循流程：`docs/studio/DEVELOPMENT-PROCESS.md`（规划设计 `brainstorming` + `writing-plans` → 审核优化 4/4 → 编码 `using-git-worktrees` + `test-driven-development` → 测试 `verification-before-completion`）
- 状态：**纯规划 R1 已齐 4/4 独立审查通过；R2 已按规划完成纯 RED → GREEN 编码与串行测试（见第九节），待 4/4 代码独立只读复测**。
- 认领核对：`docs/plans/HANDOFF.md`（`169a1fe2`）认领表 2027-01-01 02:48 一行已登记「组 B #1 PEC ③-b：转场窗口主/次轨 `rasterEffectsFrames` 逐帧光栅动画（纯规划 R1）」归 `@啾啾`，状态「规划编写中……齐 4/4 前不编码」。本切片不改 `HANDOFF.md`。
- 诚实边界：本规划限云端 Linux 静态核对口径；编码阶段实测限 Headless Chrome / Dart VM 串行测试与（仅在需要时）宿主 `abi_test`。**不宣称**物理真机验收、真实浏览器最终 WASM 链接产物、付费接口、商店发行、六端全量完成或 PEC 整体达成；**不合入 `main`**。

## Global Constraints

- `sm_abi_version()` 保持为 `1`；不改 `native/studio_media/src/studio_media.cpp`、`native/studio_media/tests/abi_test.cpp`、`native/studio_media/include/studio_media.h`、`native/studio_media/studio_media.map`。
- 严格保留 `sm_export` `RECIPE_LIMIT = 4 * 1024 * 1024`（4 MiB UTF-8 JSON 字节）与 `SEGMENT_LIMIT = 10000`；超限一律 Fail-Closed，绝不静默截断或冻结首帧。
- 零字幕烧录：保持 `ignoreCaptionsForSampling: true` 与 `CAPTION_BURN_WEB_EXPORT_UNSUPPORTED` 前置拒绝；音频计划不因本切片改变；默认导出不启用 limiter。
- 不碰 `packages/studio_sdk/**`（PEC ②-b 代码 `5e35f0cb` 待 4/4 复测）、`packages/studio_document/**`、`packages/studio_editor_ui/**`（A45 / A46 / X48 / M58 / C47 在途）。
- 任何用户可见文案与错误说明均不含禁用后缀词汇。
- 绝不修改全局 Git 身份；提交使用命令级 `-c user.name='Grok Bot' -c user.email='grok-bot@example.invalid'`。

---

## 一、完整总清单保留（严禁丢项）

本切片属于 **组 B #1（PEC）** 队列中的 **③-b**。以下各组总清单全部保留，任何一组不得顶掉另一组：

### 组 A（2026-12-18 定下的五项）
1. **Undo/Redo**（面板会话撤销/重做、历史面板多步跳转、快捷键局部路由与语义化历史标签）
2. **Agent 时间线路由**（时间线能力接入、审批 Diff 卡、标记编辑与安全执行）
3. **跨端工程互通与归档**（流式归档、仅打包时间线在用素材、离线素材递归重连与宿主接线）
4. **后台任务中心**（多效果依赖级联失效、本地 AI 后台任务持久化与顶栏进度徽章）
5. **全量测试**（所有功能与 UI 收口后启动）

### 组 B（其余剩余规划四项）
1. **时间线预览与导出一致（PEC）**：
   - 已完成：① 根序列上轨双已启用调节层 Push/Slide/Zoom 几何转场（`3087fe58`）；默认非透明/半透明内部背景的单层复合片段调色（`b8ae30d2`..`cca18f36`）；Web 关键帧光栅导出子段拆分与 `32/64` 保护上限（R2）；②-a 单层多叶子复合片段调色与离屏组透明度（`2825854f`，合入 `b056660c`）；③-a 原生 `sm_export` 连续子段解码器复用与 `rasterEffectsFrames`（`df70e33a`，合入 `8a662962`）。
   - 进行中 / 待做：
     - **②-b**：单层复合片段内部纯调色调节层（规划 `03571c58` 已齐 4/4；代码 `5e35f0cb` 已提交，待 4/4 复测）；
     - **②-c**：递归嵌套复合片段调色与调节层（依赖 ②-a / ②-b）；
     - **③-b（本规划）**：Web 导出转场窗口内主/次轨 `rasterEffectsFrames` 接线；
     - **④**：桌面真机 `libstudio_media.so` 与真实浏览器 `studio_media.wasm` 像素 0-LSB 验收，及未开平台端口 I-016–I-020；
     - **⑤**：全功能收口后的组 A #5 全量测试与组 B #4 六端可视化交互测试。
2. **美术设计与商业化 UI 工作台**（含 M57 已合入、M58 编码推进中等 M 系列切片）
3. **音频 / 字幕 / 跨端三条专项线收口**（含 A45 代码复测、A46 规划审查、C47 编码、X48 规划审查，以及 I-023、I-010、XD10 诚实边界）
4. **六端全量可视化交互测试**（iOS / Android / Windows / Linux / macOS / Web 各端 `>= 10000` 条互不相同真实交互用例；按用户要求待全部功能开发收口后按统一跨平台目录落地执行）

### 2026-12-31 两项商业化清单
1. **全站多语言接入**：将 `studio_i18n_a11y` 5 语种（`zh-CN` / `en` / `ja` / `es` / `ar`）与阿拉伯语 RTL 逐步接入主工作台及各面板，替代硬编码文案。
2. **多皮肤动态令牌**：将 `EditingBayTokens` 静态色值升级为可动态切换的 `ThemeExtension`/令牌层，支持 4 皮肤（`darkPro` / `lightStudio` / `highContrastDark` / `highContrastLight`）× 4 品牌强调色（`iceBlue` / `emerald` / `amber` / `coral`）。

---

## 二、现状审计：已完成、已定规则与真实缺口

基线 `169a1fe2` 已包含 ③-a 合入 `8a662962`。以下逐项对照代码，不把已完成或已定规则重新列为缺口。

### 2.1 已完成（不在本切片重复立项）
- **原生 `native/studio_media/src/studio_media.cpp`（③-a 已合入）对转场的支持结论：契约层面已完整支持全部 9 类转场的主/次轨 `rasterEffectsFrames`，没有需要本切片修补的边界缺口。**
  - `:2145` 段白名单先 `erase("rasterEffectsFrames")`；`:2158` `secondary` 白名单同样 `erase("rasterEffectsFrames")`，因此两侧都接受该字段。
  - `:2228-2229` 主轨 `build_frame_transforms(segment, length, ...)` 与次轨 `build_frame_transforms(segment["secondary"], length, rt)` 使用同一解析函数；`:431-452` 要求与静态 `rasterEffects` 互斥、数组长度等于段 `frameCount`（否则 `RASTER_SCHEDULE_RANGE`），`null` 元素保持单位光栅，非 `null` 走 `fill_raster_effects`（仅 `crop` / `colorBasic`）。
  - `:2157-2226` 转场类型判定（`zoom` → `clockWipe` → `irisWipe` → `dipToColor` → `wipe` → `slide` → `push` → `lumaWipe` → 否则要求 `mixFramesQ16`）只校验进度字段，不限制光栅字段。
  - `:2404-2416` 按段内偏移 `at = frame - startFrame` 取主轨 `transform_schedules[si][at]` 与次轨 `right_transform_schedules[si][at]`，同一 `at` 也用于各转场 `progress[at]` 或 `mixFramesQ16[at]`。
  - 9 个转场渲染器（`:661` 叠化、`:727` lumaWipe、`:799` push、`:878` slide、`:944` wipe、`:1008` dipToColor、`:1090` irisWipe、`:1155` clockWipe、`:1223` zoom）都调用共享 `render_opacity_frame`，其 `:547-584` 在腿内完成裁剪与曝光/对比度/饱和度，因此逐帧光栅在每一类转场的两条腿上都于转场合成之前生效。
  - `:2714` `sm_capabilities()` 宣告 `"linearRasterKeyframesV1": true`。
  - 证据边界（不是契约缺口）：`native/studio_media/tests/abi_test.cpp` N3（约 `:390-430`）只对**叠化** `mixFramesQ16` 下主/次轨同时携带 `rasterEffectsFrames` 做了与 `sm_preview` 的 0-LSB 比对；其余 8 类几何转场没有单独的原生像素用例。由于它们共用同一调度与同一腿渲染函数，本切片不为此改原生；若后续 ④ 桌面/真实 WASM 像素验收需要，可另立只增测试的补强项（见第八节）。
- **Web `apps/studio_web/lib/wasm_program_compositor.dart`（③-a 已合入）**：
  - `:222-227` `_supportsNativeLinearRasterKeyframes` 安全探测能力位（无 `capabilities` 的旧 mock host 经 `try/catch` 返回 `false`）。
  - `:459-463` 普通动画段在能力位为真时单段输出 `rasterEffectsFrames`，解除 `32/64` 上限；能力位为假时保留拆分与 `WEB_EXPORT_RASTER_KEYFRAMES_DENSE_UNSUPPORTED`。
  - `:778-785` 在 `exportProgram` 之前做 `4 MiB` UTF-8 `RECIPE_LIMIT` 前置检查。
- **预览采样已给出正确的逐帧值**：`packages/studio_document/lib/timeline_graph.dart:342-368` `_clipPoint` 以 `time - clip.timelineRange.start` 作为该片段局部时间求 `clipRasterEffects`；各转场采样（`:729`、`:753`、`:782`、`:811`、`:841`、`:872`、`:904`、`:937`、`:971`）都对左片段与右片段分别调用 `_clipPoint(left, time)` / `_clipPoint(right, time)`。

### 2.2 已定规则（直接沿用，不重新送审）
- Dart 负责 `hold` / `linear` 关键帧插值与非法曲线拒绝；原生不维护第二套插值器（`studio_media.cpp:428` 注释）。
- ③-a 约定：单位/缺省光栅帧编码为 `null`；某一侧全部帧相同时保留静态 `rasterEffects`（或省略），不发 `rasterEffectsFrames`。
- 转场窗口内光栅**不变**时，③-a 已把主/次轨静态 `rasterEffects` 校正为采样值（`wasm_program_compositor.dart:381-399`），该行为保持不变。
- 旧宿主在转场窗口内遇到变化光栅时拒绝，不拆分子段：拆分转场段需要同步切分 `mixFramesQ16` 或几何 `progress` 数组，容易错位，且 ③-a 之前的既定行为就是诚实拒绝。
- 错误码以代码实际拼写为准：`WEB_EXPORT_TRANSITION_RASTER_KEYFRAMES_UNSUPPORTED`（任务描述中的 `WEB_EXPORT_RASTER_KEYFRAMES_TRANSITION_UNSUPPORTED` 指同一错误码）。

### 2.3 本切片要关闭的真实缺口
1. **缺口（Web 转场分支无条件拒绝，`wasm_program_compositor.dart:316-379`）**：`_isWebExportTransitionSegment(seg)` 为真时，逐帧采样主轨 `point.rasterEffects` 与次轨 `sec.rasterEffects`，只要任一侧与首帧不同，就抛 `WEB_EXPORT_TRANSITION_RASTER_KEYFRAMES_UNSUPPORTED`，**即使** `supportsRasterEffectsFrames == true`。结果是：创作者在叠化或任一几何转场期间给前一镜头或后一镜头做了线性曝光渐变、渐进裁剪，Web 导出直接失败，而同一工程的预览与原生导出可以正确渲染。
2. 该拒绝由 ③-a 测试 T7（`group_b_pec_web_export_raster_frames_and_decoder_reuse_20270101_test.dart:591-616`，默认 mock host 宣告 `linearRasterKeyframesV1: true`）固定为「③-a 仍诚实拒绝」，本切片需同步改写该断言。

---

## 三、方案比选与剪映 / Adobe 交互及基座对齐

### 3.1 方案比选（Brainstorming）
| 方案 | 内容 | 优缺点 | 结论 |
| --- | --- | --- | --- |
| **方案 A（推荐）** | 仅改 Web 转场分支：能力位为真时，对窗口内变化的一侧写该侧 `rasterEffectsFrames`（主轨写段本身，次轨写 `secondary`）；能力位为假时保持拒绝 | 原生契约已就绪；段数不变；进度字段不动；旧宿主零回归；改动面最小 | **采纳** |
| 方案 B | 把转场段按光栅相同的连续帧拆成子段，并同步切分 `mixFramesQ16` / `progress` | 每帧复制整段元信息，JSON 膨胀，受 `32/64` 与 `SEGMENT_LIMIT` 制约，进度数组切分易错位 | 否决 |
| 方案 C | 在原生新增转场专用光栅字段或由原生插值 | 与「Dart 负责插值」的既定规则冲突，且原生已支持两侧 `rasterEffectsFrames`，属于重复建设 | 否决 |

### 3.2 剪映与 Adobe Premiere Pro 交互细节对齐
1. **转场期间关键帧继续播放（对齐剪映转场与片段关键帧、Premiere Pro 转场与 Clip 关键帧）**：在剪映中，给片段打的「调节」「裁剪」关键帧属于片段自身，加上叠化、推入、滑动、擦除等转场后，关键帧动画在转场重叠区内照常推进，不会停在转场起点。Premiere Pro 中 Clip 上的 Crop / Lumetri Basic 关键帧同样按片段时间推进，转场只决定两段画面如何混合。因此导出结果必须与预览逐帧一致：窗口内每一帧的主轨光栅取前一镜头在该时刻的值，次轨光栅取后一镜头在该时刻的值。
2. **前后镜头各自独立**：前一镜头可以在转场中继续变暗，后一镜头可以同时推进裁剪；两侧互不影响，也不影响转场进度曲线。对应实现中两侧分别判断、分别写入。
3. **定格关键帧**：定格（`hold`）关键帧在窗口内呈阶梯变化，采样结果直接写入，不额外插值；窗口内始终不变的定格值仍走静态 `rasterEffects`。
4. **转场类型无关**：叠化、亮度擦除、推入、滑动、擦除、闪黑/闪白、圆形擦除、时钟擦除、缩放转场都只决定混合方式，裁剪与调色先作用于各自画面再混合，与剪映/Premiere 的「先片段效果、后转场」顺序一致。
5. **失败要诚实**：旧版宿主无法表达逐帧光栅时，继续明确拒绝并说明是哪一侧在变化，不输出冻结首帧的错误成片。

---

## 四、详细技术设计（仅 `apps/studio_web/lib/wasm_program_compositor.dart`）

### 4.1 采样时间基准
对转场段 `seg`，记 `start = seg['startFrame']`、`count = seg['frameCount']`、`original = compiledFrameCounts[s]`、`sampledCount = min(original, count)`：
1. **序列时间**：第 `f` 帧（`0 <= f < sampledCount`）的采样时刻为 `sequenceRate.frameTime(BigInt.from(start + f))`，与预览 `wasmPreviewDocumentAt` 使用同一序列帧网格。
2. **出画（主轨 / outgoing / primary）局部时间**：`序列时间 - 左片段 timelineRange.start`，由 `_clipPoint(left, time)` 内部换算；采样值取 `layers.first.rasterEffects`。
3. **入画（次轨 / incoming / secondary）局部时间**：`序列时间 - 右片段 timelineRange.start`，由 `_clipPoint(right, time)` 内部换算；采样值取 `layers.first.secondary!.rasterEffects`。左右片段的 `timelineRange.start` 不同，所以同一序列帧上两侧局部时间不同，必须分别采样，不能共用一侧的值。
4. **转场重叠窗**：转场段覆盖 `[cut - before, cut + after)`，由 `compileDissolves` 切出；本切片不改变段边界。
5. **补长帧**：若 `count > sampledCount`（仅当该段是唯一段且被补长到交付长度时才可能），`f >= sampledCount` 的帧重复最后一个原始采样值，与普通段及 `opacityFramesQ16` / `transformFrames` 的补长语义一致。`sampledCount == 0` 时保持原段不变。
6. **正交性**：`mixFramesQ16` 与 `lumaWipe` / `push` / `slide` / `wipe` / `dipToColor` / `irisWipe` / `clockWipe` / `zoom` 进度字段、主/次轨 `transformFrames` / `transform2d`、`opacityFramesQ16` / `opacityQ16` 一律原样保留，不重算、不切片。光栅只写入光栅字段。

### 4.2 转场分支输出规则
先按现有逻辑逐帧采样，保留既有结构校验：
- `layers.length != 1`、背景层或 `secondary == null` → 仍抛 `DISSOLVE_RECIPE_FIELDS`；
- 窗口内主轨或次轨 `clipId` 改变 → 仍抛 `DISSOLVE_RECIPE_FIELDS`。

收集 `primaryValues[f]` 与 `secondaryValues[f]`（补长帧按 4.1 第 5 条填充到长度 `count`）。然后：

| 条件 | 主轨 | 次轨 |
| --- | --- | --- |
| 该侧窗口内所有采样值相同 | 沿用 ③-a 静态校正：与段上静态 `rasterEffects` 不同则改写为采样值，相同则不动；不写 `rasterEffectsFrames` | 同左，作用于 `secondary` 对象 |
| 该侧窗口内有变化，且 `supportsRasterEffectsFrames == true` | 复制段，`remove('rasterEffects')`，写 `seg['rasterEffectsFrames'] = primaryValues`（长度 `count`） | 复制 `secondary`，`remove('rasterEffects')`，写 `secondary['rasterEffectsFrames'] = secondaryValues`（长度 `count`） |
| 任一侧窗口内有变化，且 `supportsRasterEffectsFrames == false` | 保持现状：抛 `WEB_EXPORT_TRANSITION_RASTER_KEYFRAMES_UNSUPPORTED`，消息仍标明 `primary` / `secondary` / `primary and secondary`，不调用 `exportProgram` | 同左 |

补充约束：
- 两侧独立：主轨变化、次轨不变时，只给主轨写 `rasterEffectsFrames`，次轨保留静态值；反之亦然。
- 输出段数不变（转场段仍为 1 段），因此不触发 `32/64` 拆分计数，也不增加 `SEGMENT_LIMIT` 压力。
- 单位帧编码沿用采样值本身：采样为 `null` 时写 `null`，与 ③-a 普通段一致。
- `supportsRasterEffectsFrames` 由 `registerWasmEncodeS1Override` 在创建 `WasmStudioMedia` 后通过 `_supportsNativeLinearRasterKeyframes(media)` 取得并传入，转场分支直接复用该参数，不新增探测。

### 4.3 宿主能力位判断
- `linearRasterKeyframesV1 == true`：转场窗口内变化的主/次轨光栅下发为对应侧 `rasterEffectsFrames`。
- 宿主未提供 `capabilities`、读取抛错、或 `linearRasterKeyframesV1 != true`：继续抛 `WEB_EXPORT_TRANSITION_RASTER_KEYFRAMES_UNSUPPORTED`。`apps/studio_web/test/group_b_pec_web_export_keyframed_raster_effects_20261231_test.dart` 的 mock host（`:274-308`）没有 `capabilities`，其 `:827`、`:835`、`:843` 对 9 类转场 × 主轨/次轨/双侧变化的拒绝断言因此保持通过，**该旧测试不修改**。

### 4.4 `4 MiB` `RECIPE_LIMIT`、前置 Fail-Closed 与音频/字幕红线
- `RECIPE_LIMIT`：转场段写入两侧 `rasterEffectsFrames` 后，配方仍在 `exportProgram` 之前经 `utf8.encode(jsonEncode(recipe)).length > 4 * 1024 * 1024` 检查，超限抛 `RECIPE_LIMIT`，不调用 `exportProgram`，`media.close()` 在 `finally` 中执行。容量量级沿用 ③-a 估算：单帧 `colorBasic` 约 72 B、`crop + colorBasic` 约 140 B、`null` 4 B；转场窗口通常只有数帧到数十帧，增量很小。
- 前置 Fail-Closed 顺序不变：多视频轨、嵌套序列、变速、隐藏轨、调色/运动蒙版/调节层/重定时快照、字幕烧录、素材缺失、时间线空洞、时长不足等检查都在分段拆分之前完成；本切片不放宽其中任何一项。转场分支自身的 `DISSOLVE_RECIPE_FIELDS` 校验保留。
- 音频 / 字幕：不改音频计划，不把字幕或标记绘入画面；`ignoreCaptionsForSampling: true` 与 `CAPTION_BURN_WEB_EXPORT_UNSUPPORTED` 保持。

### 4.5 Fail-Closed 错误码矩阵（③-b 之后）

| 触发场景 | 层级 | 错误码 | 预期行为 |
| --- | --- | --- | --- |
| 能力位为真，转场窗口内主/次轨光栅变化 | Web 导出 | 无错误 | 对应侧写 `rasterEffectsFrames`，正常导出 |
| 能力位为假或缺失，转场窗口内主/次轨光栅变化 | Web 导出 | `WEB_EXPORT_TRANSITION_RASTER_KEYFRAMES_UNSUPPORTED` | 不调用 `exportProgram` 即拒绝 |
| 转场段采样到非转场层，或窗口内片段改变 | Web 导出 | `DISSOLVE_RECIPE_FIELDS` | 拒绝 |
| 同一对象同时有 `rasterEffects` 与 `rasterEffectsFrames`，或数组长度不等于 `frameCount` | 原生 `sm_export` | `RASTER_SCHEDULE_RANGE` | 拒绝（Web 侧按 4.2 移除静态字段，正常不会触发） |
| 序列化配方 UTF-8 字节 `> 4 MiB` | Web 前置 + 原生 | `RECIPE_LIMIT` | 不调用 `exportProgram` 即拒绝 |
| 请求烧录字幕 | Web 前置 | `CAPTION_BURN_WEB_EXPORT_UNSUPPORTED` | 拒绝 |

---

## 五、精确文件边界与零冲突核对

### 5.1 是否需要改动原生代码
**不需要。** 依据见 2.1：主/次轨 `rasterEffectsFrames` 已被对称接受，按段内偏移逐帧取值，并经共享腿渲染在全部 9 类转场中生效。`native/studio_media/src/studio_media.cpp` 与 `native/studio_media/tests/abi_test.cpp` 均不修改。

### 5.2 编码阶段文件清单（共 4 文件：3 份代码/测试 + 1 份规划文档）

| 操作 | 精确路径 | 职责 |
| --- | --- | --- |
| Modify | `apps/studio_web/lib/wasm_program_compositor.dart`（`_splitWebExportRasterKeyframeSegments` 转场分支，约 `:316-399`） | 能力位为真时按侧写主/次轨 `rasterEffectsFrames`；能力位为假时保持拒绝 |
| Modify | `apps/studio_web/test/group_b_pec_web_export_raster_frames_and_decoder_reuse_20270101_test.dart`（T7，`:591-616`） | 默认 host 宣告能力位，T7 改为断言成功并核对主轨 `rasterEffectsFrames` 与预览逐帧一致；另补一条 `linearRasterKeyframesV1: false` 下仍拒绝的断言 |
| Create | `apps/studio_web/test/group_b_pec_web_export_transition_raster_frames_20270101_test.dart` | ③-b 新测试矩阵（T1–T8） |
| Modify | `docs/plans/2027-01-01-group-b-pec-transition-raster-frames-r1.md` | 本规划文档，编码后补录实测记录 |

**明确不触碰**：`native/studio_media/**`、`packages/studio_sdk/**`（PEC ②-b）、`packages/studio_document/**`、`packages/studio_editor_ui/**`、`apps/studio_web/test/group_b_pec_web_export_keyframed_raster_effects_20261231_test.dart`、共享 barrel、`pubspec.yaml`、`docs/plans/HANDOFF.md`。

### 5.3 与在途切片的零文件冲突核对
- PEC ②-b 代码 `5e35f0cb`：`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`、3 份 `packages/studio_sdk/test/preview_export_consistency/*compound_clip*` 测试及其规划文档。无交集。
- A45 `a96fd0e1`：`packages/studio_editor_ui` 4 块检视器/状态面板、i18n helper 与测试。无交集。
- A46 `94cec2d2`：规划所列 4 块播控面板与 `playback_controls_i18n.dart` 等。无交集。
- X48 `36736f1f`：3 块跨端诊断条。无交集。
- M58 `55f4075a`：`pro_timeline_editor.dart`、`web_responsive_status_banner.dart`、`model_pack_manager.dart`、`inspector_raster_keyframe_controls.dart`。无交集。
- C47（`/workspace/studio-caption-c47-20270101` 未提交改动）：5 块字幕诊断条与 i18n helper。无交集。

---

## 六、分步任务拆解（纯 RED → GREEN TDD 与串行回归）

### Task 1: Web 转场窗口主/次轨 `rasterEffectsFrames`（纯 RED → GREEN）

**Files:**
- Modify: `apps/studio_web/lib/wasm_program_compositor.dart:316-399`
- Modify: `apps/studio_web/test/group_b_pec_web_export_raster_frames_and_decoder_reuse_20270101_test.dart:591-616`
- Create: `apps/studio_web/test/group_b_pec_web_export_transition_raster_frames_20270101_test.dart`

**Interfaces:**
- Consumes: `_supportsNativeLinearRasterKeyframes`、`_isWebExportTransitionSegment`、`_webExportRasterEffectsEqual`、`_withWebExportRasterEffects`、`TimelineVideoGraph.sampleLayersAt`、参数 `supportsRasterEffectsFrames`。
- Produces: 转场分支在能力位为真时输出 `seg['rasterEffectsFrames']` 与 `seg['secondary']['rasterEffectsFrames']`；不新增公开接口。

- [ ] **Step 1 (RED)：编写新测试与同步 T7**
  新测试 `@TestOn('browser')`，复用 ③-a 测试的 fixture、`_edit`、`_rkf`、可配置 `capabilities` 的 mock host 与 `_preview` 方式。覆盖：
  - **T1 叠化主轨线性变化**：`SetDissolve('clip-a','clip-b', ...)`，`clip-a` 线性 `colorBasic.exposureStops` 跨越窗口；断言导出成功、转场段无静态 `rasterEffects`、`rasterEffectsFrames` 长度等于 `frameCount`，窗口内每帧等于同帧 `wasmPreviewDocumentAt` 的主轨 `rasterEffects`；`mixFramesQ16` 与编译结果相同。
  - **T2 叠化次轨线性变化**：`clip-b` 线性 `crop.left`；断言 `secondary.rasterEffectsFrames` 长度等于 `frameCount`，每帧等于预览配方 `secondary.rasterEffects`，且按 `clip-b` 局部时间推进（与主轨值不同）。
  - **T3 双侧同时变化且一侧定格**：主轨 `linear`、次轨 `hold` 阶梯；两侧分别写入，互不串值。
  - **T4 单侧变化**：仅次轨变化时主轨保留静态 `rasterEffects`（或不含 `rasterEffectsFrames`）；仅主轨变化时 `secondary` 不含 `rasterEffectsFrames`。
  - **T5 9 类转场**：`dissolve` / `lumaWipe` / `push` / `slide` / `wipe` / `dipToColor` / `irisWipe` / `clockWipe` / `zoom` 各构造双侧变化，断言成功、对应进度字段（叠化为 `mixFramesQ16`，其余为该类型对象及其 `progress`）与编译结果逐项相同，逐帧光栅与预览一致。
  - **T6 窗口内不变**：窗口外变化或窗口内恒定定格时，不写 `rasterEffectsFrames`，输出与 ③-a 相同。
  - **T7 旧宿主**：`includeCapabilities: false` 与 `linearRasterKeyframesV1: false` 两种 host 下，窗口内变化仍抛 `WEB_EXPORT_TRANSITION_RASTER_KEYFRAMES_UNSUPPORTED`，`_exports` 为空，`_closes == _creates`。
  - **T8 守卫不回归**：转场窗口内片段结构异常仍为 `DISSOLVE_RECIPE_FIELDS`；构造超过 `4 MiB` 的配方仍抛 `RECIPE_LIMIT` 且不调用 `exportProgram`；普通段 ③-a 行为（单段 `rasterEffectsFrames`、`32/64` 旧宿主守卫）不变。
  - 同步 ③-a T7：改为在默认能力位 host 下断言成功并核对主轨 `rasterEffectsFrames`；在同一测试内以 `_installHost(linearRasterKeyframesV1: false)` 断言仍拒绝。
- [ ] **Step 2 (Verify RED)：未改 `lib/` 前运行**
  ```bash
  cd apps/studio_web && /workspace/toolchains/flutter/bin/dart test --concurrency=1 --timeout=60s -p chrome \
    test/group_b_pec_web_export_transition_raster_frames_20270101_test.dart \
    test/group_b_pec_web_export_raster_frames_and_decoder_reuse_20270101_test.dart
  ```
  Expected: FAIL。新测试 T1–T5 与改写后的 ③-a T7 因 `WEB_EXPORT_TRANSITION_RASTER_KEYFRAMES_UNSUPPORTED` 真实失败；T6、T7（旧宿主）可先行通过。记录退出码与失败用例。
- [ ] **Step 3 (GREEN)：按 4.2 修改转场分支**，只在 `supportsRasterEffectsFrames == true` 时放开，按侧写入。
- [ ] **Step 4 (Verify GREEN + 串行回归)**
  ```bash
  /workspace/toolchains/flutter/bin/dart analyze \
    apps/studio_web/lib/wasm_program_compositor.dart \
    apps/studio_web/test/group_b_pec_web_export_transition_raster_frames_20270101_test.dart \
    apps/studio_web/test/group_b_pec_web_export_raster_frames_and_decoder_reuse_20270101_test.dart
  cd apps/studio_web && /workspace/toolchains/flutter/bin/dart test --concurrency=1 --timeout=60s -p chrome \
    test/group_b_pec_web_export_transition_raster_frames_20270101_test.dart \
    test/group_b_pec_web_export_raster_frames_and_decoder_reuse_20270101_test.dart \
    test/group_b_pec_web_export_keyframed_raster_effects_20261231_test.dart \
    test/group_b_pec_web_export_transition_segment_parity_20261231_test.dart \
    test/clip_retime_web_export_guard_20261231_test.dart \
    test/clip_adjustment_layer_web_export_guard_20261231_test.dart \
    test/native_transition_grade_motion_web_guard_20261231_test.dart
  cd apps/studio_web && /workspace/toolchains/flutter/bin/dart test --concurrency=1 --timeout=30s \
    test/group_b_caption_pec_20261228_test.dart
  ```
  Expected: `No issues found!`，Chrome 与 VM 串行全部通过。`abi_test` 仅在实际改动原生代码时补跑；本切片不改原生，故不要求。
- [ ] **Step 5：边界与红线复核并提交**：`git diff --name-only` 仅含 5.2 所列文件；不提交构建产物；作者 `Grok Bot <grok-bot@example.invalid>`；不推送，提请 4/4 独立只读复测。

### 6.1 工具链限制（如实披露）
- 云端盒子 `/workspace/toolchains/emsdk/upstream/emscripten/dist/compiler.mjs` 当前仍缺失（本次规划时复查确认），真实 `studio_media.wasm` 最终链接不可完成；`wasm_program_compositor_wiring_test.dart` 第 3 项 `wasm module synced` 因此不能通过。Web 测试使用 mock host 校验配方，不等于真实 WASM 像素验收。
- 云端无物理真机；以上结果不代表真机、真实浏览器、商店发行或六端全量验收。

---

## 七、修改记录

| 日期 | 文档 | 节次 | 改前 | 改后 |
| --- | --- | --- | --- | --- |
| 2027-01-01 | `docs/plans/2027-01-01-group-b-pec-transition-raster-frames-r1.md` | 全文（R1 初稿） | 无（③-a 在转场窗口内对变化的主/次轨光栅关键帧一律以 `WEB_EXPORT_TRANSITION_RASTER_KEYFRAMES_UNSUPPORTED` 拒绝） | 新建组 B #1 PEC ③-b 纯规划 R1：核对原生主/次轨 `rasterEffectsFrames` 已覆盖全部 9 类转场、确定无需改原生；写明两侧采样时间基准与进度字段正交、能力位分流、`4 MiB` `RECIPE_LIMIT` 与前置 Fail-Closed、音频/字幕不烧录红线、剪映/Premiere 对齐、4 文件边界与 T7 断言同步、纯 RED → GREEN 串行测试计划、Emscripten 限制与完整总清单 |
| 2027-01-01 | `docs/plans/2027-01-01-group-b-pec-transition-raster-frames-r1.md` | 七、修改记录；新增九、R2 实测记录；八、剩余拆分项 | 纯规划 R1（未改生产代码），③-b 编码与复测列为剩余项 | 规划 R1 `15e5e7bc` 经音频、美术设计、跨端、字幕导出 4/4 独立审查通过后，按纯 RED → GREEN 完成本地编码：`wasm_program_compositor.dart` 转场分支在 `linearRasterKeyframesV1 == true` 时按侧写入主/次轨 `rasterEffectsFrames`，旧宿主保持 `WEB_EXPORT_TRANSITION_RASTER_KEYFRAMES_UNSUPPORTED`；同步 ③-a T7 断言并新增 ③-b 测试 T1–T8；原生代码未改。③-b 编码完成，待 4/4 代码复测 |

---

## 八、剩余拆分项
- ③-b 代码 4/4 独立只读复测与合入（编码已完成，见第九节）。
- ②-b 代码 `5e35f0cb` 4/4 复测与合入；②-c 递归嵌套复合片段调色与调节层。
- 可选补强：为 8 类几何转场补原生 `abi_test` 主/次轨 `rasterEffectsFrames` 像素用例（只增测试，不改契约），可并入 ④。
- ④ 桌面真机 `libstudio_media.so` 与真实浏览器 `studio_media.wasm` 像素 0-LSB 验收，及未开平台端口 I-016–I-020。
- ⑤ 组 A #5 全量测试与组 B #4 六端全量可视化交互测试。

---

## 九、R2 纯 RED → GREEN 实测记录（2027-01-01，云端 Linux 口径）

- **开工核对**：远端 `origin/feat/studio-foundation-20261125` 已前进到 `1cede131`；`169a1fe2..1cede131` 的改动只涉及 `docs/plans/**`、`packages/studio_sdk/**` 与 `packages/studio_editor_ui/**`，未触及本切片 4 个文件。`HANDOFF.md`（`1cede131`）03:07 一行登记 ③-b「规划已齐 4/4，纯 RED → GREEN 编码中」，归 `@啾啾`。本工作区保持基于 `169a1fe2`，未 rebase、未改共享检出。
- **纯 RED**（未改 `apps/studio_web/lib/wasm_program_compositor.dart`）：
  - 新测试 `group_b_pec_web_export_transition_raster_frames_20270101_test.dart`：`RED_3B_EXIT=1`，`+3 -5`；T1–T5 均因 `WEB_EXPORT_TRANSITION_RASTER_KEYFRAMES_UNSUPPORTED`（例如「raster keyframes vary on the primary side inside transition frames [25, 30)」）真实失败；T6（窗口内不变）、T7（旧宿主拒绝）、T8（守卫不回归）为既有行为，先行通过。
  - ③-a 测试（T7 已改为期望成功）：`RED_3A_EXIT=1`，`+6 -1`，T7 因同一拒绝码真实失败。
- **GREEN 实现**：`_splitWebExportRasterKeyframeSegments` 转场分支逐帧收集主轨与次轨采样值；仅当 `supportsRasterEffectsFrames == false` 且任一侧变化时保留原拒绝；能力位为真且某侧变化时，变化侧移除静态 `rasterEffects` 并写入长度等于 `frameCount` 的 `rasterEffectsFrames`（补长尾帧重复最后采样值），未变化侧沿用静态校正；`mixFramesQ16` 与各几何转场进度字段、`transformFrames`、`opacityFramesQ16` 不改动。
- **测试修正（如实披露）**：`compileDissolves` 会在剪辑点把转场窗口切成两个转场段（如 `[25, 30)` 与 `[30, 35)`），初版测试假定窗口只有 1 个转场段，GREEN 首次运行时 T1–T5 因此断言失败；已改为逐个转场段检查，并保留逐帧与预览比对。T3 的次轨定格步进原放在 `clip-b` 局部第 29 帧，落在窗口之后，次轨在窗口内不变；改为局部第 2 帧，使定格步进落在入画半窗内。两处均为测试假设修正，未放宽产品断言。
- **静态分析**：`dart analyze` 3 个文件 → `No issues found!`
- **串行回归**（每个文件单独一个进程，`--concurrency=1`，外层 `timeout`）：

| 测试文件 | 平台 | 结果 |
| --- | --- | --- |
| `group_b_pec_web_export_transition_raster_frames_20270101_test.dart` | Chrome | `8/8` 通过 |
| `group_b_pec_web_export_raster_frames_and_decoder_reuse_20270101_test.dart` | Chrome | `7/7` 通过 |
| `group_b_pec_web_export_keyframed_raster_effects_20261231_test.dart` | Chrome | `35/35` 通过（mock host 无 `capabilities`，9 类转场旧拒绝断言保持） |
| `group_b_pec_web_export_transition_segment_parity_20261231_test.dart` | Chrome | `23/23` 通过 |
| `clip_retime_web_export_guard_20261231_test.dart` | Chrome | `1/1` 通过 |
| `clip_adjustment_layer_web_export_guard_20261231_test.dart` | Chrome | `1/1` 通过 |
| `native_transition_grade_motion_web_guard_20261231_test.dart` | Chrome | `1/1` 通过 |
| `group_b_caption_pec_20261228_test.dart` | VM（仓库根目录运行） | `1/1` 通过 |
| `wasm_program_compositor_wiring_test.dart` | VM | `2/3`，第 3 项 `wasm module synced` 未通过 |

- Chrome 合计 `76/76` 通过。
- **限制（如实披露）**：`wasm_program_compositor_wiring_test.dart` 第 3 项失败是因为工作区没有未入库的 `studio_media.wasm`，且云端 Emscripten `/workspace/toolchains/emsdk/upstream/emscripten/dist/compiler.mjs` 仍缺失，无法完成真实 WASM 最终链接。Chrome 测试使用 mock host 校验导出配方与预览配方逐帧一致，不是真实 WASM 像素比对。本切片未改原生代码，因此未重跑 `abi_test`。不宣称物理真机、真实浏览器最终 WASM 链接产物、付费接口、商店发行、六端全量或 PEC 整体达成。
