#!/usr/bin/env python3
"""Official V-012 objective probe for the Linux SAM 2.1 Hiera Tiny run path.

Measures clauses that can be done honestly on this host:
- a confirmed cut clears official memory and does not inherit identity
  into the next shot, on a constructed two-shot fixture
- locked-mask pixel change = 0 on a constructed lock fixture
- processing network requests = 0
- source frames are not overwritten

Does not invent a visible-annotation-frame IoU median.
Does not invent an identity-switch field measurement presented as
official V-012 qualification.
Does not invent a temporal-inpaint human-review median.
Does not treat a constructed-fixture IoU as official gold or as V-012
remainingAcceptance. Does not treat bbox or per-frame LaMa as stable
repair. Does not open I-045 temporal inpaint. Does not invent a
CUDA, CoreML, or mobile success.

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
        "STUDIO_SAM21_RUN",
        "/workspace/toolchains/sam2-runtime/bin/studio-sam21-run",
    )
)
CHECKPOINT = Path(
    "/workspace/studio-model-packs/sam2.1-hiera-tiny@1.0.0/"
    "versions/1.0.0/sam2.1_hiera_tiny.pt"
)
V012_RA = (
    "可见标注帧IoU中位目标≥0.75、身份切换=0；"
    "时序补全人评≥3.5/5；切镜不传播、锁mask不改；未过高级补全明确no-go。"
)
CATALOG = "7402e0d864fa82708a20fbd15bc84245c2f26dff0eb43a4b5b93452deb34be69"
SOURCE_REVISION = "2b90b9f5ceec907a1c18123530e92e794ad901a4"
PACK_SOURCE_REVISION = "aa9b8722d0585b661ded4b3dff1bd103540554ae"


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

    frames = tmp / "frames"
    frames.mkdir(parents=True, exist_ok=True)
    # Shot 1: red rectangle on blue, slight motion.
    for index in range(4):
        image = Image.new("RGB", (256, 256), (20, 40, 140))
        shift = index * 4
        ImageDraw.Draw(image).rectangle(
            (48 + shift, 64, 127 + shift, 191), fill=(220, 30, 30)
        )
        image.save(frames / f"{index:05d}.jpg", quality=95)
    # Shot 2 after a hard cut: different background and a different object.
    for index in range(4, 8):
        image = Image.new("RGB", (256, 256), (20, 120, 40))
        ImageDraw.Draw(image).rectangle((144, 80, 223, 199), fill=(230, 210, 40))
        image.save(frames / f"{index:05d}.jpg", quality=95)
    lock = tmp / "lock.png"
    lock_img = Image.new("L", (256, 256), 0)
    ImageDraw.Draw(lock_img).rectangle((0, 0, 47, 47), fill=255)
    lock_img.save(lock)
    base = tmp / "base.png"
    Image.new("L", (256, 256), 0).save(base)
    gold = tmp / "constructed-object.png"
    gold_img = Image.new("L", (256, 256), 0)
    ImageDraw.Draw(gold_img).rectangle((48, 64, 127, 191), fill=255)
    gold_img.save(gold)
    return {"frames": frames, "lock": lock, "base": base, "gold": gold}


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
    with tempfile.TemporaryDirectory(prefix="sam21-v012-") as tmp:
        tmp_path = Path(tmp)
        fixtures = write_fixtures(tmp_path)
        result_json = tmp_path / "run.json"
        masks = tmp_path / "masks"
        result = run_runner(
            [
                "--frames-dir",
                str(fixtures["frames"]),
                "--point",
                "88,128",
                "--prompt-frame",
                "0",
                "--cut-frame",
                "4",
                "--lock-mask",
                str(fixtures["lock"]),
                "--base-mask",
                str(fixtures["base"]),
                "--output-json",
                str(result_json),
                "--output-dir",
                str(masks),
            ]
        )
        prompt_mask = masks / "00000.png"
        fixture_iou = constructed_iou(prompt_mask, fixtures["gold"]) if prompt_mask.is_file() else None
        post_cut_fg = {
            key: value
            for key, value in (result.get("foregroundPixelsByFrame") or {}).items()
            if int(key) >= 4
        }
    report = {
        "increment": "4.59",
        "profile": args.profile,
        "timezone": "Asia/Shanghai",
        "host": "linux-cloud",
        "v012RemainingAcceptance": V012_RA,
        "v012RemainingAcceptanceMet": False,
        "v012Passed": False,
        "v012RemainsBlocked": True,
        "i044RemainsPartial": True,
        "i044RemainingAcceptanceUnchanged": True,
        "iouMedianInvented": False,
        "iouMedianMeasured": False,
        "identitySwitchFieldMeasurementInvented": False,
        "identitySwitchFieldMeasurementMeasured": False,
        "temporalInpaintReviewMedianInvented": False,
        "temporalInpaintReviewMedianMeasured": False,
        "constructedFixtureIou": fixture_iou,
        "constructedFixtureIouIsOfficialMedian": False,
        "constructedFixtureIsOfficialGold": False,
        "cutClearedMemory": result.get("cutClearedMemory"),
        "identityInheritedAcrossCut": result.get("identityInheritedAcrossCut"),
        "postCutObjectIds": result.get("postCutObjectIds"),
        "postCutForegroundPixelsByFrame": post_cut_fg,
        "cutDoesNotPropagateIdentityMet": bool(result.get("cutClearedMemory"))
        and result.get("identityInheritedAcrossCut") is False
        and result.get("postCutObjectIds") == []
        and all(value == 0 for value in post_cut_fg.values())
        and result.get("code") == "OK",
        "lockedRegionPixelChange": result.get("lockedRegionPixelChange"),
        "lockedRegionChangedPixels": result.get("lockedRegionChangedPixels"),
        "lockedPixels": result.get("lockedPixels"),
        "lockedRegionMet": result.get("lockedRegionPixelChange") == 0
        and result.get("code") == "OK",
        "offlineNetworkRequestCount": result.get("networkRequestCount"),
        "offlineNetworkMet": result.get("networkRequestCount") == 0
        and result.get("code") == "OK",
        "originalOverwritten": bool(result.get("originalOverwritten")),
        "paddingInverseApplied": result.get("paddingInverseApplied"),
        "backend": result.get("backend"),
        "sourceRevision": result.get("sourceRevision", SOURCE_REVISION),
        "packSourceRevision": result.get("packSourceRevision", PACK_SOURCE_REVISION),
        "packDigestSha256": result.get("digestSha256", CATALOG),
        "weightsOnly": result.get("weightsOnly"),
        "officialLoadUsedTorchLoadWithoutWeightsOnly": result.get(
            "officialLoadUsedTorchLoadWithoutWeightsOnly"
        ),
        "torchVersion": result.get("torchVersion"),
        "modelCfg": result.get("modelCfg"),
        "imageSize": result.get("imageSize"),
        "officialCudaExtensionBuilt": bool(result.get("officialCudaExtensionBuilt")),
        "fillHolesPostprocessSkipped": bool(result.get("fillHolesPostprocessSkipped")),
        "cudaUsed": bool(result.get("cudaUsed")),
        "coremlUsed": bool(result.get("coremlUsed")),
        "mobileReadyClaimed": bool(result.get("mobileReadyClaimed")),
        "sam20CheckpointUsed": bool(result.get("sam20CheckpointUsed")),
        "sam3Used": bool(result.get("sam3Used")),
        "fromPretrainedUsed": bool(result.get("fromPretrainedUsed")),
        "officialOnnxUsedAsRunPath": bool(result.get("officialOnnxUsedAsRunPath")),
        "bboxTreatedAsStableRepair": bool(result.get("bboxTreatedAsStableRepair")),
        "perFrameLamaTreatedAsStableRepair": bool(
            result.get("perFrameLamaTreatedAsStableRepair")
        ),
        "temporalInpaintOpened": bool(result.get("temporalInpaintOpened")),
        "advancedInpaintPassed": bool(result.get("advancedInpaintPassed")),
        "runnerCode": result.get("code"),
        "promptForegroundPixels": result.get("promptForegroundPixels"),
        "foregroundPixelsByFrame": result.get("foregroundPixelsByFrame"),
        "wallSeconds": time.time() - started,
        "notes": [
            "A constructed-fixture IoU on a synthetic red rectangle is a technical smoke test only. It is not a visible-annotation-frame IoU median and is not official gold.",
            "Cut-does-not-propagate-identity was measured on a constructed two-shot fixture after official reset_state. This is not a dataset-wide identity-switch=0 qualification measurement.",
            "Locked-mask pixel change was measured on a constructed lock fixture after official prediction; locked tiles of the base mask stayed unchanged.",
            "Official fill_holes post-processing was skipped because the official SAM 2 CUDA extension was not built on this CPU path (SAM2_BUILD_CUDA=0). Official INSTALL.md says results remain usable.",
            "I-045 temporal inpaint was not opened. Bbox and per-frame LaMa were not treated as stable repair.",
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
    print(json.dumps({"report": str(report_path), "code": result.get("code")}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
