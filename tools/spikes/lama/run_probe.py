#!/usr/bin/env python3
"""Official V-011 objective probe for the Linux LaMa big run path.

Measures clauses that can be done honestly on this host:
- official FFCResNetGenerator CPU inference, with official
  pad_img_to_modulo(..., 8) and unpad back to exact input H×W,
  including a non-multiple-of-8 rectangular ROI fixture
- locked-region pixel change = 0 (outside the editable mask and
  inside the locked mask)
- unmasked pixel change = 0
- masked region actually filled (non-zero delta vs the masked hole,
  no NaN/Inf, valid uint8 [0, 255])
- processing network requests = 0

Does not invent a visible-object mask IoU median.
Does not invent a fill-review median.
Does not treat a constructed fixture as official gold or as V-011
remainingAcceptance. LaMa is ROI image fill, not matting, not
MobileSAM point/box, and not I-045 temporal video inpaint. Official
ONNX/CoreML conversion is not this run path. best.ckpt is not
renamed to last.ckpt.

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
        "STUDIO_LAMA_RUN",
        "/workspace/toolchains/lama-runtime/bin/studio-lama-run",
    )
)
PACK_ZIP = Path(
    "/workspace/studio-model-packs/lama-big@1.0.0/versions/1.0.0/big-lama.zip"
)
V011_RA = (
    "可见对象mask IoU中位目标≥0.85；人工锁区像素变化=0；"
    "填充审片中位≥3.5/5；所有处理网络调用=0。"
)
PIN_SHA = "f1b358ca24093b93a106183b98a3dea6e8ed09f3b43ea7251eb2c81e7b4575f6"
SOURCE_REVISION = "786f5936b27fb3dacd2b1ad799e4de968ea697e7"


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

    # Square 256x256, multiple of 8, with a lock rectangle and a
    # center hole over a two-color field so fill vs the zeroed hole
    # is measurable.
    square = tmp / "square.png"
    image = Image.new("RGB", (256, 256), (20, 80, 170))
    draw = ImageDraw.Draw(image)
    draw.rectangle((0, 0, 255, 127), fill=(20, 80, 170))
    draw.rectangle((0, 128, 255, 255), fill=(200, 40, 30))
    image.save(square)

    hole = tmp / "square-hole.png"
    hole_img = Image.new("L", (256, 256), 0)
    ImageDraw.Draw(hole_img).rectangle((96, 96, 159, 159), fill=255)
    hole_img.save(hole)

    lock = tmp / "square-lock.png"
    lock_img = Image.new("L", (256, 256), 0)
    ImageDraw.Draw(lock_img).rectangle((8, 8, 55, 55), fill=255)
    lock_img.save(lock)

    # Non-multiple-of-8 rectangle: 250x185 (250 % 8 = 2, 185 % 8 = 1).
    rect = tmp / "rect.png"
    wide = Image.new("RGB", (250, 185), (20, 80, 170))
    ImageDraw.Draw(wide).rectangle((0, 0, 249, 92), fill=(20, 80, 170))
    ImageDraw.Draw(wide).rectangle((0, 93, 249, 184), fill=(200, 40, 30))
    wide.save(rect)

    rect_hole = tmp / "rect-hole.png"
    rect_hole_img = Image.new("L", (250, 185), 0)
    ImageDraw.Draw(rect_hole_img).rectangle((90, 60, 159, 124), fill=255)
    rect_hole_img.save(rect_hole)

    rect_lock = tmp / "rect-lock.png"
    rect_lock_img = Image.new("L", (250, 185), 0)
    ImageDraw.Draw(rect_lock_img).rectangle((8, 8, 55, 55), fill=255)
    rect_lock_img.save(rect_lock)

    return {
        "square": square,
        "square_hole": hole,
        "square_lock": lock,
        "rect": rect,
        "rect_hole": rect_hole,
        "rect_lock": rect_lock,
    }


def main() -> int:
    args = parse_args()
    report_path = Path(args.report).resolve()
    started = time.time()
    if not PACK_ZIP.is_file():
        print(f"MODEL_NOT_INSTALLED: {PACK_ZIP}", file=sys.stderr)
        return 2
    if not RUNNER.is_file():
        print(f"MODEL_ABI_UNVERIFIED: {RUNNER}", file=sys.stderr)
        return 2

    with tempfile.TemporaryDirectory(prefix="studio-lama-probe-") as tmp_name:
        tmp = Path(tmp_name)
        fixtures = write_fixtures(tmp)
        square_json = tmp / "square.json"
        square_out = tmp / "square-out.png"
        square = run_runner(
            [
                "--pack-zip",
                str(PACK_ZIP),
                "--image",
                str(fixtures["square"]),
                "--mask",
                str(fixtures["square_hole"]),
                "--lock-mask",
                str(fixtures["square_lock"]),
                "--output-image",
                str(square_out),
                "--output-json",
                str(square_json),
            ]
        )
        rect_json = tmp / "rect.json"
        rect_out = tmp / "rect-out.png"
        rect = run_runner(
            [
                "--pack-zip",
                str(PACK_ZIP),
                "--image",
                str(fixtures["rect"]),
                "--mask",
                str(fixtures["rect_hole"]),
                "--lock-mask",
                str(fixtures["rect_lock"]),
                "--output-image",
                str(rect_out),
                "--output-json",
                str(rect_json),
            ]
        )

    wall = time.time() - started
    locked_met = (
        square.get("lockedRegionPixelChange", 1) == 0
        and rect.get("lockedRegionPixelChange", 1) == 0
    )
    unmasked_met = (
        square.get("unmaskedPixelChange", 1) == 0
        and rect.get("unmaskedPixelChange", 1) == 0
    )
    filled = (
        int(square.get("maskedDeltaVsHole") or 0) > 0
        and int(rect.get("maskedDeltaVsHole") or 0) > 0
        and not square.get("hasNan")
        and not rect.get("hasNan")
        and not square.get("hasInf")
        and not rect.get("hasInf")
        and square.get("validUint8Range") is True
        and rect.get("validUint8Range") is True
    )
    unpad_met = (
        square.get("officialUnpadApplied") is True
        and rect.get("officialUnpadApplied") is True
        and square.get("outputSize") == [256, 256]
        and rect.get("outputSize") == [250, 185]
        and square.get("originalSize") == [256, 256]
        and rect.get("originalSize") == [250, 185]
    )
    network_met = (
        square.get("networkRequestCount", 1) == 0
        and rect.get("networkRequestCount", 1) == 0
    )

    report = {
        "increment": "4.63",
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
        "constructedFixtureIsOfficialGold": False,
        "lockedRegionPixelChange": square.get("lockedRegionPixelChange"),
        "lockedRegionChangedPixels": square.get("lockedRegionChangedPixels"),
        "lockedPixels": square.get("lockedPixels"),
        "lockedRegionMet": locked_met,
        "unmaskedPixelChange": square.get("unmaskedPixelChange"),
        "rectUnmaskedPixelChange": rect.get("unmaskedPixelChange"),
        "unmaskedPixelChangeMet": unmasked_met,
        "maskedDeltaVsHole": square.get("maskedDeltaVsHole"),
        "rectMaskedDeltaVsHole": rect.get("maskedDeltaVsHole"),
        "hasNan": bool(square.get("hasNan") or rect.get("hasNan")),
        "hasInf": bool(square.get("hasInf") or rect.get("hasInf")),
        "validUint8Range": bool(
            square.get("validUint8Range") and rect.get("validUint8Range")
        ),
        "maskedRegionFilled": filled,
        "officialPadAppliedSquare": square.get("officialPadApplied"),
        "officialUnpadAppliedSquare": square.get("officialUnpadApplied"),
        "officialPadAppliedRect": rect.get("officialPadApplied"),
        "officialUnpadAppliedRect": rect.get("officialUnpadApplied"),
        "unpadExactInputDimensions": unpad_met,
        "squareOriginalSize": square.get("originalSize"),
        "squarePaddedSize": square.get("paddedSize"),
        "squareOutputSize": square.get("outputSize"),
        "rectOriginalSize": rect.get("originalSize"),
        "rectPaddedSize": rect.get("paddedSize"),
        "rectOutputSize": rect.get("outputSize"),
        "offlineNetworkRequestCount": square.get("networkRequestCount"),
        "rectNetworkRequestCount": rect.get("networkRequestCount"),
        "offlineNetworkMet": network_met,
        "originalOverwritten": False,
        "backend": square.get("backend"),
        "sourceRevision": SOURCE_REVISION,
        "packDigestSha256": PIN_SHA,
        "payloadKind": "zip",
        "weightsOnly": square.get("weightsOnly"),
        "weightsOnlyReason": square.get("weightsOnlyReason"),
        "loadStateDictStrict": square.get("loadStateDictStrict"),
        "missingKeys": square.get("missingKeys"),
        "unexpectedKeys": square.get("unexpectedKeys"),
        "bestCkptRenamedToLastCkpt": False,
        "trustRemoteCodeUsed": False,
        "fromPretrainedUsed": False,
        "yamlEvalUsed": False,
        "refinePredictUsed": False,
        "onnxOrCoremlConversionOpened": False,
        "i045Started": False,
        "cudaUsed": False,
        "coremlUsed": False,
        "mobileReadyClaimed": False,
        "binaryMaskTreatedAsMatting": False,
        "mattingTreatedAsBackgroundFill": False,
        "lamaIsRoiFill": True,
        "runnerCode": square.get("code"),
        "rectRunnerCode": rect.get("code"),
        "wallSeconds": round(wall, 2),
        "notes": (
            "Objective clauses measured on constructed fixtures only. "
            "Visible-object mask IoU median and fill-review median "
            "were not invented. Official remainingAcceptance is unmet. "
            "LaMa is ROI fill, not matting and not I-045."
        ),
    }
    report_path.parent.mkdir(parents=True, exist_ok=True)
    report_path.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(json.dumps({"report": str(report_path), "v011RemainingAcceptanceMet": False}))
    return 0


if __name__ == "__main__":
    sys.exit(main())
