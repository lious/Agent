# s10 — Official lama-big@1.0.0 pack pin (v1)

Increment 4.62 officializes the already-planned s8o / s6b / s10
Studio pack id `lama-big@1.0.0` by pinning and installing the official
advimman/lama "best model" (Places2, Places Challenge) download
`big-lama.zip` named by official README after official Yandex disk
links went bad. This is pin-and-install only through the shared
`studio_model_install` module. It is not a LaMa Linux runtime, not an
ONNX or CoreML conversion, not I-045, and not a product-wiring
rewrite.

## Official pin

- pack id: `lama-big@1.0.0`
- URL:
  `https://huggingface.co/smartywu/big-lama/resolve/05cb2be7f8dbe6ca7c6e78f4fc827a4b2baaa4a9/big-lama.zip`
- filename: `big-lama.zip`
- sizeBytes: 381428720
- digestSha256:
  `f1b358ca24093b93a106183b98a3dea6e8ed09f3b43ea7251eb2c81e7b4575f6`
- payloadKind: `zip`
- verifyKind: `upstreamDigest`
- sourceRevision: official advimman/lama main
  `786f5936b27fb3dacd2b1ad799e4de968ea697e7` (still names this
  download); official README first named the HF URL at
  `d4239d84c0e1040aabf7a95e3dc85cf728dfc9f4`; official zip artifact
  revision `05cb2be7f8dbe6ca7c6e78f4fc827a4b2baaa4a9`
- file count: 1 official download (the zip)
- pack root: `/workspace/studio-model-packs` (outside the git work
  tree)

s8o names the training checkpoint as `big-lama/last.ckpt`. Official
unzip of this published zip yields:

- `big-lama/config.yaml` (3947 bytes, sha256
  `4fdeed49926e13b101c4dd9e193acec9e58677dfdb4ba49dd6a3a8927964e2a7`)
- `big-lama/models/best.ckpt` (410046389 bytes, sha256
  `fccb7adffd53ec0974ee5503c3731c2c2f1e7e07856fd9228cdcc0b46fd5d423`)

This pin does not rename `best.ckpt` to `last.ckpt`. Production
verify is the official zip digest. Install does not unpickle the
inner checkpoint.

LaMa is the already-planned ROI fill path, not matting and not
MobileSAM intelligent point/box. A binary mask is not matting;
matting is not background fill. Alpha-only does not call inpaint.

## License evidence

Official project LICENSE is Apache-2.0, recorded from official GitHub
main `786f5936b27fb3dacd2b1ad799e4de968ea697e7`, termsSha256
`4ceeeac5a802e86c413c22b16cce8e9a22027b0250c97e6f8ac97c14cf0542c0`.
Official README does not separately clarify checkpoint license scope.
Commercial-grant evidence stays unknown / missing with
`allow_with_warning`. No Studio signature is forged. The pack is not
marked already licensed or granted.

## Acceptance that stays unmet

V-011 official remainingAcceptance stays exactly:

可见对象mask IoU中位目标≥0.85；人工锁区像素变化=0；填充审片中位≥3.5/5；所有处理网络调用=0。

This increment does not invent an IoU median or a fill-review median.
V-011 stays blocked. I-043 stays partial. I-043 remainingAcceptance
is historically non-empty and is left unchanged. A missing pack
remains `MODEL_NOT_INSTALLED`. A missing local model must not be
auto-promoted to a paid cloud job. Manual brush and alpha-only stay
available when the model is missing
(`MODEL_MISSING_BLOCKS_MANUAL_EDIT` remains forbidden).

## Out of scope

Do not start a LaMa Linux runtime, CoreML/ONNX conversion, I-045, or
product-wiring rewrite in this increment. Do not invent
`rnnoise@1.0.0`, a SCUNet Studio pack id, or a CosyVoice3 /
OpenVoiceV2 pack id. Do not claim I-043, V-011, or I-045 passed. Do
not start typography, XD v1.8, schema v10, or I-004 attach.
`user_version` stays 9. Weights must never be committed.
