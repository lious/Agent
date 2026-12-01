# s10 — Official Linux ACE-Step 1.5 runtime for acestep-1.5@1.0.0 (v1)

Increment 4.67 / ADR 0350 officializes the already-planned Linux CPU
run path for the Increment 4.66 installed pack `acestep-1.5@1.0.0`.
This is not a V-016 pass. v016RemainingAcceptanceMet is false.

## Runtime pin

- Official pack id: `acestep-1.5@1.0.0`
- Official snapshot: `ACE-Step/Ace-Step1.5` (live alias
  `ACE-Music/Ace-Step1.5`)
- Components: `acestep-v15-turbo` + `acestep-5Hz-lm-1.7B` + official
  VAE + `Qwen3-Embedding-0.6B`
- Catalog sha256:
  `9be55a72fba19f6d1e9287aaf3ca8f2efa14da0a14a7ebab3c7dc9ea396f2d7a`
- size: `10092102593` bytes
- Official engine: `ACE-Music/ACE-Step-1.5`
  (`https://github.com/ACE-Music/ACE-Step-1.5`)
- Official commit: `ca1e85fe9430179831e6bc6be790c332190a3866`
- Recorded LICENSE commit:
  `910a4dd82aa663925451d0b161a32d21d92ac297`
- License: MIT (see evidence `ACE-Step-1.5.LICENSE`)
- Backend: CPU only. CUDA is not enabled.
- Wrapper: `/workspace/toolchains/acestep-runtime/bin/studio-acestep-run`
  (source under `tools/spikes/ace/`, not a second downloader)
- Offline: `HF_HUB_OFFLINE=1`, `TRANSFORMERS_OFFLINE=1`,
  `networkRequestCount=0`
- `trust_remote_code` is not used. DiT modules load from the pinned
  source tree.

## Inference contract

- Device: `cpu`
- Official CPU default dtype is float32. This 15GiB host loads
  official weights in bfloat16 as a memory adaptation and runs the
  LM planner, then turbo DiT + VAE decode, sequentially.
- Official turbo `inference_steps=8` for a 10s clip
- Official VAE sample rate: 48000
- Structured JSON: sampleRate, channels, durationSeconds, RMS,
  peak, `hasNan`, `hasInf`, `corruptOutputCount`,
  `networkRequestCount`, `paidApiSpendUsd`, wallSeconds, rssKb,
  BPM estimate, and which of LM / DiT / VAE ran on CPU
- Advertised GPU speed is not an SLA

## Dart API

`AceStepLinuxRuntime` in `packages/studio_generation`:

- Missing pack: `MODEL_NOT_INSTALLED`. Manual editing stays allowed.
- Missing wrapper / digest mismatch: `MODEL_ABI_UNVERIFIED`.
- Invokes `/workspace/toolchains/acestep-runtime/bin/studio-acestep-run`.
- Is not bound to `MusicProvider` / `MusicPlan`. Frozen I-041 tests
  stay frozen.
- `autoAccept(v016Met: false)` raises `V016_GATE_UNMET`.

## Probe

`tools/spikes/ace/run_probe.py --report <external.json>`
(`--profile` optional). It must not also write in-tree evidence.
`v016RemainingAcceptanceMet` is false. An 8-clip human listening
median ≥ 3.5/5 is not invented. BPM error on a rhythmic fixture is
a soft advisory when it exceeds 5%. Linux CPU wall time is not an
official promotional-speed SLA.

## Non-claims and hygiene

- Do not commit weight files, `.wav`, `.safetensors`, `.pt`, or
  venv binaries.
- `LICENSE.core` stays untouched. `user_version` stays 9.
- V-016 remains blocked. I-041 remains partial. Official
  remainingAcceptance strings stay exactly as already recorded.
