# I-010 OpenType 整形与 SDF 路径合同（C.5 addendum）

这是用户授权（t177u / t172u，经啾啾书面转达）的**新准入合同**，用来把 s4 / s6 与 I-010 仍关闭的 FreeType + HarfBuzz 整形、确定性 glyph-run、GPU SDF/MSDF 以及描边/模糊/阴影补成可执行接口。本文是独立 addendum，**不回写、不改写**原规格快照（包括 `docs/studio/spec`、work-items、`page-data.json`、`page-source.canvas.tsx` 与 SHA256SUMS）。

合同来源只使用官方规划归档中的四份规划：

1. `docs/studio/spec/FULL-SPEC.md`（其中 s4 `textStyle` / `TextNode`、s6 预览与导出同一语义图且禁止另拼 `drawtext`，以及 s7b 仅作为依赖/SBOM **候选**章节被引用，不作为已落地许可证据）
2. `docs/studio/tasks/work-items.json` 的 I-010 任务合同
3. `docs/studio/reference/page-data.json`
4. `docs/studio/reference/page-source.canvas.tsx`

不发明第五个产品表面，不打开 I-004 attach，不打开源字幕区间裁切或 MP4/预览烧录，不把 I-010 标 complete，不宣称任意 ASS 效果往返无损。

## 职责划分

- **FreeType**：字体加载、Bezier 轮廓、复合字形、曲线平化、（可选）光栅。轮廓平化不属于 HarfBuzz。
- **HarfBuzz**：OpenType 整形，执行 GSUB/GPOS、连字、marks；以 FreeType face 作为 font functions 后端。
- **FriBidi**：Unicode 双向算法的 run 切分与段落方向。HarfBuzz 按 run 方向整形；L2 重排在 **run** 粒度进行，避免把已经是视觉序的 RTL run 再反序一次。FriBidi 以动态链接使用，许可是 LGPL-2.1-or-later，不是 s7b 已接纳证据。
- 颜色字体只按规划已有名称报告：**COLR**、**sbix** / **CBDT**、**SVG**。不发明「三色 / 十色彩」，本批不绘制颜色字形图层。

## API / 类型

共享入口仍是 `packages/studio_text_shaper`。

- `OpenTypeFontRegistry`：在 C.4 `FontRegistry` 之外保留字体字节，供本地引擎使用。仍只接受显式 `fontRef` / 字体字节 SHA-256（`sha256:` + 64 位小写十六进制）。禁止系统默认字体。
- `OpenTypeShapeRequest`：包装 C.4 `ShapeRequest`，并增加 `script`、`language`、`direction`（`ltr` / `rtl` / `auto`）。
- `OpenTypeTextShaper.shape`：调用本地 `libstudio_text_shaper.so`（FreeType + HarfBuzz + FriBidi）。Linux 官方测试必须实际执行该引擎；若库不存在，抛出 `ENGINE_BACKEND_UNAVAILABLE`，不得静默退回 C.4 冒充 OpenType 结果。
- `OpenTypeShapedText`：在共享 `ShapedText` / `TextNode(cueId, glyphRunHash)` 之上记录引擎版本、GSUB/GPOS 是否执行、连字是否发生、bidi 是否重排。
- 预览与导出仍走同一 `SharedTextGraph`；组装 FFmpeg `drawtext` 仍是 `FFMPEG_DRAWTEXT_FORBIDDEN`。
- C.4 `SharedTextShaper` 保持 `deterministicShapingClaimed = false`，不被本批改写。

## 确定性

`glyphRunHash` 在本路径使用规范 payload `studio.glyphRun.v2`，除文本、样式度量、量化位置、font hash 和 glyph id 外，还包含 **engineId**（FreeType / HarfBuzz / FriBidi 版本）以及 script / language / direction。

确定性声明的边界是：**同一文本、样式、fontRef/字体字节、script/language/direction，以及同一已记录引擎版本**，得到稳定的 glyph-run / `glyphRunHash`。不宣称：

- 跨引擎升级后的 hash 不变
- 任意 GPU 上栅格 bit 一致
- 任意 ASS 效果往返无损
- 真机硬件验收通过

## SDF / MSDF、描边、模糊、阴影

SDF/MSDF 的主要目的是**任意字号仍然清晰**。描边、模糊、阴影从同一距离场导出。

- CPU 参考路径由 `SdfGenerator` / `SdfCompositor` 实现，官方测试必须执行。
- GPU 路径是 GLES2 着色器合同（`kGlyphSdfFragmentSource` / `studio_sdf_gpu_render`）。在本 Linux 箱上经 Mesa llvmpipe pbuffer 实测；这是软件实现的 GLES 路径，不是真机 GPU 验收，也不要求与 CPU 参考 bit 一致（只比较容差）。
- 若没有可用的 EGL/GLES 上下文，官方测试必须以 `GPU_CONTEXT_UNAVAILABLE` 或等价错码 **诚实 skip**，不得伪造 GPU 结果。

## 错码

沿用且不改变已有含义：`SYSTEM_FONT_DEFAULT_FORBIDDEN`、`FONT_REF_REQUIRED`、`FONT_HASH_MISMATCH`、`FONT_NOT_REGISTERED`、`FONT_BYTES_INVALID`、`TEXT_STYLE_INVALID`、`LAYOUT_RECT_INVALID`、`SAFE_AREA_INVALID`、`SAFE_AREA_VIOLATION`、`FFMPEG_DRAWTEXT_FORBIDDEN`。

本批新增或明确使用：

- `ENGINE_BACKEND_UNAVAILABLE`：本机引擎库不存在、无法加载或初始化失败
- `GPU_CONTEXT_UNAVAILABLE`：没有可用的 EGL/GLES 上下文
- `GPU_SHADER_COMPILE_FAILED`：官方着色器编译或链接失败

## 证据期望

官方新测试位于 `packages/studio_text_shaper/test/text/shaping/i010_opentype_shaping_test.dart`。冻结的 C.4 / 2.94 / 2.95 测试与证据哈希不得改写。`tools/acceptance/run_task.py` 路由不改。I-010 仍为 partial，`fullTaskComplete=false`。FreeType / HarfBuzz / FriBidi 的版本与许可见 `docs/implementation/third-party/freetype-harfbuzz-fribidi.md`。
