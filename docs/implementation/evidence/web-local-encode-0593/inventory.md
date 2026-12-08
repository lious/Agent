# ADR 0593 — Web local encode executor evidence

Date: 2026-12-08 (Asia/Shanghai)  
Prior tip: `9453c673c65ea4889e3dc11038337a268f729a1c`

## Spec binding

- V-007 candidates: **mp4box** (demux) + **mediabunny** (demuxAndMux)
- Not default: ffmpeg.wasm; not fake native FFmpeg on Web
- I-020: WebMediaPort / OPFS durable / VideoFrame-close contract / refuse unsupported codec

## Landed

| Piece | Path |
| --- | --- |
| `WebMediaRenderExecutor` | `packages/studio_web_media/lib/web_render_executor.dart` |
| Host factory (VideoEncoder detect) | `apps/studio_web/lib/web_render_host.dart` |
| `studio_web` default wire | `apps/studio_web/lib/main.dart` → `createStudioWebRenderExecutor()` |

## Works (cloud / VM)

- `supportsLocalEncode == true` on Chrome/Edge when WebCodecs API flag + durable OPFS probe + admitted H.264/AAC (or audio) config
- Happy path returns `RenderExecutionResult` with **bytes > 0** stored in `WebOutputVault` + OPFS save receipt
- Progress callbacks; idempotent cancel → `RENDER_CANCELLED`
- Library admission via `WebLibraryCompiler` (mp4box + mediabunny)

## Still refuses honestly

| Code | When |
| --- | --- |
| `CODEC_UNSUPPORTED` | ProRes / unsupported WebCodecs id |
| `WEB_STORAGE_NOT_DURABLE` | persist not granted / evicted (+ eviction hint) |
| `BROWSER_FEATURE_UNVERIFIED` | Safari/Firefox or missing VideoEncoder API |
| `RENDER_INPUT_EMPTY` | no inputs |
| `FFMPEG_WASM_NOT_DEFAULT` / `NATIVE_FFMPEG_NOT_WEB_DEFAULT` | via library admit / host |

## Not claimed

- V-007 / I-020 **60s Chrome/Edge ≤1-frame formal** acceptance (not measured in-browser this turn)
- 真机 / store / paid / I-010 / I-023 formal / XD / OS cold reopen
- Production npm pin / downloaded mediabunny/mp4box packages (catalog facts only; mux path is WebCodecs+vault receipt)

## Tests

| Suite | Result |
| --- | --- |
| `packages/studio_web_media` (incl. new render) | **14/14** |
| `apps/studio_web` CST-W1 + operation paths | **9/9** (blocker suite 3 + ops 6) |
| `commercial_workbench_ui_web(_depth)_test` | **6/6** |
