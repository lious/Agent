# Increment 4.79 reviews

Official V-017 remainingAcceptance stays exactly:
4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。

Official V-025 remainingAcceptance stays exactly:
已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。

## 1. Contract / architecture

The new `packages/studio_collab_edit` package is web-safe (zero
`dart:io` under `lib/`) and is the only new mutation path for
cross-device proposals. It reuses official `EditOperation` /
`applyEdit` / `ProjectCommandPort` through `CollabProjectPort`.
Workers may submit proposals; only a writer-lease holder applies.
There is no CRDT merge function and no last-writer-wins path:
overlapping targets become `TARGET_OVERLAP`, `RANGE_OVERLAP`,
`FIELD_LOCKED`, or `READSET_STALE`, and the user must pick
`acceptLocal`, `acceptRemote`, `manualMerge`, or `rebaseProposal`.
SQLite `user_version` stays 9; no `edit_proposals` table was
added. I-005 `ConflictReplanAdmission` was not rewritten.
`CollabEditPanel` is a `dart:io`-free editor_ui library mounted in
FoundationApp and WebStudioApp.

## 2. Concurrency / idempotency / edge-cases

`CollabSession` serializes ingest, resolve, undo, and redo on a
single future chain. Duplicate delivery of an idempotency key is a
no-op even after a later local undo. A reused key with a different
payload is `IDEMPOTENCY_KEY_REUSED`. Journal coverage is required
before a stale-base auto-merge; a gap is `READSET_STALE` and needs
an explicit rebase. Two devices cannot hold the same
`WriterLeaseLedger`. Auto-merge of disjoint caption / title /
parameter writes was tested, as were overlapping ranges, same-clip
structural edits, AI writeback vs manual captions, worker-direct
refusal, parked proposals without a lease, and single-transaction
undo/redo.

## 3. Redlines / static-analysis

`dart analyze packages/studio_collab_edit` reported 0 issues.
`flutter analyze packages/studio_editor_ui` reported 0 issues.
`flutter analyze apps/studio_web` reported 0 issues.
`dart test packages/studio_collab_edit` passed 16/16.
`flutter test packages/studio_editor_ui/test/collab_edit_panel_test.dart`
passed 2/2. The new Python guardrail
`tools/tests/test_s10_xd008_collab_edit_guardrail.py` covers
counts, remainingAcceptance, LICENSE.core, user_version=9, frozen
prior guardrails vs base `68e9eea5a4622e067b3c20a164377798f3db31dc`,
and the four resolution strategies. Official 87-task counts stay
0/62/12/13. Official XD counts stay 0/8/1/1 and XD-008 stays
`planned`. I-016–I-019 stay planned. Typography, schema v10, and
I-004 attach were not started. Weight files and build outputs were
not committed.
