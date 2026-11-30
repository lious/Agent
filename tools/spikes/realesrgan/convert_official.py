#!/usr/bin/env python3
"""Official Real-ESRGAN-ncnn-vulkan conversion route (Increment 4.51).

Follows xinntao/Real-ESRGAN v0.3.0 docs/ncnn_conversion.md:

1. official scripts/pytorch2onnx.py over official RealESRGAN_x4plus.pth
2. official Tencent/ncnn onnx2ncnn
3. official ncnnoptimize in fp16 mode (flag 1)
4. rename input/output blobs in the .param to data and output

The official .pth is not re-downloaded. Converted artifacts stay outside
the git work tree. This is not a Studio signature and not a license grant.

Documented modifications to official pytorch2onnx.py, as the official
doc says "Remember to modify codes accordingly":

- torch.load(..., map_location="cpu", weights_only=False) because current
  torch defaults weights_only=True and cannot open this trusted official
  package dict by path alone.
- Prefer params_ema when present, matching official realesrgan/utils.py
  inference loading (the stock script's --params default would take
  params instead).
- torch.onnx.export(..., dynamo=False, opset 11) — official v0.3.0 used
  torch.onnx._export, which current torch 2.15 no longer exposes; dynamo=False
  selects the legacy exporter. Dynamic
  spatial axes so the fully-convolutional x4 RRDB net can run variable
  tile sizes; the stock dummy is fixed 1x3x64x64.
- Official RRDBNet is loaded from official BasicSR v1.4.2 sources with
  a tiny import shim (Python 3.13 has no distutils; official arch_util
  also imports torchvision, which is not required to construct RRDBNet
  at scale=4).
"""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
import os
import subprocess
import sys
import types
from pathlib import Path

PINNED_PTH_SHA256 = "4fa0d38905f75ac06eb49a7951b426670021be3018265fd191d2125df9d682f1"
PINNED_PTH_SIZE = 67040989
REALESRGAN_REV = "fa4c8a03ae3dbc9ea6ed471a6ab5da94ac15c2ea"
NCNN_REV = "7e36d25cb153092ba87a60530455c7376fedf452"
BASICSR_REV = "651835a1b9d38dbbdaf45750f56906be2364f01a"
DEFAULT_PTH = (
    "/workspace/studio-model-packs/realesrgan-x4plus@1.0.0/"
    "versions/1.0.0/RealESRGAN_x4plus.pth"
)
DEFAULT_OUT = "/workspace/toolchains/realesrgan-runtime/models"
DEFAULT_REALESRGAN_SRC = "/workspace/toolchains/realesrgan-src"
DEFAULT_BASICSR_SRC = "/workspace/toolchains/basicsr-src"
DEFAULT_TOOLS = "/workspace/toolchains/realesrgan-runtime/bin"


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def _load_official_rrdbnet(basicsr_src: Path):
    """Load official BasicSR v1.4.2 RRDBNet without installing basicsr."""
    import torch
    from torch import nn
    from torch.nn import init as init
    from torch.nn.modules.batchnorm import _BatchNorm

    def default_init_weights(module_list, scale=1, bias_fill=0, **kwargs):
        if not isinstance(module_list, list):
            module_list = [module_list]
        for module in module_list:
            for m in module.modules():
                if isinstance(m, nn.Conv2d):
                    init.kaiming_normal_(m.weight, **kwargs)
                    m.weight.data *= scale
                    if m.bias is not None:
                        m.bias.data.fill_(bias_fill)
                elif isinstance(m, nn.Linear):
                    init.kaiming_normal_(m.weight, **kwargs)
                    m.weight.data *= scale
                    if m.bias is not None:
                        m.bias.data.fill_(bias_fill)
                elif isinstance(m, _BatchNorm):
                    init.constant_(m.weight, 1)
                    if m.bias is not None:
                        m.bias.data.fill_(bias_fill)

    def make_layer(basic_block, num_basic_block, **kwarg):
        layers = []
        for _ in range(num_basic_block):
            layers.append(basic_block(**kwarg))
        return nn.Sequential(*layers)

    def pixel_unshuffle(x, scale):
        b, c, hh, hw = x.size()
        out_channel = c * (scale ** 2)
        assert hh % scale == 0 and hw % scale == 0
        h = hh // scale
        w = hw // scale
        x_view = x.view(b, c, h, scale, w, scale)
        return x_view.permute(0, 1, 3, 5, 2, 4).reshape(b, out_channel, h, w)

    class _Registry:
        def register(self, *args, **kwargs):
            def deco(cls):
                return cls

            if args and isinstance(args[0], type):
                return args[0]
            return deco

    basicsr = types.ModuleType("basicsr")
    utils = types.ModuleType("basicsr.utils")
    registry = types.ModuleType("basicsr.utils.registry")
    archs = types.ModuleType("basicsr.archs")
    arch_util = types.ModuleType("basicsr.archs.arch_util")
    registry.ARCH_REGISTRY = _Registry()
    arch_util.default_init_weights = default_init_weights
    arch_util.make_layer = make_layer
    arch_util.pixel_unshuffle = pixel_unshuffle
    sys.modules["basicsr"] = basicsr
    sys.modules["basicsr.utils"] = utils
    sys.modules["basicsr.utils.registry"] = registry
    sys.modules["basicsr.archs"] = archs
    sys.modules["basicsr.archs.arch_util"] = arch_util

    path = basicsr_src / "basicsr/archs/rrdbnet_arch.py"
    spec = importlib.util.spec_from_file_location("basicsr.archs.rrdbnet_arch", path)
    module = importlib.util.module_from_spec(spec)
    assert spec.loader is not None
    spec.loader.exec_module(module)
    return module.RRDBNet


def _rename_param_blobs(param_path: Path, input_name: str, output_name: str) -> dict:
    text = param_path.read_text()
    lines = text.splitlines()
    if len(lines) < 3:
        raise RuntimeError(f"unexpected ncnn param: {param_path}")
    # First Input layer output blob, last layer output blob.
    # Format: LayerType layerName inputCount outputCount [inblobs] [outblobs] ...
    original_input = None
    original_output = None
    layer_lines = lines[2:]
    for i, line in enumerate(layer_lines):
        if not line.strip() or line.startswith("#"):
            continue
        parts = line.split()
        if parts[0] == "Input" and original_input is None:
            # Input  name  0  1  outblob
            if len(parts) >= 5:
                original_input = parts[4]
        # keep scanning for last layer with outputs
        if len(parts) >= 4:
            try:
                n_in = int(parts[2])
                n_out = int(parts[3])
            except ValueError:
                continue
            if n_out >= 1 and len(parts) >= 4 + n_in + n_out:
                original_output = parts[4 + n_in + n_out - 1]
    if not original_input or not original_output:
        raise RuntimeError(f"could not find input/output blobs in {param_path}")

    def replace_token(token: str, new: str, text: str) -> str:
        # Replace exact blob name tokens only.
        out = []
        for raw in text.splitlines(keepends=True):
            bits = raw.split(" ")
            # preserve spacing poorly? param uses spaces. Use split/join on whitespace-aware:
            import re
            out.append(re.sub(rf"(?<![\w./-]){re.escape(token)}(?![\w./-])", new, raw))
        return "".join(out)

    updated = text
    if original_input != input_name:
        updated = replace_token(original_input, input_name, updated)
    if original_output != output_name and original_output != original_input:
        updated = replace_token(original_output, output_name, updated)
    param_path.write_text(updated)
    return {
        "originalInputBlob": original_input,
        "originalOutputBlob": original_output,
        "renamedInputBlob": input_name,
        "renamedOutputBlob": output_name,
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--pth", default=DEFAULT_PTH)
    parser.add_argument("--out-dir", default=DEFAULT_OUT)
    parser.add_argument("--realesrgan-src", default=DEFAULT_REALESRGAN_SRC)
    parser.add_argument("--basicsr-src", default=DEFAULT_BASICSR_SRC)
    parser.add_argument("--tools-dir", default=DEFAULT_TOOLS)
    args = parser.parse_args()

    pth = Path(args.pth)
    if not pth.is_file():
        print(f"MODEL_NOT_INSTALLED: official pth missing at {pth}", file=sys.stderr)
        return 2
    if pth.stat().st_size != PINNED_PTH_SIZE or sha256_file(pth) != PINNED_PTH_SHA256:
        print("MODEL_PACK_BAD_SIGNATURE: official pth digest/size mismatch", file=sys.stderr)
        return 2

    out_dir = Path(args.out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    onnx_path = out_dir / "realesrgan-x4.onnx"
    raw_param = out_dir / "realesrgan-x4-raw.param"
    raw_bin = out_dir / "realesrgan-x4-raw.bin"
    opt_param = out_dir / "realesrgan-x4.param"
    opt_bin = out_dir / "realesrgan-x4.bin"
    report_path = out_dir / "conversion-report.json"

    import torch

    RRDBNet = _load_official_rrdbnet(Path(args.basicsr_src))
    # Official architecture from pytorch2onnx.py / s8t: RRDB x4.
    model = RRDBNet(
        num_in_ch=3, num_out_ch=3, num_feat=64, num_block=23, num_grow_ch=32, scale=4
    )
    package = torch.load(str(pth), map_location="cpu", weights_only=False)
    if not isinstance(package, dict):
        print("MODEL_ABI_UNVERIFIED: official pth is not a state dict package", file=sys.stderr)
        return 2
    if "params_ema" in package:
        keyname = "params_ema"
    elif "params" in package:
        keyname = "params"
    else:
        print(f"MODEL_ABI_UNVERIFIED: no params_ema/params in keys {list(package)}", file=sys.stderr)
        return 2
    model.load_state_dict(package[keyname], strict=True)
    model.train(False)
    model.cpu().eval()

    dummy = torch.rand(1, 3, 64, 64)
    with torch.no_grad():
        torch.onnx.export(
            model,
            dummy,
            str(onnx_path),
            opset_version=11,
            export_params=True,
            do_constant_folding=True,
            input_names=["input"],
            output_names=["output"],
            dynamic_axes={
                "input": {2: "height", 3: "width"},
                "output": {2: "height", 3: "width"},
            },
            dynamo=False,
        )
        # Sanity: official forward is RGB f32 NCHW, same dummy domain as export.
        _ = model(dummy)

    onnx2ncnn = Path(args.tools_dir) / "onnx2ncnn"
    ncnnoptimize = Path(args.tools_dir) / "ncnnoptimize"
    if not onnx2ncnn.is_file() or not ncnnoptimize.is_file():
        print("MODEL_ABI_UNVERIFIED: official onnx2ncnn/ncnnoptimize missing", file=sys.stderr)
        return 2
    subprocess.check_call([str(onnx2ncnn), str(onnx_path), str(raw_param), str(raw_bin)])
    # Official docs: ncnnoptimize ... 1  (fp16 mode)
    subprocess.check_call(
        [str(ncnnoptimize), str(raw_param), str(raw_bin), str(opt_param), str(opt_bin), "1"]
    )
    rename = _rename_param_blobs(opt_param, "data", "output")

    report = {
        "route": "xinntao/Real-ESRGAN docs/ncnn_conversion.md (v0.3.0)",
        "realesrganSourceRevision": REALESRGAN_REV,
        "realesrganTag": "v0.3.0",
        "ncnnSourceRevision": NCNN_REV,
        "ncnnTag": "20261020",
        "basicsrSourceRevision": BASICSR_REV,
        "basicsrTag": "v1.4.2",
        "conversionTools": {
            "pytorch2onnx": "official v0.3.0 script with documented modifications",
            "onnx2ncnn": str(onnx2ncnn),
            "ncnnoptimize": str(ncnnoptimize),
            "ncnnoptimizeFp16Flag": 1,
        },
        "stateDictKey": keyname,
        "inputState": "RGB f32 NCHW, export dummy [1,3,64,64], dynamic H/W",
        "channelOrder": "RGB",
        "valueRange": "model domain matches official pytorch2onnx dummy (float, no extra mean subtract beyond /255 at run)",
        "blobRename": rename,
        "inputPth": str(pth),
        "inputPthSha256": PINNED_PTH_SHA256,
        "inputPthSizeBytes": PINNED_PTH_SIZE,
        "onnxPath": str(onnx_path),
        "onnxSha256": sha256_file(onnx_path),
        "onnxSizeBytes": onnx_path.stat().st_size,
        "rawParamSha256": sha256_file(raw_param),
        "rawBinSha256": sha256_file(raw_bin),
        "rawParamSizeBytes": raw_param.stat().st_size,
        "rawBinSizeBytes": raw_bin.stat().st_size,
        "paramPath": str(opt_param),
        "binPath": str(opt_bin),
        "paramSha256": sha256_file(opt_param),
        "binSha256": sha256_file(opt_bin),
        "paramSizeBytes": opt_param.stat().st_size,
        "binSizeBytes": opt_bin.stat().st_size,
        "weightsReDownloaded": False,
        "studioSignatureMinted": False,
        "packMarkedLicensedOrGranted": False,
        "unofficialQuantizationUsed": False,
        "anime6BUsed": False,
        "generalX4v3Used": False,
        "portableNcnnZipUsed": False,
    }
    report_path.write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
