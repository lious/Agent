# s10-lama-big-official-pack-v1

Increment 4.62 evidence for the official `lama-big@1.0.0`
pin-and-install.

- `contract.json` — increment contract. This is not a V-011, I-043,
  or I-045 pass, and not a LaMa runtime.
- `official-pin.json` — official URL, sourceRevision, filename,
  sizeBytes, sha256, payloadKind, verifyKind, license evidence, and
  inner official files recorded after unzip.
- `install-report.json` — shared-module install result and
  independently re-measured digest.
- `advimman-lama.LICENSE` — official Apache-2.0 LICENSE from official
  GitHub main `786f5936b27fb3dacd2b1ad799e4de968ea697e7`.
- `reviews.md` — three reviews: plan binding (official upstream and
  best.ckpt vs last.ckpt), acceptance gates (shared-module install and
  license evidence), and non-claims.

On-disk pack path (outside the git work tree):

`/workspace/studio-model-packs/lama-big@1.0.0/versions/1.0.0/big-lama.zip`

Production verify is the pinned official zip digest plus recorded
license evidence. Missing commercial-grant evidence stays unknown
with `allow_with_warning`. Weights are not committed. The inner
checkpoint is not unpickled in this slice.
