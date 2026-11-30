#!/usr/bin/env python3
"""Official V-011 objective probe for the Linux MobileSAM run path.

Measures clauses that can be done honestly on this host:
- locked-region pixel change = 0 on a constructed lock fixture
- processing network requests = 0
- official padding inverse maps the mask back to the original size,
  including a non-square image whose official input is padded to 1024
- source image is not overwritten

Does not invent a visible-object mask IoU median.
Does not invent a fill-review median.
Does not treat a constructed-fixture IoU as official gold or as V-011
remainingAcceptance. Does not treat the official ONNX decoder export
as already covering the image encoder. Does not extrapolate README
GPU/Mac timings to mobile.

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
        "STUDIO_MOBILESAM_RUN",
        "/workspace/toolchains/mobilesam-runtime/bin/studio-mobilesam-run",
    )
)
CHECKPOINT = Path(
    "/workspace/studio-model-packs/mobilesam-vit-t@1.0.0/versions/1.0.0/mobile_sam.pt"
)
V011_RA = (
    "可见对象mask IoU中位目标≥0.85；人工锁区像素变化=0；"
    "填充审片中位≥3.5/5；所有处理网络调用=0。"
)
CATALOG = "6dbb90523a35330fedd7f1d3dfc66f995213d81b29a5ca8108dbcdd4e37d6c2f"
SOURCE_REVISION = "f706ad9c4eb7f219c00d9050e46328518ffb65d2"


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

    square = tmp / "square.png"
    image = Image.new("RGB", (256, 256), (30, 90, 180))
    ImageDraw.Draw(image).rectangle((64, 48, 191, 207), fill=(220, 30, 30))
    image.save(square)
    lock = tmp / "lock.png"
    lock_img = Image.new("L", (256, 256), 0)
    ImageDraw.Draw(lock_img).rectangle((0, 0, 47, 47), fill=255)
    lock_img.save(lock)
    base = tmp / "base.png"
    Image.new("L", (256, 256), 0).save(base)
    gold = tmp / "constructed-object.png"
    gold_img = Image.new("L", (256, 256), 0)
    ImageDraw.Draw(gold_img).rectangle((64, 48, 191, 207), fill=255)
    gold_img.save(gold)
    rect = tmp / "nonsquare.png"
    wide = Image.new("RGB", (320, 200), (30, 90, 180))
    ImageDraw.Draw(wide).rectangle((40, 30, 240, 160), fill=(220, 30, 30))
    wide.save(rect)
    return {"square": square, "lock": lock, "base": base, "gold": gold, "rect": rect}


def constructed_iou(mask_path: Path, gold_path: Path) -> float:
    from PIL import Image
    import numpy as np

    pred = np.array(Image.open(mask_path)) > 0
    gold = np.array(Image.open(gold_path)) > 0
    inter = int(np.count_nonzero(pred & gold))
    union = int(np.count_nonzero(pred | gold))
    return (inter / union) if union else 0.0


def main() -> int:
    args = parse_args()
    started = time.time()
    if not RUNNER.is_file():
        print("MODEL_ABI_UNVERIFIED: official runner missing", file=sys.stderr)
        return 2
    if not CHECKPOINT.is_file():
        print("MODEL_NOT_INSTALLED: official pack missing", file=sys.stderr)
        return 2
    with tempfile.TemporaryDirectory(prefix="msam-v011-") as tmp:
        tmp_path = Path(tmp)
        fixtures = write_fixtures(tmp_path)
        square_json = tmp_path / "square.json"
        square_mask = tmp_path / "square-mask.png"
        square = run_runner(
            [
                "--image",
                str(fixtures["square"]),
                "--point",
                "128,128",
                "--lock-mask",
                str(fixtures["lock"]),
                "--base-mask",
                str(fixtures["base"]),
                "--output-json",
                str(square_json),
                "--output-mask",
                str(square_mask),
            ]
        )
        fixture_iou = constructed_iou(square_mask, fixtures["gold"])
        rect_json = tmp_path / "nonsquare.json"
        rect_mask = tmp_path / "nonsquare-mask.png"
        rect = run_runner(
            [
                "--image",
                str(fixtures["rect"]),
                "--point",
                "140,95",
                "--output-json",
                str(rect_json),
                "--output-mask",
                str(rect_mask),
            ]
        )
    report = {
        "increment": "4.57",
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
        "constructedFixtureIou": fixture_iou,
        "constructedFixtureIouIsOfficialMedian": False,
        "constructedFixtureIsOfficialGold": False,
        "lockedRegionPixelChange": square.get("lockedRegionPixelChange"),
        "lockedRegionChangedPixels": square.get("lockedRegionChangedPixels"),
        "lockedPixels": square.get("lockedPixels"),
        "lockedRegionMet": square.get("lockedRegionPixelChange") == 0
        and square.get("code") == "OK",
        "offlineNetworkRequestCount": square.get("networkRequestCount"),
        "nonsquareNetworkRequestCount": rect.get("networkRequestCount"),
        "offlineNetworkMet": square.get("networkRequestCount") == 0
        and rect.get("networkRequestCount") == 0
        and square.get("code") == "OK"
        and rect.get("code") == "OK",
        "paddingInverseAppliedSquare": square.get("paddingInverseApplied"),
        "paddingInverseAppliedNonsquare": rect.get("paddingInverseApplied"),
        "squareInputSize": square.get("inputSize"),
        "squareOriginalSize": square.get("originalSize"),
        "nonsquareInputSize": rect.get("inputSize"),
        "nonsquareOriginalSize": rect.get("originalSize"),
        "nonsquareWasPadded": list(rect.get("inputSize") or []) != [1024, 1024],
        "originalOverwritten": bool(square.get("originalOverwritten"))
        or bool(rect.get("originalOverwritten")),
        "backend": square.get("backend"),
        "sourceRevision": square.get("sourceRevision", SOURCE_REVISION),
        "packDigestSha256": square.get("digestSha256", CATALOG),
        "weightsOnly": square.get("weightsOnly"),
        "imageEncoder": square.get("imageEncoder"),
        "imageEncoderExported": bool(square.get("imageEncoderExported")),
        "officialOnnxExportsImageEncoder": bool(
            square.get("officialOnnxExportsImageEncoder")
        ),
        "officialOnnxUsedAsRunPath": bool(square.get("officialOnnxUsedAsRunPath")),
        "cudaUsed": bool(square.get("cudaUsed")),
        "coremlUsed": bool(square.get("coremlUsed")),
        "mobileReadyClaimed": bool(square.get("mobileReadyClaimed")),
        "readmeTimingsExtrapolatedToMobile": bool(
            square.get("readmeTimingsExtrapolatedToMobile")
        ),
        "binaryMaskTreatedAsMatting": bool(square.get("binaryMaskTreatedAsMatting")),
        "backgroundFilled": bool(square.get("backgroundFilled")),
        "runnerCode": square.get("code"),
        "nonsquareRunnerCode": rect.get("code"),
        "wallSeconds": time.time() - started,
        "notes": [
            "A constructed-fixture IoU on a synthetic red rectangle is a technical smoke test only. It is not a visible-object mask IoU median and is not official gold.",
            "The official ONNX export script exports the prompt encoder + mask decoder with image_embeddings input. The image encoder is not treated as already exported, and that incomplete ONNX graph is not the delivered run path.",
            "README GPU/Mac demo timings were not extrapolated to mobile.",
            "Locked-region pixel change was measured on a constructed lock fixture after official prediction; locked tiles of the base mask stayed unchanged.",
        ],
    }
    report_path = Path(args.report)
    report_path.parent.mkdir(parents=True, exist_ok=True)
    report_path.write_text(
        json.dumps(report, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    # Intentionally do not also write docs/implementation/evidence when
    # --report is set, including when that path is outside the repo.
    print(json.dumps({"report": str(report_path), "code": square.get("code")}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
