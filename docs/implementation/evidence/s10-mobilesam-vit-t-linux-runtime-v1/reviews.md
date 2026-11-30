# Increment 4.57 reviews

## What landed

A real Linux official ChaoningZhang/MobileSAM
`f706ad9c4eb7f219c00d9050e46328518ffb65d2` CPU run path that loads
the already-installed official `mobilesam-vit-t@1.0.0` checkpoint
through `packages/studio_model_install`. The complete official path
is TinyViT image encoder + prompt encoder + mask decoder, then
official `postprocess_masks` padding inverse mapping back to the
original size. Official load uses `torch.load(..., map_location=cpu,
weights_only=True)`. The official ONNX export script is not treated
as already exporting the image encoder and is not the delivered run
path. A missing pack is `MODEL_NOT_INSTALLED`. A missing runner is
`MODEL_ABI_UNVERIFIED`. Manual brush and alpha-only stay available
when the pack is missing. Frozen I-043 suites were not rewritten.

## What was measured

On this Linux cloud host, a constructed 256x256 red-rectangle fixture
with a point prompt and a 48x48 locked corner produced a 256x256
mask. Locked-region pixel change was 0 (2304 locked pixels, 0
changed). Processing network request count was 0. The source image
was not overwritten. A 320x200 non-square fixture was officially
resized/padded to input size (640, 1024) and inverse-mapped back to
(200, 320). A constructed-fixture IoU of 0.9998 on the synthetic
rectangle is a technical smoke test only and is not a visible-object
mask IoU median and not official gold.

## What was not claimed

The visible-object mask IoU median was not invented and was not
measured. The fill-review median was not invented. V-011 remains
blocked. I-043 remains partial. 87-task counts stay 0 complete / 62
partial / 12 planned / 13 blocked. A binary mask is not matting.
Matting is not background fill. README GPU/Mac demo timings were not
extrapolated to mobile. CoreML or mobile delivery was not claimed.
The pack was not re-downloaded, not signed, and not marked licensed
or granted. SAM 2, BiRefNet, and LaMa were not pinned or run.
