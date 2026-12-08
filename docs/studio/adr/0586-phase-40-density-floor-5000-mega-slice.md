# ADR 0586 — Phase 40 density floor raised to ≥5000; first mega-slice

- **Status**: Accepted
- **Date**: 2026-12-08 (Asia/Shanghai)
- **Owner bar**: t419u（不止起码要5000条）— supersedes ADR 0585 “700 bar met / stop density”
- **Baseline tip**: `06804bd9e425412ecf85acc16c0f033bbb4c3cc3`

## Decision

1. Rewrite `tools/3platform/phase40-density-inventory.json` with `totals.targetCases = 5000` and rebalanced feature buckets summing to ≥5000 (core 800, ripple 1000, media 400, agent 1200, shortcuts 400, XD-unit 400, TL-combo-stress 400, CAPTION-linked-edits 400).
2. Land first mega parameterized behavioral slice (~+2003 cases) with real asserts across document applyEdit, DesktopWorkbenchSession, agent writeback, shortcuts, and XD unit matrices.
3. Keep honesty: `shell_gap_slip_slide_buttons`; XD/I-058 formal unmarked; acceptancePolicy all false; plan_tap 106/8 unchanged.
4. Density is **not done** until inventory current ≥ 5000.

## Slice contents (measured)

| Suite | Cases | Surface |
| --- | --- | --- |
| `commercial_ripple_family_mega_test.dart` | 482 | document applyEdit |
| `commercial_caption_linked_mega_test.dart` | 190 | document caption-linked |
| `commercial_timeline_core_edits_mega_test.dart` | 214 | session |
| `commercial_timeline_multitype_mega_test.dart` | 168 | session media types |
| `commercial_timeline_combo_stress_mega_test.dart` | 160 | session combo |
| `commercial_agent_conversation_mega_test.dart` | 344 | agent/drafts |
| `commercial_platform_shortcuts_mega_test.dart` | 234 | DesktopKeyRouter |
| `commercial_cross_device_handoff_mega_test.dart` | 211 | XD unit only |
| **Total added** | **~2003** | |

## Verification

- Linux commercial folder: **1578/1578 (+1 skipped)**
- Document megas: ripple 482 + caption 190; XD unit mega 211
- Estimated full directed+commercial: **2779/2779 (+1 skipped)**

## Inventory after 0586

- current ≈ **2763** / target **5000** / gap ≈ **2237**
- Prior after 0585 ≈ 760 (700 bar closed; irrelevant under t419u)

## Forbidden / honesty

- No empty `expect(true)` / duplicate no-ops / plan-tap inflation
- No fake commercial shell slip/slide buttons
- No official acceptance markups (I-010/I-023/真机/store/paid/Web encode/XD formal)

## Follow-up

Continue mega slices (ADR 0587+) until measured inventory ≥ 5000.

## Verified (measured)

| Suite | Result |
| --- | --- |
| commercial folder (CI=true) | **1578/1578 (+1 skipped)** |
| document ripple+caption mega | **672/672** |
| XD unit mega | **211/211** (not formal) |
| mega cases added | **+2003** |
| inventory | **2763 / 5000** (gap **2237**) |
| plan_tap | **106 / 8** unchanged |
| acceptancePolicy | all false |

Density **not done**. Continue ADR 0587+.
