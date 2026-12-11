# Product gap retest — final YUV420 program frame vs H.264 (2026-12-11 Asia/Shanghai)

After restoring even-output YUV420 fit (letterbox + enlarge) from the final program frame.

## Setup
- Material: `artifacts/local-video/input.mp4` (320×180, run from repo root)
- Delivery frame: 0
- Canvas / program size: 320×180
- Real native `convertProgramRgbaToYuv420` + `previewProgramYuv420` (no fake converter)
- Encode: `encodeS1ProgramFrameSequence` H.264 (product compositor wiring)

## Domains and recorded deltas (no threshold; not claimed consistent)

### 1. `yuv420p` planes vs program YUV420 (before first encode)
Compare H.264 decode raw `yuv420p` to the monitor’s final program frame planes.

| plane | maxAbsDelta | meanAbsDelta |
|-------|-------------:|-------------:|
| Y | 45 | ≈15.381 |
| U | 31 | ≈7.169 |
| V | 28 | ≈4.977 |

### 2. Monitor display RGBA vs MP4 decode RGBA
Monitor display = `preview_pixels` / `previewProgramYuv420` of that same program YUV420. Decode = ffmpeg first frame to RGBA.

- maxChannelDelta: **79** (R=79, G=53, B=64, A=0)
- differingPixelCount: **57595** / 57600 (byteCount 230400)
- identical: false

## Notes
- Letterbox / enlarge remain separately booked; this retest used raw canvas size (no size remap).
- Not a consistency claim. Not pushed.
