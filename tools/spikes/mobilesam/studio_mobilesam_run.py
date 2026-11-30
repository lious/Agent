#!/usr/bin/env python3
"""Official Linux MobileSAM vit_t CPU runner.

Loads the already-installed official mobilesam-vit-t@1.0.0 checkpoint
through official ChaoningZhang/MobileSAM source at
f706ad9c4eb7f219c00d9050e46328518ffb65d2. The complete official path
is TinyViT image encoder + prompt encoder + mask decoder, then the
official postprocess_masks padding inverse back to the original size.

The official scripts/export_onnx_model.py exports only the prompt
encoder + mask decoder and takes image_embeddings as input. This
runner does not treat the image encoder as already exported and does
not use that incomplete ONNX graph as the delivered run path.

CPU only. CoreML / CUDA / mobile success is not invented. The source
image is never overwritten. A missing checkpoint is MODEL_NOT_INSTALLED.
A failed official load is MODEL_ABI_UNVERIFIED.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import socket
import sys
from pathlib import Path
from typing import Any, Optional

PIN_SHA256 = "6dbb90523a35330fedd7f1d3dfc66f995213d81b29a5ca8108dbcdd4e37d6c2f"
PIN_SIZE = 40728226
PACK_SOURCE_REVISION = "a509aac54fdd7af59f843135f2f7cee307283c88"
SOURCE_REVISION = "f706ad9c4eb7f219c00d9050e46328518ffb65d2"
DEFAULT_CHECKPOINT = Path(
    "/workspace/studio-model-packs/mobilesam-vit-t@1.0.0/versions/1.0.0/mobile_sam.pt"
)
DEFAULT_SRC = Path("/workspace/toolchains/mobilesam-src")
WEIGHTS_ONLY = True
BACKEND = "cpu"


class RunnerError(Exception):
    def __init__(self, code: str, detail: str) -> None:
        super().__init__(detail)
        self.code = code
        self.detail = detail


class NetworkGuard:
    def __init__(self) -> None:
        self.count = 0
        self._orig = socket.socket

    def _blocked_socket(self, *args: Any, **kwargs: Any):
        self.count += 1
        raise RunnerError(
            "MODEL_ABI_UNVERIFIED",
            f"processing network request blocked ({self.count})",
        )

    def install(self) -> None:
        socket.socket = self._blocked_socket  # type: ignore[misc]

    def uninstall(self) -> None:
        socket.socket = self._orig  # type: ignore[misc]


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def verify_checkpoint(path: Path) -> dict[str, Any]:
    if not path.is_file():
        raise RunnerError("MODEL_NOT_INSTALLED", f"official checkpoint missing at {path}")
    size = path.stat().st_size
    digest = sha256_file(path)
    if size != PIN_SIZE or digest != PIN_SHA256:
        raise RunnerError(
            "MODEL_PACK_BAD_SIGNATURE",
            f"official digest mismatch size={size} sha256={digest}",
        )
    return {"path": str(path), "sizeBytes": size, "digestSha256": digest}


def add_src_to_path(src: Path) -> None:
    if not (src / "mobile_sam").is_dir():
        raise RunnerError("MODEL_ABI_UNVERIFIED", f"official MobileSAM source missing at {src}")
    sys.path.insert(0, str(src))


def load_official_vit_t(checkpoint: Path):
    import torch
    from mobile_sam.build_sam import build_sam_vit_t
    from mobile_sam.predictor import SamPredictor

    # Official build_sam_vit_t uses torch.load(f) with no map_location
    # and no weights_only. This runner loads the official vit_t
    # architecture, then official state_dict with disclosed flags.
    model = build_sam_vit_t(checkpoint=None)
    with checkpoint.open("rb") as handle:
        state = torch.load(handle, map_location="cpu", weights_only=WEIGHTS_ONLY)
    model.load_state_dict(state)
    model.to("cpu")
    model.eval()
    if torch.cuda.is_available():
        raise RunnerError(
            "MODEL_ABI_UNVERIFIED",
            "this host path is official CPU; a CUDA success is not claimed",
        )
    return model, SamPredictor(model)


def parse_point(value: str) -> tuple[float, float]:
    parts = value.split(",")
    if len(parts) != 2:
        raise RunnerError("INVALID_ID", "point must be x,y in original image pixels")
    return float(parts[0]), float(parts[1])


def parse_box(value: str) -> tuple[float, float, float, float]:
    parts = value.split(",")
    if len(parts) != 4:
        raise RunnerError("INVALID_ID", "box must be x0,y0,x1,y1 in original image pixels")
    return tuple(float(p) for p in parts)  # type: ignore[return-value]


def load_mask_l(path: Path, size: tuple[int, int]):
    from PIL import Image
    import numpy as np

    image = Image.open(path).convert("L")
    if image.size != (size[1], size[0]):
        raise RunnerError(
            "MODEL_ABI_UNVERIFIED",
            f"mask size {image.size} does not match image (W,H)=({size[1]}, {size[0]})",
        )
    return (np.array(image) > 0)


def apply_lock(predicted, lock, base):
    import numpy as np

    out = predicted.copy()
    if base is None:
        base = np.zeros_like(out, dtype=out.dtype)
    out[lock] = base[lock]
    change = int(np.max(np.abs(out[lock].astype(np.int16) - base[lock].astype(np.int16)))) if lock.any() else 0
    changed = int(np.count_nonzero(out[lock] != base[lock])) if lock.any() else 0
    return out, change, changed


def write_mask_png(path: Path, mask) -> None:
    from PIL import Image
    import numpy as np

    path.parent.mkdir(parents=True, exist_ok=True)
    pixels = (mask.astype("uint8") * 255)
    Image.fromarray(pixels, mode="L").save(path)


def dump_json(path: Path, payload: dict[str, Any]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def parse_args(argv: Optional[list[str]] = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument("--checkpoint", default=str(DEFAULT_CHECKPOINT))
    parser.add_argument("--source-src", default=str(DEFAULT_SRC))
    parser.add_argument("--image")
    parser.add_argument("--point", help="x,y in original image pixels")
    parser.add_argument("--point-label", type=int, default=1)
    parser.add_argument("--box", help="x0,y0,x1,y1 in original image pixels")
    parser.add_argument("--lock-mask")
    parser.add_argument("--base-mask")
    parser.add_argument("--output-json", required=True)
    parser.add_argument("--output-mask")
    parser.add_argument("--load-only", action="store_true")
    parser.add_argument(
        "--multimask-output",
        action="store_true",
        default=None,
        help="Force official multimask_output=True (default: True for a single point, False for a box).",
    )
    parser.add_argument("--no-multimask-output", action="store_true")
    return parser.parse_args(argv)


def main(argv: Optional[list[str]] = None) -> int:
    args = parse_args(argv)
    out: dict[str, Any] = {
        "code": "OK",
        "detail": None,
        "backend": BACKEND,
        "sourceRevision": SOURCE_REVISION,
        "packSourceRevision": PACK_SOURCE_REVISION,
        "modelType": "vit_t",
        "weightsOnly": WEIGHTS_ONLY,
        "officialLoadUsedTorchLoadWithoutWeightsOnly": False,
        "imageEncoder": "official-tinyvit-pytorch",
        "promptEncoder": "official-pytorch",
        "maskDecoder": "official-pytorch",
        "imageEncoderExported": False,
        "officialOnnxExportsImageEncoder": False,
        "officialOnnxUsedAsRunPath": False,
        "paddingInverseApplied": False,
        "cudaUsed": False,
        "coremlUsed": False,
        "mobileReadyClaimed": False,
        "readmeTimingsExtrapolatedToMobile": False,
        "binaryMaskTreatedAsMatting": False,
        "backgroundFilled": False,
        "originalOverwritten": False,
        "cloudJobStarted": False,
        "iouMedianInvented": False,
        "fillReviewMedianInvented": False,
        "unofficialQuantizationUsed": False,
        "mobileSamV2Used": False,
        "efficientSamUsed": False,
        "sam2Used": False,
        "networkRequestCount": 0,
    }
    os.environ["CUDA_VISIBLE_DEVICES"] = ""
    os.environ["HF_HUB_OFFLINE"] = "1"
    os.environ["TRANSFORMERS_OFFLINE"] = "1"
    os.environ["HF_HUB_DISABLE_TELEMETRY"] = "1"
    guard = NetworkGuard()
    try:
        checkpoint = verify_checkpoint(Path(args.checkpoint))
        out["checkpointPath"] = checkpoint["path"]
        out["digestSha256"] = checkpoint["digestSha256"]
        out["sizeBytes"] = checkpoint["sizeBytes"]
        add_src_to_path(Path(args.source_src))
        import torch

        model, predictor = load_official_vit_t(Path(args.checkpoint))
        out["encoderImgSize"] = int(model.image_encoder.img_size)
        out["torchVersion"] = torch.__version__
        out["cudaAvailable"] = bool(torch.cuda.is_available())
        guard.install()
        if args.load_only:
            out["loadOnly"] = True
            out["networkRequestCount"] = guard.count
            dump_json(Path(args.output_json), out)
            return 0
        if not args.image:
            raise RunnerError("MODEL_ABI_UNVERIFIED", "an --image is required unless --load-only")
        if not args.point and not args.box:
            raise RunnerError("MODEL_ABI_UNVERIFIED", "a --point and/or --box prompt is required")
        image_path = Path(args.image)
        if not image_path.is_file():
            raise RunnerError("MODEL_ABI_UNVERIFIED", f"image missing at {image_path}")
        original_sha = sha256_file(image_path)
        from PIL import Image
        import numpy as np

        image = np.array(Image.open(image_path).convert("RGB"))
        height, width = image.shape[:2]
        predictor.set_image(image, image_format="RGB")
        point_coords = None
        point_labels = None
        box = None
        if args.point:
            x, y = parse_point(args.point)
            point_coords = np.array([[x, y]], dtype=np.float32)
            point_labels = np.array([args.point_label], dtype=np.int32)
        if args.box:
            box = np.array(parse_box(args.box), dtype=np.float32)
        if args.no_multimask_output:
            multimask = False
        elif args.multimask_output:
            multimask = True
        else:
            multimask = box is None
        masks, ious, _low = predictor.predict(
            point_coords=point_coords,
            point_labels=point_labels,
            box=box,
            multimask_output=multimask,
        )
        best = int(np.argmax(ious))
        predicted = masks[best].astype(bool)
        if predicted.shape != (height, width):
            raise RunnerError(
                "MODEL_ABI_UNVERIFIED",
                f"official postprocess size {predicted.shape} != original {(height, width)}",
            )
        lock_change = 0
        lock_changed_pixels = 0
        locked_pixels = 0
        if args.lock_mask:
            lock = load_mask_l(Path(args.lock_mask), (height, width))
            base = (
                load_mask_l(Path(args.base_mask), (height, width))
                if args.base_mask
                else np.zeros((height, width), dtype=bool)
            )
            locked_pixels = int(np.count_nonzero(lock))
            predicted, lock_change, lock_changed_pixels = apply_lock(predicted, lock, base)
        if args.output_mask:
            write_mask_png(Path(args.output_mask), predicted)
        if sha256_file(image_path) != original_sha:
            raise RunnerError("MODEL_ABI_UNVERIFIED", "source image was overwritten")
        out.update(
            {
                "loadOnly": False,
                "imagePath": str(image_path),
                "originalSha256": original_sha,
                "originalOverwritten": False,
                "originalWidth": width,
                "originalHeight": height,
                "inputSize": list(predictor.input_size),
                "originalSize": list(predictor.original_size),
                "paddingInverseApplied": True,
                "point": list(parse_point(args.point)) if args.point else None,
                "pointLabel": args.point_label if args.point else None,
                "box": list(parse_box(args.box)) if args.box else None,
                "multimaskOutput": multimask,
                "maskCount": int(masks.shape[0]),
                "selectedMaskIndex": best,
                "modelPredictedIou": float(ious[best]),
                "modelPredictedIouIsOfficialMedian": False,
                "foregroundPixels": int(np.count_nonzero(predicted)),
                "lockedPixels": locked_pixels,
                "lockedRegionPixelChange": lock_change,
                "lockedRegionChangedPixels": lock_changed_pixels,
                "outputMask": str(Path(args.output_mask)) if args.output_mask else None,
                "networkRequestCount": guard.count,
            }
        )
        dump_json(Path(args.output_json), out)
        return 0
    except RunnerError as error:
        out["code"] = error.code
        out["detail"] = error.detail
        out["networkRequestCount"] = guard.count
        dump_json(Path(args.output_json), out)
        print(f"{error.code}: {error.detail}", file=sys.stderr)
        return 2
    finally:
        guard.uninstall()


if __name__ == "__main__":
    raise SystemExit(main())
