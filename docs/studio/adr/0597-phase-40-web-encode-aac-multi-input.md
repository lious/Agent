# ADR 0597 — Web encode deepen: AAC mux + multi-input honesty

- **Status**: Accepted (implemented / in progress; 60s formal still open)
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Prior tip**: `e8582827812e885ea3874e3be55299913b1153d1` (ADR 0594)
- **Deepens**: ADR 0594 real ftyp MP4 path

## Decision

1. Extend `studio_web_encode.mjs` / Dart bridge to mux **H.264 + AAC** when
   the H.264 preset implies AAC (`mp4a.40.2`):
   - Prefer WebCodecs `AudioEncoder` when the browser supports AAC encode.
   - Otherwise mux **prebaked AAC-LC packets** via mediabunny
     `EncodedAudioPacketSource` (not ffmpeg.wasm; not native FFmpeg at runtime).
2. Executor asserts output contains `ftyp` and, when audio requested, `mp4a`/`soun`.
3. **Multi-input honesty**: `inputCount > 1` refuses with
   `WEB_ENCODE_MULTI_INPUT_DEMUX_UNSUPPORTED` (mp4box demux/compose not wired;
   do not silently encode a single procedural canvas as if all clips were used).
4. Chrome spike evidence under
   `docs/implementation/evidence/web-real-encode-0597/` (`formal60sClaimed=false`).
5. Do **not** mark V-007/I-020 60s formal complete. Do **not** rewrite frozen
   `remainingAcceptance`. Leave distinct-coverage (ADR 0595/0596) alone.

## Consequences

Happy-path Web H.264 receipts carry a real AAC audio track when requested.
Multi-clip Web encode remains blocked until demux/compose lands.
Safari/Firefox and 60s matrix still open.
