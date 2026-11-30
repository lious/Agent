# Reviews — s10 birefnet-general Linux runtime (Increment 4.61)

Timezone: Asia/Shanghai (UTC+8).

Official ZhengPeng7/BiRefNet source `847fd9c325820b8b1649306d9f5afe0daf937f39`
loads the already-installed official general `model.safetensors`
(sha256 `9ab37426bf4de0567af6b5d21b16151357149139362e6e8992021b8ce356a154`,
444473596 bytes) with a strict state-dict match (0 missing / 0
unexpected). The official weight was not re-downloaded. Official
load uses `safetensors.torch.load_file` and official
`check_state_dict`; `trust_remote_code` and
`from_pretrained` were not used. Official FP16 weights were moved to
CPU float32 because this host has no CUDA.

Official inference followed official `inference.py`: 1024x1024
ImageNet-normalized resize, official sigmoid probability, official
bilinear interpolate back to the original size. A constructed 256x256
fixture and a constructed 320x200 non-square fixture both returned to
their original sizes. Official `refine_foreground` was not used.

Objective V-011 clauses measured on constructed fixtures: locked-
region pixel change=0 (2304 locked pixels), processing network
requests=0. A constructed-fixture IoU on a synthetic red ellipse is a
technical smoke test only and is not a visible-object mask IoU median
and is not official gold. The fill-review median was not invented.
V-011 stays blocked. I-043 stays partial. Frozen I-043 suites were
not rewritten. Product wiring for `proposeSmartMask` / `proposeMatting`
was not opened.

A binary mask is not matting; matting is not background fill. LaMa
was not pinned. Earlier official packs were kept.
