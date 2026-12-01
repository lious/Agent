# Increment 4.68 reviews

Timezone: Asia/Shanghai (UTC+8).

## Review 1 — plan binding

s6b R13 and s8d already name official YuE2 as
`m-a-p/YuE2-3B + YuE2-Vae`, with model and decoder revisions frozen
separately. V-017 is official `stabilityai/stable-audio-open-small`.
This increment first live-checked V-017 anonymously: the model card
and API return HTTP 200 with `gated=auto`, but official `LICENSE`
raw and `model.safetensors` resolve return HTTP 401 with
`x-error-code: GatedRepo` and the message "Access to model
stabilityai/stable-audio-open-small is restricted. You must have
access to it and be authenticated to access it. Please log in."
No unofficial mirror was used. V-017 is not pinned.

The increment then pinned the already-planned V-018 combination as
the plan-grounded pack id `yue2-3b@1.0.0`. Official `m-a-p/YuE2-3B`
revision `8f24312f187763b9854adeec87e437e2b03bbff1` and official
`m-a-p/YuE2-Vae` revision
`152733a19ad43aa67e367f9b5503ef8075bb5126` are public and ungated
(`gated=false`, HTTP 200). The official snapshot is 43 files,
7827121998 bytes, catalog sha256
`4c1cca66e69fdfc3869607fab55644ab38b642f91e7e273eac65b6e5361918c0`.
Official `YuE2-Vae-legacy`, SheetSage2, and MERT2 are not this pack
and do not get new invented Studio pack ids. Official GitHub
`multimodal-art-projection/YuE` main observed at
`1116bea76032bee5668e5f097294d082fa0b84f0`.

## Review 2 — acceptance gates

Production verify is the pinned official upstream digest of each
file plus the catalog digest. It is not a Studio publisher
signature. Official weight LICENSE on both cards is CC BY-NC 4.0
(terms sha256
`060985741d20e70613b4c189c7de106cabd3fb2109fbbfb6d705c9d619417dd0`).
Official code is Apache-2.0. Official `MODEL_LICENSE` records the
2026-09-16 personal-creator addendum and does not grant commercial
App hosting or weight redistribution. `licenseStatus` stays
`unknown`, `grantRef` stays null, the install is
`allow_with_warning` with `LICENSE_EVIDENCE_MISSING`, and no Studio
signature or grant is minted.

A missing pack remains `MODEL_NOT_INSTALLED`. Manual editing stays
available (`MODEL_MISSING_BLOCKS_MANUAL_EDIT` remains forbidden). A
missing local model is not auto-promoted to a paid cloud job. This
increment does not open a YuE2 Linux runtime or a V-018 probe.
Listening medians, plan round-trip rates, and stem alignment rates
are not invented. `v018RemainingAcceptanceMet` is false. V-017 and
V-018 official remainingAcceptance stay exactly:

V-017：「4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。」

V-018：「3份plan可roundtrip无字段丢失；3段生成至少2段审听≥3.5/5；分轨SR/时码对齐；缺许可默认警告而非商业硬阻。」

`user_version` stays 9. `LICENSE.core` is untouched. Counts stay
0 complete / 62 partial / 12 planned / 13 blocked. Weights are not
committed. Earlier official packs are kept.

## Review 3 — non-claims

This increment is official pack pin-and-install only. It does not
rewrite frozen tests. It does not invent an RNNoise pack id, a new
SCUNet Studio pack id, or CosyVoice3 / OpenVoiceV2 pack ids. It does
not pin official V-017 through an unofficial mirror. It does not
open a YuE2 runtime, a V-018 objective probe, typography, XD v1.8,
schema v10, or I-004 attach. It does not claim I-041, V-017, or
V-018 complete.

V-017 stays blocked because the official upstream repo is gated.
V-018 stays blocked because remainingAcceptance was not invented
and no inference probe was opened.
