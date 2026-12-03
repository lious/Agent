# Local open-source portrait matting runner

Increment 8.01 runner for Studio portrait cut-out and background replacement.
It reads a still image or short video, runs a real local ONNX human
segmentation model, feathers the alpha, composites a new background, and
writes a `studio.localPortraitMatte.v1` JSON report that
`packages/studio_motion_fx` can parse.

This package never performs inference inside the Dart library (and the Dart
library never imports `dart:io`). The Python runner is a Linux-side tool.

## Model, license, and cache path

Weights are cached **outside the git repository**:

```
/workspace/models/matting/human_segmentation_pphumanseg_2023mar.onnx
```

| Asset | Source | License | Notes |
| --- | --- | --- | --- |
| OpenCV Zoo PP-HumanSeg `human_segmentation_pphumanseg_2023mar.onnx` (6,163,938 bytes) | [OpenCV Zoo](https://huggingface.co/opencv/opencv_zoo/tree/main/models/human_segmentation_pphumanseg) official weight, also mirrored from the [opencv_zoo GitHub tree](https://github.com/opencv/opencv_zoo/tree/main/models/human_segmentation_pphumanseg) | Apache-2.0 | SHA-256 `552d8a984054e59b5d773d24b9b12022b22046ceb2bbc4c9aaeaceb36a9ddf24` |

Pass `--download-model` to fetch the official ONNX file into the cache when it
is missing. The runner refuses a cached file whose size or SHA-256 does not
match the official 2023-03 PP-HumanSeg weight. **Never commit `.onnx` /
`.tflite` / `.pb` / `.pth` / `.bin` / videos into git.**

## Setup

Reuse the Phase 7 vision virtualenv and add `onnxruntime` if needed:

```bash
python3 -m venv /workspace/venv-vision
/workspace/venv-vision/bin/pip install -r tools/local_matting/requirements.txt
```

The runner prefers `onnxruntime` and falls back to `cv2.dnn` if the former is
unavailable. The `backend` field in the JSON report records which one ran.

## Run

```bash
/workspace/venv-vision/bin/python tools/local_matting/matte_portrait.py \
  --input /path/to/portrait.png \
  --output /tmp/portrait_solid.png \
  --report /tmp/portrait_solid.json \
  --model-dir /workspace/models/matting \
  --download-model \
  --background solid_color \
  --solid-color '#00FF00' \
  --feather-radius 2
```

Background modes:

- `solid_color` — fill the background with `#RRGGBB`
- `gaussian_blur` — blur the original frame (`--blur-radius`)
- `custom_image` — resize a caller-supplied still (`--custom-image`) to the source resolution

Optional `--feather-radius`, `--foreground-threshold` and `--alpha-smooth-radius`
soften the matte edge. `performsModelInference` is `true` only when ONNX
inference actually ran on at least one frame. Missing weights or unreadable
media yield an honest `available: false` document with
`performsModelInference: false` and no invented alpha.

## End-to-end verification

`run_e2e_verify.sh` (or `test_local_matting_e2e.py`) will:

1. Generate an original (not third-party) synthetic talking-head still, a
   patterned replacement background, and a short `/tmp` video with `ffmpeg`.
2. Run `matte_portrait.py` for all three background modes, including feathering.
3. Check that outputs exist, background pixels actually change as expected,
   `0 < meanForegroundRatio < 1`, and `performsModelInference` is true.
4. Ask `packages/studio_motion_fx` to parse the real runner JSON through the
   Dart contract.

```bash
tools/local_matting/run_e2e_verify.sh
```

Temporary media and JSON stay under `/tmp/studio_p8_matting_e2e` and are not
part of the repository working tree.
