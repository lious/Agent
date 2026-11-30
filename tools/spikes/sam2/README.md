# Official Linux SAM 2.1 Hiera Tiny run path (Increment 4.59)

Loads the already-installed official `sam2.1-hiera-tiny@1.0.0`
checkpoint through official facebookresearch/sam2
`2b90b9f5ceec907a1c18123530e92e794ad901a4` on CPU. The delivered
official path is `build_sam2_video_predictor` +
`add_new_points_or_box` + `propagate_in_video`. Official
`_load_checkpoint` uses `torch.load(..., map_location="cpu",
weights_only=True)`. A confirmed cut clears memory with official
`reset_state` and does not inherit identity across the cut.

This is SAM 2.1 (`configs/sam2.1/sam2.1_hiera_t.yaml`), not SAM 2.0
`sam2_hiera_tiny.pt` (072824), and not SAM 3. Official CUDA kernels
are not built (`SAM2_BUILD_CUDA=0`). This is not an ONNX/CoreML
conversion.

```sh
tools/spikes/sam2/setup_runtime.sh

/workspace/toolchains/sam2-runtime/bin/studio-sam21-run \
  --frames-dir /path/to/jpeg-frames \
  --point 88,128 \
  --cut-frame 4 \
  --lock-mask /path/to/lock.png \
  --output-json /tmp/sam21.json \
  --output-dir /tmp/sam21-masks

python tools/spikes/sam2/run_probe.py \
  --profile SMALL-AI-linux-cloud \
  --report /tmp/V-012.json
```

`--report` writes only the given path and does not also write in-tree
evidence. Missing pack is `MODEL_NOT_INSTALLED`. Missing runner is
`MODEL_ABI_UNVERIFIED`. Manual / pack-free cut-clears-memory stays
available when the model is missing. This Linux path does not prove
mobile CoreML delivery and does not invent V-012 medians.
