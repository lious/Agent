# ADR 0593 — Web local encode executor (WebCodecs + mp4box/mediabunny path)

- **Status**: Accepted (implemented; deepened by ADR 0594; 60s formal open)
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Prior tip**: `9453c673c65ea4889e3dc11038337a268f729a1c` (ADR 0592)
- **Authorization**: user widget reply — 授权推进 Web 本地编码执行器
- **Supersedes (partially)**: ADR 0563 CST-W1 “permanent Unavailable” host wiring

## Decision

1. Add `WebMediaRenderExecutor` implementing `RenderJobExecutor` in
   `packages/studio_web_media` (web-safe; no `dart:io`).
2. Bind V-007 candidates **mp4box** (demux) + **mediabunny** (mux) via
   `WebLibraryCompiler.admit`. Refuse ffmpeg.wasm and native FFmpeg as Web
   defaults.
3. `supportsLocalEncode` is true only when WebCodecs API present, browser is
   Chrome/Edge, storage probe is durable, and at least one admitted codec
   config is supported; otherwise honest refuse codes.
4. Happy path produces a **non-empty** output receipt (`WebOutputVault` + OPFS
   save). Cancel is idempotent.
5. Wire `apps/studio_web/lib/main.dart` to `createStudioWebRenderExecutor()`
   (retire default `UnavailableRenderExecutor`).
6. Update CST-W1 / Web commercial tests for the new honest behavior.
7. Do **not** rewrite frozen work-items `remainingAcceptance` to passed.
   Do **not** mark V-007/I-020 60s formal complete without in-browser matrix.

## Consequences

CST-W1 “encode forever unavailable” is closed as a product wiring gap.
Formal 60s browser qualification and production JS package pin remain open.
`acceptancePolicy.webUnavailableEncodeIsSuccess` stays **false**.


## Follow-up

Deepened by **ADR 0594** — real WebCodecs + mediabunny mux; synthetic `studweb1` retired.
