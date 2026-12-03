#!/usr/bin/env python3
"""End-to-end: synthetic portrait -> local ONNX matter -> Dart contract parse."""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

import cv2
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
TOOL_DIR = Path(__file__).resolve().parent
DEFAULT_TMP = Path("/tmp/studio_p8_matting_e2e")
MODEL_DIR = Path("/workspace/models/matting")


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


def _run(cmd: list[str], **kwargs) -> None:
    print("+", " ".join(str(c) for c in cmd), flush=True)
    subprocess.run(cmd, check=True, **kwargs)


def _load_report(path: Path) -> dict:
    data = json.loads(path.read_text(encoding="utf-8"))
    print(
        f"report {path.name}: available={data.get('available')} "
        f"inference={data.get('performsModelInference')} "
        f"model={data.get('modelId')} backend={data.get('backend')} "
        f"frames={data.get('frameCount')} meanFG={data.get('meanForegroundRatio')} "
        f"mode={(data.get('backgroundReplacement') or {}).get('mode')}",
        flush=True,
    )
    return data


def _assert_success_report(data: dict, *, min_frames: int = 1) -> None:
    if not data.get("available"):
        raise SystemExit(f"runner marked available=false: {data.get('message')}")
    if data.get("schemaVersion") != "studio.localPortraitMatte.v1":
        raise SystemExit("unexpected schemaVersion")
    if not data.get("performsModelInference"):
        raise SystemExit("runner did not perform ONNX model inference")
    if not data.get("runnerId") or not data.get("modelId"):
        raise SystemExit("runnerId/modelId missing")
    if not data.get("modelLicense") or not data.get("backend"):
        raise SystemExit("modelLicense/backend missing")
    if int(data.get("frameCount") or 0) < min_frames:
        raise SystemExit(f"frameCount < {min_frames}")
    ratio = float(data.get("meanForegroundRatio") or 0.0)
    if not (0.05 < ratio < 0.90):
        raise SystemExit(f"meanForegroundRatio out of expected range: {ratio}")
    bg = data.get("backgroundReplacement")
    if not isinstance(bg, dict) or not bg.get("mode"):
        raise SystemExit("backgroundReplacement missing")
    if data.get("featherRadius") is None or float(data["featherRadius"]) < 0:
        raise SystemExit("featherRadius missing or invalid")


def _corner_mean(image: np.ndarray, size: int = 24) -> np.ndarray:
    h, w = image.shape[:2]
    patches = [
        image[0:size, 0:size],
        image[0:size, w - size : w],
        image[h - size : h, 0:size],
        image[h - size : h, w - size : w],
    ]
    return np.mean([p.reshape(-1, 3).mean(axis=0) for p in patches], axis=0)


def _center_patch(image: np.ndarray, size: int = 80) -> np.ndarray:
    h, w = image.shape[:2]
    y0 = max(0, h // 3 - size // 2)
    x0 = max(0, w // 2 - size // 2)
    return image[y0 : y0 + size, x0 : x0 + size]


def main() -> int:
    tmp = Path(os.environ.get("STUDIO_P8_MATTING_TMP", DEFAULT_TMP))
    if tmp.exists():
        shutil.rmtree(tmp)
    tmp.mkdir(parents=True)
    py = _python()

    print("== generate original synthetic portrait, custom background, short video ==")
    _run(
        [
            py,
            str(TOOL_DIR / "generate_portrait_media.py"),
            "--outdir",
            str(tmp),
            "--width",
            "640",
            "--height",
            "800",
            "--fps",
            "12",
            "--frames",
            "16",
        ]
    )
    source = tmp / "portrait_source.png"
    custom_bg = tmp / "custom_background.png"
    video = tmp / "portrait_clip.mp4"
    for path in (source, custom_bg, video):
        if not path.is_file() or path.stat().st_size < 1000:
            raise SystemExit(f"missing or tiny fixture: {path}")
    print(f"source={source} ({source.stat().st_size} B)")
    print(f"video={video} ({video.stat().st_size} B)")

    runner = [
        py,
        str(TOOL_DIR / "matte_portrait.py"),
        "--model-dir",
        str(MODEL_DIR),
        "--download-model",
        "--media-ref",
    ]

    cases = [
        {
            "name": "solid_color",
            "input": source,
            "output": tmp / "portrait_solid.png",
            "report": tmp / "portrait_solid.json",
            "media_ref": "portrait_source.png",
            "extra": ["--background", "solid_color", "--solid-color", "#00FF00", "--feather-radius", "2"],
            "min_frames": 1,
        },
        {
            "name": "gaussian_blur",
            "input": source,
            "output": tmp / "portrait_blur.png",
            "report": tmp / "portrait_blur.json",
            "media_ref": "portrait_source.png",
            "extra": ["--background", "gaussian_blur", "--blur-radius", "25", "--feather-radius", "3"],
            "min_frames": 1,
        },
        {
            "name": "custom_image",
            "input": video,
            "output": tmp / "portrait_custom.mp4",
            "report": tmp / "portrait_custom.json",
            "media_ref": "portrait_clip.mp4",
            "extra": [
                "--background",
                "custom_image",
                "--custom-image",
                str(custom_bg),
                "--feather-radius",
                "2",
                "--max-frames",
                "16",
            ],
            "min_frames": 8,
        },
    ]

    reports: list[Path] = []
    for case in cases:
        print(f"== run local matter ({case['name']}) ==")
        _run(
            runner
            + [
                case["media_ref"],
                "--input",
                str(case["input"]),
                "--output",
                str(case["output"]),
                "--report",
                str(case["report"]),
                *case["extra"],
            ]
        )
        out = Path(case["output"])
        if not out.is_file() or out.stat().st_size < 1000:
            raise SystemExit(f"output missing or empty: {out}")
        report = _load_report(Path(case["report"]))
        _assert_success_report(report, min_frames=case["min_frames"])
        reports.append(Path(case["report"]))

    print("== pixel-level background replacement checks ==")
    original = cv2.imread(str(source), cv2.IMREAD_COLOR)
    if original is None:
        raise SystemExit("could not re-read source portrait")
    solid = cv2.imread(str(tmp / "portrait_solid.png"), cv2.IMREAD_COLOR)
    blur = cv2.imread(str(tmp / "portrait_blur.png"), cv2.IMREAD_COLOR)
    if solid is None or blur is None:
        raise SystemExit("could not read composited stills")

    # Solid green background: corners should land near #00FF00 (BGR 0,255,0).
    solid_corners = _corner_mean(solid)
    print(f"solid corner mean BGR={solid_corners}")
    if abs(float(solid_corners[1]) - 255) > 30 or float(solid_corners[0]) > 30 or float(solid_corners[2]) > 30:
        raise SystemExit(f"solid-color corners are not green enough: {solid_corners}")
    # Person (head) region should stay close to the source, not solid green.
    face_delta = np.mean(np.abs(_center_patch(solid).astype(np.int16) - _center_patch(original).astype(np.int16)))
    print(f"solid face mean abs delta={face_delta:.2f}")
    if face_delta > 25:
        raise SystemExit("solid-color composite changed the foreground too much")

    # Gaussian blur: corners should be smoother than the source corners.
    def _sharpness(img: np.ndarray) -> float:
        gray = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY)
        h, w = gray.shape
        corners = np.block(
            [
                [gray[0:40, 0:40], gray[0:40, w - 40 : w]],
                [gray[h - 40 : h, 0:40], gray[h - 40 : h, w - 40 : w]],
            ]
        )
        return float(cv2.Laplacian(corners, cv2.CV_64F).var())

    src_sharp = _sharpness(original)
    blur_sharp = _sharpness(blur)
    print(f"corner Laplacian variance: source={src_sharp:.3f} blurred={blur_sharp:.3f}")
    if blur_sharp >= src_sharp * 0.85:
        # Office background is already quite flat; also require a visible pixel change.
        corner_delta = np.mean(np.abs(_corner_mean(blur) - _corner_mean(original)))
        print(f"blur corner mean abs delta={corner_delta:.2f}")
        if corner_delta < 1.5 and blur_sharp >= src_sharp:
            raise SystemExit("gaussian-blur background did not change the backdrop")
    face_delta_blur = np.mean(
        np.abs(_center_patch(blur).astype(np.int16) - _center_patch(original).astype(np.int16))
    )
    print(f"blur face mean abs delta={face_delta_blur:.2f}")
    if face_delta_blur > 25:
        raise SystemExit("gaussian-blur composite changed the foreground too much")

    # Custom-image video: first composited frame corners should follow the patterned bg,
    # not the original office wall. Extract frame 1 via ffmpeg.
    first_custom = tmp / "custom_frame0.png"
    _run(
        [
            "ffmpeg",
            "-y",
            "-loglevel",
            "error",
            "-i",
            str(tmp / "portrait_custom.mp4"),
            "-frames:v",
            "1",
            str(first_custom),
        ]
    )
    custom_frame = cv2.imread(str(first_custom), cv2.IMREAD_COLOR)
    custom_src = cv2.imread(str(custom_bg), cv2.IMREAD_COLOR)
    if custom_frame is None or custom_src is None:
        raise SystemExit("could not read custom-image frame")
    custom_corners = _corner_mean(custom_frame)
    pattern_corners = _corner_mean(custom_src)
    office_corners = _corner_mean(original)
    dist_pattern = float(np.linalg.norm(custom_corners - pattern_corners))
    dist_office = float(np.linalg.norm(custom_corners - office_corners))
    print(
        f"custom corners BGR={custom_corners} "
        f"dist(pattern)={dist_pattern:.2f} dist(office)={dist_office:.2f}",
        flush=True,
    )
    if dist_pattern > 40 or dist_pattern >= dist_office:
        raise SystemExit("custom-image corners did not follow the replacement background")

    print("== dart contract parse of real runner reports ==", flush=True)
    env = os.environ.copy()
    env["STUDIO_LOCAL_MATTING_E2E_JSON"] = ";".join(str(p) for p in reports)
    env["PATH"] = str(Path(_dart()).parent) + os.pathsep + env.get("PATH", "")
    proc = subprocess.run(
        [_dart(), "test", "test/portrait_matting_test.dart"],
        cwd=ROOT / "packages/studio_motion_fx",
        env=env,
    )
    if proc.returncode != 0:
        return proc.returncode
    print("E2E OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
