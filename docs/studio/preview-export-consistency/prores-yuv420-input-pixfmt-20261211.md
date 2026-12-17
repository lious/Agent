# ProRes from final YUV420 — measured pix_fmt (2026-12-11 Asia/Shanghai)

- Input to ffmpeg: rawvideo `-pix_fmt yuv420p` (final program frame).
- Measured output pix_fmt: `yuv422p10le`.
- Prior audit (RGBA input): `yuv444p10le`.
- Prior standalone yuv420p→prores_ks: `yuv422p10le`.
- **ProRes remains not-consistent** (storage format change 4:2:0→encoder format).
- Not a consistency claim. Linux only.
