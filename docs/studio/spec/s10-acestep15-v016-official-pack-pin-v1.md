# s10 — Official ACE-Step 1.5 pack pin for V-016 (v1)

Increment 4.66 / ADR 0349 officializes the pack pin-and-install for
the already-planned V-016 ACE-Step 1.5 music main profile. This is
not a V-016 pass and not an inference runtime.

## Pack identity

- Official Studio pack id: `acestep-1.5@1.0.0` (plan-grounded under
  t170u; no prior Studio pack id existed)
- Official card: `https://huggingface.co/ACE-Step/Ace-Step1.5`
  (s6b R12). Live alias: `ACE-Music/Ace-Step1.5`. Ungated.
- Official revision:
  `19671f406d603126926c1b7e2adc169acbcade22`
- Official main snapshot contents, matching the official INSTALL
  "main model" download and the V-016 turbo+LM combination:
  - `acestep-v15-turbo`
  - `acestep-5Hz-lm-1.7B`
  - official `vae`
  - `Qwen3-Embedding-0.6B` (files on this official card; not a
    separate Studio pack id and not `qwen3-1.7b@1.0.0`)
- fileCount: 28
- sizeBytes: 10092102593
- catalog sha256 (`officialSnapshotCatalogDigest`):
  `9be55a72fba19f6d1e9287aaf3ca8f2efa14da0a14a7ebab3c7dc9ea396f2d7a`
- payloadKind: `official-snapshot`
- verifyKind: `upstreamDigest`

Official ACE-Step 1.5 base, sft, XL, and the separate 0.6B / 4B LM
cards are not this pack.

## Install

Install through the shared `ModelPackInstaller` /
`downloadAndInstallSnapshot` into
`/workspace/studio-model-packs/acestep-1.5@1.0.0/versions/1.0.0/`.
Each official file is independently re-hashed after install. Official
Python modeling files are stored and not executed.
`silence_latent.pt` is digest-verified and is not unpickled.
Untrusted payloadKind pickle / yaml-new / eval-script remain refused.

## License evidence

- Official code / project LICENSE: MIT on
  `ACE-Music/ACE-Step-1.5` at
  `910a4dd82aa663925451d0b161a32d21d92ac297`
  (terms sha256
  `05a6bce42a62636d2cfb24139cc008b6b899754e244175814bb5dd2f4a485357`).
- Official weights snapshot has no LICENSE file (HTTP 404).
- `licenseStatus=unknown`, `grantRef=null`,
  `LICENSE_EVIDENCE_MISSING`, `allow_with_warning`.
- No Studio signature or grant is minted.

## Non-claims

This increment does not open an ACE-Step runtime or V-016 probe.
It does not invent listening-review medians, BPM error rates,
official promotional speed as an SLA, or a V-016 pass. It does not
invent an RNNoise pack id, a SCUNet Studio pack id, or CosyVoice3 /
OpenVoiceV2 pack ids. Weights are not committed. `LICENSE.core` is
untouched. `user_version` stays 9. V-016 remains blocked. Official
remainingAcceptance stays exactly: 「8段中≥6段审听≥3.5/5；NaN/损坏输出=0；仅BPM合适样本目标误差≤5%，未达标为软建议；花费不超批准上限。」

v016RemainingAcceptanceMet is false.
