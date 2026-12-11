# YUV420 size remap status (2026-12-11 Asia/Shanghai)

Revised plan Q2: export size change must start from the final YUV420 program frame.

**Current behavior:**
- **Same-aspect proportional shrink** (even output width/height): implemented. Scales the final YUV420 program frame with ffmpeg `scale=W:H:flags=bilinear:in_color_matrix=bt709:out_color_matrix=bt709` (libswscale bilinear — same family as native `fit_yuv420p_into_canvas`). Result marker `yuv420SizeRemap=same-aspect-proportional-shrink`. Comparisons against a remapped export must state the **output** size, not the canvas size.
- **等比放大** (same aspect, larger output): still `S1_YUV420_SIZE_REMAP_UNAVAILABLE` (separately booked).
- **Different aspect / letterbox**: still `S1_YUV420_SIZE_REMAP_UNAVAILABLE` (separately booked).

Not a consistency claim. Not pushed.
