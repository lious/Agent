# Web wasm 导出缺口（2026-12-11）

记录 `apps/studio_web` 经同一份 `studio_media.cpp` wasm（`sm_preview` / `sm_export`）的导出限制。不宣称预览与导出一致，不标 Web 产品验收通过。

## 已接线（产品壳）

- `ensureStudioMediaWasmHostReady` → `tryCreateWasmProgramCompositor` → session `programCompositor`
- `registerWasmEncodeS1Override` → `encodeS1ProgramFrameSequence` Web 路径走 `sm_export`（非 WebCodecs）
- `renderOutputDirectory: 'web-export:/studio-renders'`（虚拟根，无 dart:io）
- 导出 override 对 delivery frame 0：`composePixels` 与 `preEncoderSamples` 字节对照，结果写入 `preEncoderMatchMonitorComposePixels`

## 多轨拒绝原因

`sm_export` 段配方是**单活动段**时间线：按 `startFrame`/`frameCount` 推进，同一时刻只取一个 segment；`secondary` 仅用于段内 dissolve/luma wipe，不是 S5 多轨堆叠。

监视器多轨可走 Dart `S1NativeCpuFrameSource` / S5 stack + 每轨 `sm_preview`。Linux IO 导出用逐帧 `composePixels` 再 ffmpeg 编码，因此能带上多轨堆叠结果。

Web wasm 导出若映射为多个重叠 segment，`sm_export` 不能表示堆叠；若改为逐帧 compose 再喂编码器，需要另一条「原始帧序列」配方（当前 `sm_export` 没有）。因此 Web 仍诚实拒绝：

- `S5_MULTI_VIDEO_TRACK_NOT_IMPLEMENTED`（与产品多轨未实现码一致）

**结论：** 不能仅靠现有原生 `sm_export` 支持完整多轨堆叠导出；缺口记下，未谎称支持。

## 其他诚实拒绝

| 码 | 含义 |
|----|------|
| `WEB_WASM_MEDIA_URI_MISSING` / `WEB_WASM_MEDIA_BYTES_MISSING` | 缺媒体 URI 或未快照字节 |
| `WEB_WASM_EXPORT_TIMELINE_GAP` | 段间时间线空洞（sm_export 不能表示 gap） |
| `WEB_WASM_EXPORT_DURATION_SHORT` | 段覆盖短于请求帧数且无法单段延长 |
| `WEB_WASM_EXPORT_RETIME_NOT_MAPPED` | 非 linear-1x 的 retime（piecewise/curves）尚未映射进 segment |
| `SEGMENT_OVERLAP_OR_RANGE` | 段重叠 |
| `UNSUPPORTED` 族 via `RetimeMap` | 曲线等既有拒绝 |

## 复杂片段 / 转场

`sm_export` 支持 segment.`secondary` + `mixFramesQ16` / `lumaWipe`。产品 NLE 转场/叠化项尚未映射进该配方；监视器 `composePixels`/`sm_preview` 路径可另议。未映射则不静默降级。

## 与 harness 的关系

Chrome `browser_harness.html` 证明同一 wasm 上 preview 与 export preEncoder 样本可对齐；**不是**完整 Flutter Web 界面端到端，也不是产品 Web 验收通过。

## Flutter Web 完整界面（本轮尝试）

`flutter build web`（release 与 debug，`--no-wasm-dry-run`）在本工作树 **干净 HEAD `f4b03883` 与本轮改动后均失败**：

- dart2js：`package:sqlite3` FFI `external`（Only JS interop members may be external）
- 导入链经 `studio_sdk` → `studio_store` / `studio_media`（及 peer_io、text_shaper）进入 Web 编译图
- 预存阻塞，不是本轮 wasm 接线引入；未改 `user_version` / store schema 来绕开

因此本轮 **没有** 跑通「完整 Flutter Web 界面：导入 → 节目监视器 composePixels → 导出」点击链。产品壳侧导出闸门与 wasm encode override 已接线；对照证据仍来自 browser harness（非产品 UI）。

## Flutter Web 编译（续 2026-12-11）

对照临时 worktree `4973a2de^`（`f528dfa1`）：**当时能** `flutter build web`。
失败是 wasm 接线后 `apps/studio_web` 经 `wasm_program_compositor` → `studio_sdk` 桶拉进
`dart:ffi`/`dart:io`（`studio_media`、`atomic_file`、store、peer_io 等）引入的，不是更早预存。

修复：

- `packages/studio_media`：`studio_media_io.dart`（FFI）/ `studio_media_stub.dart`；barrel 默认 IO，`dart.library.js_interop` → stub；`stream_document.dart` 纯 Dart
- `packages/studio_store/atomic_file`：同样默认 IO / js_interop stub
- `wasm_program_compositor.dart`：只直接 import `s1_native_cpu_frame_source.dart` + `preview_cache.dart`

结果：`flutter build web --debug` 通过；Chrome 打开 build/web 见 `flutter-view`、`studioMediaWasmHost`、`__studioWebWasmCompositorBound=true`。
完整导入/监视器/导出点击链与编码前样本对照仍未在 Flutter UI 内自动化（卡在无障碍语义/人机路径，非编译）。

## 2026-12-11 Asia/Shanghai — program YUV420 convert not wired on Web

`apps/studio_web/lib/wasm_program_compositor.dart` constructs `S1ProgramCompositor` without `rgbaToYuv420` / `yuv420ToDisplayRgba`. Linux product paths (studio_demo + studio_sdk encodeS1) now inject native converters. Web remains low priority (user t581u): no wasm convert invented. Product Web export that reaches `encodeS1ProgramFrameSequence` will refuse with `S1_PROGRAM_YUV420_CONVERSION_UNAVAILABLE`. Not a consistency claim; not implemented.
