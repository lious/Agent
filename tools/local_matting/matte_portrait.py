#!/usr/bin/env python3
"""Local open-source portrait matting / background-replacement runner.

Reads a still image or short video, runs the official OpenCV Zoo PP-HumanSeg
ONNX model, feathers the alpha, composites a new background, and writes a
`studio.localPortraitMatte.v1` JSON report that packages/studio_motion_fx can
parse. Weights are cached outside the git repo (default:
/workspace/models/matting). This script never sets performsModelInference
unless real ONNX inference actually ran on at least one frame.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import shutil
import subprocess
import sys
import tempfile
import urllib.request
from pathlib import Path

SCHEMA_VERSION = "studio.localPortraitMatte.v1"
RUNNER_ID = "studio.local_matting.matte_portrait.v1"

DEFAULT_MODEL_DIR = Path("/workspace/models/matting")
MODEL_FILENAME = "human_segmentation_pphumanseg_2023mar.onnx"
MODEL_ID = "opencv-zoo/human_segmentation_pphumanseg_2023mar"
MODEL_LICENSE = "Apache-2.0"
MODEL_INPUT_SIZE = 192
MODEL_INPUT_NAME = "x"
# Official OpenCV Zoo PP-HumanSeg 2023-03 weight (FP32 ONNX, 6.16 MB).
MODEL_SHA256 = "552d8a984054e59b5d773d24b9b12022b22046ceb2bbc4c9aaeaceb36a9ddf24"
MODEL_SIZE = 6163938
MODEL_URLS = (
    "https://huggingface.co/opencv/opencv_zoo/resolve/main/models/"
    "human_segmentation_pphumanseg/human_segmentation_pphumanseg_2023mar.onnx",
    "https://media.githubusercontent.com/media/opencv/opencv_zoo/main/models/"
    "human_segmentation_pphumanseg/human_segmentation_pphumanseg_2023mar.onnx",
)

HONESTY_INFERENCE = (
    "The alpha mask came from a real local open-source ONNX human-"
    "segmentation runner that executed model inference (OpenCV Zoo "
    "PP-HumanSeg). This is not a cloud AI service, not Adobe/RVM/MODNet "
    "binary compatibility, and not official platform portrait segmentation."
)
HONESTY_UNAVAILABLE = (
    "Local portrait matting is unavailable. No alpha mask or background "
    "replacement was invented. Callers should leave the source media unchanged."
)

IMAGE_SUFFIXES = {".png", ".jpg", ".jpeg", ".webp", ".bmp", ".tif", ".tiff"}
VIDEO_SUFFIXES = {".mp4", ".mov", ".mkv", ".webm", ".avi", ".m4v"}


def _normalize_hex(color: str) -> str:
    text = (color or "").strip()
    if len(text) != 7 or not text.startswith("#"):
        raise ValueError(f"solid color must be #RRGGBB, got {color!r}")
    body = text[1:]
    if any(c not in "0123456789abcdefABCDEF" for c in body):
        raise ValueError(f"solid color must be #RRGGBB, got {color!r}")
    return "#" + body.upper()


def _parse_hex_bgr(color: str) -> tuple[int, int, int]:
    hex_color = _normalize_hex(color)
    r = int(hex_color[1:3], 16)
    g = int(hex_color[3:5], 16)
    b = int(hex_color[5:7], 16)
    return (b, g, r)


def _mode_to_json(mode: str) -> str:
    return {
        "solid_color": "solidColor",
        "solidColor": "solidColor",
        "gaussian_blur": "gaussianBlur",
        "gaussianBlur": "gaussianBlur",
        "custom_image": "customImage",
        "customImage": "customImage",
    }[mode]


def _canonical_mode(mode: str) -> str:
    mapping = {
        "solid_color": "solid_color",
        "solidColor": "solid_color",
        "gaussian_blur": "gaussian_blur",
        "gaussianBlur": "gaussian_blur",
        "custom_image": "custom_image",
        "customImage": "custom_image",
    }
    if mode not in mapping:
        raise ValueError(f"unknown background mode: {mode}")
    return mapping[mode]


def _background_json(args: argparse.Namespace) -> dict:
    mode = _mode_to_json(_canonical_mode(args.background))
    payload: dict = {"mode": mode}
    if mode == "solidColor":
        payload["solidColor"] = _normalize_hex(args.solid_color)
    elif mode == "gaussianBlur":
        payload["blurRadius"] = float(args.blur_radius)
    else:
        payload["imageRef"] = str(args.custom_image or "")
    return payload


def _unavailable(
    *,
    reason: str,
    message: str,
    report_path: Path | None = None,
    media_ref: str = "",
    background: dict | None = None,
    feather_radius: float = 0.0,
    runner_id: str = RUNNER_ID,
    model_id: str = "",
    model_license: str = "",
    backend: str = "",
    output_ref: str = "",
) -> dict:
    return {
        "schemaVersion": SCHEMA_VERSION,
        "available": False,
        "status": "unavailable",
        "runnerId": runner_id,
        "modelId": model_id,
        "modelLicense": model_license,
        "backend": backend,
        "performsModelInference": False,
        "frameCount": 0,
        "meanForegroundRatio": 0.0,
        "featherRadius": float(feather_radius),
        "backgroundReplacement": background
        or {"mode": "solidColor", "solidColor": "#000000"},
        "outputRef": output_ref,
        "reasonCode": reason,
        "message": message,
        "honestyNote": HONESTY_UNAVAILABLE,
        "mediaRef": media_ref,
        "frames": [],
    }


def _write_report(path: Path | None, payload: dict) -> None:
    text = json.dumps(payload, ensure_ascii=False, indent=2) + "\n"
    if path is not None:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
    sys.stdout.write(text)


def _sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def _looks_valid_model(path: Path) -> bool:
    if not path.is_file() or path.stat().st_size != MODEL_SIZE:
        return False
    return _sha256_file(path) == MODEL_SHA256


def ensure_model(model_dir: Path, download: bool) -> Path | None:
    path = model_dir / MODEL_FILENAME
    if _looks_valid_model(path):
        return path
    if path.is_file() and path.stat().st_size > 0:
        # Present but corrupt or unexpected; refuse to use it.
        if not download:
            return None
    if not download:
        return None
    model_dir.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(".onnx.download")
    last_error = ""
    for url in MODEL_URLS:
        try:
            req = urllib.request.Request(
                url,
                headers={"User-Agent": "studio-local-matting/8.01"},
            )
            with urllib.request.urlopen(req, timeout=60) as response, tmp.open("wb") as handle:
                shutil.copyfileobj(response, handle)
            if _sha256_file(tmp) != MODEL_SHA256 or tmp.stat().st_size != MODEL_SIZE:
                tmp.unlink(missing_ok=True)
                last_error = f"checksum mismatch from {url}"
                continue
            tmp.replace(path)
            path.with_suffix(".onnx.sha256").write_text(
                f"{MODEL_SHA256}  {MODEL_FILENAME}\n", encoding="utf-8"
            )
            return path
        except Exception as exc:  # noqa: BLE001 — honest download fallback
            last_error = str(exc)
            tmp.unlink(missing_ok=True)
            continue
    sys.stderr.write(f"model download failed: {last_error}\n")
    return None


def _load_session(model_path: Path):
    """Return (session_or_net, backend_id). Prefer onnxruntime, else cv2.dnn."""
    try:
        import onnxruntime as ort

        session = ort.InferenceSession(
            str(model_path), providers=["CPUExecutionProvider"]
        )
        return session, "onnxruntime"
    except Exception:
        import cv2

        net = cv2.dnn.readNet(str(model_path))
        net.setPreferableBackend(cv2.dnn.DNN_BACKEND_OPENCV)
        net.setPreferableTarget(cv2.dnn.DNN_TARGET_CPU)
        return net, "cv2.dnn"


def _preprocess(bgr):
    import cv2
    import numpy as np

    rgb = cv2.cvtColor(bgr, cv2.COLOR_BGR2RGB)
    resized = cv2.resize(
        rgb, (MODEL_INPUT_SIZE, MODEL_INPUT_SIZE), interpolation=cv2.INTER_LINEAR
    )
    blob = resized.astype(np.float32) / 255.0
    blob = (blob - 0.5) / 0.5
    return blob.transpose(2, 0, 1)[None, ...]


def infer_alpha(session, backend: str, bgr):
    import cv2
    import numpy as np

    h, w = bgr.shape[:2]
    blob = _preprocess(bgr)
    if backend == "onnxruntime":
        logits = session.run(None, {MODEL_INPUT_NAME: blob})[0][0]
    else:
        session.setInput(blob, MODEL_INPUT_NAME)
        logits = session.forward()[0]
    # PP-HumanSeg already emits per-class probabilities that sum to 1.
    person = np.clip(logits[1].astype(np.float32), 0.0, 1.0)
    alpha = cv2.resize(person, (w, h), interpolation=cv2.INTER_LINEAR)
    return np.clip(alpha, 0.0, 1.0)


def refine_alpha(
    alpha,
    *,
    feather_radius: float,
    foreground_threshold: float | None,
    alpha_smooth_radius: float,
):
    import cv2
    import numpy as np

    out = alpha.astype(np.float32)
    if foreground_threshold is not None:
        thr = float(foreground_threshold)
        if thr < 0 or thr >= 1:
            raise ValueError("foreground threshold must be in [0, 1)")
        out = np.clip((out - thr) / max(1e-6, 1.0 - thr), 0.0, 1.0)
    if alpha_smooth_radius > 0:
        out = cv2.GaussianBlur(
            out, (0, 0), sigmaX=float(alpha_smooth_radius), sigmaY=float(alpha_smooth_radius)
        )
        out = np.clip(out, 0.0, 1.0)
    if feather_radius > 0:
        out = cv2.GaussianBlur(
            out, (0, 0), sigmaX=float(feather_radius), sigmaY=float(feather_radius)
        )
        out = np.clip(out, 0.0, 1.0)
    return out


def _resize_background(image, width: int, height: int):
    import cv2

    return cv2.resize(image, (width, height), interpolation=cv2.INTER_LINEAR)


def compose_frame(bgr, alpha, args, custom_bg):
    import cv2
    import numpy as np

    h, w = bgr.shape[:2]
    mode = _canonical_mode(args.background)
    if mode == "solid_color":
        background = np.empty_like(bgr)
        background[:, :] = _parse_hex_bgr(args.solid_color)
    elif mode == "gaussian_blur":
        radius = float(args.blur_radius)
        if radius <= 0:
            raise ValueError("blurRadius must be > 0")
        background = cv2.GaussianBlur(
            bgr, (0, 0), sigmaX=radius, sigmaY=radius
        )
    else:
        if custom_bg is None:
            raise ValueError("custom_image mode requires --custom-image")
        background = _resize_background(custom_bg, w, h)
    alpha3 = alpha[:, :, None]
    composed = bgr.astype(np.float32) * alpha3 + background.astype(np.float32) * (
        1.0 - alpha3
    )
    return np.clip(composed, 0, 255).astype("uint8")


def _is_image(path: Path) -> bool:
    return path.suffix.lower() in IMAGE_SUFFIXES


def _is_video(path: Path) -> bool:
    return path.suffix.lower() in VIDEO_SUFFIXES


def _open_media(path: Path):
    import cv2

    if _is_image(path):
        image = cv2.imread(str(path), cv2.IMREAD_COLOR)
        if image is None:
            raise FileNotFoundError(f"could not read image: {path}")
        return "image", image, None, 0.0
    capture = cv2.VideoCapture(str(path))
    if not capture.isOpened():
        # Some stills use an unexpected suffix; try as an image last.
        image = cv2.imread(str(path), cv2.IMREAD_COLOR)
        if image is not None:
            return "image", image, None, 0.0
        raise FileNotFoundError(f"could not open media: {path}")
    fps = float(capture.get(cv2.CAP_PROP_FPS) or 0.0)
    return "video", None, capture, fps


def _write_image(path: Path, bgr) -> None:
    import cv2

    path.parent.mkdir(parents=True, exist_ok=True)
    if not cv2.imwrite(str(path), bgr):
        raise RuntimeError(f"failed to write image: {path}")


def _encode_video_ffmpeg(frame_dir: Path, output: Path, fps: float, width: int, height: int) -> None:
    ffmpeg = shutil.which("ffmpeg")
    if not ffmpeg:
        raise RuntimeError("ffmpeg is required to write video output")
    output.parent.mkdir(parents=True, exist_ok=True)
    cmd = [
        ffmpeg,
        "-y",
        "-loglevel",
        "error",
        "-framerate",
        f"{fps if fps > 0 else 12}",
        "-i",
        str(frame_dir / "frame_%06d.png"),
        "-s",
        f"{width}x{height}",
        "-c:v",
        "libx264",
        "-pix_fmt",
        "yuv420p",
        "-movflags",
        "+faststart",
        str(output),
    ]
    subprocess.run(cmd, check=True)


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", required=True, help="Source image or short video")
    parser.add_argument("--output", required=True, help="Composited image or video path")
    parser.add_argument("--report", help="JSON report path (default: <output>.json)")
    parser.add_argument(
        "--model-dir",
        default=str(DEFAULT_MODEL_DIR),
        help="Cache directory for ONNX weights (outside git)",
    )
    parser.add_argument(
        "--download-model",
        action="store_true",
        help="Fetch the official PP-HumanSeg ONNX weight if missing",
    )
    parser.add_argument(
        "--background",
        default="solid_color",
        help="solid_color | gaussian_blur | custom_image",
    )
    parser.add_argument("--solid-color", default="#00FF00", help="Background #RRGGBB")
    parser.add_argument(
        "--blur-radius",
        type=float,
        default=21.0,
        help="Gaussian background blur sigma (pixels)",
    )
    parser.add_argument("--custom-image", help="Background image for custom_image mode")
    parser.add_argument(
        "--feather-radius",
        type=float,
        default=0.0,
        help="Gaussian feather applied to the alpha edge (pixels, >= 0)",
    )
    parser.add_argument(
        "--foreground-threshold",
        type=float,
        default=None,
        help="Optional soft threshold in [0, 1) applied before feathering",
    )
    parser.add_argument(
        "--alpha-smooth-radius",
        type=float,
        default=0.0,
        help="Optional pre-feather Gaussian smoothing of the alpha (pixels)",
    )
    parser.add_argument("--max-frames", type=int, default=None)
    parser.add_argument("--target-fps", type=float, default=None)
    parser.add_argument("--media-ref", default="")
    parser.add_argument("--preferred-model-id", default="")
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    source = Path(args.input)
    output = Path(args.output)
    report_path = Path(args.report) if args.report else output.with_suffix(output.suffix + ".json")
    media_ref = args.media_ref or source.name
    feather = float(args.feather_radius)

    def fail(reason: str, message: str, extra_bg: dict | None = None, model_id: str = "") -> int:
        try:
            background = extra_bg if extra_bg is not None else _background_json(args)
        except Exception:
            background = {"mode": "solidColor", "solidColor": "#000000"}
        payload = _unavailable(
            reason=reason,
            message=message,
            media_ref=media_ref,
            background=background,
            feather_radius=max(0.0, feather) if feather == feather else 0.0,
            model_id=model_id,
        )
        _write_report(report_path, payload)
        return 1

    try:
        mode = _canonical_mode(args.background)
        if feather < 0 or feather != feather or feather == float("inf"):
            return fail("invalidRequest", "featherRadius must be a finite number >= 0")
        if mode == "solid_color":
            _normalize_hex(args.solid_color)
        elif mode == "gaussian_blur" and float(args.blur_radius) <= 0:
            return fail("invalidRequest", "blurRadius must be > 0")
        elif mode == "custom_image" and not (args.custom_image or "").strip():
            return fail("invalidRequest", "custom_image mode requires --custom-image")
        if args.max_frames is not None and args.max_frames <= 0:
            return fail("invalidRequest", "maxFrames must be >= 1")
        if args.target_fps is not None and args.target_fps <= 0:
            return fail("invalidRequest", "targetFps must be > 0")
    except ValueError as exc:
        return fail("invalidRequest", str(exc))

    if not source.is_file():
        return fail("invalidRequest", f"input does not exist: {source}")

    custom_bg = None
    if mode == "custom_image":
        import cv2

        custom_bg = cv2.imread(str(args.custom_image), cv2.IMREAD_COLOR)
        if custom_bg is None:
            return fail("invalidRequest", f"could not read custom background: {args.custom_image}")

    model_path = ensure_model(Path(args.model_dir), args.download_model)
    if model_path is None:
        return fail(
            "modelMissing",
            "Official PP-HumanSeg ONNX weight is missing or failed checksum. "
            "Pass --download-model and cache it under /workspace/models/matting/.",
        )

    try:
        session, backend = _load_session(model_path)
    except Exception as exc:  # noqa: BLE001
        return fail("inferenceFailed", f"failed to load ONNX model: {exc}", model_id=MODEL_ID)

    try:
        kind, still, capture, source_fps = _open_media(source)
    except Exception as exc:  # noqa: BLE001
        return fail("invalidRequest", str(exc), model_id=MODEL_ID)

    frame_stats: list[dict] = []
    ratios: list[float] = []
    width = height = 0
    wrote_frames = 0
    out_fps = float(args.target_fps) if args.target_fps else (source_fps or 0.0)
    sample_period = (1.0 / args.target_fps) if args.target_fps else None

    try:
        if kind == "image":
            alpha = refine_alpha(
                infer_alpha(session, backend, still),
                feather_radius=feather,
                foreground_threshold=args.foreground_threshold,
                alpha_smooth_radius=float(args.alpha_smooth_radius or 0.0),
            )
            composed = compose_frame(still, alpha, args, custom_bg)
            height, width = composed.shape[:2]
            if _is_video(output):
                with tempfile.TemporaryDirectory(prefix="studio_p8_matte_") as tmp:
                    frame_path = Path(tmp) / "frame_000001.png"
                    _write_image(frame_path, composed)
                    _encode_video_ffmpeg(
                        Path(tmp), output, out_fps if out_fps > 0 else 12.0, width, height
                    )
            else:
                _write_image(output, composed)
            ratio = float(alpha.mean())
            ratios.append(ratio)
            frame_stats.append({"index": 0, "timeMs": 0, "foregroundRatio": ratio})
            wrote_frames = 1
        else:
            import cv2

            wanted_fps = args.target_fps
            max_frames = args.max_frames
            next_keep_t = 0.0
            index = 0
            tmp_dir_ctx = tempfile.TemporaryDirectory(prefix="studio_p8_matte_")
            tmp_dir = Path(tmp_dir_ctx.name)
            try:
                while True:
                    ok, frame = capture.read()
                    if not ok or frame is None:
                        break
                    t_ms = capture.get(cv2.CAP_PROP_POS_MSEC)
                    t_sec = (t_ms / 1000.0) if t_ms and t_ms > 0 else (
                        index / source_fps if source_fps > 0 else index / 12.0
                    )
                    if sample_period is not None and t_sec + 1e-9 < next_keep_t:
                        index += 1
                        continue
                    if sample_period is not None:
                        next_keep_t += sample_period
                    alpha = refine_alpha(
                        infer_alpha(session, backend, frame),
                        feather_radius=feather,
                        foreground_threshold=args.foreground_threshold,
                        alpha_smooth_radius=float(args.alpha_smooth_radius or 0.0),
                    )
                    composed = compose_frame(frame, alpha, args, custom_bg)
                    height, width = composed.shape[:2]
                    wrote_frames += 1
                    ratio = float(alpha.mean())
                    ratios.append(ratio)
                    time_ms = int(round(t_sec * 1000.0))
                    frame_stats.append(
                        {
                            "index": wrote_frames - 1,
                            "timeMs": max(0, time_ms),
                            "foregroundRatio": ratio,
                        }
                    )
                    if _is_image(output) and wrote_frames == 1:
                        _write_image(output, composed)
                    elif not _is_image(output):
                        _write_image(tmp_dir / f"frame_{wrote_frames:06d}.png", composed)
                    index += 1
                    if max_frames is not None and wrote_frames >= max_frames:
                        break
                if wrote_frames == 0:
                    return fail("inferenceFailed", "video contained no readable frames", model_id=MODEL_ID)
                if not _is_image(output):
                    if out_fps <= 0:
                        out_fps = source_fps if source_fps > 0 else 12.0
                    _encode_video_ffmpeg(tmp_dir, output, out_fps, width, height)
            finally:
                tmp_dir_ctx.cleanup()
    except Exception as exc:  # noqa: BLE001
        return fail("inferenceFailed", f"matting failed: {exc}", model_id=MODEL_ID)
    finally:
        if capture is not None:
            capture.release()

    if wrote_frames <= 0 or not output.is_file() or output.stat().st_size <= 0:
        return fail("inferenceFailed", "no composited output was written", model_id=MODEL_ID)

    mean_ratio = float(sum(ratios) / len(ratios)) if ratios else 0.0
    mean_ratio = min(1.0, max(0.0, mean_ratio))
    payload = {
        "schemaVersion": SCHEMA_VERSION,
        "available": True,
        "status": "available",
        "runnerId": RUNNER_ID,
        "modelId": MODEL_ID,
        "modelLicense": MODEL_LICENSE,
        "backend": backend,
        "performsModelInference": True,
        "frameCount": wrote_frames,
        "width": int(width),
        "height": int(height),
        "meanForegroundRatio": mean_ratio,
        "featherRadius": feather,
        "backgroundReplacement": _background_json(args),
        "outputRef": str(output),
        "mediaRef": media_ref,
        "honestyNote": HONESTY_INFERENCE,
        "message": (
            f"Matted {wrote_frames} frame(s) with {MODEL_ID} via {backend}."
        ),
        "frames": frame_stats,
        "preferredModelId": args.preferred_model_id or None,
    }
    if kind == "video" or _is_video(output):
        payload["fps"] = float(out_fps if out_fps > 0 else (source_fps or 12.0))
    # Drop null optional to keep the Dart contract tidy.
    if payload["preferredModelId"] is None:
        del payload["preferredModelId"]
    _write_report(report_path, payload)
    return 0


if __name__ == "__main__":
    sys.exit(main())
