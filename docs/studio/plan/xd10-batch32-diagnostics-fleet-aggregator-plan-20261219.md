# XD10 Batch 32: Pure-Dart Web-Safe `ComputeSessionDiagnosticsFleetAggregator` Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:test-driven-development` and `superpowers:verification-before-completion` once 4/4 peer review approves this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a pure-Dart, Web-safe, stateless fleet diagnostics aggregator (`ComputeSessionDiagnosticsFleetAggregator`) in `packages/studio_peer_ui/lib/compute_session_diagnostics_fleet_aggregator.dart` that transforms a `ComputeSessionDiagnosticsRemoteState` (Batch 31) and an explicit `nowMs` clock reading into an immutable, deterministically ordered, SHA-256 tamper-evident `ComputeSessionDiagnosticsFleetSummary` (`schemaVersion: 'studio.computeSessionDiagnosticsFleetSummary.v1'`) with per-peer freshness/clock-skew classification and fail-closed policy invariants.

**Architecture:** Consumes `ComputeSessionDiagnosticsRemoteState` (`latestBySender`, `highWaterSequenceBySender`, `acceptedEnvelopeCount`, `rejectedEnvelopeCount`, `isClosed`) and `ComputeSessionDiagnosticsWireEnvelope` (`senderPeerId`, `sequenceNumber`, `emittedAtMs`, `snapshotDigest`, `snapshotJson`) directly from Batch 31 and Batch 30 without mutating either class or touching `studio_peer_ui.dart` barrel. Evaluates every sender deterministically in lexicographic `senderPeerId` order using explicit `nowMs` (zero `DateTime.now()`, zero `Timer.`), classifies liveness (`fresh` / `stale` / `clockSkewed`), extracts snapshot health/capability summary fields fail-closed, verifies `directRtcAvailable == false`, and computes a canonical JSON + SHA-256 `summaryDigest` via `package:crypto/crypto.dart`.

**Tech Stack:** Dart 3 (`packages/studio_peer_ui`), `package:crypto/crypto.dart`, `flutter_test` (cloud Linux host test口径).

## Global Constraints

- **Base commit:** `234899c8` (`origin/feat/studio-foundation-20261125`).
- **Pure-Dart Web-safe boundary:** Zero `dart:io`, `dart:ffi`, `package:flutter/`, `studio_peer_io`, `studio_editor_ui`, `DateTime.now`, or `Timer.` in the new library and test files.
- **Direct RTC policy invariant:** `directRtcAvailable == false` remains locked; any peer envelope claiming `directRtcAvailable != false` in `snapshotJson` marks the fleet summary `policyViolationCount > 0` and downgrades overall fleet status to `degraded` (fail-closed, never bypassed).
- **Platform claim honesty:** Verification runs on cloud Linux local Dart/Flutter tests only; never claims Windows/macOS/Web/iOS/Android real-device completion; `I-016～I-019` remain `planned`, `I-020` remains `partial`.
- **Zero untouched boundaries:** Zero edits to `packages/studio_peer_ui/lib/studio_peer_ui.dart` barrel, `packages/studio_editor_ui/`, `packages/studio_document/`, `packages/studio_sdk/`, `native/`, `apps/`, audio domain, subtitle export domain, `schemas/project.schema.json`, SQLite `user_version=9`, `LICENSE.core`, `docs/implementation/`, or frozen tests.
- **Git hygiene:** Isolated worktree/branch, `remote.origin.pushurl = DISABLED`, identity `Grok Bot <grok-bot@example.invalid>`, no auto-push, no merge to `main`.

---

## Design Options Considered (Brainstorming)

1. **Option A (Recommended): Stateless pure-Dart aggregator (`ComputeSessionDiagnosticsFleetAggregator.aggregate(...)`) with explicit `nowMs`, `staleAfterMs`, and `maxFutureSkewMs`.**
   - *Pros:* Deterministic across Web/desktop/mobile and tests (zero wall-clock or `Timer` nondeterminism); cleanly separates aggregation from stateful caching (Batch 31); produces canonical JSON + SHA-256 `summaryDigest` for audit/UI consumption; zero changes to Batch 30/31 files.
   - *Cons:* Callers pass `nowMs` explicitly (already standard across Batch 25/29/30).
2. **Option B: Embed fleet aggregation inside `ComputeSessionDiagnosticsRemoteReceiver` (Batch 31).**
   - *Pros:* Single object for callers.
   - *Cons:* Couples freshness evaluation (which depends on `nowMs`) into a receiver that only fires on `ingestWireMap`/`evictSender`, forcing either internal `Timer`/wall-clock (violating Web-safe deterministic rule) or stale cached health; unnecessarily modifies already-merged Batch 31 code.
3. **Option C: Build a Flutter Widget directly in `studio_editor_ui` that reads `ComputeSessionDiagnosticsRemoteState`.**
   - *Pros:* Immediate visual panel.
   - *Cons:* Skips pure-Dart aggregation contract, crosses into `studio_editor_ui` boundary without an intermediate Web-safe model, and makes cross-device digest verification untestable without widget pumps.

**Decision:** Choose **Option A**.

---

## File Structure

- Create (code stage): `packages/studio_peer_ui/lib/compute_session_diagnostics_fleet_aggregator.dart`
- Create (code stage): `packages/studio_peer_ui/test/compute_session_diagnostics_fleet_aggregator_test.dart`
- Update (code stage R2 evidence): `docs/studio/plan/xd10-batch32-diagnostics-fleet-aggregator-plan-20261219.md`

---

## API & Behavior Specification

### Types

1. `enum ComputePeerDiagnosticsLiveness { fresh, stale, clockSkewed }`
   - Given `deltaMs = nowMs - envelope.emittedAtMs`:
     - If `deltaMs < -maxFutureSkewMs` → `clockSkewed`
     - Else if `deltaMs > staleAfterMs` → `stale`
     - Else → `fresh`
2. `enum ComputeSessionFleetHealth { empty, healthy, degraded }`
   - `empty`: `peers.isEmpty`
   - `degraded`: `peers.isNotEmpty` AND (`stalePeerCount > 0 || clockSkewedPeerCount > 0 || policyViolationCount > 0 || receiverClosed`)
   - `healthy`: `peers.isNotEmpty` AND all peers `fresh`, `policyViolationCount == 0`, and `!receiverClosed`
3. `final class ComputePeerDiagnosticsSummary` (immutable)
   - Fields:
     - `String senderPeerId`
     - `int sequenceNumber`
     - `int emittedAtMs`
     - `int ageMs` (`nowMs - emittedAtMs`, may be negative when slightly ahead within `maxFutureSkewMs` or `clockSkewed`)
     - `ComputePeerDiagnosticsLiveness liveness`
     - `String snapshotDigest`
     - `bool directRtcAvailable` (extracted fail-closed from `envelope.snapshotJson['directRtcAvailable']`; treated as policy violation if `!= false`)
     - `bool hasPolicyViolation` (`directRtcAvailable != false`)
   - `Map<String, Object?> toJson()` with deterministic key order.
4. `final class ComputeSessionDiagnosticsFleetSummary` (immutable)
   - `static const String schemaId = 'studio.computeSessionDiagnosticsFleetSummary.v1';`
   - Fields:
     - `String schemaVersion`
     - `String sessionId`
     - `int evaluatedAtMs`
     - `int staleAfterMs`
     - `int maxFutureSkewMs`
     - `bool receiverClosed`
     - `int acceptedEnvelopeCount`
     - `int rejectedEnvelopeCount`
     - `int totalPeerCount`
     - `int freshPeerCount`
     - `int stalePeerCount`
     - `int clockSkewedPeerCount`
     - `int policyViolationCount`
     - `bool directRtcAvailable` (always `false` unless a violation was detected; exposed alongside `policyViolationCount`)
     - `ComputeSessionFleetHealth fleetHealth`
     - `List<ComputePeerDiagnosticsSummary> peers` (`List.unmodifiable`, sorted lexicographically by `senderPeerId`)
     - `String summaryDigest` (lowercase 64-hex SHA-256 over canonical JSON of all fields except `summaryDigest`)
   - `Map<String, Object?> toJson()` including `summaryDigest`.
5. `abstract final class ComputeSessionDiagnosticsFleetAggregator`
   - `static const int defaultStaleAfterMs = 15000;`
   - `static const int defaultMaxFutureSkewMs = 2000;`
   - `static ComputeSessionDiagnosticsFleetSummary aggregate(ComputeSessionDiagnosticsRemoteState remoteState, {required int nowMs, int staleAfterMs = defaultStaleAfterMs, int maxFutureSkewMs = defaultMaxFutureSkewMs})`
     - Parameter validation (fail-closed `ArgumentError`): `nowMs < 0`, `staleAfterMs < 0`, `maxFutureSkewMs < 0`.

---

## TDD Task Plan (Executed Only After 4/4 Plan Approval)

### Task 1: Write Failing Tests (RED) — T1–T4 + T5 Static Gate

**Files:**
- Create: `packages/studio_peer_ui/test/compute_session_diagnostics_fleet_aggregator_test.dart`

- [ ] **Step 1:** Author T1–T4 unit tests covering:
  - **T1 (Empty & Healthy Multi-Peer Deterministic Aggregation):** Empty `ComputeSessionDiagnosticsRemoteState` yields `fleetHealth == empty`, `totalPeerCount == 0`, valid 64-hex `summaryDigest`; ingesting 3 peers in unsorted order (`peer-z`, `peer-a`, `peer-m`) yields `peers` strictly sorted `[peer-a, peer-m, peer-z]`, `fleetHealth == healthy`, `freshPeerCount == 3`, `policyViolationCount == 0`, and identical `summaryDigest` regardless of ingestion order.
  - **T2 (Freshness, Stale, Clock-Skew Boundaries & Closed Receiver):** Exact boundary checks at `deltaMs == staleAfterMs` (`fresh`), `deltaMs == staleAfterMs + 1` (`stale` → `degraded`), `deltaMs == -maxFutureSkewMs` (`fresh`), `deltaMs == -(maxFutureSkewMs + 1)` (`clockSkewed` → `degraded`), and `receiver.close()` (`receiverClosed == true` → `degraded` even if all cached peers are fresh).
  - **T3 (Immutability, Argument Validation & Canonical Digest Verification):** Mutating `summary.peers` throws `UnsupportedError`; mutating `summary.toJson()` does not affect subsequent `toJson()` calls; negative `nowMs`/`staleAfterMs`/`maxFutureSkewMs` throw `ArgumentError`; independent SHA-256 recomputation over canonical JSON payload (excluding `summaryDigest`) matches `summary.summaryDigest` byte-for-byte.
  - **T4 (Evicted Sender Exclusion & Rejected Counter Propagation):** Calling `receiver.evictSender('peer-b')` removes `peer-b` from `summary.peers` while preserving `acceptedEnvelopeCount` / `rejectedEnvelopeCount`; tampered/replayed envelopes rejected by receiver increment `rejectedEnvelopeCount` in fleet summary without polluting `peers`.
- [ ] **Step 2:** Run `flutter test --no-pub test/compute_session_diagnostics_fleet_aggregator_test.dart` and verify compile-time RED failure (`RED_EXIT=1`).

### Task 2: Implement `ComputeSessionDiagnosticsFleetAggregator` (GREEN) & Verify

**Files:**
- Create: `packages/studio_peer_ui/lib/compute_session_diagnostics_fleet_aggregator.dart`

- [ ] **Step 1:** Implement `ComputePeerDiagnosticsLiveness`, `ComputeSessionFleetHealth`, `ComputePeerDiagnosticsSummary`, `ComputeSessionDiagnosticsFleetSummary`, and `ComputeSessionDiagnosticsFleetAggregator` with zero `dart:io`/`dart:ffi`/`package:flutter/`/`DateTime.now`/`Timer.`.
- [ ] **Step 2:** Run **T5 Static Gate** (`rg` scan for forbidden imports/APIs across the new library & test → expect `T5_ZERO_HITS`).
- [ ] **Step 3:** Run `dart analyze` on `compute_session_diagnostics_fleet_aggregator.dart` and `compute_session_diagnostics_fleet_aggregator_test.dart` → expect `No issues found!`.
- [ ] **Step 4:** Run `flutter test --no-pub` across Batch 32 + Batch 31 + Batch 30 + Batch 25 + Batch 29 test suites → expect all green.
- [ ] **Step 5:** Record R2 verification evidence in this plan doc and commit cleanly with `push=DISABLED` for 4-way code review.

---

## Self-Review Checklist

- [x] **No placeholders:** Zero TBD/TODO/vague steps; exact types, fields, error handling, and boundary conditions specified.
- [x] **Type consistency:** Exact field names verified against `ComputeSessionDiagnosticsRemoteState` and `ComputeSessionDiagnosticsWireEnvelope` (`senderPeerId`, `sequenceNumber`, `emittedAtMs`, `snapshotDigest`, `snapshotJson`, `latestBySender`, `acceptedEnvelopeCount`, `rejectedEnvelopeCount`, `isClosed`).
- [x] **Scope & boundary check:** Pure-Dart Web-safe single-file addition + test file; zero touch to barrels, UI, SDK, document, native, audio, subtitle, schema v9, or frozen tests.
- [x] **No code written yet:** Pure documentation commit on isolated branch awaiting 4/4 peer review.

---

## 修改记录（R1 / R2）

- **R1（2026-12-19，规划提交 `ef85f5ba`，基线 `234899c8`）**：初稿完成方案 A/B/C 对比、API 规格、T1–T5 先红后绿 TDD 计划与自审清单，齐 4/4（字幕导出、啾啾、音频、美术设计）审阅通过。
- **R2（2026-12-19，编码交付，基线 `9015f784`）**：
  - 采纳四方编码期非阻塞建议：`ComputeSessionDiagnosticsFleetSummary.directRtcAvailable` 硬锁为 `false`（违例统一由 `policyViolationCount > 0` 与 `fleetHealth == degraded` 表达）；补充 `evaluatePeer` + `aggregatePeers` 组合入口并在 T3 中直接单测覆盖 `directRtcAvailable: true` 的 fail-closed 违例分支；
  - 严格先红后绿 TDD 实证（仅限云端 Linux 本机 Dart/Flutter 测试口径，不宣称六端真机验收）：
    - **RED**：先落盘 T1–T4 单测运行确证编译先红（`RED_EXIT=1`）；
    - **T5 静态门禁**：`T5_ZERO_HITS`（零 `dart:io` / `dart:ffi` / `package:flutter/` / `studio_peer_io` / `studio_editor_ui` / `DateTime.now` / `Timer.`）；
    - **`dart analyze`**：`compute_session_diagnostics_fleet_aggregator.dart` 与 `compute_session_diagnostics_fleet_aggregator_20261219_test.dart` 均 **`No issues found!`**；
    - **`flutter test --no-pub`**（Batch 32 + Batch 31 + Batch 30 + Batch 25 + Batch 29 共 5 份测试）：**24/24 全绿（`+24: All tests passed!`）**。
