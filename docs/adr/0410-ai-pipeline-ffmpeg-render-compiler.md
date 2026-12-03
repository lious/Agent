# ADR 0410 — AI pipeline FFmpeg render compiler

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 9.03 / @音频

## Context

Phase 7–8 local AI outputs (vision crop/reframe, portrait matting, voice
denoise, bilingual captions) needed a single deterministic path into the
existing FFmpeg export queue without importing `dart:io` into
`studio_interchange`.

## Decision

1. **`AiRenderPipelineSpec` / `AiPipelineRenderCompiler` (pure Dart)** compose
   optional stages: 7.02/6.03 crop+scale (9:16 / 1:1 / 16:9 / even custom),
   8.01 matted primary or `overlay`, 8.02 denoised voice + 6.04 `loudnorm`
   (−14/−16/−23 LUFS), and 8.04 hard-burn ASS/SRT or soft `mov_text`.
2. Filtergraph path escaping rejects NUL/control/newline characters.
3. **`tools/local_render_ai/run_e2e_verify.sh`** synthesizes fixtures under
   `/tmp/studio_p9_ai_render_e2e`, compiles real FFmpeg args, exports MP4 with
   host FFmpeg 7.1, and `ffprobe`-validates streams.

## Consequences

- `packages/studio_interchange/lib/` stays Web-safe (zero `dart:io`).
- Generated media stays outside the repo.
- Does not modify `studio_editor_ui`, ledgers, `LICENSE.core`, or SQLite v9.
