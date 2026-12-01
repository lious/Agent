# s10-lama-big-linux-runtime-v1

Increment 4.63 evidence for the official `lama-big@1.0.0` Linux CPU
run path and V-011 objective probe.

- `contract.json` — increment contract. This is not a V-011, I-043,
  or I-045 pass, and not an ONNX/CoreML conversion.
- `probe-report.json` — objective V-011 probe copied from an
  external `--report` run. The probe itself does not also write
  in-tree evidence.
- `reviews.md` — three reviews: plan binding, acceptance gates, and
  non-claims.

On-disk runtime assets (outside the git work tree):

- Official source: `/workspace/toolchains/lama-src` at
  `786f5936b27fb3dacd2b1ad799e4de968ea697e7`
- Official wrapper:
  `/workspace/toolchains/lama-runtime/bin/studio-lama-run`
- Official unpacked cache:
  `/workspace/toolchains/lama-runtime/unpacked/big-lama/models/best.ckpt`

The official zip stays at
`/workspace/studio-model-packs/lama-big@1.0.0/versions/1.0.0/big-lama.zip`.
`best.ckpt` is not renamed to `last.ckpt`. Weights are not committed.
