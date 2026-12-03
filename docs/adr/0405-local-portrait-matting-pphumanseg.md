# ADR 0405 — Local Portrait Matting (PP-HumanSeg) (8.01)

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 8.01
- Baseline tip before cherry-pick: `41032e85b35027683345174b20bb4070c0d07a44`
- Source commit (teammate clone, unchanged): `0e91a036c0409a20d286c1e89b61980c6a22d848`

## Context

Creators need local portrait cutout and background replacement (solid /
blur / custom plate) without cloud matting APIs. Increment 7.02 already
ships subject tracking; this increment adds a real local segmentation
matte path that stays Web-safe in shared Dart and never checks weights
into git.

## Decision

1. **Web-safe Dart contracts** in `packages/studio_motion_fx` (`PortraitMatte*`
   request/result, `LocalPortraitMatter` / `UnavailableLocalPortraitMatter`,
   background replacement helpers): zero `dart:io`; inference is claimed
   only when a named runner + model produced usable mattes.
2. **Linux local runner** `tools/local_matting/matte_portrait.py` + E2E
   harness: ONNX Runtime + **OpenCV Zoo PP-HumanSeg**
   `human_segmentation_pphumanseg_2023mar.onnx` (Apache-2.0) cached outside
   the repo at `/workspace/models/matting/`.
3. **Honesty boundaries**: Linux cloud-box E2E is proven here.
   True-device CoreML/NNAPI/DirectML paths, store packaging, and commercial
   matting APIs remain **unverified / not claimed**.

## Consequences

Parent verification re-runs analyze, package tests, and the real E2E
script. Default workbench UI wiring is deferred to a later assembly
increment.
