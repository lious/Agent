# ADR 0345 — Official lama-big@1.0.0 pack pin and install

## Status

Accepted for Increment 4.62. Owner grant t189u / t190u authorizes
continuing official weight download and advancing one model and one
feature at a time. This increment starts the next already-official
Studio pack after BiRefNet: `lama-big@1.0.0` / I-043 / V-011. It is
pin-and-install only. It does not open a LaMa Linux runtime, does not
run official ONNX or CoreML conversion, does not start I-045, and does
not open `EraseLayerSession.proposeSmartMask` / `proposeMatting`
product wiring. RNNoise has no pack id and one is not invented. A new
SCUNet Studio pack id is not invented. CosyVoice3 / OpenVoiceV2 do not
get a new invented Studio pack id. Official ONNX/CoreML conversion of
the complete MobileSAM encoder+decoder stays deferred. SAM 2 CoreML/
ONNX conversion and official CUDA kernels / fill_holes stay unopened /
unbuilt and are not this slice. Official BiRefNet `refine_foreground`
is not this slice.

## Decision

Officialize and install the already-planned s8o / s6b / s10 pack id
`lama-big@1.0.0` by pinning the official advimman/lama "best model"
(Places2, Places Challenge) download `big-lama.zip` named by official
README:

`curl -LJO https://huggingface.co/smartywu/big-lama/resolve/main/big-lama.zip`

Official Yandex disk links went bad. Official README names this URL
as the best-model download, and names an official Google Drive folder
as the all-models path. This pin uses the official-README-named
best-model zip, not a third-party quantization, not lama-cleaner, and
not CoreMLaMa. The official artifact is a single zip. Production
verify is the pinned official upstream sha256 and size, independently
re-measured after install through the shared
`packages/studio_model_install` module. This is not a Studio
signature and not a Studio production publisher root.

The official pin is:

- URL:
  `https://huggingface.co/smartywu/big-lama/resolve/05cb2be7f8dbe6ca7c6e78f4fc827a4b2baaa4a9/big-lama.zip`
- filename: `big-lama.zip`
- sizeBytes: 381428720
- digestSha256:
  `f1b358ca24093b93a106183b98a3dea6e8ed09f3b43ea7251eb2c81e7b4575f6`
- sourceRevision: official advimman/lama main
  `786f5936b27fb3dacd2b1ad799e4de968ea697e7`, which still names this
  download; official README first named the HF URL at
  `d4239d84c0e1040aabf7a95e3dc85cf728dfc9f4`; official zip artifact
  revision `05cb2be7f8dbe6ca7c6e78f4fc827a4b2baaa4a9`

s8o names the training checkpoint as `big-lama/last.ckpt`. Official
unzip of the published best-model zip yields `big-lama/config.yaml`
and `big-lama/models/best.ckpt`. This pin does not rename `best.ckpt`
to `last.ckpt`. Inner official files and their independently measured
digests are recorded in evidence after unzip of the verified official
zip; they are not separate official download URLs. Install does not
unpickle the inner checkpoint. Untrusted `payloadKind` pickle remains
refused.

LaMa is the already-planned ROI fill path, not matting and not
MobileSAM intelligent point/box. A binary mask is not matting;
matting is not background fill. Alpha-only does not call inpaint.
This increment does not claim advanced inpaint or I-045 passed.

Official project LICENSE evidence is Apache-2.0, recorded from
official main `786f5936b27fb3dacd2b1ad799e4de968ea697e7`, termsSha256
`4ceeeac5a802e86c413c22b16cce8e9a22027b0250c97e6f8ac97c14cf0542c0`.
Official README does not separately clarify checkpoint license scope.
Commercial-grant evidence is missing and stays `unknown` with
`allow_with_warning`. A Studio signature is not forged. The pack is
not marked already licensed or granted.

V-011 official remainingAcceptance stays exactly: 「可见对象mask IoU中位目标≥0.85；人工锁区像素变化=0；填充审片中位≥3.5/5；所有处理网络调用=0。」 This increment does not invent those IoU or
fill-review medians and does not mark V-011 or I-043 complete. I-043
remainingAcceptance is historically non-empty and is left unchanged.
I-043 stays partial. V-011 stays blocked. Counts stay 0 complete /
62 partial / 12 planned / 13 blocked.

`user_version` stays 9. `LICENSE.core` is not touched. Weight files
are not git-added. Earlier installed official packs are kept. A
missing local model is not auto-promoted to a paid cloud job. Manual
editing stays possible when the pack is missing (ADR 0237).

The Increment 4.56 official mobilesam-vit-t Dart suite, the Increment
4.58 official sam2.1-hiera-tiny Dart suite, and the Increment 4.60
official birefnet-general Dart suite had asserted that `packLamaBig`
was not yet in `officialStudioPackPins`. Those earlier non-claims are
updated by one surgical line each so this already-planned official
pack can be added; the rest of those frozen pin assertions are left
unchanged.

## Consequences

Linux hosts can install the official LaMa big best-model zip through
the shared module and verify the pinned upstream digest.
Qualification stays blocked while official remainingAcceptance is
unmet. The LaMa runtime, CoreML/ONNX conversion, I-045, and
product-wiring rewrite are not started in this increment.

## Evidence

`docs/implementation/evidence/s10-lama-big-official-pack-v1/`.

## Follow-up

Do not mark V-011 passed until official remainingAcceptance is
actually met, including the visible-object mask IoU median and the
fill-review median, which this increment does not invent. Do not
invent `rnnoise@1.0.0`. Do not invent a SCUNet Studio pack id. The
next increment may officialize the already-planned LaMa Linux run
path, or take the next already-official pack and feature, one at a
time. Do not open paid APIs. Do not merge to main. Do not commit
weights.
