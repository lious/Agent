# Increment 4.67 reviews

Timezone: Asia/Shanghai (UTC+8).

## Review 1 — plan binding

Official Studio pack id remains exactly `acestep-1.5@1.0.0` from
Increment 4.66. Official weights remain the official
`ACE-Step/Ace-Step1.5` main snapshot
(`acestep-v15-turbo` + `acestep-5Hz-lm-1.7B` + official VAE +
`Qwen3-Embedding-0.6B`) at revision
`19671f406d603126926c1b7e2adc169acbcade22`, catalog sha256
`9be55a72fba19f6d1e9287aaf3ca8f2efa14da0a14a7ebab3c7dc9ea396f2d7a`,
size `10092102593`. Official source for this run path is
`ACE-Music/ACE-Step-1.5` current official main, commit
`ca1e85fe9430179831e6bc6be790c332190a3866`, MIT License. The
LICENSE-update commit `910a4dd82aa663925451d0b161a32d21d92ac297`
is recorded and is not the runtime pin. The runtime is CPU-only
and lives outside the git work tree. Official inference uses the
verified local snapshot only, with `HF_HUB_OFFLINE=1` /
`TRANSFORMERS_OFFLINE=1`, and loads DiT classes from the pinned
source tree rather than `trust_remote_code`. The installed official
catalog digest is verified before load. This runtime does not
invent an RNNoise, SCUNet, CosyVoice3, or OpenVoiceV2 Studio pack
id.

On this 15GiB host, official weights are loaded in bfloat16 (the
official CPU default is float32) and the 5Hz LM planner is run
first, then unloaded, then official turbo DiT (8 steps) and
official VAE decode run on CPU. That is a memory adaptation, not a
claimed official CPU dtype and not advertised GPU speed as an SLA.

## Review 2 — acceptance gates

`AceStepLinuxRuntime` fail-closes with `MODEL_NOT_INSTALLED` when
the pack is missing, and `MODEL_ABI_UNVERIFIED` when the official
wrapper or runtime is missing or a digest mismatches. Manual
editing stays available when the model is missing
(`MODEL_MISSING_BLOCKS_MANUAL_EDIT` remains forbidden). A missing
local model is not auto-promoted to a paid cloud job.

Objective V-016 clauses measured on the 10s rhythmic 120 BPM
fixture, official turbo `inference_steps=8`, seed 42: valid stereo
WAV at 48000 Hz, duration 10.0s, non-silent RMS, peak finite,
`hasNan=false`, `hasInf=false`, `corruptOutputCount=0`,
`networkRequestCount=0`, `paidApiSpendUsd=0`. LM planner, turbo
DiT, official VAE, and `Qwen3-Embedding-0.6B` all ran on CPU.
End-to-end wall time and RSS were measured on this Linux CPU host.
Envelope-autocorrelation BPM estimation reported 60 BPM versus the
requested 120 BPM (50% error, including a half-tempo octave lock);
that is a soft advisory per official remainingAcceptance, not a
hard fail and not a listening score. An 8-clip human listening
median ≥ 3.5/5 was not invented. `v016RemainingAcceptanceMet` is
false. V-016 official remainingAcceptance stays exactly:
「8段中≥6段审听≥3.5/5；NaN/损坏输出=0；仅BPM合适样本目标误差≤5%，未达标为软建议；花费不超批准上限。」

`user_version` stays 9. `LICENSE.core` is untouched. Counts stay
0 complete / 62 partial / 12 planned / 13 blocked. Weights,
generated `.wav`, and venv binaries are not committed. Earlier
official packs are kept.

## Review 3 — non-claims

This increment opens the official Linux CPU run path and a V-016
objective probe only. It does not rewrite frozen I-041
`MusicProvider` tests and does not bind `AceStepLinuxRuntime` to
`MusicPlan`. It does not invent an 8-clip listening median. It
does not claim official promotional GPU speed as an SLA. Measured
Linux CPU wall time for a 10s / 8-step clip is not that SLA.
bfloat16 on CPU is a host-memory adaptation, not a claim that
official CPU default dtype changed. Local offline inference is
not a cloud job and is not a paid API. BPM estimation is a soft
advisory only.

V-016 stays blocked. I-041 stays partial. I-041 and V-016
remainingAcceptance strings are left unchanged. This increment
does not claim I-041, V-016, V-017, or V-018 complete.
