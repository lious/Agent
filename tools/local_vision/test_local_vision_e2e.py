#!/usr/bin/env python3
"""End-to-end: ffmpeg test video -> local vision runner -> Dart AutoReframePlanner."""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TOOL_DIR = Path(__file__).resolve().parent
DEFAULT_TMP = Path("/tmp/studio_p7_vision_e2e")
FIXTURE = ROOT / "packages/studio_motion_fx/test/fixtures/local_vision_track_moving_subject.json"


def _python() -> str:
    candidates = [
        Path("/workspace/venv-vision/bin/python"),
        Path(sys.executable),
    ]
    for cand in candidates:
        if cand.is_file():
            return str(cand)
    return "python3"


def _dart() -> str:
    env = os.environ.get("DART")
    if env:
        return env
    for cand in (
        Path("/workspace/toolchains/flutter/bin/cache/dart-sdk/bin/dart"),
        Path(shutil.which("dart") or ""),
    ):
        if cand.is_file():
            return str(cand)
    raise SystemExit("dart executable not found")


def main() -> int:
    tmp = Path(os.environ.get("STUDIO_P7_VISION_TMP", DEFAULT_TMP))
    if tmp.exists():
        shutil.rmtree(tmp)
    tmp.mkdir(parents=True)
    video = tmp / "moving_subject_1280x720.mp4"
    track_json = tmp / "moving_subject_track.json"
    py = _python()

    print("== generate test video with ffmpeg ==")
    subprocess.run(
        [
            py,
            str(TOOL_DIR / "generate_moving_subject_video.py"),
            "--output",
            str(video),
            "--workdir",
            str(tmp / "work"),
        ],
        check=True,
    )
    if not video.is_file() or video.stat().st_size < 1000:
        raise SystemExit(f"ffmpeg did not produce a usable video at {video}")
    print(f"video: {video} ({video.stat().st_size} bytes)")

    print("== run local vision tracker ==")
    subprocess.run(
        [
            py,
            str(TOOL_DIR / "track_subject.py"),
            "--input",
            str(video),
            "--output",
            str(track_json),
            "--model-dir",
            "/workspace/models/vision",
            "--download-yunet",
            "--preference",
            "auto",
            "--confidence-threshold",
            "0.35",
            "--media-ref",
            "moving_subject_1280x720.mp4",
        ],
        check=True,
    )
    data = json.loads(track_json.read_text())
    frames = data.get("frames") or []
    usable = [f for f in frames if f.get("available") and f.get("confidence", 0) > 0]
    print(
        "tracker:",
        "available=",
        data.get("available"),
        "inference=",
        data.get("performsModelInference"),
        "runner=",
        data.get("runnerId"),
        "model=",
        data.get("modelId"),
        "frames=",
        len(frames),
        "usable=",
        len(usable),
        "sources=",
        (data.get("runnerMeta") or {}).get("usedSources"),
    )
    if not data.get("available") or not usable:
        raise SystemExit("tracker produced no usable detections")
    if not data.get("performsModelInference"):
        raise SystemExit("tracker did not perform model/detector inference (HOG/YuNet)")
    if not data.get("runnerId") or not data.get("modelId"):
        raise SystemExit("runnerId/modelId missing")

    xs = [f["x"] + f["width"] / 2 for f in usable]
    print(f"subject center x: {xs[0]:.4f} -> {xs[-1]:.4f}")
    if xs[-1] <= xs[0] + 0.15:
        raise SystemExit("subject center did not travel clearly left-to-right")
    # Allow small Kalman/detector jitter, but require a mostly increasing path.
    decreases = sum(1 for i in range(1, len(xs)) if xs[i] + 0.03 < xs[i - 1])
    if decreases > max(2, len(xs) // 8):
        raise SystemExit(f"subject path is not smoothly left-to-right ({decreases} drops)")

    # Refresh the committed fixture with this real runner output (JSON only).
    if os.environ.get("STUDIO_P7_UPDATE_FIXTURE") == "1":
        FIXTURE.parent.mkdir(parents=True, exist_ok=True)
        FIXTURE.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n")
        print(f"updated fixture {FIXTURE}")

    print("== dart AutoReframePlanner follow-through ==")
    env = os.environ.copy()
    env["STUDIO_LOCAL_VISION_E2E_JSON"] = str(track_json)
    env["PATH"] = (
        str(Path(_dart()).parent)
        + os.pathsep
        + env.get("PATH", "")
    )
    proc = subprocess.run(
        [
            _dart(),
            "test",
            "test/local_vision_reframe_e2e_test.dart",
        ],
        cwd=ROOT / "packages/studio_motion_fx",
        env=env,
    )
    if proc.returncode != 0:
        return proc.returncode
    print("E2E OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
