# ADR 0569 · Phase 40 full-test push: Linux E2E expansion + multiplatform CI

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Branch: `feat/studio-foundation-20261125`
- Plan: `docs/studio/plan/phase-40-commercial-system-test-linux-web-android-v1.md` (v1.3)
- Depends on: ADR 0567, ADR 0568
- Tip at authoring: post-`ef81a335`

## Context

Owner t410u asked to advance full-platform testing (add iOS/Windows/macOS Actions and continue automatable chains). Owner t411u required unfinished **Linux** E2E to continue, not only CI for other platforms. Android Actions run 47820289347 failed: `sdkmanager` could not find obsolete package `tools` (default of `android-actions/setup-android@v3`).

## Decision

1. **Linux E2E expansion** (`commercial_e2e_more_chains_linux_test.dart`):
   - CHAIN-proxy-qa-prefab: prefer-proxy → prerender → high-res proxy → p19 proxy plan → prefab apply → QA erase evaluate.
   - CHAIN-ai-writeback: ASR run → apply → undo → redo on AiWorkbenchActionPanel.
   - Closer-to-cold reopen: dispose session + drafts, InMemoryDraftsStorage codec round-trip, restore (still same OS process; not Flutter-engine cold start).
   - Mixer→bake: p20 cleanup plan → p36 bake graphs + fingerprint.
   - L0 114-title inventory remains entry coverage only — not per-feature full E2E.

2. **Android CI fix**: set `android-actions/setup-android@v3` `packages: platform-tools` (drop obsolete `tools`).

3. **Multiplatform standard Actions** (no larger runners):
   - `.github/workflows/desktop-commercial.yml` — ubuntu/windows/macos-latest: commercial editor tests + studio_demo debug build (windows/macos via CI-only `flutter create --platforms=`).
   - `.github/workflows/ios-simulator-commercial.yml` — macos-latest: commercial tests + `flutter build ios --simulator --no-codesign`.
   - Simulator/desktop CI ≠ 真机 / store / paid acceptance.

4. **Web**: keep encode fail-closed; add capability-note assertion (no executor implementation).

## Consequences

Box Android AVD remains `KVM_HOST_BUG`. I-010 / I-023 / 真机 / paid / store stay unmarked. Linux still has inventory-only surfaces among the 114 titles; cold OS process restart and real-device typography remain gaps.
