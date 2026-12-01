# s10-lama-big-linux-runtime-v1

Increment 4.63 official Linux CPU run path for the already-installed
`lama-big@1.0.0` pack (ADR 0346). This is pin-and-run, not a new
pack id, not I-045, and not a V-011 pass.

## Official source and pack

- Official repository: https://github.com/advimman/lama
- Official source revision: `786f5936b27fb3dacd2b1ad799e4de968ea697e7`
- Official pack: `lama-big@1.0.0` already installed in Increment 4.62
- Official zip:
  `/workspace/studio-model-packs/lama-big@1.0.0/versions/1.0.0/big-lama.zip`
- Official zip sha256:
  `f1b358ca24093b93a106183b98a3dea6e8ed09f3b43ea7251eb2c81e7b4575f6`
  (381428720 bytes)
- Official inner files after digest-verified unzip, not renamed:
  - `big-lama/config.yaml` sha256
    `4fdeed49926e13b101c4dd9e193acec9e58677dfdb4ba49dd6a3a8927964e2a7`
  - `big-lama/models/best.ckpt` sha256
    `fccb7adffd53ec0974ee5503c3731c2c2f1e7e07856fd9228cdcc0b46fd5d423`

## Official inference

- `FFCResNetGenerator` with the bound official big-lama schema
  (`n_blocks=18`, `add_out_act=sigmoid`, FFC ratios 0 / 0.75)
- Official `pad_img_to_modulo(..., 8)` and unpad back to exact input
  H×W, including non-multiple-of-8 rectangles
- RGB [0,1] + binary mask [0,1], `concat_mask=true`
- Official compositing: `mask * predicted + (1 - mask) * image`
- CPU only. `trust_remote_code` is not used.
- Pack YAML is hash-checked with `yaml.safe_load`. OmegaConf
  interpolation is not the production architecture source. Pack YAML
  is not eval'd.
- Official `best.ckpt` is a PyTorch Lightning checkpoint. After
  official digest verify, `torch.load(..., weights_only=False)` is
  required because `weights_only=True` cannot reconstruct Lightning
  `ModelCheckpoint` metadata. Generator `load_state_dict` is strict
  (missing=0, unexpected=0).
- Official `refine_predict` is not this run path.

## Product contracts

- Dart API: `LamaLinuxRuntime` in `packages/studio_image_editor`
- Missing pack: `MODEL_NOT_INSTALLED`
- Missing runner or digest mismatch: `MODEL_ABI_UNVERIFIED`
- Manual brush and alpha-only stay available when the model is
  missing (`MODEL_MISSING_BLOCKS_MANUAL_EDIT` remains forbidden)
- A missing local model is not auto-promoted to a paid cloud job
- Locked-region pixels stay unchanged
- `EraseLayerSession.removeAndFill` / `proposeSmartMask` /
  `proposeMatting` are not rewritten
- LaMa is ROI fill, not matting, not MobileSAM point/box, and not
  I-045 temporal video inpaint. A binary mask is not matting.
  Matting is not background fill. Alpha-only does not call inpaint.

## V-011

Official remainingAcceptance stays exactly: 「可见对象mask IoU中位目标≥0.85；人工锁区像素变化=0；填充审片中位≥3.5/5；所有处理网络调用=0。」

Objective clauses measured on constructed fixtures are recorded.
The visible-object mask IoU median and fill-review median are not
invented. `v011RemainingAcceptanceMet` stays false. V-011 stays
blocked. I-043 stays partial. I-043 remainingAcceptance is
historically non-empty and is left unchanged.

The probe accepts `--report /external/path.json` and does not also
write in-tree evidence.

## Non-claims

No CUDA, CoreML, or mobile-ready claim. No ONNX/CoreML conversion.
No I-045. No invented medians. No Studio grant. `user_version`
stays 9. `LICENSE.core` is untouched. Weights are not committed.
