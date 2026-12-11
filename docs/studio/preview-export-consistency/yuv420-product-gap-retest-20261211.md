# Product gap retest — final YUV420 program frame vs H.264 (2026-12-11 Asia/Shanghai)

After restoring even-output YUV420 fit (letterbox + enlarge) from the final program frame, then fixing untagged rawvideo → ffmpeg auto matrix convert (see `yuv420-ffmpeg-input-color-tags-20261211.md`).

## Setup
- Material: `artifacts/local-video/input.mp4` (320×180, run from repo root)
- Delivery frame: 0
- Canvas / program size: 320×180
- Real native `convertProgramRgbaToYuv420` + `previewProgramYuv420` (no fake converter)
- Encode: `encodeS1ProgramFrameSequence` H.264 (product compositor wiring)
- Test: `packages/studio_sdk/test/preview_export_consistency/yuv420_program_frame_product_gap_retest_20261211_test.dart`

## Domains and recorded deltas (no threshold; not claimed consistent)

### Before input color-tag fix
| plane | maxAbsDelta | meanAbsDelta |
|-------|-------------:|-------------:|
| Y | 45 | ≈15.381 |
| U | 31 | ≈7.169 |
| V | 28 | ≈4.977 |
| monitor RGBA vs MP4 decode RGBA maxChannelDelta | **79** | differingPixelCount 57595/57600 |

### After input color-tag fix (this retest)
Compare H.264 decode raw `yuv420p` to the monitor’s final program frame planes.

| plane | maxAbsDelta | meanAbsDelta |
|-------|-------------:|-------------:|
| Y | 26 | ≈0.693 |
| U | 26 | ≈1.045 |
| V | 26 | ≈1.155 |

Monitor display = `preview_pixels` / `previewProgramYuv420` of that same program YUV420. Decode = ffmpeg first frame to RGBA.

- maxChannelDelta: **64** (R=64, G=39, B=64, A=0)
- differingPixelCount: **24379** / 57600 (byteCount 230400)
- identical: false

## Notes
- Letterbox / enlarge remain separately booked; this retest used raw canvas size (no size remap).
- Mean plane gaps dropped from ~15 (matrix convert) to ~1. Calling that “quantization scale” without controls was premature; see `yuv420-remaining-diff-source-20261211.md` for qp0/FFV1 = 0/0/0, CRF-default product loss, spatial pattern, and RGBA-64 = plane error via agreed display convert (not a decode matrix mismatch). Remaining gap is recorded only.
- Not a consistency claim. Not pushed.
