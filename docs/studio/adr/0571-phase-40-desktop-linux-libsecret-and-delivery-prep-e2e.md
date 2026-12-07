# ADR 0571 · Phase 40: desktop Linux libsecret fix + delivery-prep E2E

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Branch: `feat/studio-foundation-20261125`
- Plan: `docs/studio/plan/phase-40-commercial-system-test-linux-web-android-v1.md` (v1.5)
- Depends on: ADR 0570
- Tip at authoring: post-`0b07d4a7`

## Context

Desktop-commercial run `47824920101`: Windows/macOS jobs succeeded; Linux job failed at
`flutter build linux --debug` for `apps/studio_demo` with CMake error
`The following required packages were not found: - libsecret-1>=0.18.4`
from `flutter_secure_storage_linux` (`pkg_check_modules`). Commercial widget tests on
that job had already run. Owner t411u still requires unfinished Linux E2E to continue.

## Decision

1. **desktop-commercial Linux apt deps**: add `libsecret-1-dev` alongside existing
   clang/cmake/ninja/pkg-config/libgtk-3-dev/liblzma-dev. Root cause was missing
   development package for `libsecret`, not a studio_demo CMakeLists defect and not
   absence of the entire Linux platform tree (linux/ already in-tree).
2. **Linux E2E**: add `CHAIN-delivery-prep` — brand starter/apply → look plan → QC
   analyze → publish build → project archive → delivery matrix → finisher bake plan.
   Coherent pre-delivery product path; not a grab-bag of unrelated filters; not
   I-010/I-023/真机 closeout.
3. Most of 114 phase titles remain L0 inventory-only.

## Consequences

One desktop-commercial verification run after push. Android/iOS green runs are left alone.
Desktop/CI success ≠ store/真机/paid. Web encode still unimplemented.
