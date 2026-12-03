#!/usr/bin/env python3
"""Deterministic local scene-cut detector (HSV histogram + frame difference).

This is classical computer vision, not deep-learning model inference.
`performsModelInference` is always false. The script never invents cuts when
the input cannot be read; it emits an honest unavailable report instead.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path
from typing import Any

import cv2
import numpy as np

SCHEMA_VERSION = "studio.localSceneCutDetect.v1"
ENGINE_ID = "studio.local_scene.hsv_framediff.v1"
DEFAULT_THRESHOLD = 0.35
DEFAULT_MIN_SCENE_MS = 400
# Fusion weights for the normalized combination score in [0, 1].
HIST_WEIGHT = 0.70
FRAME_WEIGHT = 0.30
H_BINS = 32
S_BINS = 16
V_BINS = 8

HONESTY_NOTE = (
    "Deterministic HSV-histogram and frame-difference scene-cut detection. "
    "This is classical computer vision, not deep-learning model inference, "
    "and not a claim of production-grade shot detection on every edit style."
)


def _unavailable_payload(
    *,
    reason_code: str,
    message: str,
    media_ref: str = "",
    threshold: float = DEFAULT_THRESHOLD,
    min_scene_ms: int = DEFAULT_MIN_SCENE_MS,
    input_path: str = "",
) -> dict[str, Any]:
    return {
        "schemaVersion": SCHEMA_VERSION,
        "available": False,
        "status": "unavailable",
        "engineId": ENGINE_ID,
        "performsModelInference": False,
        "fps": 0.0,
        "durationMs": 0,
        "frameCount": 0,
        "threshold": threshold,
        "minSceneDurationMs": min_scene_ms,
        "cutTimestampsMs": [],
        "cuts": [],
        "sceneCount": 0,
        "reasonCode": reason_code,
        "message": message,
        "honestyNote": HONESTY_NOTE,
        "mediaRef": media_ref,
        "input": input_path,
    }


def _write_json(path: Path | None, payload: dict[str, Any]) -> None:
    text = json.dumps(payload, ensure_ascii=False, indent=2) + "\n"
    if path is None:
        sys.stdout.write(text)
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


def _hsv_histogram(frame_bgr: np.ndarray) -> np.ndarray:
    hsv = cv2.cvtColor(frame_bgr, cv2.COLOR_BGR2HSV)
    hist = cv2.calcHist(
        [hsv],
        [0, 1, 2],
        None,
        [H_BINS, S_BINS, V_BINS],
        [0, 180, 0, 256, 0, 256],
    )
    hist = cv2.normalize(hist, None, alpha=1.0, beta=0.0, norm_type=cv2.NORM_L1)
    return hist.astype(np.float32)


def _hist_diff(prev_hist: np.ndarray, curr_hist: np.ndarray) -> float:
    # Bhattacharyya distance on L1-normalized histograms is in [0, 1].
    dist = float(cv2.compareHist(prev_hist, curr_hist, cv2.HISTCMP_BHATTACHARYYA))
    if not np.isfinite(dist):
        return 1.0
    return float(min(1.0, max(0.0, dist)))


def _frame_diff(prev_gray: np.ndarray, curr_gray: np.ndarray) -> float:
    delta = cv2.absdiff(prev_gray, curr_gray)
    return float(np.mean(delta, dtype=np.float64) / 255.0)


def _fusion_score(hist_diff: float, frame_diff: float) -> float:
    score = HIST_WEIGHT * hist_diff + FRAME_WEIGHT * frame_diff
    return float(min(1.0, max(0.0, score)))


def _timestamp_ms(frame_index: int, fps: float) -> int:
    if fps <= 0:
        return 0
    return int(round(frame_index * 1000.0 / fps))


def _select_peaks(
    scores: list[float],
    hist_diffs: list[float],
    frame_diffs: list[float],
    later_frame_indices: list[int],
    *,
    fps: float,
    threshold: float,
    min_scene_ms: int,
    duration_ms: int,
    window_start_ms: int | None = None,
    window_end_ms: int | None = None,
) -> list[dict[str, Any]]:
    """Pick local maxima above threshold, then NMS by min scene duration.

    `scores[i]` is the fusion score for arriving at frame
    `later_frame_indices[i]` (the difference versus the previous frame).
    """
    n = len(scores)
    candidates: list[int] = []
    for i, score in enumerate(scores):
        if score < threshold:
            continue
        left = scores[i - 1] if i > 0 else -1.0
        right = scores[i + 1] if i + 1 < n else -1.0
        if score >= left and score >= right:
            candidates.append(i)

    # Highest score first; earlier frame breaks ties. Reject a candidate
    # that falls within min_scene_ms of an already accepted cut, or that
    # would create a head/tail shorter than min_scene_ms.
    ranked = sorted(candidates, key=lambda i: (-scores[i], later_frame_indices[i]))
    accepted: list[int] = []
    accepted_ts: list[int] = []
    for i in ranked:
        frame_index = later_frame_indices[i]
        ts = _timestamp_ms(frame_index, fps)
        if ts <= 0 or ts >= duration_ms:
            continue
        if window_start_ms is not None and ts < window_start_ms:
            continue
        if window_end_ms is not None and ts >= window_end_ms:
            continue
        if ts < min_scene_ms or (duration_ms - ts) < min_scene_ms:
            continue
        if any(abs(ts - other) < min_scene_ms for other in accepted_ts):
            continue
        accepted.append(i)
        accepted_ts.append(ts)

    accepted.sort(key=lambda i: later_frame_indices[i])
    cuts: list[dict[str, Any]] = []
    for i in accepted:
        frame_index = later_frame_indices[i]
        score = float(scores[i])
        cuts.append(
            {
                "timestampMs": _timestamp_ms(frame_index, fps),
                "frameIndex": int(frame_index),
                "score": score,
                "histDiff": float(hist_diffs[i]),
                "frameDiff": float(frame_diffs[i]),
                "confidence": score,
            }
        )
    return cuts


def detect_scenes(
    input_path: Path,
    *,
    threshold: float = DEFAULT_THRESHOLD,
    min_scene_ms: int = DEFAULT_MIN_SCENE_MS,
    media_ref: str = "",
    start_ms: int | None = None,
    end_ms: int | None = None,
) -> dict[str, Any]:
    media_ref = media_ref or input_path.name
    input_str = str(input_path)

    if not input_path.is_file():
        return _unavailable_payload(
            reason_code="runnerMissing",
            message=f"Input video does not exist: {input_str}",
            media_ref=media_ref,
            threshold=threshold,
            min_scene_ms=min_scene_ms,
            input_path=input_str,
        )

    cap = cv2.VideoCapture(input_str)
    if not cap.isOpened():
        return _unavailable_payload(
            reason_code="detectionFailed",
            message=f"OpenCV could not open the input video: {input_str}",
            media_ref=media_ref,
            threshold=threshold,
            min_scene_ms=min_scene_ms,
            input_path=input_str,
        )

    try:
        fps = float(cap.get(cv2.CAP_PROP_FPS) or 0.0)
        scores: list[float] = []
        hist_diffs: list[float] = []
        frame_diffs: list[float] = []
        later_frame_indices: list[int] = []
        prev_hist: np.ndarray | None = None
        prev_gray: np.ndarray | None = None
        frame_count = 0

        while True:
            ok, frame = cap.read()
            if not ok or frame is None:
                break
            hist = _hsv_histogram(frame)
            gray = cv2.cvtColor(frame, cv2.COLOR_BGR2GRAY)
            if prev_hist is not None and prev_gray is not None:
                h_diff = _hist_diff(prev_hist, hist)
                f_diff = _frame_diff(prev_gray, gray)
                hist_diffs.append(h_diff)
                frame_diffs.append(f_diff)
                scores.append(_fusion_score(h_diff, f_diff))
                later_frame_indices.append(frame_count)
            prev_hist = hist
            prev_gray = gray
            frame_count += 1
    finally:
        cap.release()

    if fps <= 0 or frame_count <= 0:
        return _unavailable_payload(
            reason_code="emptyMedia",
            message=f"Input video has no readable frames or unknown fps: {input_str}",
            media_ref=media_ref,
            threshold=threshold,
            min_scene_ms=min_scene_ms,
            input_path=input_str,
        )

    duration_ms = _timestamp_ms(frame_count, fps)
    cuts = _select_peaks(
        scores,
        hist_diffs,
        frame_diffs,
        later_frame_indices,
        fps=fps,
        threshold=threshold,
        min_scene_ms=min_scene_ms,
        duration_ms=duration_ms,
        window_start_ms=start_ms,
        window_end_ms=end_ms,
    )
    timestamps = [int(c["timestampMs"]) for c in cuts]
    scene_count = len(timestamps) + 1 if duration_ms > 0 else 0
    message = (
        f"Detected {len(timestamps)} cut(s) / {scene_count} scene(s) "
        f"over {frame_count} frames at {fps:.6g} fps."
    )
    return {
        "schemaVersion": SCHEMA_VERSION,
        "available": True,
        "status": "available",
        "engineId": ENGINE_ID,
        "performsModelInference": False,
        "fps": fps,
        "durationMs": duration_ms,
        "frameCount": frame_count,
        "threshold": threshold,
        "minSceneDurationMs": min_scene_ms,
        "cutTimestampsMs": timestamps,
        "cuts": cuts,
        "sceneCount": scene_count,
        "message": message,
        "honestyNote": HONESTY_NOTE,
        "mediaRef": media_ref,
        "input": input_str,
        "histWeight": HIST_WEIGHT,
        "frameWeight": FRAME_WEIGHT,
    }


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", required=True, type=Path, help="Input video path")
    parser.add_argument(
        "--output-json",
        type=Path,
        default=None,
        help="Output standard JSON path (default: stdout)",
    )
    parser.add_argument(
        "--threshold",
        type=float,
        default=DEFAULT_THRESHOLD,
        help="Sensitivity threshold in (0, 1]; lower is more sensitive "
        f"(default: {DEFAULT_THRESHOLD})",
    )
    parser.add_argument(
        "--min-scene-ms",
        type=int,
        default=DEFAULT_MIN_SCENE_MS,
        help="Minimum scene duration in milliseconds used to suppress jitter "
        f"(default: {DEFAULT_MIN_SCENE_MS})",
    )
    parser.add_argument("--media-ref", default="", help="Opaque media identifier")
    parser.add_argument("--start-ms", type=int, default=None)
    parser.add_argument("--end-ms", type=int, default=None)
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    if not (0.0 < args.threshold <= 1.0):
        raise SystemExit("--threshold must be in (0, 1]")
    if args.min_scene_ms <= 0:
        raise SystemExit("--min-scene-ms must be > 0")
    if args.start_ms is not None and args.start_ms < 0:
        raise SystemExit("--start-ms must be >= 0")
    if args.end_ms is not None and args.end_ms <= 0:
        raise SystemExit("--end-ms must be > 0")
    if (
        args.start_ms is not None
        and args.end_ms is not None
        and args.start_ms >= args.end_ms
    ):
        raise SystemExit("--start-ms must be < --end-ms")

    payload = detect_scenes(
        args.input,
        threshold=args.threshold,
        min_scene_ms=args.min_scene_ms,
        media_ref=args.media_ref,
        start_ms=args.start_ms,
        end_ms=args.end_ms,
    )
    _write_json(args.output_json, payload)
    if not payload.get("available"):
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
