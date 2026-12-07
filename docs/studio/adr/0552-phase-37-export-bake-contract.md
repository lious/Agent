# ADR 0552 — Phase 37 export bake apply contract

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Increment: 37.01

## Context

Phase 37 closes the gap left after Phase 36: baked
`filter_complex` graphs were planned and fingerprinted, but
`RenderExecutionRequest` had no fields for export apply, so
local FFmpeg encode could ignore bake while the cache key
changed. Increment 37.01 adds a Web-safe contract and pure-Dart
validator/argv helper so later increments (37.02–37.04) can
honestly hang `-filter_complex` without rewriting
`ai_pipeline_render_compiler` or inventing a second set of
filter semantics.

The work belongs in
`packages/studio_interchange/lib/src/render/export_bake_apply/`
plus a minimal extension of `render_executor.dart`. Isolated
replay kept dest barrel order (ending in `delivery_finisher_bake`
after 36.02) and only appended
`export 'src/render/export_bake_apply/export_bake_apply.dart';`.
`freeze_hold/`, `ai_pipeline_render_compiler.dart`, LICENSE.core,
frozen tests, remainingAcceptance, SQLite `user_version`, and
public task counts were left untouched. Dest was at plan SHA
`59be24326d7480ed2b6dfcbb3756a1c944e5bf4b`; file contents were
copied from clone
`d57204b72fdc4544936926417e6296bc3e1a2a44` onto the tip rather
than cherry-picking or fast-forwarding. No ADR 0552 existed in
the originating clone. 37.02–37.05 were not started in this
commit.

## Decision

1. Extend `RenderExecutionRequest` with optional
   `videoFilterComplex` / `audioFilterComplex` (`String`,
   default `''`) so existing constructors stay compatible.
2. Add `ExportBakeApplyPlanner` (`plan` / `planRequest` /
   `planGraphs`) producing `ExportBakeApplyPlan` with
   `ok`, applied graphs, `combinedFilterComplex`,
   `filterComplexArgv` (`[-filter_complex, graph]` or `[]`),
   `coverageNotes`, and `issues`.
3. Reject rules (no clamp, no reorder; failures clear applied
   graphs and argv):
   - `invalidExportBakeSpec`: non-empty graph contains
     `stop_mode=clone`, bare `apad`, `loudnorm`, or `enable=`
   - `insufficientExportBakeSpec`: unparsable pads, or video
     does not end at `[vout]`, or audio does not end at
     `[aout]`
4. Empty / whitespace / report_only / all-skip graphs are
   legal (`ok=true`, no `-filter_complex`).
5. `ExportPreset.isAudioOnly`: coverage note
   `audioOnlyIgnoredVideoFilterComplex` ignores a *valid*
   video graph; illegal video graphs are still rejected first.
6. Planners never launch FFmpeg; they only validate and build
   argv fragments consuming Phase 36 baked graphs.

## Consequences

Independent verification on dest after copy + this ADR
(`PATH=/workspace/toolchains/flutter/bin:$PATH`, 2026-12-07
Asia/Shanghai):

- `dart analyze packages/studio_interchange`: 0 issues
- `dart test packages/studio_interchange`: **465/465**
  (baseline 443 + 22)
- Optional Python guardrails
  (`/workspace/phase6-ui-609-notes/.pyguards/bin/pytest
  tools/tests/test_s10_*guardrail*.py -q`): **44/44**

Redlines: LICENSE.core sha256
`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`
untouched; no new `dart:io` in the planner package; no unsafe
int64 literals; SQLite `user_version` still 9; public 87-task
counts untouched. Teammate clone
`/workspace/studio-p37-export-bake-contract` left at
`d57204b72fdc4544936926417e6296bc3e1a2a44`. This commit writes
only ADR 0552. 37.02–37.05 were not started.
