# Remaining plane/RGBA gap sources after input color-tag fix (2026-12-11 Asia/Shanghai)

## Verdict

After tagging encodeS1 rawvideo input as BT.709 limited, the large matrix-convert gap is gone. On the product path (material `artifacts/local-video/input.mp4`, delivery frame 0, 320×180, real native), remaining plane max abs deltas are **26/26/26** (mean ≈0.69/1.04/1.16) and monitor RGBA vs MP4-decode RGBA max channel delta is **64** (24379/57600 pixels differ).

**Evidence now supports:** those remaining plane deltas come from **libx264 lossy encode under current product H.264 args** (preset `veryfast` / profile `main` / level; **no** `-b:v`, **no** `-crf` → libx264 default **CRF 23**). Display-domain 64 is the same plane error after the agreed BT.709 limited→full RGBA convert — **not** a separate ffmpeg decode color-matrix bug.

**Still not claimed:** preview = export consistent. Design 1.2 §3 names encoder quantization as an *allowed category* of post-compose difference; this note does **not** mark the product gap “within allowed quantization” or close consistency. Product bitrate tiers are **not** reviewed; do not change product bitrate to shrink numbers. Letterbox / enlarge remain separately booked.

Machine-readable run: `artifacts/preview-export-consistency-gap-diag-20261211/remaining-diff-source-report-20261211.json`  
Test: `packages/studio_sdk/test/preview_export_consistency/yuv420_remaining_diff_source_diag_20261211_test.dart`

## 1. Lossless / qp0 control (same program frame, tagged input)

| control | max Y/U/V | mean Y/U/V |
|---------|-----------|------------|
| libx264 `-qp 0`, 1 frame, input tagged bt709/tv | **0/0/0** | 0 |
| libx264 `-qp 0`, 3 frames, tagged | **0/0/0** | 0 |
| FFV1 (math lossless), 1 frame, tagged | **0/0/0** | 0 |

x264 log for qp0: `frame I:1 Avg QP: 0.00`. Path can preserve the final program YUV420 when encode is lossless. Therefore remaining product deltas are introduced by **lossy** encode parameters, not by a second matrix convert on the feed.

## 2. Product encode parameters, actual rate, QP, spatial pattern

Product `encodeS1` H.264 args (unchanged by this diagnosis): `-preset veryfast -profile:v main -level … -pix_fmt yuv420p` + output BT.709/tv tags; input rawvideo also tagged bt709/tv after `364e0bf8`. **No `-b:v` / `-crf` / `-qp`** → libx264 default CRF 23.

Observed on this clip (3 delivery frames, ~0.1 s):

| metric | value |
|--------|-------|
| plane max / mean | Y 26 / ≈0.693; U 26 / ≈1.045; V 26 / ≈1.155 |
| ffprobe stream bit_rate | ≈385680 |
| file size | 5730 bytes |
| format duration | 0.100000 |

Manual encode with the **same** product-like args, 3 copies of frame 0, verbose x264:

- I-frame **Avg QP ≈ 18.76**; plane max ≈ **25/28/20** (same order as product 26/26/26).

Y abs-delta distribution (product decode vs program):

- Histogram: 40738 zeros; most of the rest in 1–3; long tail to 26 (one sample at 26).
- **High-gradient** regions in the program Y (sobel-ish ≥24): mean abs delta ≈ **3.17**; **low-gradient**: mean ≈ **0.46**. Higher error where high frequency / edges in content — consistent with block transform quantization.
- Frame **border** band (4 px) mean ≈0.49 max 12; **interior** mean ≈0.71 max 26 — error is **not** an edge-only pad/crop artifact.

Explicit `-crf 23` on a 1-frame tagged encode matches unlabeled product-like 1-frame byte-for-byte in deltas (42/32/33, Avg QP 21.13), confirming the default is CRF 23.

## 3. Display-domain 64 vs monitor `preview_pixels`

Monitor display = native `previewProgramYuv420` / `preview_pixels`: YUV420 BT.709 **limited** → RGBA full, `SWS_CS_ITU709`.

| path | maxChannelDelta vs monitor | notes |
|------|---------------------------:|-------|
| A. product MP4 → ffmpeg RGBA (default; uses stream tags) | **64** | same as retest |
| B. product MP4 → ffmpeg `scale=in_color_matrix=bt709:in_range=tv:…` | **64** | identical counts to A |
| C. product decode **yuv420p** → `previewProgramYuv420` | **64** | **same convert as monitor**; only plane error left |
| D. product decode yuv → ffmpeg RGBA bt709/tv | **64** | |
| E. program yuv (**no encode**) → ffmpeg RGBA bt709/tv | **0** | convert agrees when planes agree |
| F. qp0 MP4 → ffmpeg RGBA default | **0** | |
| `preview_pixels` vs ffmpeg RGBA on **same** decoded (lossy) yuv | **0** | converts match |

Verbose ffmpeg decode of product → RGBA inserts `auto_scale_0` only as **yuv420p(tv, bt709) → rgba(pc, gbr)** (necessary pixel-format convert). No “YUV color matrix differs / intermediate RGB” language on this decode. That auto_scale is **not** the harmful encode-side YUV→RGB→YUV from untagged input.

**Conclusion for 64:** it is the RGB view of the lossy plane deltas through the agreed display convert. **Do not** attribute 64 to a mismatched decode color range/matrix relative to the monitor.

## 4. Why diagnostic table 42/32/33 ≠ retest 26/26/26

Same material, same tagged product-like args; **different frame counts → different x264 rate control / I-frame QP**:

| encode | frames | I Avg QP | max Y/U/V |
|--------|-------:|---------:|-----------|
| manual product-like + tagged (old table row) | **1** | **21.13** | **42/32/33** (mean ≈0.94/1.28/1.43) |
| manual product-like + tagged, frame0×3 | **3** | **18.76** | **25/28/20** |
| product `encodeS1` (3 delivery frames) | **3** | (same args family) | **26/26/26** |
| same args + explicit `-crf 23`, 1 frame | **1** | **21.13** | **42/32/33** |

The old “product-like + tagged in” row was a **1-frame** manual encode. The independent product retest encodes **3** delivery frames. Lower I-frame QP on the short multi-frame sequence explains the smaller max plane deltas. **Not** a conflicting measurement of two different root causes.

## 5. Correction to earlier wording

- `yuv420-ffmpeg-input-color-tags-20261211.md` previously said remaining post-fix deltas “are encode quantization” **without** qp0 / distribution / decode-convert evidence. That claim is replaced by this note’s measured controls.
- `yuv420-product-gap-retest-20261211.md` said mean gaps dropped to “quantization scale”. Replace with: mean ~1 after removing matrix convert; remaining deltas characterized here as libx264 CRF-default loss under current args — **recorded only**, not a consistency pass.

## 6. Plan / implementation drift

- **No new product-code drift found** in this pass against the approved program-frame plan (feed final YUV420 BT.709 limited; H.264 consumes that plane; input color tags required so ffmpeg does not auto matrix-convert).
- **No design 1.2 §3 text change.**
- **No product bitrate change** (tiers not reviewed).
- If bitrate tiers are later reviewed and set, re-measure; do not silently raise bitrate to paint over gaps.

## Not done / still open

- Preview vs export still **not** consistent.
- Letterbox / enlarge still separately booked.
- Product H.264 still uses default CRF 23 rather than reviewed 更低/推荐/更高/自定义 bitrate tiers (design export section).
- Full consistency criteria in design 1.2 remain unmet.
