# ADR 0416 — Project archive pack and lossless migration

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 10.03 / @字幕导出

## Context

Projects need a one-click archive that collects media, captions, LUTs, brand
kits and fonts, remaps absolute paths safely, and supports lossless reopen on
another machine without inventing missing assets.

## Decision

1. **Web-safe Dart engine** (`ProjectArchivePlanner` / `Manifest` /
   `Verifier`, pure-Dart SHA-256) supports `fullMaster` and
   `trimmedWithHandles` modes, strips proxy/cache payloads, merges trimmed
   ranges, and remaps Unix/Windows absolute paths to POSIX-relative archive
   paths while rejecting `..`, drive letters, NUL and encoded traversal.
2. Unpack verification reports missing/corrupt/undeclared/unsafe paths and
   emits a deterministic one-click relink plan.
3. No `dart:io` in `packages/studio_interchange/lib/`; no archive blobs are
   committed.

## Consequences

- Cross-machine migration stays honest about missing files.
- Does not modify `studio_editor_ui`, ledgers, `LICENSE.core`, or SQLite v9.
