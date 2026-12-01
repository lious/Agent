# S10 XD-008 collaborative edit protocol binding (Increment 4.79)

This supplement binds the official joint-editing rule in
`docs/addenda/multidevice-v1.md` (single-writer lease, revision /
read-set CAS, 冲突显示/重提, no LWW, no CRDT, workers cannot edit
the project) to a concrete, web-safe code layer.

It does not change official XD-008 status (`planned`) or
`verifiedScopeOrRemaining`, does not bump SQLite `user_version`
past 9, and does not introduce an `edit_proposals` table.

## Envelope

A proposal is identified by `proposalId` plus an `idempotencyKey`.
It names `actorDeviceId`, `actorKind` (`editor` or `worker`),
`baseRevision`, and a logical clock used only to order auto-merges
deterministically. Optional `parentProposalId` records a rebase or
manual merge.

## Intents and targets

- `RenameTitleIntent` writes `projectTitle`.
- `UpsertCaptionsIntent` writes per-cue caption or `aiWriteback`
  targets (range-aware). It is not a full caption-store overwrite
  at classify time; materialization unions the patch into the
  current store via official `SetCaptions`.
- `UpsertMarkersIntent` writes per-marker targets and materializes
  through official `SetMarkers`.
- `ApplyOperationIntent` wraps an official `EditOperation`. Known
  clip / parameter / audio operations get precise write sets;
  unknown operations occupy the document-wide target so they cannot
  silently interleave.

Structural clip edits on the same clip overlap. Parameter edits
overlap only when the parameter name matches. A structural clip
edit does not overlap a parameter edit on that clip.

## Classification

Against the collaboration journal since `baseRevision`, plus any
still-open pending proposals:

- disjoint sets → `autoMerge` (apply at the current revision)
- overlapping ids or ranges → `TARGET_OVERLAP` / `RANGE_OVERLAP`
- AI writeback vs manual captions → `FIELD_LOCKED`
- missing journal coverage for intervening revisions → `READSET_STALE`
- already recorded idempotency key, same payload → no-op
- already recorded key, different payload → `IDEMPOTENCY_KEY_REUSED`

## Resolution

`acceptLocal` keeps the local document and records the remote
proposal as rejected (reconnect replay is then a no-op).
`acceptRemote` applies the remote intent in one command-stack
transaction. `rebaseProposal` issues a child proposal at the
current revision and re-classifies. `manualMerge` requires an
explicit merged intent and applies it in one transaction.

## Storage

Proposals, the writer lease, the apply journal, and the audit trail
live in the in-memory `CollabSession` (and later a session
coordinator). They are not written into SQLite in this increment.
