# 组 B #1（PEC ③-a）：原生 `sm_export` 连续子段解码器复用与 `rasterEffectsFrames` 逐帧调度实现规划（R1）

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 在保持 `sm_abi_version() == 1` 与既有配方完全向后兼容的前提下，于 `native/studio_media/src/studio_media.cpp` 落地 `sm_export` 连续子段解码器复用（消除 `O(N^2)` 重开/重解）与 `rasterEffectsFrames` 逐帧光栅调度，并在 `apps/studio_web/lib/wasm_program_compositor.dart` 按能力位启用该路径，彻底解除 Web 导出密集线性光栅动画的 `32/64` 子段保护上限，同时保持逐帧 RGBA 预览与导出 0-LSB 一致。

**Architecture:** 原生层将 `render()` 中每段无条件销毁重建 `Input` 的逻辑升级为「单调前进复用 + 非单调/切流显式 RAII 重置 + 静帧画布缓存复用」，并将 `Transform2d` 的光栅效果解析抽离为独立辅助函数 `fill_raster_effects` 与 `raster_effects_frames`（与 `transformFrames` 正交合成、兼容主片段与 `secondary`），通过 `sm_capabilities()` 追加 `linearRasterKeyframesV1` 与 `continuousSubsegmentDecoderReuseV1` 两个向后兼容布尔能力位；Web 导出层仅在检测到 `linearRasterKeyframesV1 == true` 时对普通动画片段直接输出单段 `rasterEffectsFrames`（不再拆分为 `>32/64` 个子段）并前置校验 `4 MiB` UTF-8 `RECIPE_LIMIT`，旧版 WASM 或无能力位宿主自动回落既有子段拆分与 `32/64` Fail-Closed 守卫。

**Tech Stack:** C++20 (`native/studio_media`, FFmpeg 7.1.1 / `libavformat` / `libavcodec` / `libswscale`, `nlohmann/json`), Emscripten WASM (`studio_media.wasm`, MEMFS), Dart / Flutter Web (`apps/studio_web`, `package:studio_web_media`, `package:studio_document`).

- 分支：`jiujiu/pec-sm-export-decoder-reuse-20270101`（独立工作区 `/workspace/studio-jiujiu-pec-sm-export-decoder-reuse-20270101`，基线 `f2199311e9f60f3cfa72bbeb1e085ec0406ec712`）
- 遵循流程：`docs/studio/DEVELOPMENT-PROCESS.md`（规划设计 `brainstorming` + `writing-plans` → 审核优化 4/4 → 编码 `using-git-worktrees` + `test-driven-development` → 测试 `verification-before-completion`）
- 状态：**纯规划 R1（未改生产代码）**；提请 `@字幕导出`、`@音频`、`@跨端`、`@美术设计` 4/4 独立只读审查，齐 4/4 前不编码。
- 诚实边界：本规划限云端 Linux 宿主库编译 / `abi_test`、Emscripten WASM 编译与 Chrome/Dart 串行测试口径；**不宣称**物理真机验收、真实桌面/移动浏览器像素验收、付费接口、商店发行、六端全量完成或 PEC 整体达成；**不合入 `main`**。

## Global Constraints

- `sm_abi_version()` 保持为 `1`，`native/studio_media/studio_media.map` 与 `native/studio_media/wasm/build.sh` 的导出 C 符号表不做破坏性变更。
- 严格保留 `sm_export` `RECIPE_LIMIT = 4 * 1024 * 1024`（4 MiB UTF-8 JSON 字节）、`SEGMENT_LIMIT = 10000`、`frameCount <= 120000`、`PACKET_LIMIT = 2000000`、`kMaxFrameEdge = 8192` 边界，超限一律 Fail-Closed 拒绝，绝不静默截断或冻结首帧。
- 零字幕烧录（不把字幕或标记绘入 MP4/预览）；默认导出不启用 limiter（`defaultExportUsesLimiter == false`）；不碰 `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`（PEC ②-a 在途）、组 A #4 持久化工作区及 A43/A44、C45/C46、M55/M56、X45 等全部 `studio_editor_ui` 文件。
- 任何用户可见文案与错误说明均不含禁用后缀词汇（严守全站文案规范）。
- 绝不修改全局 Git 身份；所有提交使用命令级 `-c user.name='Grok Bot' -c user.email='grok-bot@example.invalid'`。

---

## 一、完整总清单保留（严禁丢项）

本切片属于 **组 B #1（PEC）** 队列中的 **③-a**，以下四组总清单全部保留，任何一组不得顶掉另一组：

### 组 A（2026-12-18 定下的五项）
1. **Undo/Redo**（面板会话撤销/重做、历史面板多步跳转、快捷键局部路由与语义化历史标签）
2. **Agent 时间线路由**（时间线能力接入、审批 Diff 卡、标记编辑与安全执行）
3. **跨端工程互通与归档**（流式归档、仅打包时间线在用素材、离线素材递归重连与宿主接线）
4. **后台任务中心**（多效果依赖级联失效、本地 AI 后台任务持久化与顶栏进度徽章；代码 `2152c6e9` 复测收口中）
5. **全量测试**（所有功能与 UI 收口后启动）

### 组 B（其余剩余规划四项）
1. **时间线预览与导出一致（PEC）**：
   - 已完成：① 根序列上轨双已启用调节层 Push/Slide/Zoom 几何转场（`3087fe58`）；默认非透明/半透明内部背景的单层复合片段调色（`b8ae30d2`..`cca18f36`）；Web 关键帧光栅导出子段拆分与 `32/64` 保护上限（R2 `2026-12-31-group-b-pec-web-export-keyframed-raster-effects-r2.md`）。
   - 进行中/待做：
     - **②-a**：单层多叶子复合片段调色与离屏组透明度（纯规划 R1 `e2fe22f3`，独立工作区 `/workspace/studio-jiujiu-pec-compound-multileaf-20270101`，4/4 审查中）；
     - **②-b**：复合片段内部调节层（依赖 ②-a）；
     - **②-c**：递归嵌套复合片段调色与调节层（依赖 ②-a / ②-b）；
     - **③-a（本规划）**：原生 `sm_export` 连续子段解码器复用 + `rasterEffectsFrames` 逐帧调度，解除 Web 普通动画片段 `32/64` 子段上限；
     - **③-b（后续独立切片）**：Web 导出转场窗口内主/次片段 `rasterEffectsFrames` 接线（解除 `WEB_EXPORT_TRANSITION_RASTER_KEYFRAMES_UNSUPPORTED`）；
     - **④**：桌面真机 `libstudio_media.so` 与真实浏览器 `studio_media.wasm` 像素 0-LSB 验收，及未开平台端口 I-016–I-020；
     - **⑤**：全功能收口后的组 A #5 全量测试与组 B #4 六端可视化交互测试。
2. **美术设计与商业化 UI 工作台**（含 M55/M56 等 M 系列切片持续推进）
3. **音频 / 字幕 / 跨端三条专项线收口**（含 A43/A44、C45/C46、X45 及 I-023、I-010、XD10 诚实边界）
4. **六端全量可视化交互测试**（iOS / Android / Windows / Linux / macOS / Web 各端 `>= 10000` 条互不相同真实交互用例；按用户要求待全部功能开发收口后按统一跨平台目录落地执行）

### 2026-12-31 两项商业化清单
1. **全站多语言接入**：将 `studio_i18n_a11y` 5 语种（`zh-CN` / `en` / `ja` / `es` / `ar`）与阿拉伯语 RTL 逐步接入主工作台及各面板，替代硬编码文案。
2. **多皮肤动态令牌**：将 `EditingBayTokens` 静态色值升级为可动态切换的 `ThemeExtension`/令牌层，支持 4 皮肤（`darkPro` / `lightStudio` / `highContrastDark` / `highContrastLight`）× 4 品牌强调色（`iceBlue` / `emerald` / `amber` / `coral`）。

---

## 二、现状审计：已完成、已定规则与真实缺口

严格对照代码核实，不把已完成或已定规则列为新缺口：

### 2.1 已完成（不在本切片重复立项）
- `native/studio_media/src/studio_media.cpp`：
  - `:116-260` `struct Input` 已具备 RAII 析构（释放 `current` / `next` / `packet` / `decoder` / `format`）、`open()`、`prepare()`、`decode()`、`at(int64_t target)` 单调向前帧选择与 `START_PTS_POLICY_REQUIRED` / `SOURCE_BEFORE_FIRST_FRAME` / `NON_MONOTONIC_PTS` / `SOURCE_AFTER_LAST_FRAME` / `PACKET_LIMIT` 守卫。
  - `:405-450` `Transform2d` 已同时承载仿射矩阵（`tx, ty, sx, sy, deg, ax, ay`）与光栅效果（`left, top, right, bottom, exposure, contrast, saturation`），并已有 `transform_frames()`（`:422-435`）与静态 `rasterEffects` 解析（`:441-449`）。
  - `:453-640` `render_opacity_frame()` 为 `sm_preview` 与 `sm_export` 共享的 FP32 Rec.709 线性 CPU 参考核。
  - `:2136-2149` 已支持 `opacityFramesQ16` 与 `transformFrames` 逐帧数组（主片段与 `secondary` 均支持）。
  - `:2652-2692` `sm_capabilities()` 已返回完整 JSON 能力位。
- `apps/studio_web/lib/wasm_program_compositor.dart`（R2 已合入）：
  - `:218-488` `_splitWebExportRasterKeyframeSegments()` 已将关键帧 `crop`/`colorBasic` 按帧采样并与 `wasmPreviewDocumentAt` 对齐、合并连续相等帧（runs）、在单段 `>32` 或累计 `>64` 子段时以 `WEB_EXPORT_RASTER_KEYFRAMES_DENSE_UNSUPPORTED` 诚实拒绝，对转场窗口内变化的光栅关键帧以 `WEB_EXPORT_TRANSITION_RASTER_KEYFRAMES_UNSUPPORTED` 诚实拒绝。
- `packages/studio_web_media/lib/wasm_studio_media.dart`（`:54-62`）：已暴露 `WasmStudioMedia.capabilities` getter。

### 2.2 已定规则（直接沿用，不重新送审）
- Dart 侧负责关键帧插值（`hold`/`linear`）与非法曲线拒绝（如裁剪独立曲线交叉直接抛错，不钳位不交换）；原生 C++ 绝不维护第二套插值器（参见 `studio_media.cpp:421` 注释）。
- 配方未知字段一律拒绝（`RECIPE_FIELDS`）；`sm_export` 配方大小上限固定为 `4 * 1024 * 1024` 字节（`RECIPE_LIMIT`，`:2823`）；`segments.size() <= 10000`（`SEGMENT_LIMIT`，`:2122`）。
- 预览与导出必须共享同一 CPU 参考渲染核，0-LSB 逐帧对齐。

### 2.3 本切片要关闭的真实缺口
1. **缺口 1（原生 `O(N^2)` 解码器重建，`studio_media.cpp:2268-2346`）**：`render()` 每当 `current_segment != static_cast<int>(si)` 即无条件执行 `input = std::make_unique<Input>(); input->open(...); input->prepare();` 并销毁 `right_input` 与 `still_*`，且 `Input::at(target)` 从 `start_time` 线性解码。当同一素材被拆为 `N` 个连续子段（如 300 帧线性调色）时，触发 `N` 次重开与 `O(N^2)` 帧解码，导致 WASM 卡顿、内存抖动或触碰 `PACKET_LIMIT`。
2. **缺口 2（原生缺少 `rasterEffectsFrames` 逐帧调度，`studio_media.cpp:2130-2214`）**：`sm_export` 已有 `opacityFramesQ16` 与 `transformFrames`，独缺 `rasterEffectsFrames`。仅靠子段拆分会为每帧重复序列化整段元信息（`path`/`startFrame`/`frameCount`/`sourceStart`/`streamIndex`），使 JSON 体积膨胀约 `2.5×–3.5×`，过早撞上 `4 MiB` `RECIPE_LIMIT` 与 `10000` `SEGMENT_LIMIT`，且无法对称支持后续 ③-b 转场窗口内光栅动画。
3. **缺口 3（Web 导出 `32/64` 子段硬上限，`wasm_program_compositor.dart:218-219, 446-460`）**：一段仅 2 秒 30fps（60 帧）的线性曝光/裁剪渐变即拆出 60 个子段，直接被 `WEB_EXPORT_RASTER_KEYFRAMES_DENSE_UNSUPPORTED` 拒绝，无法导出剪映/Premiere 中最常见的平滑推进裁剪与渐进曝光调色。

---

## 三、方案比选与剪映 / Adobe 交互及基座对齐

### 3.1 方案比选（Brainstorming）
| 方案 | 内容 | 优缺点 | 结论 |
| --- | --- | --- | --- |
| **方案 A（推荐，本切片 ③-a）** | 原生同时落地「连续子段解码器复用」+「`rasterEffectsFrames` 逐帧调度」+ 能力位探测；Web 导出在 `linearRasterKeyframesV1 == true` 时对普通动画段直发 `rasterEffectsFrames` 解除 `32/64` 上限，旧宿主自动回落 | 一次解决 `O(N^2)` 解码、JSON 膨胀与 `32/64` 上限；ABI v1 零破坏；主/次轨均具备 `rasterEffectsFrames`，让 ③-b 缩减为纯 Dart 小切片 | **采纳** |
| 方案 B（仅解码器复用） | 不加 `rasterEffectsFrames`，只复用 `Input` 并放宽 Web `32/64` 拆分上限 | 仍为每帧复制整段 JSON，约 3× 提前触碰 `4 MiB` `RECIPE_LIMIT` 且受 `SEGMENT_LIMIT = 10000` 制约；转场窗口仍无法表达变化光栅 | 否决 |
| 方案 C（仅 `rasterEffectsFrames`） | 不做解码器复用，仅加逐帧数组 | 无法优化多子段/同素材顺延硬切及旧版拆分调用方的 `O(N^2)` 解码成本 | 否决 |

### 3.2 剪映与 Adobe Premiere Pro 交互细节对齐
1. **平滑关键帧动画无缝导出（对齐剪映裁剪/调节关键帧与 Premiere Pro Crop/Lumetri 关键帧）**：创作者在剪映或 Premiere 中为 2–30 秒镜头设置线性曝光渐变、对比度/饱和度渐进或平滑推进裁剪（Ken Burns 裁剪 + 缩放组合）时，无论关键帧覆盖 60 帧还是 1800 帧，预览拖动与最终导出应「所见即所得」，不得在超过 32 帧动画时突然中断导出。
2. **变换与光栅效果独立叠加正交生效**：对齐剪映「画面变换 + 裁剪 + 调节」与 Premiere「Motion + Crop + Lumetri Basic」各自独立打关键帧的习惯——`transformFrames` 与 `rasterEffectsFrames`、`opacityFramesQ16` 在同一片段上可任意组合（静态+动态、动态+动态），互不覆盖彼此字段。
3. **片段尾帧延展（补长到标尺长度）行为一致**：单片段短于序列交付长度并补长时，`rasterEffectsFrames` 沿用最后一帧有效采样值保持定格，与预览端及 `opacityFramesQ16`/`transformFrames` 补长语义完全一致。
4. **技术基座可扩展性**：
   - `rasterEffectsFrames` 在原生层同时支持主片段与 `secondary`，为 **③-b（转场窗口内变化光栅关键帧）** 直接铺平原生契约；
   - `fill_raster_effects` 独立于矩阵解析，后续扩展新光栅效果（如色温/色调、暗角、色轮）或更高阶曲线（贝塞尔/缓动，仍由 Dart 预采样为逐帧表）时，无需改动解码器复用与调度框架；
   - 桌面宿主 `libstudio_media.so` 与 Web `studio_media.wasm` 编译自同一份 `studio_media.cpp`，一次实现两处同步受益。

---

## 四、原生与 Web 详细技术设计

### 4.1 原生解码器生命周期、连续子段判定与重置策略（`studio_media.cpp`）

在 `render()` 中为 **主轨** 与 **次轨（`secondary`）** 分别维护轻量复用状态结构 `ExportDecoderSlot`（函数局部栈对象，离开 `render()` 或抛异常时按 C++ RAII 自动析构释放全部 FFmpeg 资源）：

```cpp
struct ExportDecoderSlot {
  std::unique_ptr<Input> input;
  std::string path;
  int stream_index = -1;
  bool is_still = false;
  std::unique_ptr<AVFrame, void(*)(AVFrame*)> still_norm{
      nullptr, [](AVFrame *p) { owned_frame_free(&p); }};
  std::unique_ptr<AVFrame, void(*)(AVFrame*)> still_canvas{
      nullptr, [](AVFrame *p) { owned_frame_free(&p); }};
  AVFrame *still_frame = nullptr;

  void reset() {
    still_frame = nullptr;
    still_canvas.reset();
    still_norm.reset();
    input.reset(); // ~Input() frees current, next, packet, decoder, format
    path.clear();
    stream_index = -1;
    is_still = false;
  }
};
```

**连续子段复用判定条件（严格保证 0-LSB 位等价）**：
当渲染循环进入新分段 `segments[si]`（首个输出帧 `frame == seg.startFrame`，即段内偏移 `0`）时：
1. **静帧复用**：若 `slot.input && slot.is_still && slot.path == seg_path && slot.stream_index == seg_stream && slot.still_frame != nullptr`，直接复用 `slot.still_frame`，跳过 `avformat_open_input`、解码与 `swscale`。
2. **视频单调前进复用**：若 `slot.input && !slot.is_still && slot.path == seg_path && slot.stream_index == seg_stream && slot.input->current != nullptr`：
   - 用已有流 `slot.input->format->streams[slot.input->video]` 计算本段首帧 `first_target = target_ticks(seg_source_start, 0, av_inv_q(fps), stream)`；
   - 若 `first_target >= slot.input->pts(slot.input->current)`：**命中复用！** 保留 `slot.input` 不重建，直接由后续 `slot.input->at(target)` 从当前 `current`/`next` 向前平滑步进（总复杂度 `O(N)`）；
   - 若 `first_target < slot.input->pts(slot.input->current)`（后退跳回同文件更早时间点）：**不调用 `avformat_seek_file`**，而是执行 `slot.reset()` 后重新 `open()` + `prepare()`。
     - *为什么后退采用显式 `reset()` 重建而非 `avformat_seek_file`？* `sm_export` 面向含非索引容器在内的全部本地文件；`Input::at()` 首次解码强制校验 `pts(current) == stream->start_time`（`START_PTS_POLICY_REQUIRED`），且后退 seek 在无关键帧索引或 B 帧重排流上易引发 `SEEK_UNAVAILABLE` 或与从头解码不一致的边界行为。显式 `reset()` 既保证 100% 沿用既有错误码与 0-LSB 语义，又不影响连续/单调前进子段的 `O(N)` 复用！
3. **路径或流索引变更**：`slot.path != seg_path || slot.stream_index != seg_stream` 时，立即 `slot.reset()` 释放旧句柄再打开新文件，确保任一时刻主轨最多持有 1 个打开的 `Input`、次轨最多持有 1 个打开的 `Input`（无文件描述符或内存累积）。
4. **非转场段立即释放次轨**：当 `seg` 不包含 `secondary` 时，立即执行 `secondary_slot.reset()`，不在后续普通段中滞留次轨解码器与静帧画布内存。
5. **段间空洞 / 异常 / 取消清理**：`ExportDecoderSlot` 为栈对象；一旦 `check()` 抛出 `CANCELED` 或解码抛出任何 `Error`，析构函数确定性调用 `~Input()` 与 `owned_frame_free`，保证 `sm_live_owned_frames()` 在 `sm_export` 返回后恒为 `0`。
6. **统计验证挂钩（零破坏）**：在 `render()` 返回 JSON 中**不破坏既有字段**，仅在内部或测试中验证复用（或可选返回只读统计字段？为保持既有 ABI 测试对返回字段的严格断言零回归，**不改动 `sm_export` 返回 JSON 键集**；在 `abi_test.cpp` 中通过「200 个连续单帧子段导出耗时与 `PACKET_LIMIT` 行为 + 0-LSB 逐帧 `preEncoderSamples` 比对 + `sm_live_owned_frames() == 0`」实证 `O(N)` 复用生效）。

### 4.2 原生 `rasterEffectsFrames` 契约与正交合成（`studio_media.cpp`）

1. **字段白名单（主片段与 `secondary` 对称）**：
   - `studio_media.cpp:2130`：`base.erase("rasterEffectsFrames");`
   - `studio_media.cpp:2143`：`rb.erase("rasterEffectsFrames");`
2. **解析函数拆分**：
   - 抽出 `void fill_raster_effects(Transform2d &t, const J &r)`（复用 `:441-449` 现有全部校验逻辑：必须是 1–2 个键的对象、仅允许 `crop` / `colorBasic`、`isfinite`、`CROP_RANGE`、`COLOR_BASIC_RANGE`）。
   - 新增 `std::vector<Transform2d> build_frame_transforms(const J &recipe, int64_t length, const Transform2d &base)`：
     - 若 `recipe` 不含 `transformFrames` 且不含 `rasterEffectsFrames`：返回空 vector（渲染循环直接取静态 `transforms[si]`，零额外内存分配）。
     - 若含 `transformFrames`：沿用互斥与长度校验（`recipe.contains("transform2d") || !is_array() || size != length` → `TRANSFORM_SCHEDULE_RANGE`）。
     - 若含 `rasterEffectsFrames`：强制互斥与长度校验（`recipe.contains("rasterEffects") || !is_array() || size != length` → `RASTER_SCHEDULE_RANGE`）。
     - 构造 `std::vector<Transform2d> out(length, base)`：
       - 若含 `transformFrames`，逐帧调用 `fill_transform_matrix(out[i], tf[i])`；
       - 若含 `rasterEffectsFrames`，逐帧检查元素：若 `elem.is_null()` 保持单位光栅值（`left=0,top=0,right=1,bottom=1,exposure=0,contrast=1,saturation=1`）；否则调用 `fill_raster_effects(out[i], elem)`。
   - **内存预算**：单个 `Transform2d` 为 14 个 `double`（112 字节）。即使 10,000 帧全动画片段，调度表仅占 `1.12 MB`，远低于 WASM `128 MiB` 初始堆（且受 `4 MiB` `RECIPE_LIMIT` 自然约束：JSON 中每帧至少 `4` 字节 `null`，单配方总调度帧数天然有上界）。
3. **能力位宣告（`sm_capabilities()`, `:2652-2692`）**：
   - 追加 `{"linearRasterKeyframesV1", true}` 与 `{"continuousSubsegmentDecoderReuseV1", true}`。
   - `sm_abi_version()` 仍返回 `1`。

### 4.3 Web 导出能力位探测、解除 `32/64` 上限与 `4 MiB` `RECIPE_LIMIT` 边界（`wasm_program_compositor.dart`）

1. **安全能力探测（兼容旧 WASM 与无 `capabilities` 的既有 mock host）**：
   ```dart
   bool _supportsNativeLinearRasterKeyframes(WasmStudioMedia media) {
     try {
       final raw = media.capabilities;
       final caps = raw['value'] is Map ? raw['value'] as Map : raw;
       return caps['linearRasterKeyframesV1'] == true;
     } catch (_) {
       return false;
     }
   }
   ```
   *注：已实查 `apps/studio_web/test/group_b_pec_web_export_keyframed_raster_effects_20261231_test.dart:273-308`，既有测试 mock host 未挂载 `capabilities` 属性；上述 `try/catch` 确保既有全部 Web 测试零回归，同时在具备 `linearRasterKeyframesV1: true` 的真实 WASM 与新测试中精确开启新路径。*
2. **普通动画片段编译策略（`_splitWebExportRasterKeyframeSegments` 新增 `bool supportsRasterEffectsFrames = false`）**：
   - 先照既有逻辑逐帧采样 `values`（含单片段补长到标尺长度时复用 `lastOriginal`）并合并 `runs`；
   - 若 `runs.length <= 1`：沿用单静态 `rasterEffects`（或省略），不发 `rasterEffectsFrames`，保持最小配方体积；
   - 若 `runs.length > 1` 且 `supportsRasterEffectsFrames == true`：
     - **不再拆分子段、不再受 `32/64` 上限拦截**！
     - 复制 `seg`，移除静态 `rasterEffects`，写入 `seg['rasterEffectsFrames'] = values`（长度为 `count`，单位帧为 `null`，非单位帧为 `{crop?, colorBasic?}`）；`transformFrames` 与 `opacityFramesQ16` 原样保留、完全正交；
   - 若 `runs.length > 1` 且 `supportsRasterEffectsFrames == false`：
     - 完全保留既有子段拆分与 `32`（单段）/ `64`（累计）`WEB_EXPORT_RASTER_KEYFRAMES_DENSE_UNSUPPORTED` Fail-Closed 逻辑。
3. **转场分段保持诚实边界（留待 ③-b）**：
   - 本切片 ③-a 中，转场窗口内变化的光栅关键帧仍由 `WEB_EXPORT_TRANSITION_RASTER_KEYFRAMES_UNSUPPORTED` 诚实拒绝（不静默冻结首帧）；原生侧已在 ③-a 为 `secondary` 备好 `rasterEffectsFrames`，③-b 仅需在 Dart 侧放开并补齐转场逐帧测试。
4. **`4 MiB` `RECIPE_LIMIT` 边界与容量实算**：
   - 编码示例：一帧 `colorBasic` JSON 约 `72 B`，`crop + colorBasic` 约 `140 B`，单位帧 `null` 为 `4 B`。
   - 60 秒 30fps（1800 帧）连续 `colorBasic` 渐变仅约 `130 KB`（不足 4 MiB 的 `3.2%`）；5 分钟 30fps（9000 帧）双效果渐变约 `1.26 MB`（不足 4 MiB 的 `32%`）。
   - 在 `registerWasmEncodeS1Override` 调用 `media.exportProgram(recipe)` 前，使用 `utf8.encode(jsonEncode(recipe)).length` 做前置检查：若 `> 4 * 1024 * 1024`（`4194304` 字节），在**不调用 `exportProgram`** 的前提下直接抛出 `StudioException('RECIPE_LIMIT', ...)`（与 `studio_media.cpp:2823` 同码），避免大字符串跨越 JS/WASM 堆拷贝后才失败。
5. **生命周期顺序**：
   - 仅在通过所有廉价前置校验（tracks / gaps / duration）后创建 `WasmStudioMedia` 读取 `supportsRasterFrames`（并在 `try { ... } finally { media.close(); }` 中释放），确保前置失败不泄漏原生句柄；当 `_splitWebExportRasterKeyframeSegments` 或 `RECIPE_LIMIT` 预检抛错时，`media.close()` 同样在 `finally` 中确定性执行且绝不调用 `exportProgram`。

### 4.4 Fail-Closed 错误码矩阵

| 触发场景 | 层级 | 错误码 | 预期行为 |
| --- | --- | --- | --- |
| 同对象同时提供 `rasterEffects` 与 `rasterEffectsFrames` | 原生 `sm_export` | `RASTER_SCHEDULE_RANGE` | 拒绝导出，不创建有效成片 |
| `rasterEffectsFrames` 非数组或长度 `!= frameCount` | 原生 `sm_export` | `RASTER_SCHEDULE_RANGE` | 拒绝导出 |
| `rasterEffectsFrames[i]` 非 `null` 且含未知效果键 | 原生 `sm_export` | `UNSUPPORTED_EDIT_TECHNIQUE` | 拒绝导出 |
| `rasterEffectsFrames[i]` 参数类型/NaN/Inf/空对象 | 原生 `sm_export` | `RASTER_PARAMETERS_UNSUPPORTED` | 拒绝导出 |
| `rasterEffectsFrames[i].crop` 越界或交叉 | 原生 `sm_export` | `CROP_RANGE` | 拒绝导出 |
| `rasterEffectsFrames[i].colorBasic` 越界 | 原生 `sm_export` | `COLOR_BASIC_RANGE` | 拒绝导出 |
| 序列化后配方 UTF-8 字节 `> 4 MiB`（`4194304`） | Web 前置 + 原生双守卫 | `RECIPE_LIMIT` | 不调用 `exportProgram` 即拒绝 |
| 旧宿主（无 `linearRasterKeyframesV1`）拆分 `>32` 或累计 `>64` | Web 导出 | `WEB_EXPORT_RASTER_KEYFRAMES_DENSE_UNSUPPORTED` | 不调用 `exportProgram` 即拒绝 |
| 转场窗口内主/次片段光栅关键帧变化（留待 ③-b） | Web 导出 | `WEB_EXPORT_TRANSITION_RASTER_KEYFRAMES_UNSUPPORTED` | 不调用 `exportProgram` 即拒绝 |
| 渲染过程中取消（`sm_cancel`） | 原生 `sm_export` | `CANCELED` | RAII 释放主/次解码器，`sm_live_owned_frames() == 0` |

---

## 五、本机工具链实查与精确文件边界

### 5.1 本机原生与 WASM 构建能力实查（如实披露）
已在云端 Linux 环境逐项核验：
- **可用**：
  - 宿主 Linux `libstudio_media.so` 与 `abi_test`：`/workspace/toolchains/android-sdk/ndk/28.2.13676358/toolchains/llvm/prebuilt/linux-x86_64/bin/clang++` + `/usr/lib/x86_64-linux-gnu/libav{format,codec,util}.so` + `libswscale.so.8` + `libswresample.so.5` + `libpulse.so.0` + `/workspace/toolchains/llama-cpp-src/vendor/nlohmann/json.hpp` 均存在，可通过 `native/studio_media/tool/rebuild_host_linux_ndk.sh` 编译宿主 `.so` 并用同一 NDK `clang++` 编译运行 `native/studio_media/tests/abi_test.cpp`。
  - Emscripten WASM：`studio_media.wasm` 所需的 `/workspace/toolchains/emsdk/upstream/emscripten/emcc`、`/workspace/toolchains/ffmpeg-wasm-7.1.1-x264/lib/libavcodec.a`、`/workspace/toolchains/x264-wasm/lib/libx264.a` 均存在，可通过 `native/studio_media/wasm/build.sh` 编译验证 WASM 产物（当前工作区 `native/studio_media/wasm/build/studio_media.wasm` 未预置，编译产物留在忽略目录不入库）。
  - Dart / Flutter：`/workspace/toolchains/flutter/bin/dart` 与 `/workspace/toolchains/flutter/bin/flutter` 均存在。
- **不可用 / 诚实限制**：
  - 系统默认 `PATH` 无 `g++`、`cmake`、`pkg-config`（`CMakeLists.txt` 的默认 `pkg-config` 路径不可直接运行，须使用上述 `rebuild_host_linux_ndk.sh` 与 `wasm/build.sh`）。
  - 云端无物理真机与桌面 GUI 浏览器手动验收环境；所有编码阶段实测仅代表云端 Linux 宿主库 + Emscripten WASM 编译 + Headless Chrome/Dart 测试结果，**不宣称**物理真机或六端全量验收通过。

### 5.2 精确文件边界（共 5 文件：4 份代码/测试 + 1 份规划文档）

| 操作 | 精确路径 | 职责 |
| --- | --- | --- |
| Create | `docs/plans/2027-01-01-group-b-pec-sm-export-decoder-reuse-and-raster-frames-r1.md` | 本纯规划文档（R1） |
| Modify | `native/studio_media/src/studio_media.cpp` | `ExportDecoderSlot` 连续子段解码器复用 + `fill_raster_effects` / `build_frame_transforms` + `rasterEffectsFrames`（主/次轨） + `sm_capabilities` 能力位 |
| Modify | `native/studio_media/tests/abi_test.cpp` | 原生 C++ 纯 RED → GREEN 单元测试（解码器复用、后退/切流重置、静帧复用、次轨释放、`rasterEffectsFrames` 合法/错误/正交组合、0-LSB 逐帧等价与 `sm_live_owned_frames == 0`） |
| Modify | `apps/studio_web/lib/wasm_program_compositor.dart` | `_supportsNativeLinearRasterKeyframes` 能力探测、`rasterEffectsFrames` 输出、解除 `32/64` 上限（保留旧宿主回落）与 `4 MiB` `RECIPE_LIMIT` 前置守卫 |
| Create | `apps/studio_web/test/group_b_pec_web_export_raster_frames_and_decoder_reuse_20270101_test.dart` | Web 导出纯 RED → GREEN 测试矩阵（T1–T7） |

**明确不触碰**：`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`（PEC ②-a）、`packages/studio_editor_ui/**`（组 A #4、A43/A44、C45/C46、M55/M56、X45）、`native/studio_media/include/studio_media.h`、`native/studio_media/studio_media.map`、`native/studio_media/wasm/studio_media_wasm_host.js`、`pubspec.yaml`、`analysis_options.yaml`。

---

## 六、分步任务拆解（纯 RED → GREEN TDD 与串行回归）

### Task 1: 原生 `sm_export` 连续子段解码器复用与 `rasterEffectsFrames`（纯 RED → GREEN）

**Files:**
- Modify: `native/studio_media/src/studio_media.cpp`（`:405-455`, `:2125-2385`, `:2652-2692`）
- Modify: `native/studio_media/tests/abi_test.cpp`

**Interfaces:**
- Consumes: 现有 `Input` (`:116-260`)、`Transform2d` (`:405-411`)、`fill_transform_matrix` (`:412-420`)、`target_ticks` (`:1578-1607`)、`render_opacity_frame` (`:453-640`)、`still_image_format`。
- Produces:
  - `void fill_raster_effects(Transform2d &t, const J &r)`
  - `std::vector<Transform2d> build_frame_transforms(const J &recipe, int64_t length, const Transform2d &base)`
  - `struct ExportDecoderSlot`（`render()` 局部 RAII 解码器复用槽）
  - `sm_capabilities()` 新增 `"linearRasterKeyframesV1": true` 与 `"continuousSubsegmentDecoderReuseV1": true`。

- [ ] **Step 1 (RED): 在 `native/studio_media/tests/abi_test.cpp` 写入失败用例**
  新增测试子命令 `raster_frames_reuse`，覆盖：
  - **N1 能力位**：断言 `sm_capabilities()` 含 `linearRasterKeyframesV1 == true`、`continuousSubsegmentDecoderReuseV1 == true` 且 `abi == 1`。
  - **N2 `rasterEffectsFrames` 逐帧 0-LSB 对齐**：对 6 帧测试视频施加线性 `crop` + `colorBasic`（含 `null` 单位帧），分别用 `sm_export`（单段 `rasterEffectsFrames`，`captureFrames: [0, 2, 4, 5]`）与 `sm_preview` 逐帧渲染，断言 `preEncoderSamples` 与 `sm_preview` RGBA 逐字节 0-LSB 一致；再与同参数的 6 个 1 帧连续子段 `sm_export` 比对，断言 0-LSB 一致。
  - **N3 正交组合**：同一段同时传 `transformFrames` + `rasterEffectsFrames` + `opacityFramesQ16`；以及转场段 `secondary` 携带 `rasterEffectsFrames`，均成功导出且 0-LSB 对齐。
  - **N4 连续子段解码器复用与后退/切流重置**：构造 80 个连续 1 帧子段（单调前进命中复用）、1 组后退 `sourceStart` 子段（触发 `reset()` 重建并保持 0-LSB 正确）、1 组切换 `path` 子段、以及静帧连续子段，全部导出成功且 `sm_live_owned_frames() == 0`。
  - **N5 Fail-Closed 校验**：同时传 `rasterEffects` + `rasterEffectsFrames` → `RASTER_SCHEDULE_RANGE`；长度不等于 `frameCount` → `RASTER_SCHEDULE_RANGE`；越界裁剪 → `CROP_RANGE`；越界曝光 → `COLOR_BASIC_RANGE`；未知键 → `UNSUPPORTED_EDIT_TECHNIQUE`；取消路径 `sm_live_owned_frames() == 0`。
- [ ] **Step 2 (Verify RED): 编译并运行 `abi_test raster_frames_reuse` 确认未改 `studio_media.cpp` 前真实失败**
  Run:
  ```bash
  bash native/studio_media/tool/rebuild_host_linux_ndk.sh
  # 使用同一 NDK clang++ 链接 build/libstudio_media.so 编译 build/studio_media_abi_test
  ./native/studio_media/build/studio_media_abi_test raster_frames_reuse
  ```
  Expected: FAIL（`linearRasterKeyframesV1` 缺失或 `RECIPE_FIELDS` 拒绝 `rasterEffectsFrames`）。
- [ ] **Step 3 (GREEN): 在 `native/studio_media/src/studio_media.cpp` 实施最小完整实现**
  按 §4.1–§4.2 落地 `ExportDecoderSlot`、`fill_raster_effects`、`build_frame_transforms`、白名单放行 `rasterEffectsFrames` 与 `sm_capabilities` 能力位。
- [ ] **Step 4 (Verify GREEN): 重编宿主 `.so`、`abi_test` 及 WASM，串行运行全部原生测试**
  Run:
  ```bash
  bash native/studio_media/tool/rebuild_host_linux_ndk.sh
  ./native/studio_media/build/studio_media_abi_test handles
  ./native/studio_media/build/studio_media_abi_test errors
  ./native/studio_media/build/studio_media_abi_test cancel
  ./native/studio_media/build/studio_media_abi_test raster_frames_reuse
  bash native/studio_media/wasm/build.sh
  ```
  Expected: 4 组 `abi_test` 全绿、`sm_live_owned_frames() == 0`、`wasm/build.sh` 成功生成 `native/studio_media/wasm/build/studio_media.wasm`（不提交忽略目录中的构建产物）。
- [ ] **Step 5: Commit Task 1**（仅在代码阶段执行）

### Task 2: Web 导出能力位探测、解除 `32/64` 上限与 `4 MiB` `RECIPE_LIMIT` 守卫（纯 RED → GREEN）

**Files:**
- Modify: `apps/studio_web/lib/wasm_program_compositor.dart`（`:218-490`, `:720-780`）
- Create: `apps/studio_web/test/group_b_pec_web_export_raster_frames_and_decoder_reuse_20270101_test.dart`

**Interfaces:**
- Consumes: `WasmStudioMedia.capabilities` (`packages/studio_web_media/lib/wasm_studio_media.dart:54`), `_splitWebExportRasterKeyframeSegments` (`apps/studio_web/lib/wasm_program_compositor.dart:275`).
- Produces:
  - `bool _supportsNativeLinearRasterKeyframes(WasmStudioMedia media)`
  - `_splitWebExportRasterKeyframeSegments(..., bool supportsRasterEffectsFrames = false)`
  - `const int _maxWebExportRecipeUtf8Bytes = 4 * 1024 * 1024;` 前置 UTF-8 字节守卫。

- [ ] **Step 1 (RED): 创建 `apps/studio_web/test/group_b_pec_web_export_raster_frames_and_decoder_reuse_20270101_test.dart`**
  覆盖 T1–T7：
  - **T1 解除单段 32 / 累计 64 上限**：当 mock host `capabilities()` 返回 `{"ok": true, "value": {"linearRasterKeyframesV1": true, "continuousSubsegmentDecoderReuseV1": true}}` 时，60 帧与 120 帧连续线性 `crop` + `colorBasic` 动画（原本拆出 60/120 子段被拒绝）**单段成功导出**，配方中仅 1 个 segment、无静态 `rasterEffects`、含长度等于 `frameCount` 的 `rasterEffectsFrames`，且每一帧与 `wasmPreviewDocumentAt` 完全相等。
  - **T2 单位帧与 `null` 编码**：关键帧区间外单位值帧编码为 `null`，区间内变化帧编码为精确 `{crop?, colorBasic?}`，全部恒定时保持静态/省略而不发 `rasterEffectsFrames`。
  - **T3 正交组合与补长延展**：同段叠加 `transformFrames` + `opacityFramesQ16` + `rasterEffectsFrames`，且单片段补长到标尺长度时 `rasterEffectsFrames` 尾段正确复用最后有效采样值。
  - **T4 多片段密集动画**：3 段各 40 帧线性调色（总计 120 个变化帧，远超 64 上限）在 `linearRasterKeyframesV1 == true` 时成功导出为 3 个带 `rasterEffectsFrames` 的分段。
  - **T5 旧宿主回落守卫**：当 host 未提供 `capabilities` 或 `linearRasterKeyframesV1 == false` 时，33 帧线性动画仍以 `WEB_EXPORT_RASTER_KEYFRAMES_DENSE_UNSUPPORTED` 拒绝且不调用 `exportProgram`。
  - **T6 `4 MiB` `RECIPE_LIMIT` 前置守卫**：构造序列化后 UTF-8 超过 `4 * 1024 * 1024` 字节的配方，断言抛出 `RECIPE_LIMIT` 且 `exportProgram` 调用次数为 `0`。
  - **T7 转场窗口诚实边界**：即使 `linearRasterKeyframesV1 == true`，转场窗口内主/次片段光栅关键帧变化在 ③-a 仍以 `WEB_EXPORT_TRANSITION_RASTER_KEYFRAMES_UNSUPPORTED` 拒绝且不调用 `exportProgram`（留待 ③-b）。
- [ ] **Step 2 (Verify RED): 运行新测试确认未改 `wasm_program_compositor.dart` 前真实失败**
  Run:
  ```bash
  /workspace/toolchains/flutter/bin/flutter test --no-pub --concurrency=1 --timeout=60s -p chrome \
    apps/studio_web/test/group_b_pec_web_export_raster_frames_and_decoder_reuse_20270101_test.dart
  ```
  Expected: FAIL（T1/T3/T4 抛出 `WEB_EXPORT_RASTER_KEYFRAMES_DENSE_UNSUPPORTED`）。
- [ ] **Step 3 (GREEN): 在 `apps/studio_web/lib/wasm_program_compositor.dart` 实施能力探测、`rasterEffectsFrames` 输出与 `RECIPE_LIMIT` 前置守卫**
- [ ] **Step 4 (Verify GREEN + 全套串行回归)**:
  Run:
  ```bash
  /workspace/toolchains/flutter/bin/dart analyze \
    apps/studio_web/lib/wasm_program_compositor.dart \
    apps/studio_web/test/group_b_pec_web_export_raster_frames_and_decoder_reuse_20270101_test.dart
  /workspace/toolchains/flutter/bin/flutter test --no-pub --concurrency=1 --timeout=60s -p chrome \
    apps/studio_web/test/group_b_pec_web_export_raster_frames_and_decoder_reuse_20270101_test.dart \
    apps/studio_web/test/group_b_pec_web_export_keyframed_raster_effects_20261231_test.dart \
    apps/studio_web/test/group_b_pec_web_export_transition_segment_parity_20261231_test.dart \
    apps/studio_web/test/wasm_program_compositor_wiring_test.dart \
    apps/studio_web/test/clip_retime_web_export_guard_20261231_test.dart \
    apps/studio_web/test/clip_adjustment_layer_web_export_guard_20261231_test.dart \
    apps/studio_web/test/native_transition_grade_motion_web_guard_20261231_test.dart
  /workspace/toolchains/flutter/bin/dart test --concurrency=1 \
    apps/studio_web/test/group_b_caption_pec_20261228_test.dart
  ```
  Expected: `No issues found!` 且全部测试串行通过。
- [ ] **Step 5: 终审 diff 边界与红线**
  确认仅含上述 4 个代码/测试文件 + 本规划文档，工作区干净（无未跟踪 `.so`/`.wasm` 产物），作者为 `Grok Bot <grok-bot@example.invalid>`，提请 4/4 独立只读复测。

---

## 七、修改记录

| 日期 | 文档 | 节次 | 改前 | 改后 |
| --- | --- | --- | --- | --- |
| 2027-01-01 | `docs/plans/2027-01-01-group-b-pec-sm-export-decoder-reuse-and-raster-frames-r1.md` | 全文（R1 初稿） | 无（`sm_export` 每段重建 `Input` 无复用且缺 `rasterEffectsFrames`，Web 密集光栅动画受 `32/64` 子段上限拒绝） | 新建组 B #1 PEC ③-a 纯规划 R1：明确连续子段解码器 RAII 复用与非单调显式重置策略、`rasterEffectsFrames` 主/次轨逐帧调度与 ABI v1 能力位兼容、`4 MiB` `RECIPE_LIMIT` 双守卫、剪映/Adobe 对齐、本机 NDK+Emscripten 工具链实查、精确 5 文件边界、纯 RED→GREEN TDD 与完整总清单保留 |
| 2027-01-01 | `docs/plans/2027-01-01-group-b-pec-sm-export-decoder-reuse-and-raster-frames-r1.md` | R2 编码与实测补录 | 纯规划 R1（未改生产代码） | 完成组 B #1 PEC ③-a 严格 5 文件纯 RED → GREEN 编码与本地提交：原生 `studio_media.cpp` 落地栈级 RAII `ExportDecoderSlot` 连续子段解码器复用、`fill_raster_effects` / `build_frame_transforms` / `rasterEffectsFrames`（主/次轨正交调度）与 `sm_capabilities` 能力位（`sm_abi_version() == 1`）；Web `wasm_program_compositor.dart` 落地能力探测、单段 `rasterEffectsFrames` 解除 32/64 上限、旧宿主回落、`4 MiB` UTF-8 `RECIPE_LIMIT` 前置守卫与 `finally` 释放 |

---

## 八、R2 纯 RED → GREEN 实测记录（2027-01-01，云端 Linux 口径）

- **原生纯 RED**：未改 `native/studio_media/src/studio_media.cpp` 前，以 NDK `clang++`（`FF=/workspace/toolchains/ffmpeg-host-7.1.1/include`，只读 `PA=/workspace/agent-foundation-20261125/native/studio_media/third_party/pulseaudio-17.0/src`）编译 `libstudio_media.so` 与 `abi_test`，运行 `studio_media_abi_test raster_frames_reuse` → **`NATIVE_PURE_RED_EXIT_CODE=1`**（N1 能力位断言失败）。
- **原生 GREEN（4/4 全绿，零泄露）**：实施 `ExportDecoderSlot` + `rasterEffectsFrames` + `sm_capabilities` 后重编并串行运行 4 组 `abi_test`：
  - `handles: PASS; fd delta=0`
  - `errors: PASS; fd delta=0`
  - `cancel: PASS; fd delta=0`
  - `raster_frames_reuse: PASS; fd delta=0`（覆盖 N1–N5：`sm_abi_version()==1`、`rasterEffectsFrames` vs `sm_preview` 与连续 1 帧子段 0-LSB 对齐、`transformFrames+rasterEffectsFrames+opacityFramesQ16` 正交组合、转场 `secondary` `rasterEffectsFrames`、80 连续子段复用 + 后退跳回重置 + 切流 + 静帧复用与次轨释放、8 项 Fail-Closed 错误码与取消路径 `sm_live_owned_frames()==0`）。
- **Emscripten WASM 编译核验（诚实披露）**：`em++ -std=c++20 -O2 -fPIC -fexceptions -c native/studio_media/src/studio_media.cpp -o studio_media.o` **0 错误通过**；最终 JS/WASM 链接因云端盒子 `/workspace/toolchains/emsdk/upstream/emscripten/dist/compiler.mjs` 缺失而受限（不伪造链接产物，不提交忽略目录中的构建文件）。
- **Web 纯 RED**：未改 `apps/studio_web/lib/wasm_program_compositor.dart` 前，以 `dart test --concurrency=1 --timeout=60s -p chrome test/group_b_pec_web_export_raster_frames_and_decoder_reuse_20270101_test.dart` 实跑 → **`WEB_PURE_RED_EXIT_CODE=1`**（`+2 -5`，T1/T2/T3/T4/T6 真实失败）。
- **Web GREEN 静态分析与串行全回归**：
  - `dart analyze apps/studio_web/lib/wasm_program_compositor.dart apps/studio_web/test/group_b_pec_web_export_raster_frames_and_decoder_reuse_20270101_test.dart` → **`No issues found!`**
  - 6 份 Chrome 浏览器测试串行回归（`--concurrency=1 --timeout=60s -p chrome`：`group_b_pec_web_export_raster_frames_and_decoder_reuse_20270101_test.dart` 7/7 + `group_b_pec_web_export_keyframed_raster_effects_20261231_test.dart` + `group_b_pec_web_export_transition_segment_parity_20261231_test.dart` + `clip_retime_web_export_guard_20261231_test.dart` + `clip_adjustment_layer_web_export_guard_20261231_test.dart` + `native_transition_grade_motion_web_guard_20261231_test.dart`）→ **`68/68 All tests passed!`**
  - VM 回归 `apps/studio_web/test/group_b_caption_pec_20261228_test.dart`（`--concurrency=1 --timeout=30s`）→ **`1/1 All tests passed!`**
  - 附注：`wasm_program_compositor_wiring_test.dart`（VM）前 2 项源码接线用例通过（`2/3`），第 3 项 `wasm module synced` 因工作区无未入库 `studio_media.wasm` 产物及上述 emsdk `dist/compiler.mjs` 缺失未通过，如实记录。
