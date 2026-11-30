#!/usr/bin/env python3
"""Official Linux RealESRGAN_x4plus run path (Increment 4.51).

Loads the already-installed official realesrgan-x4plus@1.0.0 .pth only
to verify the pinned upstream digest (it does not re-download and does
not unpickle for inference). Inference uses official Tencent ncnn on
CPU against the official Real-ESRGAN-ncnn-vulkan conversion artifacts
kept outside the git work tree.

This host has no Vulkan ICD and no /dev/dri; a Vulkan pass is not
invented. The official Real-ESRGAN-ncnn-vulkan executable is
Vulkan-only and is not used here. ncnn direct Metal zero-copy is not
claimed. Video frame-by-frame is not claimed flicker-free. Scale 4 is
not claimed as new real detail. The original file is never overwritten.
A missing pack is MODEL_NOT_INSTALLED; a missing runner is
MODEL_ABI_UNVERIFIED. A missing local model is not auto-promoted to a
paid cloud job.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

PINNED_PTH_SHA256 = "4fa0d38905f75ac06eb49a7951b426670021be3018265fd191d2125df9d682f1"
PINNED_PTH_SIZE = 67040989
NCNN_REV = "7e36d25cb153092ba87a60530455c7376fedf452"
REALESRGAN_REV = "fa4c8a03ae3dbc9ea6ed471a6ab5da94ac15c2ea"
DEFAULT_PTH = (
    "/workspace/studio-model-packs/realesrgan-x4plus@1.0.0/"
    "versions/1.0.0/RealESRGAN_x4plus.pth"
)
DEFAULT_PARAM = "/workspace/toolchains/realesrgan-runtime/models/realesrgan-x4.param"
DEFAULT_BIN = "/workspace/toolchains/realesrgan-runtime/models/realesrgan-x4.bin"
DEFAULT_INFER = "/workspace/toolchains/realesrgan-runtime/bin/studio-realesrgan-infer"
DEFAULT_CONVERSION = (
    "/workspace/toolchains/realesrgan-runtime/models/conversion-report.json"
)
# Official conversion output digests, filled from conversion-report after
# a successful official conversion on this host. The runner verifies them.
PINNED_PARAM_SHA256 = "8ce663a626384752718afcdab0f4f1392a34b0dafa4072160eeed51196c705c3"
PINNED_BIN_SHA256 = "3fd05236a1df65c032f0284eefbd893b178c1a258ea367d9fb9dfc29e4a4d631"
PINNED_PARAM_SIZE = 238845
PINNED_BIN_SIZE = 33424520


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def emit(path: Path | None, payload: dict, code: int) -> int:
    text = json.dumps(payload, indent=2) + "\n"
    if path is not None:
        path.write_text(text)
    else:
        sys.stdout.write(text)
    return code


def to_ppm(src: Path, dest: Path) -> None:
    if src.suffix.lower() == ".ppm":
        shutil.copyfile(src, dest)
        return
    ffmpeg = shutil.which("ffmpeg")
    if not ffmpeg:
        raise RuntimeError("ffmpeg missing; cannot decode non-PPM input")
    subprocess.check_call(
        [ffmpeg, "-y", "-i", str(src), "-pix_fmt", "rgb24", str(dest)],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def from_ppm(src: Path, dest: Path) -> None:
    if dest.suffix.lower() == ".ppm":
        shutil.copyfile(src, dest)
        return
    ffmpeg = shutil.which("ffmpeg")
    if not ffmpeg:
        raise RuntimeError("ffmpeg missing; cannot encode non-PPM output")
    subprocess.check_call(
        [ffmpeg, "-y", "-i", str(src), str(dest)],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--checkpoint", default=DEFAULT_PTH)
    parser.add_argument("--expect-sha256", default=PINNED_PTH_SHA256)
    parser.add_argument("--param", default=DEFAULT_PARAM)
    parser.add_argument("--bin", default=DEFAULT_BIN)
    parser.add_argument("--infer-bin", default=os.environ.get("STUDIO_REALESRGAN_INFER", DEFAULT_INFER))
    parser.add_argument("--conversion-report", default=DEFAULT_CONVERSION)
    parser.add_argument("--input")
    parser.add_argument("--output")
    parser.add_argument("--output-json")
    parser.add_argument("--core-tile", type=int, default=256)
    parser.add_argument("--halo", type=int, default=96)
    parser.add_argument("--full-image", action="store_true")
    parser.add_argument("--load-only", action="store_true")
    args = parser.parse_args()

    out_json = Path(args.output_json) if args.output_json else None

    def fail(code: str, message: str, extra: dict | None = None) -> int:
        payload = {
            "code": code,
            "message": message,
            "backend": "cpu",
            "vulkanAvailable": False,
            "vulkanPassInvented": False,
            "ncnnDirectMetalZeroCopyClaimed": False,
            "videoFlickerFreeClaimed": False,
            "magnificationIsNewRealDetail": False,
            "generatedDetailIsFact": False,
            "originalOverwritten": False,
            "cloudJobStarted": False,
        }
        if extra:
            payload.update(extra)
        print(f"{code}: {message}", file=sys.stderr)
        return emit(out_json, payload, 2)

    ckpt = Path(args.checkpoint)
    if not ckpt.is_file():
        return fail("MODEL_NOT_INSTALLED", f"official pack missing at {ckpt}")
    if ckpt.stat().st_size != PINNED_PTH_SIZE or sha256_file(ckpt) != args.expect_sha256:
        return fail("MODEL_PACK_BAD_SIGNATURE", "official pth digest/size mismatch")

    param = Path(args.param)
    bin_path = Path(args.bin)
    infer = Path(args.infer_bin)
    if not param.is_file() or not bin_path.is_file() or not infer.is_file():
        return fail("MODEL_ABI_UNVERIFIED", "official ncnn conversion artifacts or infer binary missing")
    if param.stat().st_size != PINNED_PARAM_SIZE or sha256_file(param) != PINNED_PARAM_SHA256:
        return fail("MODEL_PACK_BAD_SIGNATURE", "converted ncnn param digest/size mismatch")
    if bin_path.stat().st_size != PINNED_BIN_SIZE or sha256_file(bin_path) != PINNED_BIN_SHA256:
        return fail("MODEL_PACK_BAD_SIGNATURE", "converted ncnn bin digest/size mismatch")

    cmd = [
        str(infer),
        "--param",
        str(param),
        "--bin",
        str(bin_path),
        "--core-tile",
        str(args.core_tile),
        "--halo",
        str(args.halo),
        "--backend",
        "cpu",
    ]
    if args.load_only:
        tmp_json = out_json
        if tmp_json is None:
            tmp_json = Path(tempfile.mkstemp(suffix=".json")[1])
        cmd += ["--load-only", "--output-json", str(tmp_json)]
        completed = subprocess.run(cmd, capture_output=True, text=True)
        if completed.returncode != 0:
            return fail(
                "MODEL_ABI_UNVERIFIED",
                f"infer load-only exit {completed.returncode}: {completed.stderr.strip()}",
            )
        payload = json.loads(tmp_json.read_text())
        payload["checkpointPath"] = str(ckpt)
        payload["checkpointSha256"] = args.expect_sha256
        payload["conversionInputPthSha256"] = PINNED_PTH_SHA256
        payload["conversionParamSha256"] = PINNED_PARAM_SHA256
        payload["conversionBinSha256"] = PINNED_BIN_SHA256
        payload["ncnnSourceRevision"] = NCNN_REV
        payload["realesrganSourceRevision"] = REALESRGAN_REV
        payload["officialConversionRoute"] = "docs/ncnn_conversion.md"
        return emit(out_json, payload, 0)

    if not args.input or not args.output:
        return fail("MODEL_ABI_UNVERIFIED", "input and output paths required")
    src = Path(args.input)
    dest = Path(args.output)
    if not src.is_file():
        return fail("MODEL_ABI_UNVERIFIED", f"input missing: {src}")
    if src.resolve() == dest.resolve():
        return fail("UNSUPPORTED_EDIT_TECHNIQUE", "overwriteOriginal")

    original = src.read_bytes()
    with tempfile.TemporaryDirectory(prefix="studio-realesrgan-") as tmp:
        tmpdir = Path(tmp)
        in_ppm = tmpdir / "in.ppm"
        out_ppm = tmpdir / "out.ppm"
        run_json = tmpdir / "run.json"
        try:
            to_ppm(src, in_ppm)
        except Exception as exc:
            return fail("MODEL_ABI_UNVERIFIED", f"decode failed: {exc}")
        if dest.suffix.lower() == ".ppm":
            # still write to a temp first, then copy, so a failure cannot
            # truncate an existing dest that happens to be the source
            # (already rejected) or leave a partial dest.
            pass
        cmd += [
            "--input-ppm",
            str(in_ppm),
            "--output-ppm",
            str(out_ppm),
            "--output-json",
            str(run_json),
        ]
        if args.full_image:
            cmd.append("--full-image")
        completed = subprocess.run(cmd, capture_output=True, text=True)
        if src.read_bytes() != original:
            return fail("UNSUPPORTED_EDIT_TECHNIQUE", "overwriteOriginal")
        if completed.returncode != 0 or not run_json.is_file() or not out_ppm.is_file():
            code = "MODEL_ABI_UNVERIFIED"
            message = completed.stderr.strip() or f"infer exit {completed.returncode}"
            if run_json.is_file():
                try:
                    failed = json.loads(run_json.read_text())
                    if failed.get("code") and failed["code"] != "OK":
                        code = failed["code"]
                        message = failed.get("message", message)
                except json.JSONDecodeError:
                    pass
            return fail(code, message)
        try:
            from_ppm(out_ppm, dest)
        except Exception as exc:
            return fail("MODEL_ABI_UNVERIFIED", f"encode failed: {exc}")
        payload = json.loads(run_json.read_text())
        payload["checkpointPath"] = str(ckpt)
        payload["checkpointSha256"] = args.expect_sha256
        payload["conversionInputPthSha256"] = PINNED_PTH_SHA256
        payload["conversionParamSha256"] = PINNED_PARAM_SHA256
        payload["conversionBinSha256"] = PINNED_BIN_SHA256
        payload["ncnnSourceRevision"] = NCNN_REV
        payload["realesrganSourceRevision"] = REALESRGAN_REV
        payload["officialConversionRoute"] = "docs/ncnn_conversion.md"
        payload["outputPath"] = str(dest)
        if src.read_bytes() != original or payload.get("originalOverwritten"):
            return fail("UNSUPPORTED_EDIT_TECHNIQUE", "overwriteOriginal")
        return emit(out_json, payload, 0)


if __name__ == "__main__":
    raise SystemExit(main())
