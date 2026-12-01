# s10 — Official YuE2 Linux CPU runtime and V-018 probe (v1)

Increment 4.69 / ADR 0352 officializes the already-planned Linux CPU
run path and a V-018 objective probe for the installed
`yue2-3b@1.0.0` snapshot. This is not a V-018 pass.
v018RemainingAcceptanceMet is false.

## Runtime

- Official source: `multimodal-art-projection/YuE`
  `1116bea76032bee5668e5f097294d082fa0b84f0` (`yue2-infer` 0.1.6)
- Wrapper: `/workspace/toolchains/yue2-runtime/bin/studio-yue2-run`
- Dart: `Yue2LinuxRuntime` in `packages/studio_generation`
- Snapshot:
  `/workspace/studio-model-packs/yue2-3b@1.0.0/versions/1.0.0/`
- Catalog:
  `4c1cca66e69fdfc3869607fab55644ab38b642f91e7e273eac65b6e5361918c0`
- Device: CPU, `backend=torch-eager`, no CUDA
- Official dtypes: YuE2-3B `bfloat16`, YuE2-Vae `float32`
- Official ODE steps: 32
- Short official-API probe budget on this 15 GiB host: ABC max 64
  tokens, semantic max 75 tokens (`memory_budget_gib=10`)
- Offline: `HF_HUB_OFFLINE=1`, `TRANSFORMERS_OFFLINE=1`,
  `networkRequestCount=0`
- `trust_remote_code` unused; modules come from the pinned tree

## Objective probe (`tools/spikes/yue2/run_probe.py`)

- `--report /external/path.json` writes only that path
- 3 official `SymbolicPlan` save/load round-trips,
  `planRoundtripFieldLoss=0`
- Real CPU audio from official `YuE2-3B` + `YuE2-Vae`: 48 kHz stereo,
  ~3 s, non-silent, `hasNan=false`, `hasInf=false`,
  `corruptOutputCount=0`
- Official YuE2-Vae output is a single 48 kHz stereo mix; left/right
  share one clock and length. Vocal/instrumental audio stems are not
  an official decode API and are not invented
- Missing commercial license: `allow_with_warning`,
  `LICENSE_EVIDENCE_MISSING`, not a commercial hard block
- `paidApiSpendUsd=0`
- Listening median ≥ 3.5/5 is not invented
- `v018RemainingAcceptanceMet` is false

## Non-claims and hygiene

- Do not commit weight files or `.wav`
- `LICENSE.core` stays untouched. `user_version` stays 9
- V-018 remains blocked. Official remainingAcceptance stays exact
- Frozen tests, including 4.58 / 4.66 / 4.67, are not rewritten
