#!/usr/bin/env python3
"""Local open-source subject detection / tracking runner.

Reads a real video, runs OpenCV YuNet (official ONNX face detector) when the
weights are available, OpenCV HOG default people detection, and a salient /
motion fallback, then writes `studio.localVisionTrack.v1` JSON.

Weights are cached outside the git repo (default: /workspace/models/vision).
This script never invents detections or sets performsModelInference unless a
YuNet or HOG box was actually emitted.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import sys
import urllib.request
from pathlib import Path

SCHEMA_VERSION = "studio.localVisionTrack.v1"
RUNNER_ID = "studio.local_vision.track_subject.v1"

DEFAULT_MODEL_DIR = Path("/workspace/models/vision")
YUNET_FILENAME = "face_detection_yunet_2023mar.onnx"
YUNET_MODEL_ID = "opencv-zoo/face_detection_yunet_2023mar"
HOG_MODEL_ID = "opencv/hog_default_people_detector"
YUNET_LICENSE = "Apache-2.0"
YUNET_URL = (
    "https://github.com/opencv/opencv_zoo/raw/main/models/"
    "face_detection_yunet/face_detection_yunet_2023mar.onnx"
)
YUNET_SHA256 = "8f2383e4dd3cfbb4553ea8718107fc0423210dc964f9f4280604804ed2552fa4"
# Official OpenCV Zoo YuNet 2023-03 weight is 232589 bytes.
YUNET_SIZE = 232589

HONESTY_INFERENCE = (
    "Subject boxes came from a real local open-source vision runner that "
    "executed model or detector inference (OpenCV YuNet ONNX and/or OpenCV "
    "HOG people detection), with optional salient/motion fallback and "
    "Kalman smoothing. This is not a cloud AI service and is not official "
    "platform subject detection."
)
HONESTY_HEURISTIC = (
    "The runner did not emit any YuNet or HOG detections. Boxes come only "
    "from salient/motion heuristics. performsModelInference is false."
)
HONESTY_UNAVAILABLE = (
    "Local vision tracking produced no detection boxes. No measurements "
    "were invented."
)


def _err(code: str, message: str, **extra) -> int:
    payload = {
        "schemaVersion": SCHEMA_VERSION,
        "available": False,
        "status": "unavailable",
        "runnerId": RUNNER_ID,
        "modelId": "",
        "modelLicense": "",
        "backend": "",
        "performsModelInference": False,
        "honesty": HONESTY_UNAVAILABLE,
        "unavailableReasonCode": code,
        "averageConfidence": 0.0,
        "frames": [],
        "error": {"code": code, "message": message, **extra},
    }
    print(json.dumps(payload, ensure_ascii=False, separators=(",", ":")))
    return 1


def _sigmoid(x: float) -> float:
    # Honest, uncalibrated mapping of HOG SVM margin / detector scores to [0, 1].
    import math

    return 1.0 / (1.0 + math.exp(-x))


def _clamp_box(x: float, y: float, w: float, h: float, frame_w: int, frame_h: int) -> tuple[float, float, float, float] | None:
    if w < 0:
        x, w = x + w, -w
    if h < 0:
        y, h = y + h, -h
    x2 = min(frame_w, max(0.0, x + w))
    y2 = min(frame_h, max(0.0, y + h))
    x = min(frame_w, max(0.0, x))
    y = min(frame_h, max(0.0, y))
    w = x2 - x
    h = y2 - y
    if w < 1 or h < 1:
        return None
    return (x / frame_w, y / frame_h, w / frame_w, h / frame_h)


def _ensure_yunet(model_dir: Path, download: bool) -> Path | None:
    path = model_dir / YUNET_FILENAME
    if path.is_file() and path.stat().st_size == YUNET_SIZE:
        digest = hashlib.sha256(path.read_bytes()).hexdigest()
        if digest == YUNET_SHA256:
            return path
        # Corrupt cache: refuse to use it.
        return None
    if not download:
        return path if path.is_file() else None
    model_dir.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(".onnx.download")
    try:
        urllib.request.urlretrieve(YUNET_URL, tmp)
        data = tmp.read_bytes()
        digest = hashlib.sha256(data).hexdigest()
        if digest != YUNET_SHA256:
            tmp.unlink(missing_ok=True)
            return None
        tmp.replace(path)
        path.with_suffix(".onnx.sha256").write_text(f"{YUNET_SHA256}  {YUNET_FILENAME}\n")
        return path
    except Exception:
        tmp.unlink(missing_ok=True)
        return None


def _init_yunet(model_path: Path, frame_size: tuple[int, int], score_threshold: float):
    import cv2

    detector = cv2.FaceDetectorYN.create(
        str(model_path),
        "",
        frame_size,
        float(score_threshold),
        0.3,
        5000,
    )
    return detector


def _detect_yunet(detector, frame, score_threshold: float) -> list[dict]:
    import cv2

    h, w = frame.shape[:2]
    detector.setInputSize((w, h))
    _retval, faces = detector.detect(frame)
    out: list[dict] = []
    if faces is None:
        return out
    for face in faces:
        x, y, bw, bh = [float(v) for v in face[:4]]
        score = float(face[-1])
        if score < score_threshold:
            continue
        box = _clamp_box(x, y, bw, bh, w, h)
        if box is None:
            continue
        out.append(
            {
                "box": box,
                "confidence": min(1.0, max(0.0, score)),
                "label": "face",
                "source": "yunet",
            }
        )
    return out


def _detect_hog(frame, score_threshold: float) -> list[dict]:
    import cv2

    h, w = frame.shape[:2]
    hog = cv2.HOGDescriptor()
    hog.setSVMDetector(cv2.HOGDescriptor_getDefaultPeopleDetector())
    # A slightly negative hitThreshold still requires an SVM vote; we then
    # map the raw margin to [0, 1] and apply the caller's confidence threshold.
    rects, weights = hog.detectMultiScale(
        frame,
        hitThreshold=-0.4,
        winStride=(8, 8),
        padding=(16, 16),
        scale=1.05,
        groupThreshold=2,
    )
    out: list[dict] = []
    if rects is None or len(rects) == 0:
        return out
    for rect, weight in zip(rects, weights.reshape(-1)):
        conf = _sigmoid(float(weight))
        if conf < score_threshold:
            continue
        x, y, bw, bh = [float(v) for v in rect]
        box = _clamp_box(x, y, bw, bh, w, h)
        if box is None:
            continue
        out.append(
            {
                "box": box,
                "confidence": conf,
                "label": "person",
                "source": "hog",
            }
        )
    return out


def _is_compact_subject(box: tuple[float, float, float, float]) -> bool:
    _x, _y, w, h = box
    area = w * h
    # Reject near-full-frame MOG2 warm-up blobs and tiny speckles.
    return 0.004 <= area <= 0.35 and 0.03 <= w <= 0.6 and 0.08 <= h <= 0.95


def _detect_salient(frame, prev_gray, fg_mask) -> tuple[list[dict], object]:
    import cv2
    import numpy as np

    h, w = frame.shape[:2]
    hsv = cv2.cvtColor(frame, cv2.COLOR_BGR2HSV)
    gray = cv2.cvtColor(frame, cv2.COLOR_BGR2GRAY)
    highlight = ((hsv[:, :, 1] > 80) & (hsv[:, :, 2] > 80)).astype("uint8") * 255
    # Contrast versus the border median: a compact subject on a simple field.
    border = np.concatenate([gray[0, :], gray[-1, :], gray[:, 0], gray[:, -1]])
    bg = int(np.median(border))
    contrast = (cv2.absdiff(gray, np.full_like(gray, bg)) > 40).astype("uint8") * 255
    motion = None
    if prev_gray is not None:
        delta = cv2.absdiff(prev_gray, gray)
        _, motion = cv2.threshold(delta, 18, 255, cv2.THRESH_BINARY)
    fg = None
    if fg_mask is not None and (fg_mask > 0).mean() <= 0.35:
        fg = fg_mask
    if motion is not None and motion.mean() <= 0.35 * 255:
        fg = motion if fg is None else cv2.bitwise_or(fg, motion)
    combined = cv2.bitwise_or(highlight, contrast)
    if fg is not None:
        combined = cv2.bitwise_or(combined, fg)
    combined = cv2.morphologyEx(
        combined, cv2.MORPH_OPEN, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (7, 7))
    )
    combined = cv2.morphologyEx(
        combined, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (21, 21))
    )
    contours, _ = cv2.findContours(combined, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
    best = None
    for contour in contours:
        area = cv2.contourArea(contour)
        if area < (w * h) * 0.002:
            continue
        x, y, bw, bh = cv2.boundingRect(contour)
        box = _clamp_box(float(x), float(y), float(bw), float(bh), w, h)
        if box is None or not _is_compact_subject(box):
            continue
        if best is None or area > best[0]:
            best = (area, box, x, y, bw, bh)
    if best is None:
        return [], gray
    area, box, x, y, bw, bh = best
    area_score = min(1.0, area / (0.15 * w * h))
    confidence = float(0.35 + 0.45 * area_score)
    region = highlight[y : y + bh, x : x + bw]
    source = "salient" if region.size and region.mean() > 20 else "motion"
    return (
        [{"box": box, "confidence": confidence, "label": "salient", "source": source}],
        gray,
    )


class BoxKalman:
    """Constant-velocity smoother over a normalized (cx, cy, w, h) box."""

    def __init__(self) -> None:
        import cv2
        import numpy as np

        self._cv2 = cv2
        self._np = np
        kf = cv2.KalmanFilter(8, 4)
        kf.transitionMatrix = np.array(
            [
                [1, 0, 0, 0, 1, 0, 0, 0],
                [0, 1, 0, 0, 0, 1, 0, 0],
                [0, 0, 1, 0, 0, 0, 1, 0],
                [0, 0, 0, 1, 0, 0, 0, 1],
                [0, 0, 0, 0, 1, 0, 0, 0],
                [0, 0, 0, 0, 0, 1, 0, 0],
                [0, 0, 0, 0, 0, 0, 1, 0],
                [0, 0, 0, 0, 0, 0, 0, 1],
            ],
            dtype=np.float32,
        )
        kf.measurementMatrix = np.eye(4, 8, dtype=np.float32)
        kf.processNoiseCov = np.eye(8, dtype=np.float32) * 1e-3
        kf.measurementNoiseCov = np.eye(4, dtype=np.float32) * 1e-2
        kf.errorCovPost = np.eye(8, dtype=np.float32)
        self._kf = kf
        self._initialized = False

    def _meas(self, box: tuple[float, float, float, float]):
        x, y, w, h = box
        return self._np.array(
            [[x + w / 2], [y + h / 2], [w], [h]], dtype=self._np.float32
        )

    @staticmethod
    def _box_from_state(cx: float, cy: float, w: float, h: float) -> tuple[float, float, float, float] | None:
        w = min(1.0, max(1e-3, w))
        h = min(1.0, max(1e-3, h))
        x = cx - w / 2
        y = cy - h / 2
        if x < 0:
            x = 0
        if y < 0:
            y = 0
        if x + w > 1:
            x = 1 - w
        if y + h > 1:
            y = 1 - h
        if w <= 0 or h <= 0:
            return None
        return (float(x), float(y), float(w), float(h))

    def correct(self, box: tuple[float, float, float, float]) -> tuple[float, float, float, float]:
        meas = self._meas(box)
        if not self._initialized:
            self._kf.statePost[:4] = meas
            self._kf.statePost[4:] = 0
            self._initialized = True
            return box
        self._kf.predict()
        est = self._kf.correct(meas).reshape(-1)
        out = self._box_from_state(float(est[0]), float(est[1]), float(est[2]), float(est[3]))
        return out or box

    def predict(self) -> tuple[float, float, float, float] | None:
        if not self._initialized:
            return None
        est = self._kf.predict().reshape(-1)
        return self._box_from_state(float(est[0]), float(est[1]), float(est[2]), float(est[3]))


def _pick(preference: str, candidates: dict[str, list[dict]]) -> dict | None:
    order = {
        "face": ("yunet", "hog", "salient"),
        "person": ("hog", "yunet", "salient"),
        "salient": ("salient", "hog", "yunet"),
        "auto": ("yunet", "hog", "salient"),
    }[preference]

    def best(items: list[dict]) -> dict | None:
        return max(items, key=lambda d: d["confidence"]) if items else None

    for key in order:
        picked = best(candidates.get(key, []))
        if picked is not None:
            return picked
    return None


def _model_id(used_sources: set[str], yunet_ready: bool) -> str:
    parts: list[str] = []
    if "yunet" in used_sources or yunet_ready:
        # Only name YuNet when it actually contributed, unless we want to
        # list attempted models. Honesty: name models that produced boxes.
        pass
    if "yunet" in used_sources:
        parts.append(YUNET_MODEL_ID)
    if "hog" in used_sources:
        parts.append(HOG_MODEL_ID)
    if not parts:
        if "salient" in used_sources or "motion" in used_sources:
            return "heuristic/salient-motion"
        return ""
    return "+".join(parts)


def track_video(
    input_path: Path,
    *,
    model_dir: Path,
    preference: str,
    confidence_threshold: float,
    download_yunet: bool,
    media_ref: str,
    start_ms: int | None,
    end_ms: int | None,
) -> dict:
    import cv2

    cap = cv2.VideoCapture(str(input_path))
    if not cap.isOpened():
        raise RuntimeError(f"failed to open video: {input_path}")
    width = int(cap.get(cv2.CAP_PROP_FRAME_WIDTH)) or 0
    height = int(cap.get(cv2.CAP_PROP_FRAME_HEIGHT)) or 0
    fps = float(cap.get(cv2.CAP_PROP_FPS) or 0.0)
    if width <= 0 or height <= 0:
        cap.release()
        raise RuntimeError("video has invalid frame size")

    yunet_path = _ensure_yunet(model_dir, download_yunet)
    yunet = _init_yunet(yunet_path, (width, height), confidence_threshold) if yunet_path else None
    subtractor = cv2.createBackgroundSubtractorMOG2(history=80, varThreshold=16, detectShadows=False)
    kalman = BoxKalman()

    frames: list[dict] = []
    used_sources: set[str] = set()
    prev_gray = None
    index = 0
    yunet_attempted = yunet is not None
    hog_attempted = True

    while True:
        ok, frame = cap.read()
        if not ok:
            break
        if fps > 0:
            time_ms = int(round(1000.0 * index / fps))
        else:
            time_ms = int(cap.get(cv2.CAP_PROP_POS_MSEC) or 0)
        pts_us = time_ms * 1000
        index += 1
        if start_ms is not None and time_ms < start_ms:
            continue
        if end_ms is not None and time_ms > end_ms:
            break

        fg = subtractor.apply(frame)
        _, fg = cv2.threshold(fg, 200, 255, cv2.THRESH_BINARY)
        candidates: dict[str, list[dict]] = {"yunet": [], "hog": [], "salient": []}
        if yunet is not None:
            candidates["yunet"] = _detect_yunet(yunet, frame, confidence_threshold)
        candidates["hog"] = _detect_hog(frame, confidence_threshold)
        salient, prev_gray = _detect_salient(frame, prev_gray, fg)
        candidates["salient"] = salient

        picked = _pick(preference, candidates)
        if picked is not None:
            smoothed = kalman.correct(tuple(picked["box"]))
            used_sources.add(picked["source"])
            frames.append(
                {
                    "timeMs": time_ms,
                    "ptsUs": pts_us,
                    "x": smoothed[0],
                    "y": smoothed[1],
                    "width": smoothed[2],
                    "height": smoothed[3],
                    "box": [smoothed[0], smoothed[1], smoothed[2], smoothed[3]],
                    "confidence": float(picked["confidence"]),
                    "label": picked["label"],
                    "source": picked["source"],
                    "available": True,
                }
            )
        else:
            predicted = kalman.predict()
            if predicted is not None:
                frames.append(
                    {
                        "timeMs": time_ms,
                        "ptsUs": pts_us,
                        "x": predicted[0],
                        "y": predicted[1],
                        "width": predicted[2],
                        "height": predicted[3],
                        "box": [predicted[0], predicted[1], predicted[2], predicted[3]],
                        "confidence": 0.0,
                        "label": "",
                        "source": "kalman_hold",
                        "available": False,
                    }
                )

    cap.release()

    model_sources = {s for s in used_sources if s in {"yunet", "hog"}}
    performs = bool(model_sources)
    usable = [f for f in frames if f["available"]]
    available = bool(usable)
    avg = (
        sum(f["confidence"] for f in frames) / len(frames) if frames else 0.0
    )
    model_id = _model_id(used_sources, yunet_attempted)
    backend_parts = ["opencv"]
    if yunet_attempted:
        backend_parts.append("yunet-onnx")
    if hog_attempted:
        backend_parts.append("hog")
    backend_parts.append("mog2+kalman")
    status = "available" if available else "unavailable"
    if available and not performs:
        status = "degraded"
    honesty = HONESTY_INFERENCE if performs else (
        HONESTY_HEURISTIC if available else HONESTY_UNAVAILABLE
    )
    result = {
        "schemaVersion": SCHEMA_VERSION,
        "available": available,
        "status": status,
        "runnerId": RUNNER_ID,
        "modelId": model_id,
        "modelLicense": YUNET_LICENSE if performs else "",
        "backend": "/".join(backend_parts),
        "performsModelInference": performs,
        "honesty": honesty,
        "averageConfidence": avg,
        "frames": frames,
        "mediaRef": media_ref,
        "sourceWidth": width,
        "sourceHeight": height,
        "runnerMeta": {
            "yunetModelPathCached": str(yunet_path) if yunet_path else None,
            "yunetAttempted": yunet_attempted,
            "hogAttempted": hog_attempted,
            "usedSources": sorted(used_sources),
            "usableFrameCount": len(usable),
            "inputFps": fps,
        },
    }
    if not available:
        result["unavailableReasonCode"] = "noDetections"
    return result


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", required=True, type=Path, help="Input video path")
    parser.add_argument("--output", type=Path, help="Output JSON path (default: stdout)")
    parser.add_argument("--model-dir", type=Path, default=DEFAULT_MODEL_DIR)
    parser.add_argument(
        "--preference",
        choices=["auto", "face", "person", "salient"],
        default="auto",
    )
    parser.add_argument("--confidence-threshold", type=float, default=0.35)
    parser.add_argument("--download-yunet", action="store_true")
    parser.add_argument("--media-ref", type=str, default="")
    parser.add_argument("--start-ms", type=int, default=None)
    parser.add_argument("--end-ms", type=int, default=None)
    args = parser.parse_args(argv)

    if not args.input.is_file():
        return _err("invalidRequest", f"input video not found: {args.input}")
    if args.confidence_threshold < 0 or args.confidence_threshold > 1:
        return _err("invalidRequest", "confidence threshold must be in [0, 1]")

    try:
        import cv2  # noqa: F401
        import numpy  # noqa: F401
    except ImportError as exc:
        return _err("runnerMissing", f"OpenCV/numpy unavailable: {exc}")

    media_ref = args.media_ref or args.input.name
    try:
        result = track_video(
            args.input,
            model_dir=args.model_dir,
            preference=args.preference,
            confidence_threshold=args.confidence_threshold,
            download_yunet=args.download_yunet,
            media_ref=media_ref,
            start_ms=args.start_ms,
            end_ms=args.end_ms,
        )
    except Exception as exc:  # pragma: no cover - surfaced as honest JSON
        return _err("runnerMissing", str(exc))

    text = json.dumps(result, ensure_ascii=False, indent=2)
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(text + "\n")
    else:
        print(text)
    return 0 if result["available"] else 2


if __name__ == "__main__":
    sys.exit(main())
