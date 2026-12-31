# 组 B #1（PEC）切片 ②-c3-b2：复合片段内外蒙版调节层与调节层自身变换 — 纯规划 R1

> **For agentic workers:** 规划经字幕导出、音频、跨端、美术设计 **4/4 独立只读审查同意**后，使用 Superpowers `subagent-driven-development`（推荐）或 `executing-plans` 按任务执行；编码前加载 `using-git-worktrees`、`test-driven-development`，完成前加载 `verification-before-completion`，失败时用 `systematic-debugging`。代码再经 4/4 复测后才合入 `feat/studio-foundation-20261125`。
> **基线**：`f6b6f6743fea59b9e1d59f3805e98bdc15b63a63`（`origin/feat/studio-foundation-20261125`）。已 `git fetch origin` 并核对 `docs/plans/HANDOFF.md`。
> **认领**：啾啾，独立克隆 `/workspace/studio-jiujiu-pec-c3b2-20270101`，分支 `jiujiu/pec-c3b2-adjustment-mask-20270101`，`origin push=DISABLED`。本次严格只新增本文档，因此不改共享检出和 `HANDOFF.md`；合并方下次更新台账时，在「## 当前有效规划」之前登记本切片。
> **状态**：纯规划 R1（`a3435891`）已获字幕导出、音频、美术设计、跨端 4/4 审查通过。R2 已在独立克隆完成本地实现与串行验证，未推送、未合并。代码尚待 4/4 复测。

**Goal**：用户给复合片段内部的调节层，或给复合片段上方的根序列调节层添加蒙版、羽化、反相、位置、缩放、旋转及关键帧后，只对指定区域做非破坏调色，预览与导出同一帧逐字节一致。

**Architecture**：沿用 ②-c3-a 的逐层变换和 ②-c3-b1 的递归蒙版节点。内部与根调节层共用一个私有覆盖计算器，把结果作为可选覆盖数组传给现有调色混合和曝光函数；覆盖只限制调节范围，不移动下方画面。

**Tech Stack**：Dart SDK `^3.14.0`、纯 Dart CPU RGBA8、`dart test` / `flutter test`。不新增依赖、持久化字段或 schema，保持 schema v10。

## Global Constraints

- 遵循 `docs/studio/DEVELOPMENT-PROCESS.md`：规划设计 → 审核优化 → 编码 → 测试。本次规划使用 `brainstorming`、`writing-plans`。实现中发现规划不完善，先补充规划并重新审核。
- 只修改第 5 节严格列出的 9 个文件；不改共享 barrel、`packages/studio_document`、`packages/studio_store`、UI 生产代码、原生 C++ 或 `apps/studio_web`。
- 新增代码不得引入 `dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、`Color(0x...)`、`DateTime.now`、`Timer.` 或 `runtimeType.toString()`。
- Dart/Flutter 测试严格串行，每个文件一个进程，`--concurrency=1 --timeout=30s`。
- 不把字幕或标记烧进 MP4 或基础预览帧；不改音频、`SetAudioTrackState`、`syncLock`、默认 limiter 或跨端/RTC 协议。
- 不合入 `main`，不 force-push。提交作者与提交者为 `Grok Bot <grok-bot@example.invalid>`。不提交 `apps/studio_demo/analysis_options.yaml`。

## 1. 原始定义与现状

行号以基线 `f6b6f674` 为准。`S1` = `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`。上位规划：`docs/plans/2027-01-01-group-b-pec-nested-container-effects-r1.md`（②-c3-a，合并 `6dd0a9a0`）和 `docs/plans/2027-01-01-group-b-pec-nested-mask-r1.md`（②-c3-b1，合并 `dc86d527`），后者 4.3、5.2、6.2 节定义本切片；`HANDOFF.md` 316 行登记为待后续切片。

原始定义：**内部蒙版调节层、复合片段上方的根上轨蒙版调节层、这两类调节层自身的静态和关键帧 `transform2d`，以及产品双表去重**。本文保持这一范围：产品会同时生成两张表，若只开放其中一张，用户从现有面板设置蒙版仍会失败。

### 1.1 已实现或已定，不再列为待做

| 已有能力 | 当前代码 |
|---|---|
| 深度 2..8 的递归离屏合成、透明/半透明/不透明内部背景、容器与叶子调色、内部无蒙版调节层、每层单次组透明度 | `S1._buildCompoundInnerSteps`、`_renderCompoundNodeRgba`、`_applyInnerAdjustmentStepRgba`（2540–2595） |
| ②-c3-a 根容器与中间容器的静态及 `hold`/`linear` 关键帧 `transform2d` | `_compoundContainerTransform`（3095–3109）、`_transformCompoundContainerRgba`（3155 起） |
| ②-c3-b1 离屏路径上叶子、根容器和中间容器的 6 种形状蒙版、羽化、反相及 12 条视觉曲线，DAG 各路径独立局部时间 | `_CompoundMask`、`_applyCompoundMaskRgba`（2514–2533） |
| 根序列中普通片段上方的非转场调节层已支持 `ClipAdjustmentLayerSpec.masks` | `_applyUpperAdjustmentLayerStackRgba`（1959–2000） |
| 调节层之间已有的转场渲染 | `_composeUpperAdjustmentTransitionLayer`（1258 起）等原转场分支 |
| 底层算子已能按蒙版混合完整调色和曝光，保持 alpha | `packages/studio_motion_fx/lib/src/clip_adjustment_layer.dart` 的 `applyClipAdjustmentLayerToRgba8`（306 起）、`blendClipAdjustmentLayerRgba8`（385 起） |
| 产品预览、导出和导出克隆已透传两张快照表 | `program_compositor_monitor.dart` 620–624、`professional_workbench_controller.dart` 1650–1656、`export_timeline_clone.dart` 57、72、182–183 |

### 1.2 确实未实现

| 缺口 | 当前表现 | 位置 |
|---|---|---|
| 内部调节层自身蒙版 | `adjSpec.masks` 非空即抛 `UNSUPPORTED_EDIT_TECHNIQUE` / `NEST_SNAPSHOT_EFFECT_UNSUPPORTED` | `_validateCompoundInnerAdjustmentClip` 2403–2406 |
| 内部调节层的 `motionMask`（含产品重复生成的同一蒙版） | 非恒等即拒绝；全局检查也会检查投影路径中的该片段 | 2407–2409；`_refuseNestedSnapshotEffects` 3785–3806 |
| 内部调节层自身 `transform2d` | 非恒等或带任意关键帧即拒绝 | 2422 → `_refuseOpaqueInnerOuterTransform` 3252–3268 |
| 复合片段上方的根上轨蒙版调节层 | 带蒙版或非恒等 `motionMask` 即拒绝 | `_compoundRootAdjustmentAbove` 3717–3724 |
| 复合片段上方根上轨调节层自身 `transform2d` | 非转场分支不读取，用户移动或缩小调节层后，调色仍作用于整个画面 | 4260–4279 |
| 产品双表重复 | 同一份专业配置同时进入 `clipAdjustmentLayersByClipId` 和 `clipMotionMasksByClipId`；直接相乘会让羽化和透明度二次衰减 | `extractClipAdjustmentLayersByClipId`、`extractClipMotionMasksByClipId` |

## 2. 方案对比

| 方案 | 优点 | 缺点 | 结论 |
|---|---|---|---|
| A. 先对整幅下方画面调色，再在 S1 中按蒙版额外混合一次 | 不改 `studio_motion_fx` | 两次量化；现有曝光是在线性光中按覆盖缩放档位，事后混合 RGB 与现有公式不同 | 不采用 |
| B. 内部与根调节层共用覆盖计算器，给现有两个底层函数增加可选 `coverageOverride` | 沿用已审核的原规划和现有调色公式；只有一个坐标算法；文件边界明确；后续其他区域算子可复用同一覆盖接口 | 需要同步数个旧测试 | **采用** |
| C. 用白色 RGBA 图调用 `applyClipMotionMaskToRgba8`，以其 alpha 当覆盖 | 直接复用现有运动函数 | 覆盖量化为 8 位，羽化精度下降；还需另行组合文档变换 | 不采用 |
| D. 同时开放普通根片段上方调节层变换、Web 导出和 UI | 一次覆盖更多入口 | 改变已稳定的普通根片段渲染，扩大到 Web 与 UI，审查和冲突面大 | 不采用 |

扩展方式：后续新增调节算子只需接收同一份逐像素覆盖数组；UI、Agent、撤销重做和跨端归档继续写同一份工程数据，不各自实现渲染。

## 3. 产品入口与交互对齐

现有入口：`packages/studio_editor_ui/lib/professional_workbench_panels.dart` 685–696 行的「形状蒙版」「羽化」「反转蒙版」「调节图层」，以及其后的 12 项视觉动效曲线；位置、缩放、旋转写入工程文档 `effects` 中的 `transform2d`。用户把调节层放在被调节轨道之上，选中调节层后设置这些属性。内部调节层通过现有复合片段编辑进入。本切片不新增或修改 UI，也不改变进入/返回行为；本切片不做界面点击验收，新测试覆盖产品使用的同一对提取函数和 S1 入口。

| 用户操作 | 剪映 / CapCut 交互习惯 | Adobe Premiere Pro / After Effects | Studio 契约 |
|---|---|---|---|
| 在上方轨道添加调节层 | 调节层影响其下方轨道，时间范围决定生效区间 | Premiere 调整图层；AE Adjustment Layer | 只作用于本序列、本调节层下方已合成的画面；上方轨道随后叠上 |
| 给调节层加蒙版 | 选择线性、圆形、矩形、星形等蒙版，调整羽化，可反选 | AE 调节层蒙版及 Mask Feather、Inverted | 现有 `linear`、`rectangle`、`circle`、`ellipse`、`star`、`polygon`；羽化 [0,1]；蒙版外逐字节保留原画面 |
| 反选 | 只在选区外生效 | Inverted | 反相只反转形状，不反转裁剪，也不扩大到调节层矩形之外 |
| 移动、缩放、旋转调节层 | 调整调节范围的位置、大小和角度 | AE 调节层 Transform 改变图层及蒙版范围 | 只改变调节覆盖范围；下方画面不动。没有蒙版时缩小调节层，只调节缩小后的矩形 |
| 进入复合片段 | 内部调节层只影响复合片段内部 | Premiere 嵌套序列；AE 预合成内的调节层 | 内部调节层先完成，结果再经过容器调色、容器蒙版和容器变换 |
| 关键帧与拖动播放头 | 当前播放头打关键帧，拖动查看实时变化 | 图层局部时间关键帧 | 按每个路径节点的局部时间求值；修剪和源入点沿用既有映射 |
| 停用片段、隐藏轨道、禁用效果 | 效果立即消失，再次启用恢复 | 图层可见性与效果开关 | 沿用既有跳过规则；禁用 `transform2d` 等于无该变换 |
| 撤销、重做 | 一次属性修改或关键帧编辑为一步 | 历史记录 | 不新增历史栈；下一帧读取撤销或重做后的文档 |
| 导出 | 所见即所得 | 同一合成进入渲染队列 | 导出只读启动时冻结的工程和快照 |

RTL 语言不镜像视频坐标。本切片不新增文案。后续若改 UI，使用 `zh-CN`、`en`、`ja`、`es`、`ar` 五语和 RTL，直读 `WorkbenchLocaleScope.maybeOf(context)`；皮肤使用 `EditingBayPalette.of(context)`，支持 `darkPro`、`lightStudio`、`highContrastDark`、`highContrastLight` 及 `iceBlue`、`emerald`、`amber`、`coral`。不向用户显示内部术语。

**平台**：
- Linux：云端运行本文的静态分析和串行 Dart 测试，另跑一次只读 Flutter 产品快照测试。
- Windows、macOS：鼠标编辑写入同一工程数据，共用纯 Dart 算法；不验收桌面原生库。
- iOS、Android：触控编辑写入同一工程数据，共用算法，不增加移动端渲染分支；不验收真机。
- Web：新增代码保持 Web-safe。`apps/studio_web/lib/wasm_program_compositor.dart` 629、645 行仍拒绝 `CLIP_MOTION_MASK_WEB_EXPORT_UNSUPPORTED` 和 `CLIP_ADJUSTMENT_LAYER_WEB_EXPORT_UNSUPPORTED`；保留这些明确拒绝，接入归 ②-c3-b4。Web 优先级较低，但不删除。

## 4. 渲染设计

### 4.1 适用范围、坐标与时间

- 内部调节层：所有当前启用的非历史内部上轨调节层。有内部调节层时，`_admitCompoundGradeTrack` 已令 `useInnerCompositor = true`，包括深度 2 的复合片段。
- 根上轨调节层：非转场、启用、自身效果非恒等，且下方至少有一个非历史复合片段。根调节层作用于根栈已合成的画面（4260–4279），与下方复合片段采用离屏路径还是旧路径无关，因此下方为无调色或单叶非历史复合片段时同样开放。现有测试 `T4: root adjustment only (no path grade) succeeds 0-LSB` 已证明这类根调节层能渲染。这样用户无需先给复合片段加调色就能使用上方调节层蒙版。下方复合片段自身的蒙版仍留给 ②-c3-b3。
- 下方没有复合片段的根调节层保持现有行为；它们自身的 `transform2d` 作为 ②-c3-b5 保留在后续队列。
- 画布宽 `W`、高 `H` 为输出尺寸。原点左上，x 向右，y 向下，正角度顺时针。像素中心 `P = (x+0.5, y+0.5)`，归一化坐标 `((x+0.5)/W, (y+0.5)/H)`。`transform2d.translateX/Y` 与 ②-c3-a 一样直接作用于输出画布像素；`motionMask.curve` 的 `position.x/y` 是画布比例，乘 `W`、`H`。
- 内部调节层使用 `_buildCompoundInnerSteps` 传入的 `localTime = seqTime - clip.timelineRange.start`；进入子序列时 `childSeqTime = clip.sourceRange.start + local`。不再叠加调节层自己的 `sourceRange.start`。DAG 的每个路径节点分别保存自己的结果，禁止用 `_clipLocalTimeSec` 全局查找内部片段。
- 根调节层：直接从当前根轨道 `videoTracks[j]` 的 `items` 取得片段，`local = time - clip.timelineRange.start`（负值取 0），与现有根渲染函数计算强度曲线所用时间一致。交付帧时间已对齐帧网格。
- 有效区间左闭右开。`transform2d` 支持 `hold`、`linear`；专业蒙版曲线支持 `hold`、`linear`、`bezier`。首个关键帧之前保持首值，末个之后保持末值。
- 停用片段、隐藏轨道和无效时间区间沿用现有跳过规则，不解析其新增配置。

### 4.2 双表去重

在 `S1` 增加 `import 'dart:convert';`，并在 `studio_motion_fx` 导入中增加 `ShapeMask`、`KeyframeTrack`、`clipMotionVisualPropertyDefaults`。这些类型均已由 `studio_motion_fx.dart` 导出，不修改该导出文件。

```dart
final class _AdjustmentCoverageInputs {
  const _AdjustmentCoverageInputs({
    required this.spec,
    required this.localTimeSec,
    required this.transform2d,
    required this.motion,
    required this.extraMask,
    required this.extraOpacityTrack,
    required this.needsOverride,
  });
  final ClipAdjustmentLayerSpec spec;
  final double localTimeSec;
  final Map<String, double>? transform2d;
  final ClipMotionMaskSpec? motion;
  final ShapeMask? extraMask;
  final KeyframeTrack? extraOpacityTrack;
  final bool needsOverride;
}

static _AdjustmentCoverageInputs _adjustmentCoverageInputs({
  required String clipId,
  required ClipAdjustmentLayerSpec adjSpec,
  required double localTimeSec,
  required Map<String, double>? transform2d,
  required NormalizedTimelineSnapshot snapshot,
});
```

以 `clipAdjustmentLayersByClipId` 解析出的 `adjSpec` 为准。`M = _clipMotionMaskSpec(clipId, snapshot)`，损坏配置在准入时抛既有 `StudioException`。

1. **形状**：`M?.mask == null` 时 `extraMask = null`。否则比较 `M!.mask!.toJson()` 与 `adjSpec.masks` 中唯一蒙版的 `toJson()`，比较前从各自副本删除 `id`，再 `jsonEncode`。唯一蒙版存在且相同时 `extraMask = null`；不同，或调节层没有蒙版时，`extraMask = M.mask`。羽化或反相不同也属于不同蒙版。
2. **透明度**：`o = M?.visualTracks['opacity']`。`o == null` 时 `extraOpacityTrack = null`。`o` 与 `adjSpec.intensityTrack` 的 `jsonEncode(...toJson())` 相同，也不再乘。否则，若 `o` 所有关键帧值均为 1，视为无额外透明度；其余情况保存为 `extraOpacityTrack`。
3. **裁剪与运动**：`M` 存在非默认裁剪，或存在非恒等的位置、缩放、旋转曲线时，保存 `motion = M`；只有锚点变化不影响几何。阈值与 `applyClipMotionMaskToRgba8` 一致。
4. `needsOverride` 为 `transform2d != null || motion != null || extraMask != null || extraOpacityTrack != null`。仅有调节蒙版、没有上述额外内容时为 `false`，原样把 `adjSpec` 交给现有两个底层函数。
5. 不修改两张输入表。

### 4.3 覆盖计算

新增 `static Float64List? _buildAdjustmentCoverage(_AdjustmentCoverageInputs inputs, int width, int height)`。`!needsOverride` 返回 `null`；否则返回长度为 `width * height` 的 `Float64List`。曲线每帧只求值一次。每个输出像素：

1. `P = (x + 0.5, y + 0.5)`。若有 `transform2d`，按 ②-c3-a 3.5 节逆变换：
   - `ax = anchorX * W`；`ay = anchorY * H`；`rad = rotationDeg.remainder(360) * pi / 180`；
   - `dx = P.x - translateX - ax`；`dy = P.y - translateY - ay`；
   - `A.x = ( cos(rad) * dx + sin(rad) * dy) / scaleX + ax`；
   - `A.y = (-sin(rad) * dx + cos(rad) * dy) / scaleY + ay`。

   无变换时 `A = P`。将 `A - 0.5` 在与最近整数相差小于 `1e-9` 时吸附到该整数，再加回 0.5，消除 90° 旋转的浮点误差。文档变换缩放已由 `validateTransform2d` 保证在 [0.000001, 100]。
2. `A.x < 0 || A.x >= W || A.y < 0 || A.y >= H` 时覆盖为 0。蒙版反相也不会调节到调节层矩形之外。
3. 若 `motion` 含运动变换，对 `A` 再做逆变换，公式同 `applyClipMotionMaskToRgba8`：
   - `mx = anchor.x * W`；`my = anchor.y * H`；
   - `ux = A.x - mx - position.x * W`；`uy = A.y - my - position.y * H`；`theta = rotation * pi / 180`；
   - `B.x = mx + ( ux * cos(theta) + uy * sin(theta)) / scale.x`；
   - `B.y = my + (-ux * sin(theta) + uy * cos(theta)) / scale.y`。

   运动曲线缩放绝对值小于 `1e-6`，或 `B` 越界，覆盖为 0。没有运动变换时 `B = A`。
4. `u = B.x / W`，`v = B.y / H`。裁剪值先限制到 [0,1]；`crop.left + crop.right >= 1` 或 `crop.top + crop.bottom >= 1` 时整层覆盖为 0。保留范围沿用现有闭区间：`u >= crop.left && u <= 1-crop.right && v >= crop.top && v <= 1-crop.bottom`，范围外为 0，反相不改变裁剪。
5. 局部形状覆盖：`adjSpec.masks?.coverageAt(u, v, time: t) ?? 1.0`，再乘 `extraMask?.coverageAt(u, v, time: t) ?? 1.0`，再乘额外透明度 `clamp(evaluate(extraOpacityTrack, t), 0, 1)`。`t` 在 `localTimeSec` 为有限正数时取原值，否则取 0。结果限制到 [0,1]。
6. 正向顺序为「局部蒙版与裁剪 → 蒙版运动曲线 → 调节层 `transform2d`」。这里在逆变换后的连续坐标上直接计算解析覆盖，不对下方图像做重采样，因此下方画面不会移动或变模糊。每层每帧只生成一次覆盖数组，调色和曝光共用；不跨帧缓存。

### 4.4 底层算子：仅增加可选覆盖参数

在 `packages/studio_motion_fx/lib/src/clip_adjustment_layer.dart` 的 `applyClipAdjustmentLayerToRgba8` 和 `blendClipAdjustmentLayerRgba8` 参数末尾，分别增加可选命名参数 `Float64List? coverageOverride`。

- 非正尺寸的既有提前返回、RGBA 缓冲区长度检查保持原顺序。之后、在零透明度或恒等提前返回之前，若 `coverageOverride != null && coverageOverride.length != width * height`，抛 `ArgumentError.value(coverageOverride.length, 'coverageOverride.length')`。
- `coverageOverride == null` 时保持原分支和原输出。
- 非空时跳过无蒙版的快速分支，进入逐像素分支，令 `coverage = coverageOverride[py * width + px].clamp(0.0, 1.0)`，不读取原 `spec.masks`。覆盖值为 NaN 时抛 `ArgumentError`。曝光仍为 `baseStops * coverage`，调色混合仍为 `baseWeight * coverage`。
- 零透明度、零强度的提前返回继续保留。不改任何持久化结构。

### 4.5 内部调节层接线

1. `_CompoundInnerAdjustmentStep` 增加可选 `this.coverage`（`_AdjustmentCoverageInputs?`）。该对象包含变换和去重结果，对应原规划中的 `transform2d` 与 `extraMotion`。
2. `_validateCompoundInnerAdjustmentClip` 改为返回 `_AdjustmentCoverageInputs`：
   - 删除对 `adjSpec.masks` 和 `_hasNonIdentityClipMotionMask` 的拒绝；
   - 非恒等重定时、文档级不支持效果、非 1 倍速、变速曲线继续拒绝；
   - 用 `_compoundContainerTransform(docJson, clip, localTime)` 替换 `_refuseOpaqueInnerOuterTransform`，非法变换抛既有错误；
   - 调用 `_adjustmentCoverageInputs` 并保存；
   - 无论透明度或覆盖是否为 0，保留 LUT 预检 `applyClipColorGradeToRgba8(Uint8List(4), gradeSpec)`，最后返回保存的结果。
   - `_refuseOpaqueInnerOuterTransform` 本身不改。
3. 3022–3036 行保存返回值。调节层变换不加入 `compoundIds`，不修改 `_isolateRecursiveLeafDoc` 或 `_hasOffscreenContainerTransforms`。
4. 给 `_refuseNestedSnapshotEffects`（3785）增加独立命名参数 `Set<String> allowedAdjustmentCoverageIds = const <String>{}`。只从 `plan != null && plan.innerBackgroundRgba8 != null` 的树中递归收集带 `coverage` 的 `_CompoundInnerAdjustmentStep.clipId`；函数名为 `_admittedAdjustmentCoverageIds(_CompoundGradePlan? plan)`。对这些 ID 放行蒙版检查，调节层和其他重定时检查不变。单轨预检（410）、多轨预检（3769）、多轨渲染循环（4045）三处都传入。
   - `_refuseCompoundPathUnsupportedEffects` 使用的 `pathIds` 由容器和普通叶子组成；内部调节层在 `_buildCompoundInnerSteps` 中不会加入 `outLeafIds`。保持该函数不变，叶子或容器上直接挂载的调节层继续拒绝。
5. `_applyInnerAdjustmentStepRgba`：`step.coverage == null` 时不生成覆盖；否则生成一次覆盖。先完整调色并调用 `blendClipAdjustmentLayerRgba8(..., coverageOverride: coverage)`，再用同一覆盖调用 `applyClipAdjustmentLayerToRgba8(..., coverageOverride: coverage)`。调节层透明度仍通过原 `layerOpacity` 传入，每个阶段只乘一次。最后恢复输入中 `alpha == 0` 的原始像素。
6. 合成顺序不变：内部画面自底向上 → 本层调节层 → 容器调色 → 容器蒙版 → 容器变换 → 容器组透明度。父层调节层作用于子容器变换后的画面。

### 4.6 根上轨调节层接线

1. `_compoundRootAdjustmentAbove` 增加 `required List<TimelineVideoPoint> lowerLayers` 和可选 `Map<String, _AdjustmentCoverageInputs>? rootAdjustmentCoverage`。`historical = lowerLayers.any((l) => l.isNestedResolved && l.sourceDocumentJson != null)`。
2. 调节层处于转场（`p.secondary != null`）：保持原检查和原分支，复合片段上方的根调节层转场继续由 ②-c3-d 处理。
3. 非转场且 `historical`：带蒙版或非恒等 `motionMask` 继续拒绝；若根调节层自身有非恒等 `transform2d`，同样拒绝，避免历史复合片段上静默忽略变换。
4. 非转场且非历史：允许蒙版和 `motionMask`，重定时继续拒绝。从 `videoTracks[j]` 的 `items` 取得根调节层片段；找不到时抛 `_nestSnapshotEffectUnsupported`。求值 `_compoundContainerTransform` 和 `_adjustmentCoverageInputs`，写入输出表。不需要覆盖的条目在渲染端仍走直接路径。
5. `_precheckCompoundGradesMultiTrack` 增加可选 `Map<String, _AdjustmentCoverageInputs>? rootAdjustmentCoverage`，多轨入口 3990 行创建本帧局部表传入。该函数当前循环的 `layers` 即 `lowerLayers`。
6. 4261 行现有非转场根调节层分支：若输出表含 `point.clipId`，生成覆盖并传给 `_applyUpperAdjustmentLayerStackRgba`。给后者增加可选 `Float64List? coverageOverride` 并传给两个底层函数；转场调用方不传，行为不变。
7. 根调节层的既有输出规则不变：根画面 alpha 保持不变。完整调色仍在零透明度跳过之前执行，保证非法 LUT 报错。
8. 一个根调节层下方同时有历史和非历史复合片段时，历史检查使整帧失败。位于复合片段下方的根调节层只处理它自己下方的画面，不影响上方复合片段。

### 4.7 预览、导出与其他总清单功能的关系

预览读取 `liveDocument()`；导出读取启动时冻结的 `fixedProjectJson` 和同一导出快照中的两张表。单轨 `call` 与多轨 `_composeStackedVideoTracks` 共用内部渲染。渲染器无跨帧状态，不修改原始文档或导出快照。

- Undo/Redo：复用现有编辑命令，撤销或重做后下一帧按对应数据渲染。
- Agent 时间线路由：Agent 写入同一 `professionalData` 蒙版配置或 `transform2d` 后得到相同结果；不新增 Agent 命令。
- 跨端工程互通与归档：无新字段，沿用现有保存、归档和导出克隆。
- 后台任务中心：现有后台导出任务使用固定快照；导出期间继续编辑不影响该任务。调节层蒙版或变换变化时，沿用现有效果依赖级联，按依赖顺序重跑下游预渲染任务；不改 C50 在途的 `effect_dependency_cascade.dart`。

### 4.8 失败关闭与不做事项

- 所有新增解析和校验在第一次采样前完成。任一多轨预检失败，所有轨道采样次数为 0。透明度为 0、蒙版覆盖为 0 或调节层移出画布时，非法 LUT 仍抛 `CLIP_COLOR_GRADE_LUT_INVALID`。
- 错误码：调节层表中的未知形状、非字符串蒙版、非法羽化或损坏曲线为 `CLIP_ADJUSTMENT_LAYER_INVALID`；运动表中的对应蒙版错误为 `CLIP_MOTION_MASK_INVALID`，损坏运动曲线为 `CLIP_MOTION_CURVE_INVALID`。非法变换保留 `TRANSFORM_PARAMETERS_UNSUPPORTED`、`TRANSFORM_SCALE_RANGE`、`TRANSFORM_ANCHOR_RANGE`、`TRANSFORM_CPU_PROFILE_RANGE`、`KEYFRAME_NOT_ON_FRAME`。`NEST_CYCLE`、`NEST_DEPTH`、`TIMELINE_BACKGROUND_UNSUPPORTED`、`S5_TRACK_STACK_SIZE_MISMATCH`、`CANVAS_RENDER_POLICY_NOT_IMPLEMENTED` 不变。
- 组合错切和组合缩放越界保留投影阶段错误，由 ②-c3-f 统一处理。
- 后续切片完成前继续明确拒绝：嵌套转场和根复合片段转场（②-c3-c/d）、历史 snapshot pin（②-c3-e）、嵌套 0 号底轨调节层和嵌套变速/倒放/定格（②-c3-g）；直接挂在叶子或容器上的启用调节层、未支持的文档级 `mask` 效果。这些都是待处理项，不是冻结功能。
- 不新增蒙版形状编辑、自动跟踪或新的 UI 手柄。

## 5. 严格文件边界

### 5.1 ②-c3-b2：严格 9 个文件

与原规划 5.2 相同，仅把原第 9 项的既有规划文档换成本文新文档，保留已合入的 b1 文档。未写目录的测试位于 `packages/studio_sdk/test/preview_export_consistency/`。

| # | 文件 | 改动 |
|---|---|---|
| 1 | `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart` | 第 4.2、4.3、4.5、4.6 节 |
| 2 | `packages/studio_motion_fx/lib/src/clip_adjustment_layer.dart` | 仅增加可选 `coverageOverride`；`studio_sdk` 外唯一生产改动 |
| 3 | 新增 `packages/studio_sdk/test/preview_export_consistency/group_b_pec_nested_adjustment_mask_20270101_test.dart` | 第 6 节矩阵 |
| 4 | `group_b_pec_compound_clip_inner_adjustment_20270101_test.dart` | 1330–1359 蒙版拒绝改为正向；1361–1427 拆成正向与保留拒绝 |
| 5 | `group_b_pec_recursive_compound_clip_grade_20270101_test.dart` | 1821–1830、1841–1849 改为正向 |
| 6 | `group_b_pec_compound_clip_multileaf_grade_20270101_test.dart` | 1532–1560 改为正向；1605 起根调节层转场拒绝保留 |
| 7 | `group_b_pec_compound_clip_opaque_inner_bg_grade_20261231_test.dart` | 1263–1280 单轨与多轨改为正向 |
| 8 | `group_b_pec_compound_clip_color_grade_20261231_test.dart` | 1339–1370 内部蒙版调节层改为正向，直接挂载调节层拒绝保留 |
| 9 | `docs/plans/2027-01-01-group-b-pec-nested-adjustment-mask-c3b2-r1.md` | 本次新增；编码后追加 RED/GREEN 实测记录 |

旧测试改为正向时，渲染成功，并且输出不同于关闭该蒙版或变换时的输出；恒等关键帧则等于无变换输出。精确像素由新测试覆盖。实现中出现清单外回归，先记录原因、补充规划并重新送审，不擅自扩大范围。

### 5.2 并行切片避让

已核对远端 `HANDOFF.md`，并只读扫描 `/workspace` 下其他工作区（含 `/workspace/studio-*` Git 工作区）的未合入提交、未提交改动和在途规划文档。以下文件与 5.1 交集为空：

- 另一 bot 账号：其 PEC 队列已在 2026-12-31 交棒，无独占进行中文件；其商业化 UI、快捷键和预览画布变换引导文件不触碰。
- PEC ②-c2-b1：`nest_edit.dart`、`nested_compound_editor_controller.dart`、`nested_inner_timeline_i18n.dart`、`nested_inner_timeline_view.dart`、`nested_compound_editor_view.dart`、`workbench_session.dart` 及其测试和规划。
- M65：`streaming_archive_panel.dart`、`preset_thumbnail_preview_grid.dart`、`caption_source_range_crop_panel.dart`、`workbench_theme_switcher_panel.dart` 及新增 i18n 文件；台账上一版登记的 `preset_thumbnail_grid_view.dart`、`explicit_source_caption_crop_panel.dart` 同样不触碰。
- C50：`effect_dependency_cascade.dart`、`registered_keyframe_rows.dart`、`inspector_raster_keyframe_controls.dart` 及新增 i18n 文件。
- A51：`background_task_pipeline_panel.dart`、`background_task_center_panel.dart`、`draft_save_status_pill.dart`、`compact_workbench_drawer.dart`。
- X54：`agent_multistep_composer.dart`、`creation_drafts.dart`、`device_pairing_panel.dart`、`desktop_interaction.dart`。
- M66：`desktop_workbench_shell.dart`、`inspector_section_accordion.dart`、`studio_workbench_inspector.dart`、`workbench_art_inspector_4panels_i18n.dart` 等 UI 文件。

编码、合入和推送前再次 `git fetch` 并核对 `docs/plans/HANDOFF.md`。若其他执行者已认领同一 `S1`，停止重复开发并重新协调；共用 `S1` 的 PEC 子切片串行编码。

## 6. 纯 RED → GREEN 测试矩阵

### 6.1 夹具

新测试从 `group_b_pec_nested_mask_20270101_test.dart` 第 1–1200 行复制所需夹具：`_renderPair`（773）、`_base3LevelDoc`（828）、`_transform`（609）、`_opacity`（569）、`_TransformTestSampler`（687）、`_snapshot`（671）、`_rootStack`（323）、`_trackJson`（943）。额外导入 `extractClipMotionMasksByClipId`、`extractClipAdjustmentLayersByClipId`。不新增共享测试文件。

基准为 8×8、10 fps、4 秒，层级 `nest-outer → seq-mid → nest-inner → seq-grand`。用 `addGrandAdj`、`addMidAdj`、`addRootAdj` 添加 `adj-grand`、`adj-mid`、`adj-root`。默认给 `nest-outer` 加 `_outerGrade`。素材使用纯色和左右分色，便于证明下方画面没有移动。

每个正向用例运行单轨和多轨；根上轨调节层只运行多轨。`_renderPair` 断言预览与固定导出逐字节一致且原文档不变；另在调用前后对两张快照表做 `jsonEncode` 比较。

精确逐像素用例的构造：去掉 `nest-outer` 和 `nest-inner` 的调色，令 `seq-mid`、`seq-grand` 背景为不透明纯色，并使每个非调节叶子都使用与其所在序列背景相同的纯色。这样内部调节层仍会进入离屏路径，而调节前画面是已知纯色。T3 另外使用透明和半透明背景，检查 alpha 为 0 的像素。容器调色组合用例通过对照渲染检查：被蒙版排除的区域等于没有该调节层的输出，蒙版中心等于无蒙版调节层的输出。

独立参考公式写在测试内：
- `linear(c)`：`s = c/255`；`s <= 0.04045 ? s/12.92 : pow((s+0.055)/1.055, 2.4)`。
- `srgb(l)`：`l <= 0 ? 0 : l >= 1 ? 255 : round(255 * (l <= 0.0031308 ? 12.92*l : 1.055*pow(l,1/2.4)-0.055))`。
- 曝光：`effectiveStops = lift * intensity * layerOpacity * coverage`；绝对值 `<= 1e-9` 时保留原字节，否则为 `srgb(linear(c) * pow(2, effectiveStops))`。
- 完整调色：用 `applyClipColorGradeToRgba8` 得到整幅调色结果，再按 `round(base*(1-w) + graded*w)` 混合，`w = clamp(intensity*layerOpacity*coverage, 0, 1)`，阈值沿用现有 `1e-9`；两者叠加时先调色后曝光。
- 硬边居中矩形：`0.25 <= u <= 0.75 && 0.25 <= v <= 0.75`。羽化和其他形状可读取公开 `ShapeMask.coverageAt`（需额外导入），坐标变换由测试自行直写，不调用新增私有函数。

### 6.2 矩阵

| 编号 | 类型 | 操作 | 预期 |
|---|---|---|---|
| **T1 兼容基线** | 兼容，RED 可绿 | 内部与根调节层无蒙版；另传 `mask: 'none'`、仅 `audio.gainDb`；内部和根分别测试静态恒等 `transform2d`；普通片段上方的根蒙版调节层。内部禁用的非恒等变换也在此测试 | 与原无蒙版结果逐字节一致；普通根调节层仍只调节蒙版内 |
| **T2 内部蒙版六形状** | 正向，RED | `adj-grand`、`adj-mid` 分别用 6 种形状；`feather` 0 和 0.2；反相 false/true；分别曝光、完整调色、两者叠加；调节层透明度 0.5 | 与独立参考逐字节一致；硬边蒙版外保留原画面；alpha 不变；上方画面不受影响 |
| **T3 透明背景与层级** | 正向，RED | 内部背景透明、半透明、不透明；`nest-inner` 加 `translateX: 2` 和容器蒙版；内部调节层带矩形蒙版 | alpha 为 0 的输入逐字节不变；内部调节结果随父容器一起变换；父层调节层作用于子容器变换后的位置 |
| **T4 内部调节层变换** | 正向，RED | 有/无蒙版；`translateX: 2`、`scaleX=scaleY=0.5`、`rotationDeg: 90`、非中心锚点、`rotationDeg: 360`；8×4 画布；反相蒙版 | 下方左右分色边界不移动；无蒙版缩小只影响缩小矩形；反相蒙版也不影响调节层矩形外；360° 等于无变换 |
| **T5 关键帧、时间与 DAG** | 正向，RED | `transform2d` 的 `hold`/`linear`；运动曲线 `position.x`、`scale.x`、`rotation`、`crop.*` 的 `hold`/`linear`/`bezier`；`outerSourceStart` 非零；复制 b1 1655 行 DAG 夹具，两个容器以不同源入点引用同一子序列；调节层区间 [1,3) | 每帧按自身局部时间；DAG 两实例各自正确；起点生效，结束时刻不生效 |
| **T6 根上轨调节层** | 正向，RED | `adj-root` 起点 1 秒，分别加蒙版、`motionMask`、静态及关键帧 `transform2d`；其上方再放一层；根调节层移到复合片段下方；无调色非历史复合片段上方；复制单叶旧路径复合片段并在上方加根调节层 | 根局部时间正确；只影响下方已合成画面；上方图层不变；位于复合片段下方的根调节层先调节它下方的画面，随后上方完全不透明的复合片段覆盖该结果 |
| **T7 产品双表去重** | 正向，RED | 同一配置 `{'adjustment': true, 'lift': 0.8, 'mask': 'circle', 'feather': 0.3, 'curve': {'opacity': ...}}` 经两个公开提取函数生成两张表，内部和根各测；另加一组带运动曲线的配置 | 双表结果与只传调节层表逐字节一致；带运动曲线时与独立参考一致，羽化和透明度只应用一次 |
| **T8 不同附加蒙版** | 正向，RED | 调节层为矩形；运动表传圆形，或传同一矩形但羽化/反相不同；另一组只在运动表传蒙版；两组透明度曲线不同 | 覆盖为各项乘积；只在运动表传蒙版时该蒙版生效 |
| **T9 撤销重做与冻结导出** | 正向，RED | 同一帧源依次渲染 A（无蒙版）、B（蒙版+变换）、A、B；导出固定 B 后把活动文档和活动快照改为 A | A、B 重复一致；导出仍为 B；输入数据不变 |
| **T10 非法输入失败关闭** | 失败关闭，部分为 RED | 两张表分别传未知形状、非字符串蒙版、非法羽化、损坏曲线；非法变换缩放、锚点、非帧关键帧；第二轨非法调节层；透明度为 0、覆盖为 0、移出画布时附加 `_badLutGrade` | 错误码符合 4.8，预览和导出均为 0 采样。零透明度、零覆盖和移出画布加非法 LUT 必须得到 `CLIP_COLOR_GRADE_LUT_INVALID` |
| **T11 保留拒绝与停用** | 兼容，RED 可绿 | 0 号底轨调节层；重定时；非 1 倍速；叶子或容器直接挂载调节层；历史 pin；根调节层转场；停用调节层或隐藏轨道携带非法蒙版 | 不支持的配置继续失败且 0 采样；停用或隐藏不影响渲染 |

T10 中当前会被提前拒绝的配置，在 RED 阶段可能得到 `UNSUPPORTED_EDIT_TECHNIQUE`，属于有效的运行期失败；若某项当前已返回正确错误码，允许 RED 阶段通过。T6 中根调节层仅有自身变换而无蒙版时，当前代码会渲染但忽略变换，RED 阶段以像素断言失败。

为保持 RED 阶段零编译错误，T1–T11 只调用现有公开 API。GREEN 实现后，在同一新测试文件追加 **T12**：直接调用两个底层函数，传入长度错误的 `coverageOverride` 应抛 `ArgumentError`；全 1 覆盖应等于无蒙版结果；全 0 覆盖应保留输入；不传参数保持原行为。T12 属于接口回归，不计入 RED 数量。

### 6.3 实施任务

**Task 1：纯 RED**
- 文件：第 5.1 节 #3–#8。
- [ ] `git fetch origin`，核对 `HANDOFF.md` 和 4/4 审查记录。
- [ ] 按 6.1、6.2 新建 T1–T11；同步旧测试：
  - inner_adjustment：用新的 `_InnerAdjSampler(leafMap)` 和 `_render` 渲染蒙版版与去掉蒙版的对照版，断言 `.rgba` 不同。1361 行起把运动蒙版、`translateX: 2` 改为不同；关键帧 `[(Q.of(0), 0.0)]` 为恒等，断言与无变换相同。重定时和非 1 倍速保留 0 采样拒绝。
  - recursive：两处各用 `_renderPair(doc: ..., sampler: _RecursiveSampler(...), frameIndex: 2, grades: ..., adjustments: ...)`，对照去掉 `mask` 的同一调节层；保留 0 号底轨断言。采样素材沿用 1850–1865 行；1821 行保留 `nest-inner` 的 `translateX: 2` 和 `nest-outer` 调色。
  - multileaf：用 `_MultiLeafSampler(leafMap)`，对照调节层删除 `mask`。
  - opaque：用 `m(doc)` 和 `_Sampler(leafHalf)`，对照调节层删除 `mask`，写法同 1296–1309 行。
  - color_grade：用 `_render(_source(d, _solidRgba(8, 8, 200, 90, 40)), snapshot, frame: 3)`（`_source` 见 406 行，`_solidRgba` 见 66 行），分别渲染单轨 `inner` 与多轨 `asMulti(inner)` 的蒙版版和对照版，断言 `.rgba` 不同；直接挂载拒绝保留。这里的 `d` 为当前单轨或多轨文档。
- [ ] 不改 `lib/`，运行：

```bash
export PATH="/workspace/toolchains/flutter/bin:$PATH"
export LD_LIBRARY_PATH="/workspace/toolchains/sqlite-3.54.1:/workspace/agent-foundation-20261125/native/studio_media/build:${LD_LIBRARY_PATH:-}"
cd /workspace/studio-jiujiu-pec-c3b2-20270101/packages/studio_sdk
timeout 120 dart test --concurrency=1 --timeout=30s test/preview_export_consistency/group_b_pec_nested_adjustment_mask_20270101_test.dart
```

  预期退出码 1，零编译错误；正向用例因现有拒绝或像素不符而在运行期失败。编译错误不算有效 RED。记录退出码和通过/失败数。

**Task 2：底层覆盖参数**
- 文件：`packages/studio_motion_fx/lib/src/clip_adjustment_layer.dart`。
- 产出：4.4 节两个函数新增的 `Float64List? coverageOverride`。
- [ ] 按 4.4 修改两个函数。
- [ ] 在仓库根运行 `timeout 120 dart analyze packages/studio_motion_fx/lib/src/clip_adjustment_layer.dart`，预期 `No issues found!`。
- [ ] 在 `packages/studio_motion_fx` 运行 `timeout 120 dart test --concurrency=1 --timeout=30s test/clip_adjustment_layer_20261231_test.dart`，预期退出码 0。

**Task 3：内部调节层**
- 文件：`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`。
- 依赖：Task 2 的两个底层函数。产出：4.2–4.5 节的 `_AdjustmentCoverageInputs`、`_adjustmentCoverageInputs`、`_buildAdjustmentCoverage`。
- [ ] 实现去重、覆盖计算和内部调节层接线。
- [ ] 运行 Task 1 的测试命令；此时根调节层新增用例仍可失败，内部用例应全部通过。

**Task 4：根上轨调节层**
- 文件：同一 `S1`。
- 依赖：Task 3 的覆盖计算器。
- [ ] 按 4.6 实现根预检、输出表和渲染接线。
- [ ] 追加 T12，运行 Task 1 命令，预期退出码 0。

**Task 5：回归、记录与提交**
- [ ] 运行 6.4。失败时用 `systematic-debugging` 定位，修复后重跑失败文件及受影响文件。
- [ ] 将 RED/GREEN 实际结果追加到本文修改记录。
- [ ] 再次 `git fetch origin` 并核对 `HANDOFF.md`。只 `git add` 第 5.1 节的 9 个文件，用 `git -c user.name='Grok Bot' -c user.email='grok-bot@example.invalid' commit` 本地提交，送 4/4 代码复测。

### 6.4 静态分析与逐文件串行回归

新克隆若缺少包配置，先在仓库根运行 `flutter pub get --offline`；生成的依赖缓存不提交。

```bash
export PATH="/workspace/toolchains/flutter/bin:$PATH"
export LD_LIBRARY_PATH="/workspace/toolchains/sqlite-3.54.1:/workspace/agent-foundation-20261125/native/studio_media/build:${LD_LIBRARY_PATH:-}"
cd /workspace/studio-jiujiu-pec-c3b2-20270101
mapfile -t changed < <(git diff --name-only HEAD -- '*.dart'; git ls-files --others --exclude-standard -- '*.dart')
timeout 120 dart analyze "${changed[@]}"

cd /workspace/studio-jiujiu-pec-c3b2-20270101/packages/studio_motion_fx
timeout 120 dart test --concurrency=1 --timeout=30s test/clip_adjustment_layer_20261231_test.dart

cd /workspace/studio-jiujiu-pec-c3b2-20270101/packages/studio_sdk
for f in \
  test/preview_export_consistency/group_b_pec_nested_adjustment_mask_20270101_test.dart \
  test/preview_export_consistency/group_b_pec_nested_mask_20270101_test.dart \
  test/preview_export_consistency/group_b_pec_compound_container_transform_20270101_test.dart \
  test/preview_export_consistency/group_b_pec_recursive_compound_clip_grade_20270101_test.dart \
  test/preview_export_consistency/group_b_pec_compound_clip_inner_adjustment_20270101_test.dart \
  test/preview_export_consistency/group_b_pec_compound_clip_multileaf_grade_20270101_test.dart \
  test/preview_export_consistency/group_b_pec_compound_clip_color_grade_20261231_test.dart \
  test/preview_export_consistency/group_b_pec_compound_clip_opaque_inner_bg_grade_20261231_test.dart \
  test/group_b_i007_step2_nest_render_sdk_20261230_test.dart \
  test/preview_export_consistency/clip_motion_mask_compositor_pec_20261228_test.dart \
  test/preview_export_consistency/clip_adjustment_layer_compositor_pec_20261231_test.dart \
  test/preview_export_consistency/group_b_pec_adjustment_layer_full_grade_20261231_test.dart \
  test/preview_export_consistency/group_b_pec_upper_adjustment_geometric_transitions_20270101_test.dart \
  test/preview_export_consistency/group_b_pec_native_transition_adjustment_layer_20261231_test.dart \
  test/transform_keyframe_render_test.dart
do
  timeout 120 dart test --concurrency=1 --timeout=30s "$f" || break
done

cd /workspace/studio-jiujiu-pec-c3b2-20270101/packages/studio_editor_ui
timeout 120 flutter test --no-pub --concurrency=1 --timeout=30s test/group_b_pec_product_snapshot_compound_inner_leaves_20261231_test.dart
```

预期静态分析 `No issues found!`，SDK 与 `studio_motion_fx` 测试全部退出码 0。`transform_keyframe_render_test.dart` 有一个既有跳过项。UI 产品测试只读运行；②-c3-b1 记录过既有失败 `T4: recursive compound nest collects inner clips but refuses rendering`（`+35 -1`）。若仍失败，对照同基线如实记录；其他失败，包括该测试中因本切片改变的根调节层断言，都视为回归，先补充规划再处理。

## 7. 验收口径

- 通过条件：4/4 规划审查、有效纯 RED、全部新增测试 GREEN、静态分析无问题、串行回归符合 6.4、改动仅限 9 个文件、代码 4/4 复测。
- 仅限云端 Linux 编码前 RGBA 静态分析与串行 Dart/Flutter 测试。0-LSB 只指这些测试中同尺寸输出的预览与固定导出。
- 不宣称物理真机验收、真实桌面 `libstudio_media.so` 或 `studio_media.wasm` 最终链接产物像素 0-LSB、Web 导出、跨重启落盘、跨机网络实测、付费接口、模型权重下载、商店发行或六端全量测试通过；不宣称 PEC 整体达成、I-023 关闭、默认导出启用 limiter（`defaultExportUsesLimiter == false`）、直接 RTC 可用或任意 ASS 无损往返。

## 8. Studio 全局总清单（完整保留，互不替代）

- **组 A（2026-12-18 五项）**：
  1. Undo/Redo（含面板会话与剪映交互对齐）；
  2. Agent 时间线路由；
  3. 跨端工程互通与归档；
  4. 后台任务中心（明确记录接入了哪些业务功能；前置叠加效果变化后按依赖顺序重跑下游任务）；
  5. 全量测试（待全部功能与 UI 收口后执行）。
- **组 B（四项主线）**：
  1. 时间线预览与导出一致（PEC），包括 ②-c2、②-c3 全部子切片，以及桌面/WASM 像素一致性和平台端口 I-016–I-020；
  2. 美术设计与商业化 UI 工作台；
  3. 音频 / 字幕 / 跨端三条专项线收口；
  4. 六端全量可视化交互测试：iOS、Android、Windows、Linux、macOS、Web 各 ≥10000 条互不相同、覆盖全量功能的真实可视化交互用例；先完成跨平台用例设计目录，再按平台分别落地和执行。等待其他功能与 UI 工作完成后再继续，避免返工。Web 降低优先级，但不删除、不标为通过。
- **2026-12-31 两项商业化总清单**：
  1. 全站多语言接入：将 `studio_i18n_a11y` 5 语种 `zh-CN`/`en`/`ja`/`es`/`ar` 与 RTL 逐步接入主工作台及各面板，替代硬编码文案；
  2. 多皮肤动态令牌：深色 / 浅色 / 高对比度 + 品牌强调色预设，将 `EditingBayTokens` 静态色值升级为可动态切换的 ThemeExtension / 令牌层。

## 9. 保留的后续 PEC 队列

- **②-c2-b2..b5 / ②-c2-c..g**：嵌套复合片段编辑界面的其余切片；基线时 ②-c2-b1 正在代码复测。
- **②-c3-b3**：将叶子与容器蒙版扩展到无调色复合片段和深度 2 透明单叶快速路径，并同步 UI 产品快照测试。
- **②-c3-b4**：Web 导出接入嵌套蒙版与调节层渲染。
- **②-c3-b5**（本文新增登记）：下方没有复合片段的普通根调节层，也读取自身 `transform2d` 和运动曲线，使全应用调节层行为一致；单独规划审核。
- **②-c3-c**：嵌套内部线性叠化 `dissolve`。
- **②-c3-d**：其余嵌套转场、根序列上参与转场的复合片段、复合片段上方根调节层转场。
- **②-c3-e**：历史 snapshot pin 的调色与调节层。
- **②-c3-f**：组合错切（`NEST_TRANSFORM_SHEAR`）及旧路径变换统一核对。
- **②-c3-g**：嵌套 0 号底轨调节层、I-007 嵌套变速。
- **④、⑤**：桌面与 WASM 像素一致性和平台端口 I-016–I-020；功能与 UI 全部收口后的全量测试。

## 10. 修改记录

| 版本 | 日期（Asia/Shanghai，UTC+8） | 内容 |
|---|---|---|
| R1 | 2027-01-01 | 基于 `f6b6f674` 新建纯规划。对照已合入的 ②-c3-a、②-c3-b1 规划和当前代码，区分已实现与未实现；沿用 ②-c3-b2 原定义和 9 文件边界，文档项改为本文；明确根调节层作用于根栈合成结果，因此也覆盖无调色非历史复合片段；补充连续覆盖计算、旧测试当前行号、双表去重细节和串行回归；登记普通根调节层变换为 ②-c3-b5。保留全部总清单。未改代码，未运行测试，待 4/4 审查。 |
| R2 | 2027-01-01 | 规划 4/4 通过后在 `/workspace/studio-jiujiu-pec-c3b2-20270101` 实现。开工与提交前 `git fetch`，`origin/feat/studio-foundation-20261125` 仍为 `f6b6f674`，`HANDOFF.md` 未出现占用本切片 9 文件的新认领。纯 RED：新测试零编译错误，退出码 1，`+1 -15`；五个旧测试改为正向断言后均为运行期失败：inner_adjustment `+17 -2`，recursive `+5 -1`，multileaf `+21 -1`，opaque `+65 -2`，color_grade `+39 -1`。GREEN：新增覆盖计算、内部与根上轨调节层接线，并追加 T12。实现后修正测试夹具：T3 中 `nest-inner` 的矩形容器蒙版在自身 `translateX: 2` 之前生效，可见区域由 x=2..5 移到 x=4..7，断言改为该平移后的可见区与完整调节一致、区外与未调节一致；T5 的 `outerSourceStart: 1s` 同时把外层时长改为 3s，避免 `SOURCE_OUT_OF_RANGE`；T10 的 scaleX=0、anchorX=2 和未知参数在解析 `fixedProjectJson` 时被 schema 以 `SCHEMA_UNION` 拒绝且采样为 0，早于 `validateTransform2d` 的语义错误码；T11 把 `adj-grand` 换到 0 号底轨，而不是把调节层挂到叶子 `leaf-v1`。color_grade 的 `asMulti` 会在复合片段上方加入不透明 `plain-top`，盖住内部调节差异，因此该用例把新增轨道放到复合片段下方后再比较多轨。为满足静态分析零问题，删除已无调用点的 `_refuseOpaqueInnerOuterTransform`（规划写明该函数本身不改，但其唯一调用已按规划替换），并去掉新测试中未使用的复制夹具和导入。新套件 `+17` 全部通过，含 T12。`dart analyze` 对改动 Dart 文件：`No issues found!`。串行回归（`--concurrency=1 --timeout=30s`）退出码均为 0：`studio_motion_fx` clip_adjustment_layer `+5`；nested_mask `+16`；container_transform `+23`；recursive `+6`；inner_adjustment `+19`；multileaf `+22`；color_grade `+40`；opaque `+67`；i007 step2 `+3`；clip_motion_mask compositor `+6`；clip_adjustment_layer compositor `+3`；adjustment full grade `+5`；upper geometric transitions `+6`；native transition adjustment `+6`；`transform_keyframe_render_test.dart` `+0 ~1`，既有跳过（缺少原生库）。只读 UI 产品快照测试 `+35 -1`，唯一失败仍是既有 `T4: recursive compound nest collects inner clips but refuses rendering`。未推送，未合并，未改共享检出。代码待 4/4 复测。 |
