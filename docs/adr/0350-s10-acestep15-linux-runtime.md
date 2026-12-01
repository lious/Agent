# ADR 0350 — Official Linux CPU run path for the installed acestep-1.5@1.0.0 pack

## Status

Accepted for Increment 4.67. Owner grant t170u / t189u / t190u / t199u
authorizes continuing official weight use and advancing one model and
one feature at a time. This increment continues the same model and
feature as Increment 4.66 (`acestep-1.5@1.0.0` / I-041 / V-016). It
does not rewrite frozen I-041 music provider tests, and does not
bind `AceStepLinuxRuntime` to `MusicProvider` / `MusicPlan`. RNNoise
has no pack id and one is not invented. A new SCUNet Studio pack id
is not invented. CosyVoice3 / OpenVoiceV2 do not get a new invented
Studio pack id. Typography, XD v1.8, schema v10, and I-004 attach
are not started.

## Decision

Officialize the already-planned s10 / V-016 Linux CPU run path now
that Increment 4.66 has pinned and installed official
`ACE-Step/Ace-Step1.5` (live alias `ACE-Music/Ace-Step1.5`) as
`acestep-1.5@1.0.0`. The official snapshot is not re-downloaded
unless the pin is missing or a pinned digest fails. Official
`ACE-Music/ACE-Step-1.5` source is installed CPU-only outside the
git work tree.

The official Linux runtime is official `ACE-Music/ACE-Step-1.5`
current official main, commit
`ca1e85fe9430179831e6bc6be790c332190a3866` (MIT License). The
LICENSE-update commit `910a4dd82aa663925451d0b161a32d21d92ac297`
is recorded; it is not the runtime pin, because that revision is
older than the ACE-Step 1.5 turbo / 5Hz LM inference used here.
The wrapper
`/workspace/toolchains/acestep-runtime/bin/studio-acestep-run`
verifies the installed official snapshot catalog sha256
`9be55a72fba19f6d1e9287aaf3ca8f2efa14da0a14a7ebab3c7dc9ea396f2d7a`
and size `10092102593`, then runs official inference on CPU only
from the local snapshot
`/workspace/studio-model-packs/acestep-1.5@1.0.0/versions/1.0.0/`.
`HF_HUB_OFFLINE=1` and `TRANSFORMERS_OFFLINE=1` are set.
`trust_remote_code` is not used: DiT classes are registered from
the pinned source tree (`acestep/models/turbo`). Official
checkpoint Python files are not executed, and the verified pack is
not written.

On this 15GiB host, official CPU default dtype is float32, which
cannot hold acestep-v15-turbo + acestep-5Hz-lm-1.7B + official VAE +
`Qwen3-Embedding-0.6B` at once. Official weights are loaded in
bfloat16 as a memory adaptation, and LM planner then turbo DiT +
VAE decode run sequentially on CPU. This is not official default
CPU dtype and is not advertised GPU speed as an SLA. The objective
probe generates a 10s stereo 48 kHz clip with official turbo
`inference_steps=8`.

A missing pack is `MODEL_NOT_INSTALLED`. A missing or failed
official runner, or a digest mismatch, is `MODEL_ABI_UNVERIFIED`.
Manual editing stays available when the model is missing
(`MODEL_MISSING_BLOCKS_MANUAL_EDIT` remains forbidden). A missing
local model is not auto-promoted to a paid cloud job. Paid-API
spend stays zero.

The Dart API is `AceStepLinuxRuntime` in
`packages/studio_generation`. It is not wired into the frozen
`MusicProvider` / `MusicPlan` product path.

The V-016 objective probe is `tools/spikes/ace/run_probe.py`. It
accepts `--report /external/path.json` (and optional `--profile`)
and does not also write in-tree evidence. It records sampleRate,
channels, durationSeconds, RMS, peak, `hasNan`, `hasInf`,
`corruptOutputCount`, `networkRequestCount`, `paidApiSpendUsd`,
wall time, RSS, and an honest BPM estimate on a rhythmic 120 BPM
prompt. BPM error above 5% is a soft advisory.
`v016RemainingAcceptanceMet` remains false. This increment does
not invent an 8-clip listening median ≥ 3.5/5 and does not claim
official promotional speed as an SLA.

## Consequences

V-016 stays blocked. I-041 stays partial. Official
remainingAcceptance strings are unchanged. Weights, generated
`.wav`, and venv binaries are not committed. `LICENSE.core` is
untouched. SQLite `user_version` stays 9.
