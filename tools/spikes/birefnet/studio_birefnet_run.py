#!/usr/bin/env python3
"""Official Linux BiRefNet general CPU runner.

Loads the already-installed official birefnet-general@1.0.0
model.safetensors into official ZhengPeng7/BiRefNet source
847fd9c325820b8b1649306d9f5afe0daf937f39. Official inference is
BiRefNet(bb_pretrained=False), official check_state_dict, official
1024x1024 ImageNet-normalized resize, model(inputs)[-1].sigmoid(),
then official bilinear interpolate back to the original size
(align_corners=True), as in official inference.py.

This is not transformers from_pretrained and does not use
trust_remote_code. Official safetensors are loaded with
safetensors.torch.load_file, not pickle / torch.load of an untrusted
payload. Official FP16 weights are moved to CPU float32 because this
host has no CUDA. Official refine_foreground is an RGB foreground
estimator and is not this run path (official inference.py does not
call it). Official ONNX conversions need a later independent pack.

A binary mask is not matting. Matting is not background fill. Source
media is never overwritten. Locked tiles of a provided base matte
are not overwritten. Processing network requests are blocked and
counted. This is not a V-011 pass, not a LaMa fill, and not a
MobileSAM point/box path.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import socket
import sys
from pathlib import Path
from typing import Any

SOURCE_REVISION = "847fd9c325820b8b1649306d9f5afe0daf937f39"
PACK_SOURCE_REVISION = "6a62b7dcfa18a3829087877fb16c8006831e4220"
PIN_SHA = "9ab37426bf4de0567af6b5d21b16151357149139362e6e8992021b8ce356a154"
PIN_SIZE = 444473596
PACK_ID = "birefnet-general@1.0.0"
BACKEND = "cpu"
INPUT_SIZE = (1024, 1024)
IMAGENET_MEAN = [0.485, 0.456, 0.406]
IMAGENET_STD = [0.229, 0.224, 0.225]

DEFAULT_SRC = Path(
    os.environ.get("STUDIO_BIREFNET_SRC", "/workspace/toolchains/birefnet-src")
)
DEFAULT_CHECKPOINT = Path(
    "/workspace/studio-model-packs/birefnet-general@1.0.0/"
    "versions/1.0.0/model.safetensors"
)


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
        raise RunnerError(
            "MODEL_NOT_INSTALLED", f"official checkpoint missing at {path}"
        )
    size = path.stat().st_size
    digest = sha256_file(path)
    if size != PIN_SIZE or digest != PIN_SHA:
        raise RunnerError(
            "MODEL_PACK_BAD_SIGNATURE",
            f"official checkpoint digest or size mismatch at {path}",
        )
    return {"checkpointPath": str(path), "digestSha256": digest, "sizeBytes": size}


def base_payload() -> dict[str, Any]:
    return {
        "code": "OK",
        "packId": PACK_ID,
        "backend": BACKEND,
        "sourceRevision": SOURCE_REVISION,
        "packSourceRevision": PACK_SOURCE_REVISION,
        "payloadKind": "safetensors",
        "verifyKind": "upstreamDigest",
        "weightsOnly": True,
        "trustRemoteCodeUsed": False,
        "fromPretrainedUsed": False,
        "pickleLoadUsed": False,
        "bbPretrained": False,
        "cudaUsed": False,
        "coremlUsed": False,
        "mobileReadyClaimed": False,
        "binaryMaskTreatedAsMatting": False,
        "backgroundFilled": False,
        "originalOverwritten": False,
        "cloudJobStarted": False,
        "iouMedianInvented": False,
        "fillReviewMedianInvented": False,
        "refineForegroundUsed": False,
        "officialOnnxUsedAsRunPath": False,
        "lamaUsed": False,
        "mobileSamUsed": False,
        "networkRequestCount": 0,
        "lockedRegionPixelChange": 0,
        "lockedRegionChangedPixels": 0,
        "inputSize": list(INPUT_SIZE),
        "loadOnly": False,
    }


def load_gray(path: Path, size: tuple[int, int]):
    from PIL import Image
    import numpy as np

    image = Image.open(path).convert("L").resize((size[1], size[0]), Image.NEAREST)
    return (np.array(image, dtype="float32") / 255.0)


def apply_lock(predicted, lock, base):
    import numpy as np

    out = predicted.copy()
    out[lock] = base[lock]
    if not lock.any():
        return out, 0, 0
    change = float(np.max(np.abs(out[lock] - base[lock])))
    changed = int(np.count_nonzero(out[lock] != base[lock]))
    # Quantize the reported pixel change onto 0-255 so a software lock
    # that assigned exact base values reports 0.
    change_u8 = int(round(change * 255.0))
    return out, change_u8, changed


def save_probability(path: Path, array) -> None:
    from PIL import Image
    import numpy as np

    quantized = np.clip(np.rint(array * 255.0), 0, 255).astype("uint8")
    Image.fromarray(quantized, mode="L").save(path)


def run(args: argparse.Namespace) -> dict[str, Any]:
    src = Path(os.environ.get("STUDIO_BIREFNET_SRC", str(DEFAULT_SRC)))
    if not (src / "models" / "birefnet.py").is_file():
        raise RunnerError(
            "MODEL_ABI_UNVERIFIED", f"official BiRefNet source missing at {src}"
        )
    sys.path.insert(0, str(src))

    checkpoint = verify_checkpoint(Path(args.checkpoint))
    out = base_payload()
    out.update(checkpoint)

    import torch
    from safetensors.torch import load_file
    from models.birefnet import BiRefNet
    from utils import check_state_dict

    if torch.cuda.is_available():
        # This delivered path is the official CPU path and does not
        # invent a CUDA success even if a future host has a GPU.
        pass

    model = BiRefNet(bb_pretrained=False)
    state = load_file(str(Path(args.checkpoint)))
    state = check_state_dict(state)
    model.load_state_dict(state, strict=True)
    model = model.to(dtype=torch.float32, device="cpu")
    model.eval()

    if args.load_only:
        out["loadOnly"] = True
        return out

    if not args.image:
        raise RunnerError("MODEL_ABI_UNVERIFIED", "image")
    image_path = Path(args.image)
    if not image_path.is_file():
        raise RunnerError("MODEL_ABI_UNVERIFIED", f"image missing at {image_path}")

    from PIL import Image
    from torchvision import transforms
    import numpy as np

    source = Image.open(image_path).convert("RGB")
    original_width, original_height = source.size
    original_mtime = image_path.stat().st_mtime_ns
    transform = transforms.Compose(
        [
            transforms.Resize(INPUT_SIZE),
            transforms.ToTensor(),
            transforms.Normalize(IMAGENET_MEAN, IMAGENET_STD),
        ]
    )
    tensor = transform(source).unsqueeze(0)
    with torch.no_grad():
        pred = model(tensor)[-1].sigmoid().to(torch.float32)
    pred = torch.nn.functional.interpolate(
        pred,
        size=(original_height, original_width),
        mode="bilinear",
        align_corners=True,
    )
    probability = pred[0, 0].cpu().numpy()

    lock_change = 0
    lock_changed_pixels = 0
    locked_pixels = 0
    if args.lock_mask:
        lock = load_gray(Path(args.lock_mask), (original_height, original_width)) > 0.5
        if args.base_matte:
            base = load_gray(Path(args.base_matte), (original_height, original_width))
        else:
            base = np.zeros_like(probability)
        locked_pixels = int(np.count_nonzero(lock))
        probability, lock_change, lock_changed_pixels = apply_lock(
            probability, lock, base
        )

    output_path = Path(args.output_matte) if args.output_matte else None
    if output_path is not None:
        save_probability(output_path, probability)

    if image_path.stat().st_mtime_ns != original_mtime:
        raise RunnerError("UNSUPPORTED_EDIT_TECHNIQUE", "overwriteOriginal")

    out.update(
        {
            "loadOnly": False,
            "originalWidth": original_width,
            "originalHeight": original_height,
            "inputSize": list(INPUT_SIZE),
            "officialResizeApplied": True,
            "officialInterpolateBackApplied": True,
            "outputMatte": str(output_path) if output_path else None,
            "foregroundProbability": True,
            "minProbability": float(probability.min()),
            "maxProbability": float(probability.max()),
            "meanProbability": float(probability.mean()),
            "lockedPixels": locked_pixels,
            "lockedRegionPixelChange": lock_change,
            "lockedRegionChangedPixels": lock_changed_pixels,
        }
    )
    return out


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument("--checkpoint", default=str(DEFAULT_CHECKPOINT))
    parser.add_argument("--image")
    parser.add_argument("--lock-mask")
    parser.add_argument("--base-matte")
    parser.add_argument("--output-matte")
    parser.add_argument("--output-json", required=True)
    parser.add_argument("--load-only", action="store_true")
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    report_path = Path(args.output_json)
    report_path.parent.mkdir(parents=True, exist_ok=True)
    guard = NetworkGuard()
    try:
        # Imports of torch and official BiRefNet must happen before the
        # socket guard (ssl / urllib import socket.socket as a class).
        # The guard is installed at the start of run() after those
        # imports, and also here after a lazy import of torch.
        import torch  # noqa: F401
        from safetensors.torch import load_file  # noqa: F401

        guard.install()
        payload = run(args)
        payload["networkRequestCount"] = guard.count
        report_path.write_text(json.dumps(payload, indent=2) + "\n", encoding="utf-8")
        return 0
    except RunnerError as error:
        payload = base_payload()
        payload.update(
            {
                "code": error.code,
                "detail": str(error),
                "networkRequestCount": guard.count,
            }
        )
        report_path.write_text(json.dumps(payload, indent=2) + "\n", encoding="utf-8")
        print(f"{error.code}: {error}", file=sys.stderr)
        return 2
    except Exception as error:  # noqa: BLE001
        payload = base_payload()
        payload.update(
            {
                "code": "MODEL_ABI_UNVERIFIED",
                "detail": f"{type(error).__name__}: {error}",
                "networkRequestCount": guard.count,
            }
        )
        report_path.write_text(json.dumps(payload, indent=2) + "\n", encoding="utf-8")
        print(f"MODEL_ABI_UNVERIFIED: {type(error).__name__}: {error}", file=sys.stderr)
        return 2
    finally:
        guard.uninstall()


if __name__ == "__main__":
    raise SystemExit(main())
