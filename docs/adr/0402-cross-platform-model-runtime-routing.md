# ADR 0402 — Cross-Platform Model Runtime Routing (7.03)

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 7.03
- Baseline tip before cherry-pick: `641b1c40ab13e37636b664314fc85c28fc5cbb08`
- Source commit (teammate clone, unchanged): `0913380067dcd1eaef3ee965febaf4ff9f743b88`

## Context

Increments 7.01 (Whisper ASR) and 7.02 (local vision tracking) ship Linux
CPU runners. Six product targets (macOS / iOS / Windows / Linux / Android /
Web) cannot share one Python/CPU path. We need a **Web-safe decision engine**
for manifests, platform routing, and disk-budget cache eviction before any
true-device backend wiring.

## Decision

Add pure Dart package `packages/studio_model_runtime` (zero `dart:io`, no
third-party runtime deps, no weights in git):

1. **`ModelManifest` / `ModelVariantSpec` / `ModelCatalog`** — official
   metadata for ASR (Whisper `tiny.en` / `base` / `small`), vision track, and
   matte slots: SHA-256, license, size, memory floor, supported backends;
   strict validation refuses bad IDs / hashes / remote-only backend lists.
2. **`PlatformModelRouter`** — deterministic six-platform routing with
   mobile thermal/battery/memory gates and auto downshift; Web may select
   `remotePeerOffload` when a same-session desktop peer is online, otherwise
   bilingual honest degrade codes.
3. **`ModelCacheEvictionPlanner`** — disk-budget LRU (stable tie-break by
   `modelId`), protects `pinned` / `inUse`, returns exact `shortfallBytes`
   when a download still will not fit.

Parent cherry-picked the teammate commit onto tip; package files are
byte-identical to source. Root `pubspec.yaml` workspace lists
`packages/studio_model_runtime`.

## Boundaries (honest)

- This increment is a **routing / catalog / eviction planner**, not a claim
  that CoreML, DirectML, NNAPI, CUDA, WebGPU, or Metal backends are
  implemented or device-tested here.
- No model weights, converters, or paid speech/vision APIs ship in-tree.
- Web still has no local process ASR/vision; offload or unavailable only.

## Verification (parent replay)

| Check | Result |
| --- | --- |
| Source clone HEAD / clean | `0913380` clean; parent `9d66251` |
| Replayed package files vs source | **byte-identical** |
| `dart analyze packages/studio_model_runtime` | **0 issues** |
| `dart test packages/studio_model_runtime` | **49/49** |
| `dart:io` in package | **none** |
| Weights / `build/` in git | **none** |
| Redlines / ledgers | **unchanged** |
