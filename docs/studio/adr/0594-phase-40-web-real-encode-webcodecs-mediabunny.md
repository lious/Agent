# ADR 0594 — Real Web encode: WebCodecs VideoEncoder + mediabunny mux

- **Status**: Accepted (implemented / in progress; 60s formal still open)
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Prior tip**: `17f7616ab75d637c148a664260b58cc362e04586` (ADR 0593)
- **Authorization**: user authorized deepen Web local encode beyond synthetic receipt
- **Deepens**: ADR 0593 (retires `studweb1|…` + 0x5a padding happy path)

## Decision

1. Introduce injectable `WebEncodePipeline` behind `WebMediaRenderExecutor`.
2. Browser host uses `BrowserJsWebEncodePipeline` → `window.studioWebEncode`
   (`apps/studio_web/web/studio_web_encode.mjs`): **WebCodecs `VideoEncoder`**
   + **mediabunny@1.66.5** `Mp4OutputFormat` / `BufferTarget` (V-007 pin).
   Not ffmpeg.wasm. Not native FFmpeg.
3. VM / widget tests inject `FixtureWebEncodePipeline` with Chrome-spike
   fixture `tiny-avc-webcodecs-mediabunny.mp4` (real ISO BMFF `ftyp`).
4. Executor **refuses** synthetic `studweb1` receipts and non-`ftyp` mp4
   outputs (`WEB_ENCODE_SYNTHETIC_FORBIDDEN` / `WEB_ENCODE_NOT_MP4` /
   `WEB_ENCODE_FIXTURE_INVALID`).
5. Cancel remains idempotent; pipeline honors `isCancelled`.
6. Vendored mediabunny min bundle under `apps/studio_web/web/vendor/`;
   loaded from `index.html` as ES module.
7. Chrome headless spike evidence under
   `docs/implementation/evidence/web-real-encode-0594/` (`formal60sClaimed=false`).
8. Do **not** mark V-007/I-020 60s formal complete. Do **not** rewrite frozen
   `remainingAcceptance`. `acceptancePolicy` stays all false.

## Consequences

Happy-path Web encode receipts are inspectable MP4 containers (ftyp).
Formal 60s Chrome/Edge matrix and Safari/Firefox qualification remain open.
Audio-only / WebM VP9 mux paths are not yet implemented in the JS bridge
(H.264/AVC in MP4 is the first real encode path).

## Follow-up

Deepened by **ADR 0597** (AAC mux + multi-input honesty).
