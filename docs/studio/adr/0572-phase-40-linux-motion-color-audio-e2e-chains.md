# ADR 0572 · Phase 40 Linux E2E: motion stabilize, color grade, audio duck/loudness

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Branch: `feat/studio-foundation-20261125`
- Plan: `docs/studio/plan/phase-40-commercial-system-test-linux-web-android-v1.md` (v1.6)
- Depends on: ADR 0571
- Tip at authoring: post-`e9ee632e`

## Context

Owner t411u: unfinished Linux end-to-end must continue. After ADR 0571, most of
114 phase titles remained L0 inventory-only. Delivery-prep / primary-tab-plans /
caption / reopen / bake / mixer / proxy / AI writeback already landed.

## Decision

Add three coherent product workbench chains in
`commercial_e2e_more_chains_linux_test.dart`:

1. **CHAIN-motion-stabilize**: `p18-stab-plan` (+ gimbal profile) → `p29-deskew-plan`
   (+ cw preset) → `p36-bake-plan`.
2. **CHAIN-color-grade**: `p14-grade-preview` (+ sky qualifier) → `p16-lut-preview`
   (+ warm vintage) → `p34-exposure-plan` → bake plan.
3. **CHAIN-audio-duck-loudness**: `p15-duck-compile` → `p6-lufs-youtube` →
   `p12-loudness-preset-youtube` compliance badge. Honest: `reviewClaimed=false`;
   not I-023 Pulse underrun closeout.

Not cold OS restart. Not I-010 typography/device. Not Web encode.

## Consequences

Commercial suite grows; most of 114 titles still inventory-only. Matrix marks
touched titles as `covered_commercial_e2e_partial`.
