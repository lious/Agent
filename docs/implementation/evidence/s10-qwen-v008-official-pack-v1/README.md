# s10-qwen-v008-official-pack-v1

Increment 4.64 evidence for the official `qwen3-1.7b@1.0.0`
pin-and-install (official `Qwen/Qwen3-1.7B-GGUF` Q8_0).

- `contract.json` — increment contract. This is not a V-008 or I-030
  pass, not a llama.cpp runtime, and not a self-built official Q4.
- `official-pin.json` — official URL, sourceRevision, filename,
  sizeBytes, sha256, payloadKind, verifyKind, and license evidence.
- `install-report.json` — shared-module install result and
  independently re-measured digest.
- `Qwen3-1.7B-GGUF.LICENSE` — official Apache-2.0 LICENSE from
  official revision `90862c4b9d2787eaed51d12237eafdfe7c5f6077`.
- `reviews.md` — three reviews: plan binding, acceptance gates, and
  non-claims.

On-disk pack path (outside the git work tree):

`/workspace/studio-model-packs/qwen3-1.7b@1.0.0/versions/1.0.0/Qwen3-1.7B-Q8_0.gguf`

Production verify is the pinned official GGUF digest plus recorded
license evidence. Missing commercial-grant evidence stays unknown
with `allow_with_warning`. Weights are not committed.
