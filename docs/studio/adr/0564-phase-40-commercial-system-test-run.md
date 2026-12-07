# ADR 0564 · Phase 40 commercial system-test run (Linux / Web / Android)

- Status: Accepted (evidence record; **not** official acceptance pass)
- Date: 2026-12-07 (Asia/Shanghai)
- Branch: `feat/studio-foundation-20261125`
- Plan: `docs/studio/plan/phase-40-commercial-system-test-linux-web-android-v1.md`
- Depends on: ADR 0562, ADR 0563
- Tip at report authoring: `724b66cfc1321be0b08ccd055f5a4a97db700667`

## Context

Execute the Phase 40 program: regression baseline, CST-W1 evidence, Linux bake spot, Android APK, emulator attempt with time cap. Do not mark I-010 / I-023 / 真机 / store / paid-API complete.

## Results (Asia/Shanghai wall times around 2026-12-07 18:13:45 CST)

| Gate | Result |
| --- | --- |
| `flutter analyze` document + editor_ui + studio_web + studio_demo + android_harness | **0 issues** |
| Directed workbench (from `packages/studio_editor_ui`, phase10 **workbench** + phase11–37 + …) | **311/311** |
| `apps/studio_web` tests | **18/18** (16 baseline + 2 CST-W1) |
| `dart test packages/studio_document` | **870/870** |
| pytest s10 guardrails | **44/44** |
| `flutter build web --debug` | **exit 0** |
| `flutter build linux --debug` (`apps/studio_demo`) | **exit 0** |
| `flutter build apk --debug` (`apps/studio_android_harness`) | **exit 0** → `app-debug.apk` sha256 `9edcd9bd83c6df36db4cf95f454357d3aadac96779a0e6d8ef72e197770da47d` |
| `ffmpeg_multi_input_bake_e2e.sh` (CST-08) | **E2E OK**; `mismatch_code=EXPORT_BAKE_MULTI_INPUT_INHOMOGENEOUS` |
| I-023 probes (`studio_clock_probe` + `studio_downmix_probe`) | **6/6**; underrun/20ms **not claimed** (`underrunResolvedClaimed` / `underrunResolved` false) |
| Android emulator KVM (`start_emulator.sh`) | **blocked**: `/dev/kvm` not RW for box; `EMULATOR_DIED accel=on` |
| Android emulator TCG (`--accel=off`, 150s boot timeout) | **blocked**: `BOOT_TIMEOUT`; device briefly listed then stopped; **no** integration_test claimed |

## Launch blockers (remain open)

1. **Web local encode** — `UnavailableRenderExecutor` / `RENDER_EXECUTOR_UNAVAILABLE` (CST-W1; ADR 0563).
2. **I-023** Pulse underrun / 60s A-V ≤20ms — probes honest; not closed.
3. **I-010** formal + real-device typography — not marked complete.
4. **Android emulator runtime** — APK builds; booted integration_test not obtained this turn (KVM perms + TCG boot timeout).
5. **真机 / 商店 / 付费** — out of scope; not claimed.

## Cross-platform common issues

- No new product defect fix required this turn beyond documenting Web encode refuse (shared semantic: never invent encode success on a host without an executor).
- Shared caption/export fail-closed paths remained green under regression (overlap, hand-edit lock, inhomogeneous multi-input bake).

## Consequences

Continue Phase 40 only if owner asks: longer Android TCG boot, more bake E2E matrix, or Linux Pulse soak. ADR **0561** still unused (LockedCue bridge reserved).
