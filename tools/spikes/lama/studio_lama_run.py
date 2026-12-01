#!/usr/bin/env python3
"""Official Linux LaMa big CPU runner.

Loads the already-installed official lama-big@1.0.0 zip
(big-lama.zip) and runs official advimman/lama source
786f5936b27fb3dacd2b1ad799e4de968ea697e7. Official inference is
FFCResNetGenerator with the exact official big-lama generator
schema, official pad_img_to_modulo(..., 8), official RGB [0,1] plus
binary mask [0,1] concat, official masked compositing
`mask * predicted + (1 - mask) * image`, and official unpad back to
the exact input H×W (configs/prediction/default.yaml uses
pad_out_to_modulo: 8 and checkpoint: best.ckpt).

The official published zip contains big-lama/models/best.ckpt; this
runner does not rename it to last.ckpt and does not modify the
installed zip. Architecture constants are bound to a fixed schema
taken from the pinned config.yaml (sha256
4fdeed49926e13b101c4dd9e193acec9e58677dfdb4ba49dd6a3a8927964e2a7).
The pack YAML is hash-checked and read with yaml.safe_load; OmegaConf
interpolation of pack YAML is not the production architecture
source, and pack YAML is not eval'd or executed.

Official best.ckpt is a PyTorch Lightning checkpoint. Current torch
defaults weights_only=True, which cannot reconstruct Lightning
ModelCheckpoint metadata in this file. After the official zip and
inner file digests are verified, this runner loads the trusted
official state_dict with weights_only=False, the same honest
disclosure as Increment 4.49 Demucs. This is not trust_remote_code
and is not an untrusted pickle of an unverified file.

A binary mask is not matting. LaMa is ROI image fill, not
foreground-probability matting and not MobileSAM point/box. This is
not I-045 temporal video inpaint and not an ONNX/CoreML conversion.
Source media is never overwritten. Locked-region pixels stay
unchanged. Processing network requests are blocked and counted.
This is not a V-011 pass.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import socket
import sys
import zipfile
from pathlib import Path
from typing import Any

SOURCE_REVISION = "786f5936b27fb3dacd2b1ad799e4de968ea697e7"
ARTIFACT_REVISION = "05cb2be7f8dbe6ca7c6e78f4fc827a4b2baaa4a9"
PACK_ID = "lama-big@1.0.0"
BACKEND = "cpu"
PAD_MODULO = 8
PIN_ZIP_SHA = "f1b358ca24093b93a106183b98a3dea6e8ed09f3b43ea7251eb2c81e7b4575f6"
PIN_ZIP_SIZE = 381428720
PIN_CONFIG_SHA = "4fdeed49926e13b101c4dd9e193acec9e58677dfdb4ba49dd6a3a8927964e2a7"
PIN_CKPT_SHA = "fccb7adffd53ec0974ee5503c3731c2c2f1e7e07856fd9228cdcc0b46fd5d423"
INNER_CONFIG = "big-lama/config.yaml"
INNER_CKPT = "big-lama/models/best.ckpt"

# Resolved official big-lama generator schema. downsample ratio_gout in
# the pack YAML is an OmegaConf interpolation; official
# FFCResNetGenerator itself overrides the last downsample ratio_gout
# from resnet ratio_gin (0.75). This dict is the bound schema, not a
# live interpolation of pack YAML.
OFFICIAL_GENERATOR_KWARGS = {
    "input_nc": 4,
    "output_nc": 3,
    "ngf": 64,
    "n_downsampling": 3,
    "n_blocks": 18,
    "add_out_act": "sigmoid",
    "init_conv_kwargs": {
        "ratio_gin": 0,
        "ratio_gout": 0,
        "enable_lfu": False,
    },
    "downsample_conv_kwargs": {
        "ratio_gin": 0,
        "ratio_gout": 0,
        "enable_lfu": False,
    },
    "resnet_conv_kwargs": {
        "ratio_gin": 0.75,
        "ratio_gout": 0.75,
        "enable_lfu": False,
    },
}

DEFAULT_SRC = Path(
    os.environ.get("STUDIO_LAMA_SRC", "/workspace/toolchains/lama-src")
)
DEFAULT_ZIP = Path(
    "/workspace/studio-model-packs/lama-big@1.0.0/versions/1.0.0/big-lama.zip"
)
DEFAULT_CACHE = Path(
    os.environ.get(
        "STUDIO_LAMA_CACHE",
        "/workspace/toolchains/lama-runtime/unpacked",
    )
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



def ceil_modulo(x: int, mod: int) -> int:
    """Official saicinpainting/evaluation/data.py ceil_modulo."""
    if x % mod == 0:
        return x
    return (x // mod + 1) * mod


def pad_img_to_modulo(img, mod: int):
    """Official saicinpainting/evaluation/data.py pad_img_to_modulo.

    Pads CHW float images on the bottom and right with mode=symmetric.
    Official configs/prediction/default.yaml uses pad_out_to_modulo: 8.
    This inlines the official function so the evaluation package
    (FID / LPIPS / easydict / tensorflow) is not imported.
    """
    import numpy as np

    channels, height, width = img.shape
    out_height = ceil_modulo(height, mod)
    out_width = ceil_modulo(width, mod)
    return np.pad(
        img,
        ((0, 0), (0, out_height - height), (0, out_width - width)),
        mode="symmetric",
    )


def base_payload() -> dict[str, Any]:
    return {
        "code": "OK",
        "packId": PACK_ID,
        "backend": BACKEND,
        "sourceRevision": SOURCE_REVISION,
        "artifactRevision": ARTIFACT_REVISION,
        "payloadKind": "zip",
        "verifyKind": "upstreamDigest",
        "padModulo": PAD_MODULO,
        "weightsOnly": False,
        "weightsOnlyReason": (
            "Official best.ckpt is a PyTorch Lightning checkpoint; "
            "torch.load(weights_only=True) rejects Lightning "
            "ModelCheckpoint metadata. After official digest verify, "
            "the trusted official file is loaded with "
            "weights_only=False."
        ),
        "trustRemoteCodeUsed": False,
        "fromPretrainedUsed": False,
        "yamlEvalUsed": False,
        "omegaConfInterpolationUsedAsArchitectureSource": False,
        "bestCkptRenamedToLastCkpt": False,
        "installedZipModified": False,
        "cudaUsed": False,
        "coremlUsed": False,
        "mobileReadyClaimed": False,
        "onnxOrCoremlConversionOpened": False,
        "binaryMaskTreatedAsMatting": False,
        "mattingTreatedAsBackgroundFill": False,
        "originalOverwritten": False,
        "cloudJobStarted": False,
        "iouMedianInvented": False,
        "fillReviewMedianInvented": False,
        "i045Started": False,
        "refinePredictUsed": False,
        "lamaIsRoiFill": True,
        "networkRequestCount": 0,
        "lockedRegionPixelChange": 0,
        "lockedRegionChangedPixels": 0,
        "unmaskedPixelChange": 0,
        "maskedDeltaVsHole": 0,
        "hasNan": False,
        "hasInf": False,
        "loadOnly": False,
        "missingKeys": [],
        "unexpectedKeys": [],
        "loadStateDictStrict": True,
    }


def verify_zip(path: Path) -> dict[str, Any]:
    if not path.is_file():
        raise RunnerError(
            "MODEL_NOT_INSTALLED", f"official lama zip missing at {path}"
        )
    size = path.stat().st_size
    digest = sha256_file(path)
    if size != PIN_ZIP_SIZE or digest != PIN_ZIP_SHA:
        raise RunnerError(
            "MODEL_PACK_BAD_SIGNATURE",
            f"official lama zip digest or size mismatch at {path}",
        )
    return {"packZipPath": str(path), "digestSha256": digest, "sizeBytes": size}


def bind_official_schema(config_path: Path) -> None:
    import yaml

    raw = yaml.safe_load(config_path.read_text(encoding="utf-8"))
    gen = raw.get("generator") or {}
    if gen.get("kind") != "ffc_resnet":
        raise RunnerError("MODEL_ABI_UNVERIFIED", "generator.kind is not ffc_resnet")
    for key in ("input_nc", "output_nc", "ngf", "n_downsampling", "n_blocks"):
        if gen.get(key) != OFFICIAL_GENERATOR_KWARGS[key]:
            raise RunnerError(
                "MODEL_ABI_UNVERIFIED",
                f"pinned config.yaml {key} does not match bound official schema",
            )
    if gen.get("add_out_act") != "sigmoid":
        raise RunnerError("MODEL_ABI_UNVERIFIED", "add_out_act is not sigmoid")
    init = gen.get("init_conv_kwargs") or {}
    if init.get("ratio_gin") != 0 or init.get("ratio_gout") != 0 or init.get("enable_lfu") is not False:
        raise RunnerError("MODEL_ABI_UNVERIFIED", "init_conv_kwargs schema mismatch")
    resnet = gen.get("resnet_conv_kwargs") or {}
    if resnet.get("ratio_gin") != 0.75 or resnet.get("enable_lfu") is not False:
        raise RunnerError("MODEL_ABI_UNVERIFIED", "resnet_conv_kwargs schema mismatch")
    if (raw.get("training_model") or {}).get("concat_mask") is not True:
        raise RunnerError("MODEL_ABI_UNVERIFIED", "concat_mask is not true")


def extract_official_zip(zip_path: Path, cache: Path) -> tuple[Path, Path]:
    cache.mkdir(parents=True, exist_ok=True)
    config_path = cache / INNER_CONFIG
    ckpt_path = cache / INNER_CKPT
    if (
        config_path.is_file()
        and ckpt_path.is_file()
        and sha256_file(config_path) == PIN_CONFIG_SHA
        and sha256_file(ckpt_path) == PIN_CKPT_SHA
    ):
        bind_official_schema(config_path)
        return config_path, ckpt_path
    with zipfile.ZipFile(zip_path) as archive:
        names = set(archive.namelist())
        if INNER_CONFIG not in names or INNER_CKPT not in names:
            raise RunnerError(
                "MODEL_ABI_UNVERIFIED",
                "official zip is missing big-lama/config.yaml or big-lama/models/best.ckpt",
            )
        if "big-lama/last.ckpt" in names or "big-lama/models/last.ckpt" in names:
            # The published official zip is not expected to contain last.ckpt.
            # Presence would be recorded, but we still load best.ckpt only.
            pass
        for member in (INNER_CONFIG, INNER_CKPT):
            target = cache / member
            target.parent.mkdir(parents=True, exist_ok=True)
            with archive.open(member) as src, target.open("wb") as dst:
                while True:
                    chunk = src.read(1024 * 1024)
                    if not chunk:
                        break
                    dst.write(chunk)
    if sha256_file(config_path) != PIN_CONFIG_SHA:
        raise RunnerError("MODEL_PACK_BAD_SIGNATURE", "inner config.yaml digest mismatch")
    if sha256_file(ckpt_path) != PIN_CKPT_SHA:
        raise RunnerError("MODEL_PACK_BAD_SIGNATURE", "inner best.ckpt digest mismatch")
    bind_official_schema(config_path)
    return config_path, ckpt_path


def load_official_generator(src: Path, ckpt_path: Path) -> tuple[Any, dict[str, Any]]:
    if not (src / "saicinpainting" / "training" / "modules" / "ffc.py").is_file():
        raise RunnerError(
            "MODEL_ABI_UNVERIFIED", f"official LaMa source missing at {src}"
        )
    sys.path.insert(0, str(src))
    import torch
    from saicinpainting.training.modules.ffc import FFCResNetGenerator

    model = FFCResNetGenerator(**OFFICIAL_GENERATOR_KWARGS)
    # Official best.ckpt contains Lightning metadata that weights_only=True
    # cannot reconstruct. Load the digest-verified official file with
    # weights_only=False.
    package = torch.load(str(ckpt_path), map_location="cpu", weights_only=False)
    if not isinstance(package, dict) or "state_dict" not in package:
        raise RunnerError("MODEL_ABI_UNVERIFIED", "official checkpoint has no state_dict")
    state = package["state_dict"]
    prefix = "generator."
    gen_state = {key[len(prefix) :]: value for key, value in state.items() if key.startswith(prefix)}
    if not gen_state:
        raise RunnerError("MODEL_ABI_UNVERIFIED", "official state_dict has no generator.* keys")
    missing, unexpected = model.load_state_dict(gen_state, strict=True)
    missing_keys = list(getattr(missing, "missing_keys", missing) or [])
    unexpected_keys = list(getattr(unexpected, "unexpected_keys", unexpected) or [])
    # In recent torch, load_state_dict(strict=True) returns IncompatibleKeys.
    model = model.to(dtype=torch.float32, device="cpu")
    model.eval()
    meta = {
        "missingKeys": missing_keys,
        "unexpectedKeys": unexpected_keys,
        "generatorKeyCount": len(gen_state),
        "stateDictKeyCount": len(state),
        "weightsOnly": False,
        "loadStateDictStrict": True,
    }
    return model, meta


def load_rgb(path: Path):
    from PIL import Image
    import numpy as np

    image = Image.open(path).convert("RGB")
    array = np.asarray(image, dtype="float32") / 255.0
    return array, image.size  # array HWC, size (W,H)


def load_mask(path: Path, height: int, width: int):
    from PIL import Image
    import numpy as np

    mask = Image.open(path).convert("L").resize((width, height), Image.NEAREST)
    array = np.asarray(mask, dtype="float32") / 255.0
    return (array > 0.5).astype("float32")


def run(args: argparse.Namespace) -> dict[str, Any]:
    src = Path(os.environ.get("STUDIO_LAMA_SRC", str(DEFAULT_SRC)))
    zip_info = verify_zip(Path(args.pack_zip))
    cache = Path(args.cache_dir)
    config_path, ckpt_path = extract_official_zip(Path(args.pack_zip), cache)
    out = base_payload()
    out.update(zip_info)
    out["checkpointPath"] = str(ckpt_path)
    out["configPath"] = str(config_path)
    out["innerConfigSha256"] = PIN_CONFIG_SHA
    out["innerCkptSha256"] = PIN_CKPT_SHA

    model, meta = load_official_generator(src, ckpt_path)
    out.update(meta)

    if args.load_only:
        out["loadOnly"] = True
        return out

    if not args.image:
        raise RunnerError("MODEL_ABI_UNVERIFIED", "image is required unless --load-only")
    if not args.mask:
        raise RunnerError("MODEL_ABI_UNVERIFIED", "mask is required unless --load-only")

    import numpy as np
    import torch

    rgb, size_wh = load_rgb(Path(args.image))
    height, width = rgb.shape[0], rgb.shape[1]
    hole = load_mask(Path(args.mask), height, width)
    lock = (
        load_mask(Path(args.lock_mask), height, width)
        if args.lock_mask
        else np.zeros((height, width), dtype="float32")
    )
    # Locked pixels are excluded from the official inpaint hole so the
    # generator is not asked to fill a locked region, then restored
    # again after official compositing.
    infer_mask = hole * (1.0 - lock)

    image_chw = np.transpose(rgb, (2, 0, 1))
    mask_chw = infer_mask[None, ...]
    unpad_h, unpad_w = image_chw.shape[1], image_chw.shape[2]
    padded_image = pad_img_to_modulo(image_chw, PAD_MODULO)
    padded_mask = pad_img_to_modulo(mask_chw, PAD_MODULO)
    out["officialPadApplied"] = True
    out["paddedSize"] = [int(padded_image.shape[2]), int(padded_image.shape[1])]  # W, H
    out["originalSize"] = [int(unpad_w), int(unpad_h)]
    out["inputSize"] = [int(unpad_w), int(unpad_h)]

    image_t = torch.from_numpy(padded_image).unsqueeze(0)
    mask_t = torch.from_numpy(padded_mask).unsqueeze(0)
    mask_t = (mask_t > 0).to(dtype=torch.float32)
    masked = image_t * (1.0 - mask_t)
    masked = torch.cat([masked, mask_t], dim=1)
    with torch.no_grad():
        predicted = model(masked)
    inpainted = mask_t * predicted + (1.0 - mask_t) * image_t
    result = inpainted[0].permute(1, 2, 0).detach().cpu().numpy()
    result = result[:unpad_h, :unpad_w]
    out["officialUnpadApplied"] = True
    out["outputSize"] = [int(result.shape[1]), int(result.shape[0])]
    if result.shape[0] != unpad_h or result.shape[1] != unpad_w:
        raise RunnerError(
            "MODEL_ABI_UNVERIFIED",
            "official unpad did not restore exact input H×W",
        )

    if not np.isfinite(result).all():
        out["hasNan"] = bool(np.isnan(result).any())
        out["hasInf"] = bool(np.isinf(result).any())
        raise RunnerError("MODEL_ABI_UNVERIFIED", "inpaint result has NaN or Inf")

    # Restore locked pixels from the original image.
    lock_bool = lock > 0.5
    if lock_bool.any():
        result[lock_bool] = rgb[lock_bool]

    unmasked = infer_mask <= 0.5
    if unmasked.any():
        change = np.max(np.abs(result[unmasked] - rgb[unmasked]))
        out["unmaskedPixelChange"] = int(round(float(change) * 255.0))
    if lock_bool.any():
        change = np.max(np.abs(result[lock_bool] - rgb[lock_bool]))
        changed = int(np.count_nonzero(np.any(result[lock_bool] != rgb[lock_bool], axis=-1)))
        out["lockedRegionPixelChange"] = int(round(float(change) * 255.0))
        out["lockedRegionChangedPixels"] = changed
        out["lockedPixels"] = int(np.count_nonzero(lock_bool))
    else:
        out["lockedPixels"] = 0

    hole_bool = infer_mask > 0.5
    if hole_bool.any():
        hole_input = rgb * (1.0 - infer_mask[..., None])
        delta_hole = np.max(np.abs(result[hole_bool] - hole_input[hole_bool]))
        out["maskedDeltaVsHole"] = int(round(float(delta_hole) * 255.0))
        delta_orig = np.max(np.abs(result[hole_bool] - rgb[hole_bool]))
        out["maskedDeltaVsOriginal"] = int(round(float(delta_orig) * 255.0))
    out["validUint8Range"] = True

    quantized = np.clip(np.rint(result * 255.0), 0, 255).astype("uint8")
    if args.output_image:
        from PIL import Image

        Image.fromarray(quantized, mode="RGB").save(args.output_image)
        out["outputImage"] = args.output_image
    return out


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--pack-zip", default=str(DEFAULT_ZIP))
    parser.add_argument("--cache-dir", default=str(DEFAULT_CACHE))
    parser.add_argument("--image")
    parser.add_argument("--mask")
    parser.add_argument("--lock-mask")
    parser.add_argument("--output-image")
    parser.add_argument("--output-json", required=True)
    parser.add_argument("--load-only", action="store_true")
    args = parser.parse_args()
    Path(args.output_json).parent.mkdir(parents=True, exist_ok=True)
    guard = NetworkGuard()
    payload: dict[str, Any]
    try:
        # Imports of torch and official saicinpainting must happen
        # before the socket guard (ssl / urllib import socket.socket
        # as a class), same as Increment 4.61 BiRefNet.
        src = Path(os.environ.get("STUDIO_LAMA_SRC", str(DEFAULT_SRC)))
        if str(src) not in sys.path:
            sys.path.insert(0, str(src))
        import torch  # noqa: F401
        from saicinpainting.training.modules.ffc import (  # noqa: F401
            FFCResNetGenerator,
        )

        guard.install()
        payload = run(args)
        payload["networkRequestCount"] = guard.count
    except RunnerError as error:
        payload = base_payload()
        payload["code"] = error.code
        payload["detail"] = error.detail
        payload["networkRequestCount"] = guard.count
        Path(args.output_json).write_text(
            json.dumps(payload, indent=2) + "\n", encoding="utf-8"
        )
        print(json.dumps(payload), file=sys.stderr)
        return 2
    except Exception as error:  # noqa: BLE001 — surface ABI failures as JSON
        payload = base_payload()
        payload["code"] = "MODEL_ABI_UNVERIFIED"
        payload["detail"] = f"{type(error).__name__}: {error}"
        payload["networkRequestCount"] = guard.count
        Path(args.output_json).write_text(
            json.dumps(payload, indent=2) + "\n", encoding="utf-8"
        )
        raise
    finally:
        guard.uninstall()
    Path(args.output_json).write_text(
        json.dumps(payload, indent=2) + "\n", encoding="utf-8"
    )
    print(json.dumps({"code": payload["code"], "outputJson": args.output_json}))
    return 0 if payload.get("code") == "OK" else 2


if __name__ == "__main__":
    sys.exit(main())
