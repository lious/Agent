# ADR 0583 · Phase 40 density — ripple family + Agent conversation slice (t418u)

- Status: Accepted
- Date: 2026-12-08 (Asia/Shanghai)
- Branch: `feat/studio-foundation-20261125`
- Plan: v1.17
- Depends on: ADR 0582
- Prior tip: `ab8b60872a779792d91c5ea0e699fd7a502ecd87`

## Context

Density inventory still showed large gaps on **TL-ripple-roll-slip-slide**
(target 200) and **AGENT-writeback-conversation** (target 150). Specialized
FoundationApp UI tests exist but are ffmpeg-heavy and mostly one-case-per-file.

## Decision

1. Add `packages/studio_document/test/commercial_ripple_family_dense_test.dart`
   — parameterized **applyEdit** coverage for slip/roll/slide/ripple-delete/
   trim/locks (**document_algebra_surface**). Record honesty note that
   commercial DesktopWorkbenchSession shell lacks slip/slide buttons
   (FoundationApp has `Key('slip')`/`Key('slide')`).
2. Add `commercial_agent_conversation_dense2_test.dart` — creation-hub CRUD/
   search × kinds, draft+writeback round-trip, multi-asset, ASR revise.
3. Add `commercial_timeline_lock_extract_dense_test.dart` — session extract/
   delete/lock refuse (session_surface ripple-adjacent).
4. Do **not** inflate plan-tap; acceptancePolicy stays false; no Web encode.

## Verified counts

| Suite | Result |
| --- | --- |
| commercial (`studio_editor_ui/test/commercial`) | **287/287 (+1 skipped)** (+117 vs 0582) |
| document ripple family dense | **101/101** |
| estimated full directed + commercial | **605/605 (+1 skipped)** (488+117) |

## Inventory (approx after 0583)

| Feature | Target | After ≈ | Gap ≈ |
| --- | --- | --- | --- |
| TL-ripple-roll-slip-slide | 200 | 117 | 83 |
| AGENT-writeback | 150 | 152 | 0 (met) |
| TL-core-edits | 150 | 102 | 48 |
| Others | — | see inventory JSON | remaining |

## Consequences

AGENT target met this slice. Ripple family still short of 200; commercial
shell slip/slide UI E2E still blocked without Desktop shell keys / without
re-running ffmpeg Foundation paths as fake taps. Launch checklist still red.
