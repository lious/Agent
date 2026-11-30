# ADR 0339 — Official mobilesam-vit-t@1.0.0 pack pin and install

## Status

Accepted for Increment 4.56. Owner grant t189u / t190u authorizes
continuing official weight download and advancing one model and one
feature at a time. This increment starts the next already-official
Studio pack after CosyVoice: `mobilesam-vit-t@1.0.0` / I-043 / V-011.
It is pin-and-install only. It does not open a MobileSAM Linux
runtime, does not run official ONNX or CoreML conversion, and does
not also pin SAM 2, BiRefNet, or LaMa in the same increment. RNNoise
has no pack id and one is not invented. A new SCUNet Studio pack id
is not invented. CosyVoice3 / OpenVoiceV2 do not get a new invented
Studio pack id. CosyVoice leftovers already closed as implementable
in Increment 4.55 are not continued.

## Decision

Officialize and install the already-planned s8o pack id
`mobilesam-vit-t@1.0.0` by pinning the official
ChaoningZhang/MobileSAM checkpoint `weights/mobile_sam.pt` used by
`sam_model_registry["vit_t"]`. The official artifact is a single
file. Production verify is the pinned official upstream sha256 and
size, independently re-measured after install through the shared
`packages/studio_model_install` module. This is not a Studio
signature and not a Studio production publisher root.

The official pin is:

- URL:
  `https://raw.githubusercontent.com/ChaoningZhang/MobileSAM/a509aac54fdd7af59f843135f2f7cee307283c88/weights/mobile_sam.pt`
- filename: `mobile_sam.pt`
- sizeBytes: 40728226
- digestSha256:
  `6dbb90523a35330fedd7f1d3dfc66f995213d81b29a5ca8108dbcdd4e37d6c2f`
- sourceRevision: `a509aac54fdd7af59f843135f2f7cee307283c88` (the
  commit that last changed this file), still present and unchanged
  at official master `f706ad9c4eb7f219c00d9050e46328518ffb65d2`

Official project LICENSE evidence is Apache-2.0, recorded from
official master (identical at the weight-update commit), termsSha256
`c71d239df91726fc519c6eb72d318ec65820627232b2f796219e87dcf35d0ab4`.
The official tree at these revisions does not include a separate
TinyViT license file. Commercial-grant evidence is missing and stays
`unknown` with `allow_with_warning`. A Studio signature is not
forged. The pack is not marked already licensed or granted.

s6b: MobileSAM README claims ONNX support, but the official
`scripts/export_onnx_model.py` actually exports the prompt encoder +
mask decoder with `image_embeddings` input; the image encoder is not
treated as already exported. README GPU 12ms / Mac i5 demo timings
are not extrapolated to mobile. That conversion and runtime work is
a later increment, not this one.

V-011 official remainingAcceptance stays exactly: 「可见对象mask IoU中位目标≥0.85；人工锁区像素变化=0；填充审片中位≥3.5/5；所有处理网络调用=0。」 This increment does not invent those human or IoU
medians, does not invent locked-region or processing-network
measurements, and does not mark V-011 or I-043 complete. I-043
remainingAcceptance is historically non-empty and is left unchanged.
I-043 stays partial. V-011 stays blocked. Counts stay 0 complete /
62 partial / 12 planned / 13 blocked.

`user_version` stays 9. `LICENSE.core` is not touched. Weight files
are not git-added. Earlier installed official packs are kept. A
missing local model is not auto-promoted to a paid cloud job. Manual
editing stays possible when the pack is missing (ADR 0237).

## Consequences

Linux hosts can install the official MobileSAM vit_t weight through
the shared module and verify the pinned upstream digest. Qualification
stays blocked while official remainingAcceptance is unmet. The
MobileSAM runtime, ONNX/CoreML conversion, and the next official pack
are not started in this increment.

## Evidence

`docs/implementation/evidence/s10-mobilesam-vit-t-official-pack-v1/`.

## Follow-up

Do not mark V-011 passed until official remainingAcceptance is
actually met, including the visible-object mask IoU median and fill
review median, which this increment does not invent. Do not invent
`rnnoise@1.0.0`. Do not invent a SCUNet Studio pack id. The next
increment may officialize the already-planned MobileSAM run path or
conversion, or take the next already-official pack and feature, one
at a time. Do not open paid APIs. Do not merge to main. Do not commit
weights. Do not treat the official ONNX decoder export as a complete
encoder+decoder mobile path.
