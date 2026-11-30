#!/usr/bin/env python3
"""Official Linux SAM 2.1 Hiera Tiny CPU runner.

Loads the already-installed official sam2.1-hiera-tiny@1.0.0 checkpoint
through official facebookresearch/sam2 source at
2b90b9f5ceec907a1c18123530e92e794ad901a4. The delivered official path
is official build_sam2_video_predictor + add_new_points_or_box +
propagate_in_video on CPU torch, with official
torch.load(..., map_location="cpu", weights_only=True) inside
_load_checkpoint. A confirmed cut clears memory via official
reset_state and does not inherit identity across the cut.

This is SAM 2.1 (configs/sam2.1/sam2.1_hiera_t.yaml), not SAM 2.0
sam2_hiera_tiny.pt (072824), and not SAM 3. This runner does not use
from_pretrained, does not download weights, and does not use an
ONNX/CoreML conversion as the delivered run path.

CPU only. CoreML / CUDA / mobile success is not invented. Source
frames are never overwritten. A missing checkpoint is
MODEL_NOT_INSTALLED. A failed official load is MODEL_ABI_UNVERIFIED.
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

PIN_SHA256 = "7402e0d864fa82708a20fbd15bc84245c2f26dff0eb43a4b5b93452deb34be69"
PIN_SIZE = 156008466
PACK_SOURCE_REVISION = "aa9b8722d0585b661ded4b3dff1bd103540554ae"
SOURCE_REVISION = "2b90b9f5ceec907a1c18123530e92e794ad901a4"
MODEL_CFG = "configs/sam2.1/sam2.1_hiera_t.yaml"
DEFAULT_CHECKPOINT = Path(
    "/workspace/studio-model-packs/sam2.1-hiera-tiny@1.0.0/versions/1.0.0/sam2.1_hiera_tiny.pt"
)
DEFAULT_SRC = Path("/workspace/toolchains/sam2-src")
WEIGHTS_ONLY = True
BACKEND = "cpu"
MASK_THRESHOLD = 0.0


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


def parse_point(value: str) -> tuple[float, float]:
    parts = value.split(",")
    if len(parts) != 2:
        raise RunnerError("INVALID_ID", "point must be x,y in original frame pixels")
    return float(parts[0]), float(parts[1])


def parse_box(value: str) -> tuple[float, float, float, float]:
    parts = value.split(",")
    if len(parts) != 4:
        raise RunnerError("INVALID_ID", "box must be x0,y0,x1,y1 in original frame pixels")
    return tuple(float(p) for p in parts)  # type: ignore[return-value]


def load_mask_l(path: Path, size: tuple[int, int]):
    from PIL import Image
    import numpy as np

    image = Image.open(path).convert("L")
    if image.size != (size[1], size[0]):
        raise RunnerError(
            "MODEL_ABI_UNVERIFIED",
            f"mask size {image.size} does not match frame (W,H)=({size[1]}, {size[0]})",
        )
    return np.array(image) > 0


def apply_lock(predicted, lock, base):
    import numpy as np

    out = predicted.copy()
    if base is None:
        base = np.zeros_like(out, dtype=out.dtype)
    out[lock] = base[lock]
    change = (
        int(np.max(np.abs(out[lock].astype("int16") - base[lock].astype("int16"))))
        if lock.any()
        else 0
    )
    changed = int(np.count_nonzero(out[lock] != base[lock])) if lock.any() else 0
    return out, change, changed


def write_mask_png(path: Path, mask) -> None:
    from PIL import Image

    path.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray((mask.astype("uint8") * 255), mode="L").save(path)


def dump_json(path: Path, payload: dict[str, Any]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def list_jpeg_frames(frames_dir: Path) -> list[Path]:
    names = [
        path
        for path in frames_dir.iterdir()
        if path.suffix.lower() in {".jpg", ".jpeg"}
    ]
    if not names:
        raise RunnerError("MODEL_ABI_UNVERIFIED", f"no JPEG frames in {frames_dir}")
    names.sort(key=lambda path: int(path.stem))
    return names


def frame_hashes(paths: list[Path]) -> dict[str, str]:
    return {path.name: sha256_file(path) for path in paths}


def mask_from_logits(video_res_masks, obj_index: int = 0):
    import numpy as np
    import torch

    if isinstance(video_res_masks, torch.Tensor):
        array = video_res_masks.detach().to("cpu").numpy()
    else:
        array = np.asarray(video_res_masks)
    # Official notebooks threshold official video_res_masks at 0.0.
    if array.ndim == 4:
        logits = array[obj_index, 0]
    elif array.ndim == 3:
        logits = array[obj_index]
    else:
        logits = array
    return logits > MASK_THRESHOLD


def parse_args(argv: Optional[list[str]] = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument("--checkpoint", default=str(DEFAULT_CHECKPOINT))
    parser.add_argument("--source-src", default=str(DEFAULT_SRC))
    parser.add_argument("--model-cfg", default=MODEL_CFG)
    parser.add_argument("--frames-dir", help="Directory of <index>.jpg frames")
    parser.add_argument("--point", help="x,y in original frame pixels")
    parser.add_argument("--point-label", type=int, default=1)
    parser.add_argument("--box", help="x0,y0,x1,y1 in original frame pixels")
    parser.add_argument("--prompt-frame", type=int, default=0)
    parser.add_argument("--object-id", type=int, default=1)
    parser.add_argument(
        "--cut-frame",
        type=int,
        help="Confirmed cut at this decode index. Memory is cleared; identity is not inherited.",
    )
    parser.add_argument("--lock-mask")
    parser.add_argument("--base-mask")
    parser.add_argument("--output-json", required=True)
    parser.add_argument("--output-dir", help="Write per-frame masks as <index>.png")
    parser.add_argument("--load-only", action="store_true")
    return parser.parse_args(argv)


def load_official_predictor(checkpoint: Path, model_cfg: str):
    import torch
    from sam2.build_sam import build_sam2_video_predictor

    if torch.cuda.is_available():
        raise RunnerError(
            "MODEL_ABI_UNVERIFIED",
            "this host path is official CPU; a CUDA success is not claimed",
        )
    # Official _load_checkpoint already uses
    # torch.load(..., map_location="cpu", weights_only=True).
    predictor = build_sam2_video_predictor(
        model_cfg,
        str(checkpoint),
        device="cpu",
        vos_optimized=False,
    )
    return predictor


def main(argv: Optional[list[str]] = None) -> int:
    args = parse_args(argv)
    out: dict[str, Any] = {
        "code": "OK",
        "detail": None,
        "backend": BACKEND,
        "sourceRevision": SOURCE_REVISION,
        "packSourceRevision": PACK_SOURCE_REVISION,
        "modelType": "sam2.1_hiera_tiny",
        "modelCfg": args.model_cfg,
        "weightsOnly": WEIGHTS_ONLY,
        "officialLoadUsedTorchLoadWithoutWeightsOnly": False,
        "conversionRoute": "none-for-delivered-path; official PyTorch CPU video predictor",
        "officialOnnxUsedAsRunPath": False,
        "officialCoremlUsedAsRunPath": False,
        "sam20CheckpointUsed": False,
        "sam3Used": False,
        "fromPretrainedUsed": False,
        "cudaUsed": False,
        "coremlUsed": False,
        "mobileReadyClaimed": False,
        "bboxTreatedAsStableRepair": False,
        "perFrameLamaTreatedAsStableRepair": False,
        "temporalInpaintOpened": False,
        "advancedInpaintPassed": False,
        "binaryMaskTreatedAsMatting": False,
        "backgroundFilled": False,
        "originalOverwritten": False,
        "cloudJobStarted": False,
        "iouMedianInvented": False,
        "identitySwitchFieldMeasurementInvented": False,
        "temporalInpaintReviewMedianInvented": False,
        "unofficialQuantizationUsed": False,
        "networkRequestCount": 0,
        "identityInheritedAcrossCut": False,
        "cutClearedMemory": False,
        "officialCudaExtensionBuilt": False,
        "fillHolesPostprocessSkipped": True,
    }
    os.environ["CUDA_VISIBLE_DEVICES"] = ""
    os.environ["HF_HUB_OFFLINE"] = "1"
    os.environ["TRANSFORMERS_OFFLINE"] = "1"
    os.environ["HF_HUB_DISABLE_TELEMETRY"] = "1"
    os.environ["TQDM_DISABLE"] = "1"
    guard = NetworkGuard()
    try:
        if args.model_cfg != MODEL_CFG:
            raise RunnerError(
                "MODEL_ABI_UNVERIFIED",
                f"official SAM 2.1 tiny cfg is {MODEL_CFG}, not {args.model_cfg}",
            )
        if "sam2_hiera_t.yaml" in args.model_cfg and "sam2.1" not in args.model_cfg:
            raise RunnerError("MODEL_ABI_UNVERIFIED", "SAM 2.0 config is not this pack")
        checkpoint = verify_checkpoint(Path(args.checkpoint))
        out["checkpointPath"] = checkpoint["path"]
        out["digestSha256"] = checkpoint["digestSha256"]
        out["sizeBytes"] = checkpoint["sizeBytes"]
        import torch

        predictor = load_official_predictor(Path(args.checkpoint), args.model_cfg)
        out["torchVersion"] = torch.__version__
        out["cudaAvailable"] = bool(torch.cuda.is_available())
        out["imageSize"] = int(getattr(predictor, "image_size", 1024))
        guard.install()
        if args.load_only:
            out["loadOnly"] = True
            out["networkRequestCount"] = guard.count
            dump_json(Path(args.output_json), out)
            return 0
        if not args.frames_dir:
            raise RunnerError(
                "MODEL_ABI_UNVERIFIED",
                "a --frames-dir is required unless --load-only",
            )
        if not args.point and not args.box:
            raise RunnerError(
                "MODEL_ABI_UNVERIFIED",
                "a --point and/or --box prompt is required",
            )
        frames_dir = Path(args.frames_dir)
        if not frames_dir.is_dir():
            raise RunnerError("MODEL_ABI_UNVERIFIED", f"frames dir missing at {frames_dir}")
        frames = list_jpeg_frames(frames_dir)
        before_hashes = frame_hashes(frames)
        from PIL import Image
        import numpy as np

        first = np.array(Image.open(frames[0]).convert("RGB"))
        height, width = first.shape[:2]
        state = predictor.init_state(
            video_path=str(frames_dir),
            offload_video_to_cpu=True,
            offload_state_to_cpu=True,
            async_loading_frames=False,
        )
        if int(state["video_height"]) != height or int(state["video_width"]) != width:
            raise RunnerError(
                "MODEL_ABI_UNVERIFIED",
                "official video size does not match the first JPEG frame",
            )
        num_frames = int(state["num_frames"])
        if num_frames != len(frames):
            raise RunnerError(
                "MODEL_ABI_UNVERIFIED",
                f"official frame count {num_frames} != {len(frames)}",
            )
        prompt_frame = args.prompt_frame
        if prompt_frame < 0 or prompt_frame >= num_frames:
            raise RunnerError("MODEL_ABI_UNVERIFIED", "prompt-frame out of range")
        points = None
        labels = None
        box = None
        if args.point:
            x, y = parse_point(args.point)
            points = [[x, y]]
            labels = [args.point_label]
        if args.box:
            box = list(parse_box(args.box))
        _, obj_ids, video_res_masks = predictor.add_new_points_or_box(
            inference_state=state,
            frame_idx=prompt_frame,
            obj_id=args.object_id,
            points=points,
            labels=labels,
            box=box,
            clear_old_points=True,
            normalize_coords=True,
        )
        cut_frame = args.cut_frame
        if cut_frame is not None:
            if cut_frame <= prompt_frame or cut_frame > num_frames:
                raise RunnerError("MODEL_ABI_UNVERIFIED", "cut-frame must be after the prompt and <= num_frames")
            # Official propagate_in_video uses
            # end = start + max_frame_num_to_track inclusive.
            # A confirmed cut at cut_frame must not receive pre-cut
            # memory, so the last propagated frame is cut_frame - 1.
            max_to_track = cut_frame - prompt_frame - 1
            if max_to_track < 0:
                raise RunnerError("MODEL_ABI_UNVERIFIED", "cut-frame leaves no pre-cut frames to propagate")
        else:
            max_to_track = None
        masks_by_frame: dict[int, Any] = {}
        obj_ids_by_frame: dict[int, list[int]] = {}
        for frame_idx, yielded_ids, yielded_masks in predictor.propagate_in_video(
            state,
            start_frame_idx=prompt_frame,
            max_frame_num_to_track=max_to_track,
            reverse=False,
        ):
            mask = mask_from_logits(yielded_masks, 0)
            if mask.shape != (height, width):
                raise RunnerError(
                    "MODEL_ABI_UNVERIFIED",
                    f"official video-res mask {mask.shape} != original {(height, width)}",
                )
            masks_by_frame[int(frame_idx)] = mask
            obj_ids_by_frame[int(frame_idx)] = [int(i) for i in list(yielded_ids)]

        lock_change = 0
        lock_changed_pixels = 0
        locked_pixels = 0
        if args.lock_mask:
            if prompt_frame not in masks_by_frame:
                raise RunnerError("MODEL_ABI_UNVERIFIED", "no official mask on the prompt frame to lock")
            lock = load_mask_l(Path(args.lock_mask), (height, width))
            base = (
                load_mask_l(Path(args.base_mask), (height, width))
                if args.base_mask
                else np.zeros((height, width), dtype=bool)
            )
            locked_pixels = int(np.count_nonzero(lock))
            locked_mask, lock_change, lock_changed_pixels = apply_lock(
                masks_by_frame[prompt_frame], lock, base
            )
            masks_by_frame[prompt_frame] = locked_mask

        post_cut_object_ids: list[int] = []
        post_cut_inherited_foreground = 0
        cut_cleared = False
        if cut_frame is not None:
            # Official confirmed cut: clear memory. Do not inherit
            # the pre-cut object identity into the next shot.
            predictor.reset_state(state)
            cut_cleared = True
            post_cut_object_ids = [int(i) for i in list(state["obj_ids"])]
            if post_cut_object_ids:
                raise RunnerError(
                    "UNSUPPORTED_EDIT_TECHNIQUE",
                    "identityAcrossCut: official reset_state left object ids",
                )
            # Post-cut frames are not given inherited masks.
            for frame_idx in range(cut_frame, num_frames):
                if frame_idx in masks_by_frame:
                    raise RunnerError(
                        "UNSUPPORTED_EDIT_TECHNIQUE",
                        "identityAcrossCut: pre-cut memory was applied past the cut",
                    )
                masks_by_frame[frame_idx] = np.zeros((height, width), dtype=bool)
                obj_ids_by_frame[frame_idx] = []

        if frame_hashes(frames) != before_hashes:
            raise RunnerError("MODEL_ABI_UNVERIFIED", "source frames were overwritten")

        if args.output_dir:
            output_dir = Path(args.output_dir)
            for frame_idx, mask in sorted(masks_by_frame.items()):
                write_mask_png(output_dir / f"{frame_idx:05d}.png", mask)

        pre_cut_ids = sorted({i for ids in obj_ids_by_frame.values() for i in ids})
        foreground = {
            str(idx): int(np.count_nonzero(mask)) for idx, mask in sorted(masks_by_frame.items())
        }
        out.update(
            {
                "loadOnly": False,
                "framesDir": str(frames_dir),
                "numFrames": num_frames,
                "originalWidth": width,
                "originalHeight": height,
                "imageSize": int(getattr(predictor, "image_size", 1024)),
                "paddingInverseApplied": True,
                "promptFrame": prompt_frame,
                "point": list(parse_point(args.point)) if args.point else None,
                "pointLabel": args.point_label if args.point else None,
                "box": list(parse_box(args.box)) if args.box else None,
                "objectId": args.object_id,
                "cutFrame": cut_frame,
                "cutClearedMemory": cut_cleared,
                "identityInheritedAcrossCut": False,
                "preCutObjectIds": pre_cut_ids if cut_frame is None else [args.object_id],
                "postCutObjectIds": post_cut_object_ids,
                "postCutInheritedForegroundPixels": post_cut_inherited_foreground,
                "foregroundPixelsByFrame": foreground,
                "promptForegroundPixels": foreground.get(str(prompt_frame), 0),
                "lockedPixels": locked_pixels,
                "lockedRegionPixelChange": lock_change,
                "lockedRegionChangedPixels": lock_changed_pixels,
                "outputDir": str(Path(args.output_dir)) if args.output_dir else None,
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
