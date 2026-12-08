# Cold reopen / restore inventory (ADR 0590)

Timezone: Asia/Shanghai. Label added by ADR 0590: `covered_cloud_process_reopen`.
reviewClaimed=false; `acceptancePolicy.markColdReopenComplete=false`.
**≠ OS cold start / desktop app relaunch / 真机.**

| Surface | Path | Boundary simulated | Asserts | Cold OS? |
| --- | --- | --- | --- | --- |
| Marks round-trip (ADR 0581) | `commercial_ui_gap_asserts_linux_test.dart` | in-process dispose/restore | in/out marks | no |
| Separate-process probe (ADR 0574/0575/0579) | `project_reopen_probe_harness_test.dart` + depth/depth4/strict spawners | new `flutter test` OS process | clip ids, media ids | no |
| Import→edit→export→reopen chain | `commercial_e2e_chains_linux_test.dart` | drafts storage dispose | reopen/revision | no |
| I-025 six-clip reopen | `packages/studio_sdk/test/i025_sixty_second_six_clip_reopen_test.dart` | SDK reopen | six clips | no |
| **ADR 0590** | `commercial_cold_reopen_process_harness_test.dart` + `process_reopen_probe_child_test.dart` | disk JSON → dispose → new OS process fresh session | clips (slip sourceInUs, slide timing), selection, tracks mute, 4 media types (video/audio/image/prefab), markers, keyframes, playhead, in/out, undo/redo cleared; 14 corrupt variants + truncated refused, state kept | **no** |

## Undo policy (documented)

`toProjectJson` does not serialize `_undo` / `_redo`. `restoreProjectJson`
explicitly `_undo.clear(); _redo.clear();`. Cold/process reopen therefore
starts with an **empty undo stack by design**, not a defect.
