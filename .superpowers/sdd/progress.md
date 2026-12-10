# Progress ledger — preview-export-consistency v6 code

Skills: using-git-worktrees (linked worktree reused), test-driven-development, executing-plans (in-session; no nested subagents), subagent-driven-development (loaded; fallback to executing-plans).

## Complete
- 7.3a 55740a8e size/limits/options
- 7.3b b19f485e proxy720p files
- 7.3c a01b3e45 ExportOutputSelection on RenderJob
- 7.3d post-compose export size/fps into encode + H.264 level
- 7.3e e294834a frame-accurate remux + exportVideo fps verify
- 7.3f UI ExportOutputSelection + 44.1 kHz file sample rate (pending commit)

## Still open
- Audio bitrate tiers (design: still unaligned; do not invent Mbps/kbps)
- Pre-first-encode size/fps on uncompressed program frames (native renderAsync still encodes canvas/sequence in one pass; Dart has no full-sequence uncompressed program-frame export path)
- Preview/export consistency claim forbidden
- Double video encode remains when size/fps remapped
