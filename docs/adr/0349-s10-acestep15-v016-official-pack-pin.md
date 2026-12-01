# ADR 0349 — Official pack pin-and-install for ACE-Step 1.5 (V-016)

## Status

Accepted for Increment 4.66. Owner grant t170u / t189u / t190u / t199u
authorizes continuing official weight download and advancing one model
and one feature at a time. This increment is pin-and-install only for
the already-planned V-016 ACE-Step 1.5 music main profile. It does not
open an ACE-Step runtime or a V-016 inference probe. RNNoise has no
pack id and one is not invented. A new SCUNet Studio pack id is not
invented. CosyVoice3 / OpenVoiceV2 do not get a new invented Studio
pack id. Typography, XD v1.8, schema v10, and I-004 attach are not
started.

## Decision

s6b R12 already names `https://huggingface.co/ACE-Step/Ace-Step1.5`
as the official ACE-Step 1.5 card and keeps it the music main
candidate, with a turbo combination to be locked later. s8d names
`ACE-Step/acestep-v15-turbo` as the default commercial DiT and an
independently fixed LM. V-016 scope is the chosen turbo+LM
combination, without taking official promotional speed as an SLA.

No Studio pack id for ACE-Step 1.5 existed in
`packages/studio_model_install`. Under t170u this increment binds the
plan-grounded pack id `acestep-1.5@1.0.0`.

Live official upstream, observed 2026-12-01 (Asia/Shanghai):

- Hugging Face `ACE-Step/Ace-Step1.5` is public and ungated
  (`gated=false`). The URL redirects to the same official snapshot
  under `ACE-Music/Ace-Step1.5`.
- Official revision
  `19671f406d603126926c1b7e2adc169acbcade22` (current main; card last
  modified 2026-02-03) is the official INSTALL "main model" download
  and contains 28 files totaling 10092102593 bytes: official VAE,
  Qwen3-Embedding-0.6B, `acestep-v15-turbo`, and
  `acestep-5Hz-lm-1.7B`.
- Official GitHub `ace-step/ACE-Step-1.5` redirects to
  `ACE-Music/ACE-Step-1.5` and is public under MIT.

This increment pins that official main snapshot as
`acestep-1.5@1.0.0` and installs it through `ModelPackInstaller`
into `/workspace/studio-model-packs/acestep-1.5@1.0.0/versions/1.0.0/`.
Production verify is the pinned official upstream digest of each file
plus the catalog sha256 of official `path size sha256` lines
(`officialSnapshotCatalogDigest` `9be55a72fba19f6d1e9287aaf3ca8f2efa14da0a14a7ebab3c7dc9ea396f2d7a`). This is not a Studio publisher
signature. Official ACE-Step 1.5 base, sft, XL, and the separate
0.6B / 4B LM cards are not this pack and do not get new invented
Studio pack ids here.

License evidence: official project LICENSE on
`ACE-Music/ACE-Step-1.5` is MIT (terms sha256 recorded from commit
`910a4dd82aa663925451d0b161a32d21d92ac297`). The official weights
snapshot itself has no LICENSE file (HTTP 404). `licenseStatus`
stays `unknown`, `grantRef` stays null, the install is
`allow_with_warning` with `LICENSE_EVIDENCE_MISSING`, and no Studio
signature or grant is minted.

A missing pack remains `MODEL_NOT_INSTALLED`. Manual editing stays
available. A missing local model is not auto-promoted to a paid cloud
job. Official promotional A100 / 3090 speed and sub-4GB VRAM claims
are not taken as this App's SLA. Listening-review medians, BPM error
rates, and a V-016 pass are not invented.

## Consequences

V-016 stays blocked. Official remainingAcceptance is unchanged.
Weights are not committed. `LICENSE.core` is untouched. SQLite
`user_version` stays 9. Earlier official packs are kept. The next
increment may officialize the already-planned Linux CPU run path and
a V-016 objective probe, without inventing a pass.
