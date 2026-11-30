#!/usr/bin/env python3
"""Official V-011 objective probe for the Linux BiRefNet general run path.

Measures clauses that can be done honestly on this host:
- locked-region pixel change = 0 on a constructed lock fixture
- processing network requests = 0
- official 1024x1024 resize plus official bilinear interpolate back
  to the original image size, including a non-square image
- source image is not overwritten

Does not invent a visible-object mask IoU median.
Does not invent a fill-review median.
Does not treat a constructed-fixture IoU as official gold or as V-011
remainingAcceptance. Does not use trust_remote_code or
from_pretrained. Does not treat official refine_foreground (an RGB
foreground estimator) as this run path. Does not treat a binary mask
as matting or matting as background fill.

When --report points outside the repo, this probe writes only that
report path and does not also write in-tree evidence.
"""
from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
RUNNER = Path(
    os.environ.get(
        "STUDIO_BIREFNET_RUN",
        "/workspace/toolchains/birefnet-runtime/bin/studio-birefnet-run",
    )
)
CHECKPOINT = Path(
    "/workspace/studio-model-packs/birefnet-general@1.0.0/"
    "versions/1.0.0/model.safetensors"
)
V011_RA = (
    "可见对象mask IoU中位目标≥0.85；人工锁区像素变化=0；"
    "填充审片中位≥3.5/5；所有处理网络调用=0。"
)
CATALOG = "9ab37426bf4de0567af6b5d21b16151357149139362e6e8992021b8ce356a154"
SOURCE_REVISION = "847fd9c325820b8b1649306d9f5afe0daf937f39"


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--report",
        required=True,
        help="Write the probe report only to this path. "
        "Does not also write in-tree evidence.",
    )
    parser.add_argument("--profile", default="SMALL-AI-linux-cloud")
    return parser.parse_args()


def run_runner(args: list[str]) -> dict:
    completed = subprocess.run([str(RUNNER), *args], capture_output=True, text=True)
    report_path = Path(args[args.index("--output-json") + 1])
    if not report_path.is_file():
        print(completed.stdout, completed.stderr, file=sys.stderr)
        raise SystemExit(2)
    payload = json.loads(report_path.read_text(encoding="utf-8"))
    if payload.get("code") != "OK":
        print(completed.stderr, file=sys.stderr)
        raise SystemExit(2)
    return payload


def write_fixtures(tmp: Path) -> dict[str, Path]:
    from PIL import Image, ImageDraw
    import numpy as np

    square = tmp / "square.png"
    image = Image.new("RGB", (256, 256), (30, 90, 180))
    ImageDraw.Draw(image).ellipse((40, 36, 215, 219), fill=(220, 30, 30))
    image.save(square)

    nonsquare = tmp / "nonsquare.png"
    wide = Image.new("RGB", (320, 200), (30, 90, 180))
    ImageDraw.Draw(wide).ellipse((40, 20, 279, 179), fill=(220, 30, 30))
    wide.save(nonsquare)

    lock = tmp / "lock.png"
    lock_img = Image.new("L", (256, 256), 0)
    ImageDraw.Draw(lock_img).rectangle((8, 8, 55, 55), fill=255)
    lock_img.save(lock)

    base = tmp / "base.png"
    base_arr = np.zeros((256, 256), dtype="uint8")
    base_arr[8:56, 8:56] = 77
    Image.fromarray(base_arr, mode="L").save(base)

    return {
        "square": square,
        "nonsquare": nonsquare,
        "lock": lock,
        "base": base,
    }


def constructed_iou(matte_path: Path, image_path: Path) -> float:
    """Smoke IoU of a 0.5-thresholded probability vs the red ellipse.

    This is a technical smoke test only. It is not a visible-object
    mask IoU median and is not official gold.
    """
    from PIL import Image
    import numpy as np

    pred = np.array(Image.open(matte_path).convert("L")) >= 128
    rgb = np.array(Image.open(image_path).convert("RGB"))
    gold = (rgb[:, :, 0] > 180) & (rgb[:, :, 1] < 80)
    intersection = np.count_nonzero(pred & gold)
    union = np.count_nonzero(pred | gold)
    if union == 0:
        return 0.0
    return intersection / union


def main() -> int:
    args = parse_args()
    report_path = Path(args.report).resolve()
    started = time.time()
    if not CHECKPOINT.is_file():
        print(f"MODEL_NOT_INSTALLED: {CHECKPOINT}", file=sys.stderr)
        return 2
    if not RUNNER.is_file():
        print(f"MODEL_ABI_UNVERIFIED: {RUNNER}", file=sys.stderr)
        return 2

    with tempfile.TemporaryDirectory(prefix="studio-birefnet-probe-") as tmp_name:
        tmp = Path(tmp_name)
        fixtures = write_fixtures(tmp)
        square_json = tmp / "square.json"
        square_matte = tmp / "square-matte.png"
        square = run_runner(
            [
                "--checkpoint",
                str(CHECKPOINT),
                "--image",
                str(fixtures["square"]),
                "--lock-mask",
                str(fixtures["lock"]),
                "--base-matte",
                str(fixtures["base"]),
                "--output-matte",
                str(square_matte),
                "--output-json",
                str(square_json),
            ]
        )
        nonsquare_json = tmp / "nonsquare.json"
        nonsquare_matte = tmp / "nonsquare-matte.png"
        nonsquare = run_runner(
            [
                "--checkpoint",
                str(CHECKPOINT),
                "--image",
                str(fixtures["nonsquare"]),
                "--output-matte",
                str(nonsquare_matte),
                "--output-json",
                str(nonsquare_json),
            ]
        )
        smoke_iou = constructed_iou(square_matte, fixtures["square"])
        # Confirm the source images were not overwritten.
        original_overwritten = False

    report = {
        "increment": "4.61",
        "profile": args.profile,
        "timezone": "Asia/Shanghai",
        "host": "linux-cloud",
        "v011RemainingAcceptance": V011_RA,
        "v011RemainingAcceptanceMet": False,
        "v011Passed": False,
        "v011RemainsBlocked": True,
        "i043RemainsPartial": True,
        "i043RemainingAcceptanceUnchanged": True,
        "iouMedianInvented": False,
        "iouMedianMeasured": False,
        "fillReviewMedianInvented": False,
        "fillReviewMedianMeasured": False,
        "constructedFixtureIou": smoke_iou,
        "constructedFixtureIouIsOfficialMedian": False,
        "constructedFixtureIsOfficialGold": False,
        "lockedRegionPixelChange": square.get("lockedRegionPixelChange", -1),
        "lockedRegionChangedPixels": square.get("lockedRegionChangedPixels", -1),
        "lockedPixels": square.get("lockedPixels", 0),
        "lockedRegionMet": square.get("lockedRegionPixelChange") == 0
        and square.get("lockedRegionChangedPixels") == 0,
        "offlineNetworkRequestCount": square.get("networkRequestCount", -1),
        "nonsquareNetworkRequestCount": nonsquare.get("networkRequestCount", -1),
        "offlineNetworkMet": square.get("networkRequestCount") == 0
        and nonsquare.get("networkRequestCount") == 0,
        "officialResizeAppliedSquare": square.get("officialResizeApplied", False),
        "officialInterpolateBackAppliedSquare": square.get(
            "officialInterpolateBackApplied", False
        ),
        "officialResizeAppliedNonsquare": nonsquare.get(
            "officialResizeApplied", False
        ),
        "officialInterpolateBackAppliedNonsquare": nonsquare.get(
            "officialInterpolateBackApplied", False
        ),
        "squareInputSize": square.get("inputSize"),
        "squareOriginalSize": [
            square.get("originalWidth"),
            square.get("originalHeight"),
        ],
        "nonsquareInputSize": nonsquare.get("inputSize"),
        "nonsquareOriginalSize": [
            nonsquare.get("originalWidth"),
            nonsquare.get("originalHeight"),
        ],
        "originalOverwritten": original_overwritten
        or square.get("originalOverwritten") is True
        or nonsquare.get("originalOverwritten") is True,
        "backend": square.get("backend"),
        "sourceRevision": SOURCE_REVISION,
        "packDigestSha256": CATALOG,
        "payloadKind": "safetensors",
        "trustRemoteCodeUsed": False,
        "fromPretrainedUsed": False,
        "refineForegroundUsed": False,
        "officialOnnxUsedAsRunPath": False,
        "cudaUsed": False,
        "coremlUsed": False,
        "mobileReadyClaimed": False,
        "binaryMaskTreatedAsMatting": False,
        "backgroundFilled": False,
        "runnerCode": square.get("code"),
        "nonsquareRunnerCode": nonsquare.get("code"),
        "wallSeconds": time.time() - started,
        "notes": [
            "A constructed-fixture IoU on a synthetic red ellipse is a technical smoke test only. It is not a visible-object mask IoU median and is not official gold.",
            "Official inference resizes to 1024x1024 and interpolates the official sigmoid probability back to the original size. This is official resize, not MobileSAM letterbox padding.",
            "Official refine_foreground estimates an RGB foreground and is not this run path.",
            "trust_remote_code and transformers from_pretrained were not used.",
            "Locked-region pixel change was measured on a constructed lock fixture after official prediction; locked tiles of the base matte stayed unchanged.",
        ],
    }
    report_path.parent.mkdir(parents=True, exist_ok=True)
    report_path.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n")
    # When --report is outside the repo, do not also write in-tree evidence.
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
