#!/usr/bin/env python3
"""Generate an original synthetic portrait still, custom background, and short video.

The drawing is original Studio test artwork (not a third-party photograph).
Proportions follow a typical talking-head / shoulder-up human silhouette with
skin tone, hair, facial features and clothing so OpenCV Zoo PP-HumanSeg can
produce a real non-zero foreground matte. Outputs stay under /tmp (or --outdir)
and are never committed to git.
"""
from __future__ import annotations

import argparse
import shutil
import subprocess
import sys
from pathlib import Path

import cv2
import numpy as np


def make_background(width: int, height: int, *, seed: int = 0, style: str = "office") -> np.ndarray:
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:height, 0:width]
    if style == "office":
        img = np.zeros((height, width, 3), np.uint8)
        img[:, :] = (210, 200, 185)
        img[40 : min(height, 260), 40 : min(width, 280)] = (220, 180, 120)
        img[50 : min(height, 250), 50 : min(width, 270)] = (240, 210, 160)
        img[int(height * 0.72) :, :] = (90, 100, 110)
        tree_x = width - 80
        cv2.circle(img, (tree_x, height - 180), 50, (40, 120, 50), -1)
        cv2.rectangle(img, (tree_x - 15, height - 180), (tree_x + 15, height - 40), (30, 60, 40), -1)
        noise = rng.integers(0, 18, (height, width, 3), np.uint8)
        img = cv2.add(img, noise)
        return img
    # Distinctive patterned backdrop used as the custom-image replacement.
    img = np.zeros((height, width, 3), np.uint8)
    img[:, : width // 2] = (32, 48, 220)  # reddish (BGR)
    img[:, width // 2 :] = (220, 80, 40)  # blueish
    img[height // 2 :, :] = 255 - img[height // 2 :, :]
    # Circles so pixel checks are obviously not a solid fill of the source.
    for i, color in enumerate(((0, 255, 255), (255, 0, 255), (0, 200, 0))):
        cv2.circle(img, (80 + i * 90, 80 + i * 40), 36, color, -1)
    # Gentle gradient overlay
    fade = (xx / max(1, width) * 40).astype(np.uint8)
    img = cv2.add(img, np.dstack([fade, fade // 2, 255 - fade]))
    return img


def render_person(canvas: np.ndarray, *, cx: int, cy: int, seed: int = 1) -> np.ndarray:
    """Draw an original shoulder-up person onto *canvas* (in place) and return it."""
    img = canvas
    height, width = img.shape[:2]
    rng = np.random.default_rng(seed)
    # Torso / clothing
    torso = np.array(
        [
            [cx - 150, height],
            [cx - 140, int(cy + height * 0.16)],
            [cx - 90, int(cy + height * 0.04)],
            [cx + 90, int(cy + height * 0.04)],
            [cx + 140, int(cy + height * 0.16)],
            [cx + 150, height],
        ],
        np.int32,
    )
    cv2.fillConvexPoly(img, torso, (90, 50, 20))
    cv2.ellipse(img, (cx, int(cy + height * 0.20)), (70, 90), 0, 0, 360, (110, 70, 40), -1)
    # Neck
    cv2.rectangle(img, (cx - 22, int(cy + height * 0.0) - 16), (cx + 22, int(cy + height * 0.08)), (140, 168, 210), -1)
    cv2.ellipse(img, (cx, int(cy + height * 0.07)), (26, 16), 0, 0, 360, (130, 158, 200), -1)
    # Head
    head_c = (cx, int(cy - height * 0.09))
    cv2.ellipse(img, head_c, (62, 80), 0, 0, 360, (145, 175, 220), -1)
    overlay = img.copy()
    cv2.ellipse(overlay, (cx - 18, head_c[1] + 6), (40, 70), 0, 0, 360, (120, 150, 195), -1)
    cv2.addWeighted(overlay, 0.35, img, 0.65, 0, dst=img)
    cv2.ellipse(img, (cx - 62, head_c[1] + 8), (12, 18), 0, 0, 360, (135, 165, 205), -1)
    cv2.ellipse(img, (cx + 62, head_c[1] + 8), (12, 18), 0, 0, 360, (135, 165, 205), -1)
    # Hair
    cv2.ellipse(img, (cx, head_c[1] - 64), (66, 50), 0, 180, 360, (30, 35, 50), -1)
    cv2.ellipse(img, (cx - 50, head_c[1] - 8), (18, 40), 20, 0, 360, (28, 32, 48), -1)
    cv2.ellipse(img, (cx + 50, head_c[1] - 8), (18, 40), -20, 0, 360, (28, 32, 48), -1)
    cv2.ellipse(img, (cx - 10, head_c[1] - 56), (50, 22), 10, 0, 180, (25, 30, 45), -1)
    # Eyes, brows, nose, mouth
    eye_y = head_c[1]
    cv2.ellipse(img, (cx - 22, eye_y), (12, 7), 0, 0, 360, (245, 245, 250), -1)
    cv2.ellipse(img, (cx + 22, eye_y), (12, 7), 0, 0, 360, (245, 245, 250), -1)
    cv2.circle(img, (cx - 22, eye_y), 5, (80, 70, 40), -1)
    cv2.circle(img, (cx + 22, eye_y), 5, (80, 70, 40), -1)
    cv2.circle(img, (cx - 21, eye_y - 1), 2, (20, 20, 20), -1)
    cv2.circle(img, (cx + 23, eye_y - 1), 2, (20, 20, 20), -1)
    cv2.ellipse(img, (cx - 22, eye_y - 16), (14, 4), 10, 0, 180, (40, 40, 55), 2)
    cv2.ellipse(img, (cx + 22, eye_y - 16), (14, 4), -10, 0, 180, (40, 40, 55), 2)
    cv2.line(img, (cx, eye_y + 8), (cx - 4, eye_y + 32), (110, 140, 180), 2)
    cv2.ellipse(img, (cx, eye_y + 36), (8, 5), 0, 0, 180, (120, 150, 190), 2)
    cv2.ellipse(img, (cx, eye_y + 56), (16, 8), 0, 10, 170, (80, 80, 150), 2)
    cv2.ellipse(img, (cx, eye_y + 54), (16, 6), 0, 10, 170, (160, 160, 200), 1)
    noise = rng.normal(0, 4, img.shape).astype(np.float32)
    np.clip(img.astype(np.float32) + noise, 0, 255, out=noise)
    img[:, :, :] = noise.astype(np.uint8)
    return cv2.GaussianBlur(img, (3, 3), 0.6)


def generate_portrait(
    width: int = 640,
    height: int = 800,
    *,
    offset_x: int = 0,
    seed: int = 1,
    bg_style: str = "office",
    bg_seed: int = 0,
) -> np.ndarray:
    bg = make_background(width, height, seed=bg_seed, style=bg_style)
    cx = width // 2 + int(offset_x)
    cy = int(height * 0.42)
    return render_person(bg, cx=cx, cy=cy, seed=seed)


def write_image(path: Path, bgr: np.ndarray) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    if not cv2.imwrite(str(path), bgr):
        raise RuntimeError(f"failed to write {path}")


def write_video(
    path: Path,
    *,
    width: int = 640,
    height: int = 800,
    fps: float = 12.0,
    frames: int = 24,
    sway_px: int = 36,
) -> None:
    ffmpeg = shutil.which("ffmpeg")
    if not ffmpeg:
        raise RuntimeError("ffmpeg is required to encode the test video")
    path.parent.mkdir(parents=True, exist_ok=True)
    work = path.parent / f"{path.stem}_frames"
    if work.exists():
        shutil.rmtree(work)
    work.mkdir(parents=True)
    for i in range(frames):
        # Smooth left-to-right then back, so every frame is a real unique capture.
        phase = i / max(1, frames - 1)
        offset = int(round(-sway_px + 2 * sway_px * phase))
        frame = generate_portrait(width, height, offset_x=offset, seed=1)
        write_image(work / f"frame_{i + 1:06d}.png", frame)
    cmd = [
        ffmpeg,
        "-y",
        "-loglevel",
        "error",
        "-framerate",
        str(fps),
        "-i",
        str(work / "frame_%06d.png"),
        "-c:v",
        "libx264",
        "-pix_fmt",
        "yuv420p",
        "-movflags",
        "+faststart",
        str(path),
    ]
    subprocess.run(cmd, check=True)
    shutil.rmtree(work, ignore_errors=True)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--outdir", default="/tmp/studio_p8_matting_e2e")
    parser.add_argument("--width", type=int, default=640)
    parser.add_argument("--height", type=int, default=800)
    parser.add_argument("--fps", type=float, default=12.0)
    parser.add_argument("--frames", type=int, default=24)
    args = parser.parse_args(argv)
    outdir = Path(args.outdir)
    outdir.mkdir(parents=True, exist_ok=True)
    portrait = generate_portrait(args.width, args.height)
    write_image(outdir / "portrait_source.png", portrait)
    custom = make_background(args.width, args.height, seed=7, style="pattern")
    write_image(outdir / "custom_background.png", custom)
    write_video(
        outdir / "portrait_clip.mp4",
        width=args.width,
        height=args.height,
        fps=args.fps,
        frames=args.frames,
    )
    print(f"wrote {outdir / 'portrait_source.png'}")
    print(f"wrote {outdir / 'custom_background.png'}")
    print(f"wrote {outdir / 'portrait_clip.mp4'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
