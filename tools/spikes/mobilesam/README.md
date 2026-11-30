# Official Linux MobileSAM vit_t run path (Increment 4.57)

Loads the already-installed official `mobilesam-vit-t@1.0.0`
checkpoint through official ChaoningZhang/MobileSAM
`f706ad9c4eb7f219c00d9050e46328518ffb65d2` on CPU. The complete
official path is TinyViT image encoder + prompt encoder + mask
decoder, then official `postprocess_masks` padding inverse mapping
back to the original size. Official `torch.load` uses
`weights_only=True` and `map_location=cpu`.

The official `scripts/export_onnx_model.py` exports only the prompt
encoder + mask decoder and takes `image_embeddings` as input. This
path does not treat the image encoder as already exported and does
not use that incomplete ONNX graph as the delivered run path.

```sh
tools/spikes/mobilesam/setup_runtime.sh

/workspace/toolchains/mobilesam-runtime/bin/studio-mobilesam-run \
  --image /path/to/image.png \
  --point 128,128 \
  --lock-mask /path/to/lock.png \
  --output-json /tmp/msam.json \
  --output-mask /tmp/msam.png

python tools/spikes/mobilesam/run_probe.py \
  --profile SMALL-AI-linux-cloud \
  --report /tmp/V-011.json
```

`--report` writes only the given path and does not also write in-tree
evidence. Missing pack is `MODEL_NOT_INSTALLED`. Missing runner is
`MODEL_ABI_UNVERIFIED`. A binary mask is not matting. This Linux path
does not prove mobile CoreML delivery. README GPU/Mac timings are not
extrapolated to mobile.
