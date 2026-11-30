# I-010 Web/WASM 整形引擎合同（C.6 addendum）

这是用户授权（t185u / t186u，经啾啾书面转达）的**新准入合同**，用来把 C.5 ADR 已写明的后续切片——同一 Dart 合同上的 Web/WASM 引擎——补成可执行接口。本文是独立 addendum，**不回写、不改写**原规格快照，也不改写 C.5 addendum（包括 `docs/studio/spec`、work-items、`page-data.json`、`page-source.canvas.tsx` 与冻结证据哈希）。

合同来源只使用官方规划归档中的四份规划，以及已落地的 C.4 / C.5 Dart 合同：

1. `docs/studio/spec/FULL-SPEC.md`（其中 s4 `textStyle` / `TextNode`、s6 预览与导出同一语义图且禁止另拼 `drawtext`，以及 s7b 仅作为依赖/SBOM **候选**章节被引用，不作为已落地许可证据）
2. `docs/studio/tasks/work-items.json` 的 I-010 任务合同
3. `docs/studio/reference/page-data.json`
4. `docs/studio/reference/page-source.canvas.tsx`

不发明第五个产品表面，不打开 I-004 attach，不打开源字幕区间裁切或 MP4/预览烧录，不把 I-010 标 complete，不宣称任意 ASS 效果往返无损，本批不绘制颜色字形，也不做真机或硬件 GPU 验收。

## 职责划分

- **FreeType（wasm32 静态编译）**：字体加载、Bezier 轮廓、复合字形、曲线平化。轮廓平化不属于 HarfBuzz。
- **HarfBuzz（wasm32 静态编译，以 FreeType face 作为 font functions 后端）**：OpenType 整形，执行 GSUB/GPOS、连字、marks。
- **FriBidi（wasm32 静态编译）**：Unicode 双向算法的 run 切分与段落方向。L2 重排仍在 run 粒度进行。FriBidi 在 WASM 模块中是静态链接，许可是 LGPL-2.1-or-later；对应源与重新链接路径见第三方说明，不是 s7b 已接纳证据。
- 颜色字体只按规划已有名称报告：**COLR**、**sbix** / **CBDT**、**SVG**。不发明「三色 / 十色彩」，本批不绘制颜色字形图层。

## API / 类型

共享入口仍是 `packages/studio_text_shaper` 里已落地的 `OpenTypeTextShaper` / `OpenTypeShapeRequest` / `OpenTypeShapedText` / `TextNode(cueId, glyphRunHash)`。

- 新增引擎接口 `OpenTypeEngine`。Linux FFI 后端 `OpenTypeNativeEngine` 实现该接口，行为与 C.5 一致。
- `OpenTypeWasmEngine`（Dart VM / 官方 Linux 测试）通过 Node 宿主加载 `studio_text_shaper.wasm`。
- `OpenTypeWasmEngineWeb`（dart2js / 浏览器）在 `studioOtWasmHost.init` 完成后调用同一模块的同步 `shapeSync`。
- 在 VM 上，`OpenTypeTextShaper(registry)` 的默认引擎仍是 Linux native，避免改写已有 C.5 调用方。官方 C.6 测试显式注入 WASM 引擎。
- 若 WASM 模块不存在、无法构建或无法加载，抛出 `ENGINE_BACKEND_UNAVAILABLE`，不得静默退回 Linux `.so` 或 C.4 冒充 Web/WASM 结果。
- 预览与导出仍走同一 `SharedTextGraph`；组装 FFmpeg `drawtext` 仍是 `FFMPEG_DRAWTEXT_FORBIDDEN`。
- C.4 `SharedTextShaper` 保持 `deterministicShapingClaimed = false`，C.5 冻结测试不被本批改写。

## 确定性

`glyphRunHash` 仍使用规范 payload `studio.glyphRun.v2`。WASM 路径的 `engineId` 形如 `freetype/2.13.3 harfbuzz/10.2.0 fribidi/1.0.16 wasm32`。

确定性声明的边界是：**同一文本、样式、fontRef/字体字节、script/language/direction，以及同一已记录 WASM/引擎版本**，得到稳定的 glyph-run / `glyphRunHash`。不宣称：

- 与 Linux `.so` 路径的 hash 相同（`engineId` 含 `wasm32` 标签，这是预期差异）
- 跨引擎升级后的 hash 不变
- 任意 GPU 上栅格 bit 一致
- 任意 ASS 效果往返无损
- 真机或有头浏览器验收通过

## 本箱如何验证 Web

官方新测试位于 `packages/studio_text_shaper/test/text/shaping/i010_web_wasm_shaping_test.dart`。它们在本 Linux 箱上：

1. 用 Emscripten 将同一 C 合同与已钉扎的 FreeType / HarfBuzz / FriBidi 编译为 `wasm32-unknown-emscripten` 模块；
2. 通过 `native/studio_text_shaper/wasm/studio_ot_wasm_host.js` 在 Node 中加载该 JS+WASM（与浏览器将加载的是同一模块）；
3. 走完整的 Dart `OpenTypeTextShaper` 合同，包括 GSUB/GPOS、连字、双向重排、v2 hash、fallback、safeArea 与 TextNode。

本箱没有作为准入条件运行有头浏览器。若要在浏览器中使用，需先加载生成的 `studio_text_shaper.js` / `.wasm` 与宿主，再调用 `studioOtWasmHost`。不得把 Node 宿主运行写成真机或浏览器硬件验收。

## 错码

沿用且不改变已有含义：`SYSTEM_FONT_DEFAULT_FORBIDDEN`、`FONT_REF_REQUIRED`、`FONT_HASH_MISMATCH`、`FONT_NOT_REGISTERED`、`FONT_BYTES_INVALID`、`TEXT_STYLE_INVALID`、`LAYOUT_RECT_INVALID`、`SAFE_AREA_INVALID`、`SAFE_AREA_VIOLATION`、`FFMPEG_DRAWTEXT_FORBIDDEN`、`ENGINE_BACKEND_UNAVAILABLE`。本批不新增颜色字体绘制或硬件 GPU 错码。

## 证据期望

官方新测试位于 `packages/studio_text_shaper/test/text/shaping/i010_web_wasm_shaping_test.dart`。冻结的 C.5 / C.4 / 2.94 / 2.95 测试与证据哈希不得改写。`tools/acceptance/run_task.py` 路由不改。I-010 仍为 partial，`fullTaskComplete=false`。FreeType / HarfBuzz / FriBidi 的 WASM 版本与许可见 `docs/implementation/third-party/freetype-harfbuzz-fribidi-wasm.md`。
