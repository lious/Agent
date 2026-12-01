# ADR 0362 — XD-008 collaborative edit proposals and conflict integration

## Status

Accepted for Increment 4.79 (t213u). Owner grant t170u / t189u / t190u /
t199u / t204u / t205u / t208u and the explicit t213u request to
「先补完 XD-008等可以写出来的代码，并且把规划文档里可做代码实现的都先写好代码，验证的事情后面，我理解包含订阅在内都是可以做的」
authorize this increment. This increment lands the XD-008 *code layer*
only. Official XD counts stay `0 complete / 8 partial / 1 planned / 1 blocked`
and XD-008 stays `planned`. This increment does not invent official
V-017 file digests, does not claim commercial license clearance, does
not mark I-016, I-017, I-018, or I-019 complete or partial, and does
not start typography, XD v1.8, schema v10, or I-004 attach.

## Context

Official joint-editing rules in `docs/addenda/multidevice-v1.md` say
the same Session may run parallel compute and candidates, but that is
not lock-free multi-writer project editing. Official project edits go
through a single-writer lease plus revision / read-set CAS. Conflicts
are displayed and the proposal is re-submitted (冲突显示/重提). Workers
cannot edit the project directly. Last-writer-wins and CRDT claims
are forbidden.

I-005 already has a DEV-PURE `ConflictReplanAdmission` probe that
admits `REVISION_CONFLICT` / `READSET_STALE` / `FIELD_LOCKED` only
after candidate retain + replan + preview. This increment does not
rewrite that frozen probe. Official `EditOperation` / `applyEdit` /
`ProjectCommandPort` remain the only mutation algebra. SQLite
`user_version` stays 9; an `edit_proposals` table is not merged.

Official V-017 remainingAcceptance stays exactly:
4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。

Official V-025 remainingAcceptance stays exactly:
已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。

## Decision

1. Add a web-safe package `packages/studio_collab_edit` with zero
   `dart:io` so Linux desktop and Web share the same core.
2. Represent a proposal as an envelope: proposal id, idempotency key,
   actor device id, actor kind (`editor` | `worker`), base revision,
   logical clock (Lamport-style ordering only, not a CRDT merge),
   and a `CollabIntent` (`ApplyOperation`, `UpsertCaptions`,
   `UpsertMarkers`, `RenameTitle`).
3. Classify conflicts deterministically:
   - non-overlapping write/read sets auto-merge in logical-clock order;
   - same clip / track / marker / parameter, or overlapping caption
     ranges, become an explicit conflict;
   - automatic AI writebacks that overlap manual captions are
     `FIELD_LOCKED`;
   - a journal gap (out-of-band revision) is `READSET_STALE`;
   - workers cannot apply directly (`WORKER_DIRECT_EDIT_FORBIDDEN`);
   - apply requires the single-writer lease.
4. Resolve only with explicit strategies: `acceptLocal`,
   `acceptRemote`, `manualMerge`, `rebaseProposal`. Each resolution
   writes an audit record. There is no silent LWW overwrite (no LWW, no CRDT).
5. Apply is one `ProjectCommandPort` / `CollabProjectPort` transaction
   and one undo/redo entry. Duplicate delivery of the same
   idempotency key is a no-op, including after a later local undo.
   A reused key with a different payload is `IDEMPOTENCY_KEY_REUSED`.
6. Wire `EditorCollabEditController` and `CollabEditPanel` into
   `studio_editor_ui` (FoundationApp) and `apps/studio_web`
   (WebStudioApp) so proposals and conflicts are inspectable on
   Linux and Web.
7. Keep official 87-task counts and official XD counts unchanged.
   The remaining code-implementable roadmap, including subscription
   / entitlement / billing, is recorded as Increments 4.80+.

## Consequences

- Cross-device joint editing can be exercised in-process (and later
  against a session coordinator) without waiting for a physical
  XD-010 device cycle.
- Schema v10 and typography remain unstarted.
- Real multi-device acceptance, store receipts, and paid APIs stay
  out of this increment.
