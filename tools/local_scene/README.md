# Local open-source scene / shot cut detector

Increment 9.01 runner for Studio automatic scene-cut detection and timeline
batch splitting. It reads a real video, scores consecutive frames with a
deterministic mix of HSV histogram distance and pixel / luma difference, and
writes a `studio.localSceneCutDetect.v1` JSON report that
`packages/studio_nle_ops` can parse into a `SceneCutDetectResult` and feed to
`SceneCutSplitPlanner`.

This package never inspects video files inside the Dart library (and the Dart
library never imports `dart:io`). The Python runner is a Linux-side tool.
`performsModelInference` is always `false`: this is classical computer vision,
not deep-learning model inference.

## Setup

Reuse the Phase 7 / Phase 8 vision virtualenv; no model weights are required:

```bash
python3 -m venv /workspace/venv-vision
/workspace/venv-vision/bin/pip install -r tools/local_scene/requirements.txt
```

OpenCV is pinned to 4.14 to stay compatible with the other local vision tools.

## Run

```bash
/workspace/venv-vision/bin/python tools/local_scene/detect_scenes.py \
  --input /path/to/video.mp4 \
  --output-json /tmp/scene_cuts.json \
  --threshold 0.35 \
  --min-scene-ms 400
```

| Flag | Meaning | Default |
| --- | --- | --- |
| `--input` | Video file path | required |
| `--output-json` | Standard JSON report path (stdout if omitted) | stdout |
| `--threshold` | Sensitivity in `(0, 1]`; lower is more sensitive | `0.35` |
| `--min-scene-ms` | Minimum scene length used to suppress jittery cuts | `400` |

The report includes `cutTimestampsMs` (ascending unique millisecond list),
per-cut `score` / `histDiff` / `frameDiff` / `confidence` / `frameIndex`,
`sceneCount` (`len(cutTimestampsMs) + 1` when duration is positive), `fps`,
`durationMs`, `frameCount`, `engineId` (`studio.local_scene.hsv_framediff.v1`)
and `performsModelInference: false`. Unreadable media yields an honest
`available: false` document with empty cuts and no invented timestamps.
**Never commit videos or `build/` into git.**

## End-to-end verification

`run_e2e_verify.sh` (or `test_local_scene_e2e.py`) will:

1. Ask `ffmpeg` to build a 6 second, 25 fps clip in `/tmp` with three visually
   distinct scenes (2 seconds each) and true cuts at 2000 ms and 4000 ms.
2. Run `detect_scenes.py` on that clip and check that it reports exactly two
   cuts, `sceneCount == 3`, and both timestamps fall within ±200 ms of the
   true edits.
3. Ask `packages/studio_nle_ops` to parse the real runner JSON through
   `SceneCutDetectResult` and build a deterministic 3-segment split plan.

```bash
tools/local_scene/run_e2e_verify.sh
```

Temporary video and JSON stay under `/tmp/studio_p9_scene_e2e` and are not
part of the repository working tree.
