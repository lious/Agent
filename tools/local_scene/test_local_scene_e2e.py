#!/usr/bin/env python3
"""End-to-end: ffmpeg 3-scene clip -> detect_scenes.py -> Dart contract plan."""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TOOL_DIR = Path(__file__).resolve().parent
DEFAULT_TMP = Path("/tmp/studio_p9_scene_e2e")
TRUE_CUTS_MS = (2000, 4000)
MAX_ERROR_MS = 200
SCENE_COUNT = 3
FPS = 25
SCENE_SECONDS = 2
WIDTH = 640
HEIGHT = 360


def _python() -> str:
    for cand in (Path("/workspace/venv-vision/bin/python"), Path(sys.executable)):
        if cand.is_file():
            return str(cand)
    return "python3"


def _dart() -> str:
    env = os.environ.get("DART")
    if env:
        return env
    for cand in (
        Path("/workspace/toolchains/flutter/bin/cache/dart-sdk/bin/dart"),
        Path("/workspace/toolchains/flutter/bin/dart"),
        Path(shutil.which("dart") or ""),
    ):
        if cand.is_file():
            return str(cand)
    raise SystemExit("dart executable not found")


def _ffmpeg() -> str:
    found = shutil.which("ffmpeg")
    if not found:
        raise SystemExit("ffmpeg executable not found")
    return found


def _run(cmd: list[str], **kwargs) -> None:
    print("+", " ".join(str(c) for c in cmd), flush=True)
    subprocess.run(cmd, check=True, **kwargs)


def generate_three_scene_video(path: Path) -> None:
    """Synthesize a 6s clip with hard cuts at 2000ms and 4000ms.

    The three scenes are deliberately far apart in hue, texture and geometry
    so HSV-histogram + frame-difference scoring has an unambiguous peak
    at each edit (solid red grid, cyan bars, yellow/black checkerboard).
    """
    path.parent.mkdir(parents=True, exist_ok=True)
    size = f"{WIDTH}x{HEIGHT}"
    rate = str(FPS)
    duration = str(SCENE_SECONDS)
    _run(
        [
            _ffmpeg(),
            "-y",
            "-loglevel",
            "error",
            "-f",
            "lavfi",
            "-t",
            duration,
            "-i",
            f"color=c=0xD00000:s={size}:r={rate},drawgrid=w=96:h=96:t=8:c=0x400000",
            "-f",
            "lavfi",
            "-t",
            duration,
            "-i",
            f"color=c=0x00C8C8:s={size}:r={rate},drawgrid=w=16:h=160:t=8:c=0x004040",
            "-f",
            "lavfi",
            "-t",
            duration,
            "-i",
            (
                f"nullsrc=s={size}:r={rate}:d={duration},format=yuv444p,"
                "geq=r='if(mod(floor(X/32)+floor(Y/32),2),16,240)':"
                "g='if(mod(floor(X/32)+floor(Y/32),2),16,200)':"
                "b='if(mod(floor(X/32)+floor(Y/32),2),16,16)'"
            ),
            "-filter_complex",
            "[0][1][2]concat=n=3:v=1:a=0,format=yuv420p",
            "-c:v",
            "libx264",
            "-preset",
            "veryfast",
            "-crf",
            "14",
            "-bf",
            "0",
            "-g",
            rate,
            "-pix_fmt",
            "yuv420p",
            "-movflags",
            "+faststart",
            str(path),
        ]
    )


def _assert_report(data: dict, video: Path) -> None:
    if not data.get("available"):
        raise SystemExit(f"runner marked available=false: {data.get('message')}")
    if data.get("schemaVersion") != "studio.localSceneCutDetect.v1":
        raise SystemExit(f"unexpected schemaVersion: {data.get('schemaVersion')}")
    if data.get("engineId") != "studio.local_scene.hsv_framediff.v1":
        raise SystemExit(f"unexpected engineId: {data.get('engineId')}")
    if data.get("performsModelInference") is not False:
        raise SystemExit("performsModelInference must be false for classical CV")
    required = ("cutTimestampsMs", "sceneCount", "fps", "durationMs", "engineId", "cuts")
    missing = [key for key in required if key not in data]
    if missing:
        raise SystemExit(f"JSON missing required fields: {missing}")
    fps = float(data["fps"])
    duration_ms = int(data["durationMs"])
    scene_count = int(data["sceneCount"])
    cuts = [int(ts) for ts in data["cutTimestampsMs"]]
    print(
        f"report: engineId={data.get('engineId')} fps={fps} "
        f"durationMs={duration_ms} frameCount={data.get('frameCount')} "
        f"sceneCount={scene_count} cutTimestampsMs={cuts}",
        flush=True,
    )
    if fps <= 0:
        raise SystemExit(f"invalid fps: {fps}")
    if duration_ms < 5800 or duration_ms > 6200:
        raise SystemExit(f"durationMs not near 6000: {duration_ms}")
    if scene_count != SCENE_COUNT:
        raise SystemExit(f"expected sceneCount=={SCENE_COUNT}, got {scene_count}")
    if len(cuts) != 2:
        raise SystemExit(f"expected exactly 2 cuts, got {cuts}")
    if scene_count != len(cuts) + 1:
        raise SystemExit("sceneCount must equal len(cutTimestampsMs) + 1")
    for expected, actual in zip(TRUE_CUTS_MS, cuts, strict=True):
        error = abs(actual - expected)
        print(f"cut {actual}ms vs true {expected}ms (error {error}ms)", flush=True)
        if error > MAX_ERROR_MS:
            raise SystemExit(
                f"cut {actual}ms is more than ±{MAX_ERROR_MS}ms from {expected}ms"
            )
    detailed = data.get("cuts") or []
    if len(detailed) != 2:
        raise SystemExit(f"cuts[] must have 2 entries, got {len(detailed)}")
    for item, ts in zip(detailed, cuts, strict=True):
        if int(item.get("timestampMs")) != ts:
            raise SystemExit("cuts[].timestampMs does not match cutTimestampsMs")
        for field in ("score", "histDiff", "frameDiff", "confidence", "frameIndex"):
            if field not in item:
                raise SystemExit(f"cuts[] missing {field}")
    if not video.is_file() or video.stat().st_size < 1000:
        raise SystemExit(f"fixture video missing or tiny: {video}")


def main() -> int:
    tmp = Path(os.environ.get("STUDIO_P9_SCENE_TMP", DEFAULT_TMP))
    if tmp.exists():
        shutil.rmtree(tmp)
    tmp.mkdir(parents=True)
    video = tmp / "three_scenes.mp4"
    report = tmp / "scene_cuts.json"

    print("== synthesize 3-scene / 6s test video with ffmpeg ==", flush=True)
    generate_three_scene_video(video)
    print(f"video={video} ({video.stat().st_size} B)", flush=True)

    print("== run detect_scenes.py ==", flush=True)
    _run(
        [
            _python(),
            str(TOOL_DIR / "detect_scenes.py"),
            "--input",
            str(video),
            "--output-json",
            str(report),
            "--media-ref",
            "three_scenes.mp4",
            "--threshold",
            "0.35",
            "--min-scene-ms",
            "400",
        ]
    )
    data = json.loads(report.read_text(encoding="utf-8"))
    _assert_report(data, video)

    print("== dart contract parse + deterministic 3-segment split plan ==", flush=True)
    env = os.environ.copy()
    env["STUDIO_LOCAL_SCENE_E2E_JSON"] = str(report)
    env["PATH"] = str(Path(_dart()).parent) + os.pathsep + env.get("PATH", "")
    proc = subprocess.run(
        [_dart(), "test", "test/scene_detect_test.dart"],
        cwd=ROOT / "packages/studio_nle_ops",
        env=env,
    )
    if proc.returncode != 0:
        return proc.returncode
    print("E2E OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
