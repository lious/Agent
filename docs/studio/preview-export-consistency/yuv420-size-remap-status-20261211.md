# YUV420 size remap status (2026-12-11 Asia/Shanghai)

Revised plan Q2: export size change must start from the final YUV420 program frame.

**Current behavior:**
- **Same-aspect proportional shrink** (even output width/height): implemented. Fits the final YUV420 program frame with ffmpeg/libswscale bilinear (same family as native `fit_yuv420p_into_canvas`: proportional scale to even dims, center, limited-range black pad — pad is empty when aspects match). Result marker `yuv420SizeRemap=same-aspect-proportional-shrink`. Comparisons against a remapped export must state the **output** size, not the canvas size.
- **Same-aspect proportional enlarge** (even output): restored via the same fit path. Marker `yuv420SizeRemap=same-aspect-proportional-enlarge`. **Separately booked** — not claimed consistent; 1.2 item 3 still does not list enlarge as allowed.
- **Different aspect / letterbox-pillarbox** (even output): restored via the same fit path (proportional fit + centered limited black pad). Marker `yuv420SizeRemap=different-aspect-fit-black-pad`. **Separately booked** — not claimed consistent. Restoring success is not a consistency claim; “separately booked” is not refusal.
- **Odd output width or height:** refuses `PROGRAM_FRAME_ODD_DIMENSION` (Q3; was `S1_YUV420_SIZE_REMAP_UNAVAILABLE` before the audio code review) (YUV420 / native fit require even sizes).

Does not scale RGBA then convert to YUV420. Not a consistency claim. Not pushed.
