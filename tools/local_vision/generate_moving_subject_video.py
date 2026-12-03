#!/usr/bin/env python3
"""Render a 16:9 person-silhouette PNG and ask ffmpeg to fly it left-to-right."""
from __future__ import annotations

import argparse
import subprocess
import sys
from pathlib import Path

import numpy as np


def draw_person(path: Path) -> tuple[int, int]:
    import cv2

    # Pedestrian-like proportions (about 64x128 aspect, packed on a tight canvas)
    # so OpenCV's default HOG people detector has a fair chance of firing.
    w, h = 320, 580
    img = np.zeros((h, w, 4), dtype=np.uint8)
    color = (22, 22, 25, 255)
    accent = (0, 230, 255, 255)  # yellow highlight vest in BGR
    cx = w // 2
    head_r = 48
    head_c = (cx, 86)
    cv2.circle(img, head_c, head_r, color, -1)
    cv2.ellipse(img, (cx, 150), (92, 36), 0, 0, 360, color, -1)  # shoulders
    cv2.rectangle(img, (cx - 70, 140), (cx + 70, 320), color, -1)  # torso
    cv2.rectangle(img, (cx - 62, 190), (cx + 62, 300), accent, -1)  # highlight vest
    cv2.rectangle(img, (cx - 108, 150), (cx - 70, 260), color, -1)  # arms
    cv2.rectangle(img, (cx + 70, 150), (cx + 108, 260), color, -1)
    cv2.rectangle(img, (cx - 62, 320), (cx - 14, 540), color, -1)  # legs
    cv2.rectangle(img, (cx + 14, 320), (cx + 62, 540), color, -1)
    bgr = cv2.GaussianBlur(img[:, :, :3], (7, 7), 0)
    alpha = cv2.GaussianBlur(img[:, :, 3], (7, 7), 0)
    out = np.dstack([bgr, alpha])
    if not cv2.imwrite(str(path), out):
        raise RuntimeError(f"failed to write {path}")
    return w, h


def render(out_video: Path, workdir: Path, duration: float = 2.5, fps: int = 25) -> None:
    workdir.mkdir(parents=True, exist_ok=True)
    png = workdir / "subject.png"
    pw, ph = draw_person(png)
    # Start clearly on the left and finish clearly on the right, staying in frame.
    # overlay x goes from 160 to 1280-160-pw.
    start_x = 160
    end_x = 1280 - 160 - pw
    y = (720 - ph) // 2
    vf = (
        f"[0:v][1:v]overlay=x='{start_x}+({end_x}-{start_x})*t/{duration}':y={y},"
        f"gblur=sigma=0.8"
    )
    cmd = [
        "ffmpeg",
        "-y",
        "-f",
        "lavfi",
        "-i",
        f"color=c=0xe6e6e1:s=1280x720:d={duration}:r={fps}",
        "-i",
        str(png),
        "-filter_complex",
        vf,
        "-c:v",
        "libx264",
        "-pix_fmt",
        "yuv420p",
        "-crf",
        "18",
        "-movflags",
        "+faststart",
        str(out_video),
    ]
    proc = subprocess.run(cmd, capture_output=True, text=True)
    if proc.returncode != 0:
        raise RuntimeError(proc.stderr[-4000:] if proc.stderr else "ffmpeg failed")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--workdir", type=Path, default=Path("/tmp/studio_p7_vision_work"))
    parser.add_argument("--duration", type=float, default=2.5)
    parser.add_argument("--fps", type=int, default=25)
    args = parser.parse_args(argv)
    render(args.output, args.workdir, duration=args.duration, fps=args.fps)
    print(args.output)
    return 0


if __name__ == "__main__":
    sys.exit(main())
