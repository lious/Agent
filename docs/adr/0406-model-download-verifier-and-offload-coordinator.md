# ADR 0406 — Model Download Verifier & Offload Coordinator (8.03)

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 8.03
- Baseline tip before cherry-pick: `86891dbdf8586bfc8144414a1ef77007bc8c3aab`
- Source commit (teammate clone, unchanged): `bb8f9c6191b1c9e690c8306b82b8cb0f27d37d6a`

## Context

Increments 7.01–7.03 and 8.01–8.02 introduce local open-source models that
must be downloaded on demand and may be offloaded to a same-session desktop
peer. We need a **Web-safe planning / integrity / lease protocol** before any
real multi-device transport layer is claimed.

## Decision

Extend pure Dart `packages/studio_model_runtime` (still zero `dart:io`, no
third-party runtime deps, no weights in git):

1. **`ModelDownloadPlanner` / `ModelDownloadChunk` / `ModelDownloadSession` /
   `ModelIntegrityVerifier`** — resumable chunk plans, pre-download linkage
   to `ModelCacheEvictionPlanner` (exact `shortfallBytes` on refusal),
   pure-Dart SHA-256 verification with `quarantined` cleanup on digest
   mismatch, deterministic state machine + canonical JSON round-trips.
2. **`RemoteOffloadSessionCoordinator`** — explicit `now` heartbeats and
   lease timeouts; peer selection by capability / load / memory / peerId;
   offline or timed-out peers fall back to local downshift or bilingual
   honest unavailability; idempotent `requestId`; cancel releases load and
   surfaces a progress snapshot.

## Honesty boundaries

This increment validates the **contract and scheduling protocol** under unit
tests. Real multi-device network transport, signed transfer channels, and
true-device offload measurements remain **unverified / not claimed**.

## Consequences

Parent verification re-runs analyze and the expanded package suite (69
tests). Settings / workbench UI wiring for download progress and offload
leases is deferred to a later assembly increment.
