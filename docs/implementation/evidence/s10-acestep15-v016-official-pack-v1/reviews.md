# Increment 4.66 reviews

Timezone: Asia/Shanghai (UTC+8).

## Review 1 — plan binding

s6b R12 already names the official card
`https://huggingface.co/ACE-Step/Ace-Step1.5` as the ACE-Step 1.5
music main candidate and requires a locked turbo combination. s8d
names `ACE-Step/acestep-v15-turbo` as the default commercial DiT
with an independently fixed LM. V-016 scope is the chosen turbo+LM
combination and forbids taking official promotional speed as an SLA.

No Studio pack id existed. Under t170u this increment binds
`acestep-1.5@1.0.0` to the official main snapshot at revision
`19671f406d603126926c1b7e2adc169acbcade22` (observed 2026-12-01,
Asia/Shanghai; card last modified 2026-02-03). The official INSTALL
guide's main download is exactly this card: official VAE,
Qwen3-Embedding-0.6B, `acestep-v15-turbo`, and `acestep-5Hz-lm-1.7B`
(28 files, 10092102593 bytes). The s6b URL is public and ungated
and currently redirects to the same official snapshot under
`ACE-Music/Ace-Step1.5`. Official GitHub `ace-step/ACE-Step-1.5`
redirects to `ACE-Music/ACE-Step-1.5`. Official ACE-Step 1.5 base,
sft, XL, and the separate 0.6B / 4B LM cards are not this pack.

## Review 2 — acceptance gates

The official pin is installed through the shared
`ModelPackInstaller` / `downloadAndInstallSnapshot` into
`/workspace/studio-model-packs/acestep-1.5@1.0.0/versions/1.0.0/`.
Production verify is `upstreamDigest`: each official file sha256 and
size, plus the catalog sha256
`9be55a72fba19f6d1e9287aaf3ca8f2efa14da0a14a7ebab3c7dc9ea396f2d7a`
(`officialSnapshotCatalogDigest`). This is not a Studio publisher
signature. Every official file is independently re-hashed after
install. Official modeling Python is stored and not executed.
`silence_latent.pt` is not unpickled.

Official project LICENSE on `ACE-Music/ACE-Step-1.5` is MIT
(terms sha256
`05a6bce42a62636d2cfb24139cc008b6b899754e244175814bb5dd2f4a485357`,
commit `910a4dd82aa663925451d0b161a32d21d92ac297`). The official
weights snapshot has no LICENSE file (HTTP 404). `licenseStatus`
is `unknown`, `grantRef` is null, the install is
`allow_with_warning` with `LICENSE_EVIDENCE_MISSING`, and no Studio
signature or grant is minted. A missing pack remains
`MODEL_NOT_INSTALLED`. Manual editing stays available. A missing
local model is not auto-promoted to a paid cloud job.

`user_version` stays 9. `LICENSE.core` is untouched. Counts stay
0 complete / 62 partial / 12 planned / 13 blocked. Weights are not
committed. Earlier official packs are kept.

V-016 official remainingAcceptance stays exactly: 「8段中≥6段审听≥3.5/5；NaN/损坏输出=0；仅BPM合适样本目标误差≤5%，未达标为软建议；花费不超批准上限。」

## Review 3 — non-claims

This increment is pin-and-install only. It does not open an ACE-Step
Linux runtime or a V-016 objective probe. It does not invent
listening-review medians, BPM error rates, official promotional
A100 / 3090 speed or sub-4GB VRAM claims as an SLA, or a V-016 pass.
It does not invent an RNNoise pack id, a SCUNet Studio pack id, or
CosyVoice3 / OpenVoiceV2 pack ids. Qwen3-Embedding-0.6B on this
official card is not a new Qwen pack id. Official base / sft / XL /
other LM cards are not this pack.

V-016 stays blocked. Official remainingAcceptance is unchanged.
This increment does not claim V-016, I-041, V-017, or V-018
complete.
