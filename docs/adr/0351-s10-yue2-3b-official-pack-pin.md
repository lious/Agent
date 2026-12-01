# ADR 0351 — Official pack pin-and-install for YuE2 (V-018)

## Status

Accepted for Increment 4.68. Owner grant t170u / t189u / t190u / t199u
authorizes continuing official weight download and advancing one model
and one feature at a time. This increment first live-checked official
V-017 (`stabilityai/stable-audio-open-small`). That repo is gated
(API `gated=auto`; anonymous LICENSE and weight resolve return HTTP
401 with `x-error-code: GatedRepo`). No unofficial mirror was used
and V-017 was not pinned. The increment then pivoted to the already-
planned V-018 official YuE2 combination. It is pin-and-install only.
It does not open a YuE2 runtime or a V-018 inference probe. RNNoise
has no pack id and one is not invented. A new SCUNet Studio pack id
is not invented. CosyVoice3 / OpenVoiceV2 do not get a new invented
Studio pack id. Typography, XD v1.8, schema v10, and I-004 attach
are not started.

## Decision

s6b R13 already names official YuE2 and the upstream README
`https://raw.githubusercontent.com/multimodal-art-projection/YuE/main/README.md`.
s8d names the official combination `m-a-p/YuE2-3B + YuE2-Vae`, with
model and decoder revisions frozen separately. V-018 scope is that
combination. Official `YuE2-Vae-legacy`, SheetSage2, and MERT2 are
not this pack.

No Studio pack id for YuE2 existed in
`packages/studio_model_install`. Under t170u this increment binds the
plan-grounded pack id `yue2-3b@1.0.0`.

Live official upstream, observed 2026-12-01 (Asia/Shanghai):

- Hugging Face `stabilityai/stable-audio-open-small` (V-017) is
  public as a model card (HTTP 200) but `gated=auto`. Anonymous
  `LICENSE` raw and `model.safetensors` resolve return HTTP 401:
  "Access to model stabilityai/stable-audio-open-small is restricted.
  You must have access to it and be authenticated to access it.
  Please log in." (`x-error-code: GatedRepo`).
- Hugging Face `m-a-p/YuE2-3B` is public and ungated
  (`gated=false`, HTTP 200). Official revision
  `8f24312f187763b9854adeec87e437e2b03bbff1`.
- Hugging Face `m-a-p/YuE2-Vae` is public and ungated
  (`gated=false`, HTTP 200). Official revision
  `152733a19ad43aa67e367f9b5503ef8075bb5126`.
- Official GitHub `multimodal-art-projection/YuE` is public.
  Current official main observed at
  `1116bea76032bee5668e5f097294d082fa0b84f0` (Apache-2.0 code
  LICENSE; `MODEL_LICENSE` records the 2026-09-16 personal-creator
  addendum).

This increment pins the official YuE2-3B + YuE2-Vae combination as
`yue2-3b@1.0.0` and installs it through `ModelPackInstaller` into
`/workspace/studio-model-packs/yue2-3b@1.0.0/versions/1.0.0/`.
The snapshot is 43 files totaling 7827121998 bytes. Production
verify is the pinned official upstream digest of each file plus the
catalog sha256 of official `path size sha256` lines
(`officialSnapshotCatalogDigest`
`4c1cca66e69fdfc3869607fab55644ab38b642f91e7e273eac65b6e5361918c0`).
This is not a Studio publisher signature.

License evidence: official weight LICENSE on both cards is
CC BY-NC 4.0 (identical file, terms sha256
`060985741d20e70613b4c189c7de106cabd3fb2109fbbfb6d705c9d619417dd0`).
Official code LICENSE is Apache-2.0. Official `MODEL_LICENSE`
records a personal-creator / academic addendum that does not grant
commercial App hosting or weight redistribution.
`licenseStatus` stays `unknown`, `grantRef` stays null, the install
is `allow_with_warning` with `LICENSE_EVIDENCE_MISSING`, and no
Studio signature or grant is minted.

A missing pack remains `MODEL_NOT_INSTALLED`. Manual editing stays
available. A missing local model is not auto-promoted to a paid cloud
job. Listening-review medians, score round-trip rates, and a V-018
pass are not invented.

## Consequences

V-017 stays blocked (gated; not pinned). V-018 stays blocked
(pin-and-install only). Official remainingAcceptance strings are
unchanged. Weights are not committed. `LICENSE.core` is untouched.
SQLite `user_version` stays 9. Earlier official packs are kept. The
next increment may officialize the already-planned Linux CPU run
path and a V-018 objective probe, without inventing a pass.
