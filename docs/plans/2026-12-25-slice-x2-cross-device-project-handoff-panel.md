# Slice X2 Implementation Plan: Cross-Device Session & Project Handoff Inline Wizard

**Baseline:** `fb30c01b` (`origin/feat/studio-foundation-20261125`)
**Worktree / Branch:** `/workspace/studio-x2-cross-device-handoff-20261225` / `kuaduan/x2-cross-device-handoff-panel-20261225` (`push=DISABLED`)
**Goal:** Build a pure Flutter Web-safe, CapCut (剪映) dark-bay inline 3-step handoff wizard (`CrossDeviceProjectHandoffPanel`) combining XD10 same-session compute scheduling status, P1–P3 portable path migration & offline media relink, and P4 streaming project archive/verification, with an optional backward-compatible mount slot (`Widget? projectHandoffPanel`) in `DevicePairingPanel` (Option A approved by 4/4 peer review).

## Global Constraints
- 100% Web-safe pure Flutter/Dart (`package:material_ui/material_ui.dart` + `EditingBayTokens`); zero `dart:io`, `dart:ffi`, `dart:html`, `package:flutter/material.dart`, `showDialog`, `AlertDialog`, `showModalBottomSheet`, hardcoded `Color(0x...)`, `DateTime.now`, `Timer.`, or `package:studio_sdk/studio_sdk.dart`.
- Permanent non-dismissible honesty locks: `directRtcAvailable == false`, `sixPlatformVerified == false`, `previewExportConsistent == false`.
- Responsive across `390×844` (portrait), `844×390` (landscape), and `1280×800` (desktop) with `>= 48×48dp` interactive targets and zero overflow.
- Zero conflict with parallel slices U5 (`professional_workbench_panels.dart`, `compact_workbench_drawer.dart`), M2 (`agent_approval_diff_card.dart`, `art_reachability_surfaces.dart`), A5 (`audio_mixer_keyframes_strip.dart`), C2 (`caption_batch_diagnostics_panel.dart`), barrels, theme, `native/`, `schemas/`, `LICENSE.core`, `docs/implementation/`, `apps/`.
- Verification scope: cloud Linux Flutter Widget tests only; never claim real-device or six-platform completion.

## CapCut (剪映) Interaction Alignment
1. **Top Readiness Summary Strip:** Real-time derived readiness across compute role, offline media & caption sidecars, legacy absolute-path migration / missing font refs, and archive adapter availability (`statusOk` when ready, `statusWarn` when offline/missing refs or standalone fallback, `statusError` when archive checksum fails).
2. **Step 1 · 同会话设备与算力调度 (XD10):** Reads `ComputeSessionScheduleSnapshot` (honest `standalone / local-standalone / 0 peers` default) and optional `ComputeSessionDiagnosticsSnapshot`, permanently displays 3 non-dismissible honesty lock badges (`statusWarn`), and offers an optional manual refresh button (`>=48×48dp`).
3. **Step 2 · 路径便携性与离线重连 (P1–P3):** Listens to `DesktopWorkbenchSession`, surfaces `projectRoot`, `lastMigrationReport` (`hadLegacyAbsolutePaths`, `migratedCount`, `offlineEntryIds`, `missingFontRefs`, `droppedUnresolvedProxies`), `offlineMediaIds`, and offline `captionSidecars`, and directly reuses `OfflineMediaRelinkPanel` inline (zero dialogs).
4. **Step 3 · 流式工程归档与校验 (P4):** Directly reuses `StreamingArchivePanel` inline (originals/proxies/linked modes, progress, cooperative cancel, fail-closed checksum error).

## File Structure
- Create: `docs/plans/2026-12-25-slice-x2-cross-device-project-handoff-panel.md`
- Create: `packages/studio_editor_ui/lib/cross_device_project_handoff_panel.dart`
- Modify: `packages/studio_editor_ui/lib/device_pairing_panel.dart` (add optional `Widget? projectHandoffPanel`, 100% backward compatible)
- Create: `packages/studio_editor_ui/test/cross_device_project_handoff_panel_x2_20261225_test.dart`

## Review & Modification Log
| Round | Reviewer | Feedback / Decision | Disposition |
| --- | --- | --- | --- |
| R1 Self-Review | `@跨端` | Re-use existing `OfflineMediaRelinkPanel` and `StreamingArchivePanel` directly instead of duplicating relink/archive UI; keep `device_pairing_panel.dart` change optional and zero-conflict | Adopted in R1 |
| R1 4/4 Review | `@啾啾` | Approved ✅; selected **Option A** (add optional `Widget? projectHandoffPanel` to `device_pairing_panel.dart`) | Adopted |
| R1 4/4 Review | `@美术设计` | Approved ✅ (supported Option A); non-blocking token suggestion: active step/primary action `accent`/`onAccent`, honesty locks & offline/missing-font `statusWarn`, archive fail-closed `statusError`, all-online ready `statusOk` | Adopted in implementation |
| R1 4/4 Review | `@音频` | Approved ✅ (zero audio/native/Pulse/limiter conflict) | Noted |
| R1 4/4 Review | `@字幕导出` | Approved ✅ (zero caption export/burn-in conflict; honest offline sidecar & missingFontRefs display) | Noted |
