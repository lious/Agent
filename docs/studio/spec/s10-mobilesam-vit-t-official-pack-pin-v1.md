# s10 official mobilesam-vit-t@1.0.0 pack pin and install bindings v1 (Increment 4.56)

Status: official PLAN plus an implementation slice.
Base `8e861993230d83828b9457f9b0cbc9165f5cb97b` was clean and matched
origin/feat/studio-foundation-20261125 before editing. Owner grant
t189u / t190u authorizes continuing official weights and advancing one
model and one feature at a time. This increment starts the next
already-official Studio pack after CosyVoice: `mobilesam-vit-t@1.0.0`
for I-043 / V-011. It is pin-and-install only. It is not a MobileSAM
Linux runtime, not an ONNX/CoreML conversion, not typography, XD v1.8,
schema v10, or I-004 attach, and it does not also pin SAM 2, BiRefNet,
or LaMa, or invent `rnnoise@1.0.0` or a SCUNet Studio pack id.

## R1 — scope and non-claims

This increment officializes the already-planned s8o pack id
`mobilesam-vit-t@1.0.0` and installs that official upstream checkpoint
through the shared `packages/studio_model_install` module. Feature code
must not invent a second downloader.

It does not invent a fake mask or inpaint engine, does not use
unofficial or third-party quantizations, does not treat the official
ONNX export script as already exporting the TinyViT image encoder,
does not extrapolate README GPU/Mac demo timings to mobile, does not
overwrite source media, does not auto-promote a missing local model to
a paid cloud job, does not mint a Studio signature, and does not mark
the pack licensed or granted. `user_version` stays 9. `LICENSE.core`
is not touched. Weight files are not committed.

## R2 — official pin

s8o: “智能Mask：mobilesam-vit-t@1.0.0” names ChaoningZhang/MobileSAM
vit_t and official `weights/mobile_sam.pt`. The repository is
Apache-2.0; weight source and authorization interpretation are
archived with the pack. The default route is lightweight point/box
prompting. The official ONNX script exports the decoder and does not
prove that the full TinyViT encoder/decoder already runs on a phone.
EfficientSAM is an Apache-2.0 alternative and is not this pack.
s6b R05: the official export script exports the prompt encoder + mask
decoder with `image_embeddings` input; the image encoder cannot be
treated as already exported. README GPU 12ms / Mac i5 timings cannot
be extrapolated to mobile.
s8u: a missing local model is not auto-promoted to a paid cloud job;
`MODEL_NOT_INSTALLED` and `MODEL_ABI_UNVERIFIED` stay named errors.
Manual editing stays possible (ADR 0237).

The official Linux pin is a single-file upstream digest:

- URL:
  `https://raw.githubusercontent.com/ChaoningZhang/MobileSAM/a509aac54fdd7af59f843135f2f7cee307283c88/weights/mobile_sam.pt`
- filename: `mobile_sam.pt`
- sizeBytes: 40728226
- digestSha256:
  `6dbb90523a35330fedd7f1d3dfc66f995213d81b29a5ca8108dbcdd4e37d6c2f`
- sourceRevision: `a509aac54fdd7af59f843135f2f7cee307283c88`
- official master observed unchanged:
  `f706ad9c4eb7f219c00d9050e46328518ffb65d2`
- payloadKind: `torch-pth`
- verifyKind: `upstreamDigest`
- license evidence: official Apache-2.0 LICENSE, termsSha256
  `c71d239df91726fc519c6eb72d318ec65820627232b2f796219e87dcf35d0ab4`;
  commercial-grant evidence stays unknown with `allow_with_warning`

Install path:
`/workspace/studio-model-packs/mobilesam-vit-t@1.0.0/versions/1.0.0/mobile_sam.pt`.

This slice does not invent the MobileSAM encoder+decoder runtime, the
official ONNX/CoreML conversion, or a SAM 2 / BiRefNet / LaMa pin.

## R3 — V-011 / I-043 measurements

V-011 remainingAcceptance stays exactly:

可见对象mask IoU中位目标≥0.85；人工锁区像素变化=0；填充审片中位≥3.5/5；所有处理网络调用=0。

Those human and IoU medians are not invented. Locked-region pixel
change and processing-network measurements are not invented in the
absence of a runtime. V-011 stays blocked. I-043 stays partial.
I-043 remainingAcceptance is historically non-empty (Increment 2.64
geometry/locks officialization plus later pack-id / ready-gate
sentences) and is not rewritten or replaced. 87-task counts stay
0/62/12/13 in this increment.

## R4 — deferred

MobileSAM encoder export / conversion / preprocessing, ORT/CoreML
numeric checks, dynamic prompt counts, the Linux run path, typography,
cross-device v1.7/v1.8, schema v10, I-004 attach, paid APIs, SAM 2,
BiRefNet, LaMa, and every later model pack remain out of this slice.
T-4 and the overall program stay unfinished.
