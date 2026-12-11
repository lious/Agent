# YUV420 size remap status (2026-12-11 Asia/Shanghai)

Revised plan Q2: export size change must start from the final YUV420 program frame.

**Current behavior:** `encodeS1ProgramFrameSequence` refuses with `S1_YUV420_SIZE_REMAP_UNAVAILABLE` when `postCompose.needsSizeRemap` is true.

**Why not implemented this round:** A correct YUV420 proportional shrink needs a defined scaler (same family as existing libswscale / ffmpeg paths) with even output sizes, documented comparison size, and TDD. No algorithm was invented here. Keep honest failure until that lands and is reviewed.

等比放大 and letterbox for different aspect ratios remain separately booked. Not a consistency claim. Not pushed.
