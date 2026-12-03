# Local open-source vision subject tracker

Increment 7.02 runner for Studio auto-reframe. It reads a real video, runs
local open-source detectors, and writes a `studio.localVisionTrack.v1` JSON
track that `packages/studio_motion_fx` can parse into a `MotionTrackPath`
and feed to `AutoReframePlanner`.

This package never performs inference inside the Dart library (and the Dart
library never imports `dart:io`). The Python runner is a Linux-side tool.

## Models, licenses, and cache path

Weights are cached **outside the git repository**:

```
/workspace/models/vision/face_detection_yunet_2023mar.onnx
```

| Asset | Source | License | Notes |
| --- | --- | --- | --- |
| YuNet face detector `face_detection_yunet_2023mar.onnx` (~232 KB) | [OpenCV Zoo](https://github.com/opencv/opencv_zoo/tree/main/models/face_detection_yunet) official weight | Apache-2.0 | SHA-256 `8f2383e4dd3cfbb4553ea8718107fc0423210dc964f9f4280604804ed2552fa4` |
| HOG default people detector | Bundled with OpenCV (`cv2.HOGDescriptor_getDefaultPeopleDetector`) | Apache-2.0 (OpenCV) | No extra weight file |
| Salient / motion fallback | OpenCV MOG2 + chroma/motion contours + Kalman | Apache-2.0 (OpenCV) | Heuristic only |

Pass `--download-yunet` to fetch the official ONNX file into the cache when it
is missing. The runner refuses a cached file whose size or SHA-256 does not
match the official 2023-03 YuNet weight. **Never commit `.onnx` / `.pb` /
`.pth` / `.bin` / videos into git.**

## Setup

```bash
python3 -m venv /workspace/venv-vision
/workspace/venv-vision/bin/pip install -r tools/local_vision/requirements.txt
```

OpenCV is pinned to 4.14 because OpenCV 5 removed `HOGDescriptor`.

## Run

```bash
/workspace/venv-vision/bin/python tools/local_vision/track_subject.py \
  --input /path/to/video.mp4 \
  --output /tmp/track.json \
  --model-dir /workspace/models/vision \
  --download-yunet \
  --preference auto
```

`performsModelInference` is `true` only when at least one emitted frame came
from YuNet or HOG. If only the salient/motion heuristic produces boxes, the
flag stays `false`. Missing models or an unreadable video yield an honest
`available: false` document with no invented boxes.

## End-to-end verification

`run_e2e_verify.sh` (or `test_local_vision_e2e.py`) will:

1. Ask `ffmpeg` to build a 1280×720, 16:9, 2.5 s clip in `/tmp` whose
   person-like silhouette travels left to right.
2. Run `track_subject.py` on that clip.
3. Ask `packages/studio_motion_fx` to parse the JSON, convert it to a
   `MotionTrackPath`, and plan 9:16 / 1:1 / 4:5 crops that follow the subject.

```bash
tools/local_vision/run_e2e_verify.sh
```

Temporary video and JSON stay under `/tmp/studio_p7_vision_e2e` and are not
part of the repository working tree.
