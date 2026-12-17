# Progress ledger — preview-export-consistency v6 code

Skills: using-git-worktrees (linked worktree reused), test-driven-development, executing-plans (in-session; no nested subagents), subagent-driven-development (loaded; fallback to executing-plans).

## Complete
- 7.3a 55740a8e size/limits/options
- 7.3b b19f485e proxy720p files
- 7.3c a01b3e45 ExportOutputSelection on RenderJob
- 7.3d post-compose export size/fps into encode + H.264 level
- 7.3e e294834a frame-accurate remux + exportVideo fps verify
- 7.3f 42b0dd6a UI ExportOutputSelection + 44.1 kHz file audio rate
- 7.3g ea2ae00f S1 encodeS1 maps size/fps on uncompressed ProgramFramePixels before first encode; controller passes outputSelection
- 7.3h 418cfad7 native audio sampleCount ceiling → 8h; rebuild worktree .so
- 10.1/10.2 (pending commit) S4 caption delivery-frame hit + localTimeUs/durationUs helpers

## Still open
- Audio bitrate tiers (design: still unaligned; do not invent Mbps/kbps)
- SDK exportVideo native renderAsync path still encodes canvas/sequence then may remux (different from S1 OfflineRenderOutlet)
- Task 7 S1 Step 1–3 remaining gaps (image clips; S2/S4–S6; some 120s decode caps)
- Task 8 S2 filters/color/other transitions
- Task 9 S3 product-shell program audio outlet gaps
- Task 10 S4 Step 3 glyph draw blocked: CaptionMotionSampler still in independent clone (merge policy separate); Steps 1–2 helpers landed
- Task 11 S5 speed + multi-track
- Task 12 S6 six-endpoint landing
- Task 13 same delivery-frame compare
- Preview/export consistency claim forbidden
