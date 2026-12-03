# ADR 0418 — Background idle media job scheduler

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 10.01 / @跨端

## Context

High-res proxy generation and dirty timeline prerender need a background queue
that yields while the user is scrubbing/playing, without importing `dart:io`
into the Web-safe `studio_media_cache` library.

## Decision

1. **`MediaJobPriority`** ranks playhead-near dirty prerender above selected
   high-res proxy, then whole-project proxy, then remote prerender; ties break
   by playhead distance, enqueue sequence, then `jobId`.
2. **`IdleThrottlePolicy`** pauses or lowers concurrency while playing, after
   low battery / thermal / disk-budget pressure, and resumes after N idle
   seconds with bilingual reason codes.
3. **`BackgroundMediaJobScheduler`** dedupes by job fingerprint, supports
   high-priority preemption, deterministic cancel, clamped progress, immutable
   snapshots and canonical JSON round-trips.

## Consequences

- Default export stays Web-safe (zero `dart:io` in scheduler sources).
- Does not modify `studio_editor_ui`, ledgers, `LICENSE.core`, or SQLite v9.
