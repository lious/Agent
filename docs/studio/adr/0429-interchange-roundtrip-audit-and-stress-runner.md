# ADR 0429 — Interchange round-trip audit and stress runner

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 12.04 / @跨端

## Context

Phase 12 needed a Web-safe way to grade FCPXML / OTIO / EDL export-then-import
fidelity against a multi-track timeline — including frame drift, lost or
degraded features, and honest format limits — without importing `dart:io`
into `packages/studio_interchange`, and without claiming a zero-loss EDL
round-trip that the format cannot deliver.

## Decision

1. **`InterchangeRoundtripProfile`** holds a per-format capability matrix
   (`supported` / `degraded` / `unsupported`) for multi-track clips, markers,
   subtitles, constant speed, speed ramps, nested references, and
   non-integer frame rates, plus a default frame-accurate drift budget of
   ≤ 1 display frame. Factories: `fcpxml()`, `otio()`, `edl()`,
   `forFormat(...)`. Canonical JSON round-trips are required.
2. **`RoundtripDiffAuditor`** compares before/after
   `RoundtripTimelineSnapshot`s (clips, markers, subtitles, speed, nested
   refs, tracks), or runs a real package `FcpxmlCodec` / `OtioCodec` /
   `EdlCodec` export-then-import. It reports frame-drift statistics, missing
   / degraded / added items, bilingual unsupported-feature warnings, and a
   canonical JSON `RoundtripAuditReport`.
3. **`RoundtripStressRunner`** builds a deterministic large scenario
   (120+ clips, 23.976 / 29.97 / 59.94 fps, overlapping tracks, markers,
   subtitles, speed, nested refs) and emits `RoundtripAuditReport` /
   `RoundtripStressSuiteReport`. EDL limits and 59.94 degradations or
   failures are reported as-is; the runner does not invent a clean pass.

## Consequences

- `packages/studio_interchange/lib/` stays zero `dart:io`.
- Round-trip audits are in-memory against this package's codecs. They do
  not claim a third-party Final Cut, OpenTimelineIO, or CMX workstation
  accepted the file, and they do not hide EDL feature loss.
