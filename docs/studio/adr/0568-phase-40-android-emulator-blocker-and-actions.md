# ADR 0568 · Phase 40 Android emulator box blocker + standard Actions CI

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Branch: `feat/studio-foundation-20261125`
- Plan: `docs/studio/plan/phase-40-commercial-system-test-linux-web-android-v1.md` (v1.2)
- Depends on: ADR 0564, ADR 0567
- Tip at authoring: post-`b8d826ef`

## Context

Owner t406u: first fix Android emulator startup on the cloud box; if impossible, put Android tests on GitHub Actions. Prior ADR 0564 recorded KVM permission / TCG timeout probes without a booted guest.

## Decision

### Box diagnosis (this turn)

1. `/dev/kvm` exists (`root:pulse-access`, mode group rw). User `box` is in `pulse-access` in `/etc/group`, but many shells lack that supplementary group → `Permission denied` on open unless `sg pulse-access`.
2. Under `sg pulse-access`, `emulator -accel-check` reports **KVM usable**, and qemu starts with `-accel on`.
3. Guest still does **not** boot: host `dmesg` shows `kernel BUG at arch/x86/kvm/x86.c:689` / `kvm_spurious_fault` / `kvm_arch_vcpu_create` (nested KVM). qemu sits ~0% CPU; `adb devices` stays **offline** for 8+ minutes. Status: **`KVM_HOST_BUG`**. Box AVD is not bootable.
4. TCG was not re-burned unboundedly (prior BOOT_TIMEOUT at 150s while guest was still early; remaining budget after KVM diagnosis used for Actions). `start_emulator.sh` now uses `sg pulse-access` when needed and fail-closes on `KVM_HOST_BUG`.

### GitHub Actions (standard runners only)

Add `tools/3platform/github-workflows/android-commercial.yml (install to `.github/workflows/` once a token has `workflow` scope)` on `ubuntu-latest` only (public repo; **no** larger runners):

- Job `harness-unit-and-apk`: analyze + `flutter test` (widget + commercial, no AVD) + `flutter build apk --debug` artifact.
- Job `emulator-integration`: API 34 google_apis x86_64 via `reactivecircus/android-emulator-runner`, loopback compute server + `adb reverse` + `integration_test/loopback_session_test.dart`.
- Triggers: `workflow_dispatch` and path-filtered push on `feat/studio-foundation-20261125`.

## Workflow path note

The YAML is shipped under `tools/3platform/github-workflows/` because the active `gh` OAuth token lacks the `workflow` scope required to push `.github/workflows/*`. Copy into `.github/workflows/` with a scoped credential to enable runs.

## Consequences

- Box Android runtime remains a **launch gap** (`GAP-android-emulator` / `KVM_HOST_BUG`).
- CI can exercise Android harness unit tests, APK build, and (on Actions hardware) emulator integration.
- **Actions emulator ≠ official 真机 acceptance**; I-010 / I-023 / paid / store stay unmarked.
- iOS / Windows / macOS Actions remain docs-only follow-on (t403u).
