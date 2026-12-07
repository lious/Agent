# ADR 0570 · Phase 40 CI follow-up: SQLite escape on Actions + Android emu cwd

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Branch: `feat/studio-foundation-20261125`
- Plan: `docs/studio/plan/phase-40-commercial-system-test-linux-web-android-v1.md` (v1.4)
- Depends on: ADR 0569
- Tip at authoring: post-`1903ffa1`

## Context

After ADR 0569:

1. Android Actions run `47822084292`: unit+debug APK **passed** (obsolete `tools` package fix held). Emulator integration **failed** because `reactivecircus/android-emulator-runner` executes each `script:` line in a **fresh shell**, so `cd apps/studio_android_harness` did not apply to `flutter test` (looked for repo-root `integration_test/…`, missing).
2. Desktop (`47822099910`) and iOS Simulator (`47822105157`) commercial jobs failed on `CHAIN-caption-full` with `SQLITE_RUNTIME_NOT_APPROVED` — GH Actions Flutter `sqlite3` binaries are not the pinned approved provenance used on the Linux box.
3. Owner t411u still requires Linux unfinished E2E to continue.

## Decision

1. **Android emu script**: set `working-directory: apps/studio_android_harness` on `android-emulator-runner` (and keep `adb` reverse before `flutter test`). Actions emulator success still ≠ 真机.
2. **StudioWorkspace.open**: forward optional `allowUnqualifiedSqliteForDevelopment` to `DocumentRepository.open`. Commercial caption FoundationApp E2E sets it only when `Platform.environment['CI'] == 'true'`; local box keeps the strict gate.
3. **Linux E2E**: add `CHAIN-primary-tab-plans` (reframe / silence / cleanup / dynaudnorm / exposure / matrix / bake across tabs). Still not per-feature full E2E for all 114 titles; still not cold OS process restart; I-010 / I-023 unmarked.

## Consequences

Re-verify with exactly one Android Actions run after push (concurrency `cancel-in-progress`). Desktop/iOS workflows re-run commercial suite. Gaps remain: Web encode, box AVD KVM_HOST_BUG, inventory-only surfaces, 真机 / store / paid.
