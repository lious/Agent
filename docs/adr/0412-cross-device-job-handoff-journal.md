# ADR 0412 — Cross-device AI/render job handoff journal

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 9.04 / @跨端

## Context

Long-running local AI and render jobs need seamless takeover when a peer
goes offline, without redoing finished shards or inventing cloud sync.

## Decision

1. **`JobCheckpointSnapshot`** records staged/sharded progress for ASR,
   matting, denoise, translation, and render export with pure-Dart SHA-256
   artifact fingerprints (failed digests refuse completion).
2. **`CrossDeviceJobJournal`** idempotently replays offline events (duplicate
   `eventId` never rewinds), prefers higher monotonic versions, and
   fail-closes completed→incomplete regressions.
3. **`CrossDeviceHandoffCoordinator`** uses explicit `now` heartbeats/leases;
   an eligible online peer resumes from the latest verified checkpoint; late
   writes from the old holder are rejected; with no peer, status stays
   `handoffPending` (`NO_ELIGIBLE_PEER`) while preserving the checkpoint.

## Consequences

- `packages/studio_model_runtime` remains zero `dart:io` and zero third-party
  runtime dependencies.
- Does not modify `studio_editor_ui`, ledgers, `LICENSE.core`, SQLite v9, or
  claim a reserved ADR number in the source slice.
