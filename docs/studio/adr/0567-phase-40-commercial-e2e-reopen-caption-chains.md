# ADR 0567 · Phase 40 commercial E2E reopen + caption-full chains

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Branch: `feat/studio-foundation-20261125`
- Plan: `docs/studio/plan/phase-40-commercial-system-test-linux-web-android-v1.md` (v1.1)
- Depends on: ADR 0566
- Tip at authoring: post-`668b0366`

## Context

After ADR 0566, CHAIN-import-edit-export-reopen and CHAIN-caption-full remained partial (seed/bake and cross-tab/goldens only). Owner bar (t404u) requires real operation paths, not L0 title inventory.

## Decision

1. Add `packages/studio_editor_ui/test/commercial/commercial_e2e_chains_linux_test.dart`:
   - **CHAIN-import-edit-export-reopen**: split edit → finisher bake plan → CapturingRenderExecutor execute → CreationDraftsCodec save → `restoreProjectJson` → re-plan → re-execute with equal filter graphs. In-process restore (not a cold OS process); bake controller fields are not auto-hydrated from JSON (re-plan required).
   - **CHAIN-caption-full**: FoundationApp hand-edit cue + list label → WorkspaceProjectCommandPort ASR refuse/gap-append → CaptionQaEngine overlap + AutoFixer skippedUserEdited → CaptionFormats ASS font policy refuse/substitute warnings; plus workbench panels p8→p11→p22 burnin ASS.
2. Extend Web commercial drafts test: project payload (clips + finisherBake) survives browser storage reopen without claiming encode.

## Consequences

Linux chains marked covered for reopen and caption-full at commercial E2E depth available in-cloud. Explicit gaps unchanged: Web encode, Android AVD, I-010 device typography, I-023, store/paid, iOS/Win/mac Actions follow-on. L0 inventory is not relabeled as commercial-complete.
