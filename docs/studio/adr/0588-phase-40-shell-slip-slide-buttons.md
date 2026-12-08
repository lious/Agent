# ADR 0588 — Close shell_gap_slip_slide_buttons

- **Status**: Accepted
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Owner bar**: t419u / prior honesty gap
- **Depends on**: ADR 0587 (density floor met)
- **Prior tip**: `f9a8abd38fd71c2eb23e31b0bf8865345e2e2c5a`

## Decision

1. Wire **Slip** / **Slide** into commercial `DesktopWorkbenchSession` with
   document/[SlipClip]/[SlideClip] semantics (session µs surface).
2. Expose `Key('slip')` / `Key('slide')` on `DesktopWorkbenchShell` transport row.
3. Add commercial UI click tests with undo/redo + refuse paths.
4. Clear `shell_gap_slip_slide_buttons` honesty notes; **do not** mark official
   launch acceptance (I-010/I-023/真机/store/paid/Web encode/XD formal).

## Semantics

| Op | Behavior |
| --- | --- |
| `slipSelected` | Timeline start/duration fixed; `sourceInUs` shifts; refuse sourceIn &lt; 0 |
| `slideSelected` | Single selection; requires abutting left+right on same track; positive delta moves mid later (extend left out / shorten right in); source unchanged |

## Verified

| Suite | Result |
| --- | --- |
| `commercial_shell_slip_slide_ui_test.dart` | **6/6** |
| Keys present | `Key(slip)`, `Key(slide)` |
| acceptancePolicy | still all false |
| plan_tap | **106 / 8** unchanged |

## Consequences

Commercial shell can exercise slip/slide without pretending FoundationApp-only
coverage. Launch blockers remain open.
