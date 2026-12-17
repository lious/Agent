# Gap cause: untagged rawvideo → ffmpeg auto YUV→RGB→YUV (2026-12-11 Asia/Shanghai)

## Verdict
Implementation drifted from the approved program-frame plan. **Corrected in product encode.** Not a design-1.2§3 change. Preview vs export still not claimed consistent.

## What was ruled out
1. **Feed bytes:** `$outputPath.s1yuv420` first frame is byte-identical to `composeProgramYuv420` (capture + `programFrames[0]`). H.264 is fed the final program YUV420 planes.
2. **Monitor vs ffmpeg YUV→RGBA:** same program YUV → `preview_pixels` vs ffmpeg rawvideo→RGBA with explicit bt709/tv → **maxChannelDelta 0**. Display convert agrees when planes agree.

## Cause
`encodeS1` wrote `yuv420p` rawvideo **without** input `color_primaries` / `color_trc` / `colorspace` / `color_range`, while libx264 output args set `-color_range tv` and bt709. ffmpeg then **auto-inserts** `auto_scale_0`:

```
csp:unknown range:unknown → csp:bt709 range:tv
YUV color matrix differs for YUV→YUV, using intermediate RGB to convert
```

That matrix round-trip on already BT.709 limited program planes produced the large plane gaps (mean Y ≈ 15), not libx264 quantization alone.

## Evidence (material `artifacts/local-video/input.mp4`, delivery frame 0, 320×180)
| path | max Y/U/V | mean Y/U/V | output tags |
|------|-----------|------------|-------------|
| product encode (before fix) | 45/31/28 | ≈15.38/7.17/4.98 | tv/bt709/**unknown**/**unknown** |
| manual same args, untagged in | 46/31/28 | ≈15.43/… | same |
| **qp0, untagged in** | 28/15/13 | ≈15.30/… | still damaged |
| **qp0, tagged in bt709/tv** | **0/0/0** | **0** | tv/bt709/bt709/bt709 |
| product-like + tagged in | 42/32/33 | ≈**0.94**/1.28/1.43 | full bt709 tags |

Verbose ffmpeg: untagged inserts `auto_scale_0`; tagged has **no** swscale.

## Fix (aligned with approved plan)
Tag rawvideo **input** as SDR BT.709 limited before `-i` (encode + YUV420 size-remap). Plan already requires: final program frame = SDR YUV420 BT.709 limited; H.264 must feed that plane directly. No plan text change.

## Tests
- RED→GREEN: `packages/studio_sdk/test/preview_export_consistency/s1_encode_yuv420_input_color_tags_test.dart`
- Diagnostic: `yuv420_feed_encode_decode_diag_20261211_test.dart`

## Not claimed
Letterbox/enlarge still separately booked. Do not mark preview=export consistent.

## Remaining deltas (corrected)
Earlier wording here called remaining post-fix plane/RGBA deltas “encode quantization” without qp0 / spatial / decode-convert evidence. That is **withdrawn**. See `yuv420-remaining-diff-source-20261211.md`: lossless/qp0 tagged preserves 0/0/0; product lossy (default CRF 23) yields 26/26/26; display 64 is those plane errors through the agreed BT.709 limited→full convert (ffmpeg decode matrix matches `preview_pixels`). Table row “product-like + tagged in” **42/32/33** was a **1-frame** manual encode (I Avg QP ≈21.13); product retest **26/26/26** is **3-frame** encodeS1 (same arg family, lower I QP). Not claimed consistent.
