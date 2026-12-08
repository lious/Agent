# ADR 0581 · Phase 40 in/out marks restore + timeline ops / shortcuts coverage (t416u)

- Status: Accepted
- Date: 2026-12-08 (Asia/Shanghai)
- Branch: `feat/studio-foundation-20261125`
- Plan: `docs/studio/plan/phase-40-commercial-system-test-linux-web-android-v1.md` (v1.15)
- Depends on: ADR 0580
- Prior tip: `bbb7e31c7c9e48cc66cc36163919bf851f0644eb`

## Context

Owner t416u asked whether project restore failing to keep timeline In/Out
marks could be fixed, whether macOS interaction / cross-platform shortcuts /
multi-platform collaboration / timeline combo (undo/redo) were covered.
Sequence `markers` already serialized; the gap was specifically
`DesktopWorkbenchSession.inPointUs` / `outPointUs`.

## Decision

1. **Product fix:** serialize `inPointUs`/`outPointUs` in `toProjectJson`,
   restore with non-negative validation in `restoreProjectJson`, and include
   them in `_Snapshot` / `_snap` / `_restore` so timeline undo/redo does not
   wipe marks. `bindDraft` still clears marks (new draft bind).
2. Flip gap asserts to **positive** round-trip; refuse negative restore.
3. Add commercial combo UI/session test (insert→marks→split→undo/redo→delete→
   restore JSON). No fake drag. Ripple/roll/slip/slide remain in specialized
   suites — not inflated into plan-tap promotions.
4. Add host-agnostic platform shortcut tests via `DesktopInteractionPlatform`
   overrides (macOS Cmd vs Linux/Windows Ctrl) so macOS map is covered without
   a live macOS runner. Interchange Premiere-style labels already covered in
   `keymap_catalog_test.dart`.
5. Cross-device: inventory existing
   `packages/studio_model_runtime/test/cross_device_handoff_test.dart` as
   `covered_unit_cross_device_handoff` — **not** XD/I-058 acceptance.
6. Do **not** promote remaining 8 plan-tap titles; do **not** implement Web
   encode; acceptancePolicy stays all false.

## Verified counts (Asia/Shanghai)

| Suite | Result |
| --- | --- |
| commercial folder (`test/commercial`) | **65/65 (+1 skipped)** |
| web commercial combined | **14/14** |
| cross-device handoff unit | **21/21** |
| estimated full directed + commercial | **383/383 (+1 skipped)** (prior 372 + 11 new commercial cases) |

UI interaction matrix unchanged: **106** multi-step / **8** plan-tap.

## Consequences

Marks restore gap closed for project JSON. Cold OS reopen, I-010, I-023,
真机, store, paid, Web encode, XD formal, plan-tap×8, KVM_HOST_BUG remain.
Density campaign (t417u/t418u) follows as ADR 0582+.
