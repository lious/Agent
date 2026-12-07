# ADR 0554 — Phase 37 timeline filtergraph finisher-bake splice

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Increment: 37.03

## Context

Phase 37.01 (ADR 0552) defined Web-safe bake-apply fields and
`ExportBakeApplyPlanner`. Phase 37.02 (ADR 0553) taught
`FfmpegRenderExecutor` to hang validated `-filter_complex` argv
for single-input encode. Timeline compilation still produced a
main graph that ignored Phase 36 finisher bake pads, so a
timeline export could fingerprint as baked while the compiled
graph never spliced colorhold / motion / pad graphs after the
timeline terminals.

Increment 37.03 extends
`packages/studio_media_cache/lib/timeline_filtergraph.dart`
(Web-safe; no `dart:io`) plus
`test/timeline_filtergraph_bake_splice_test.dart` and
`tools/local_render_ai/timeline_bake_splice_e2e.sh`
(mode `100755`, unique env
`STUDIO_P37_TIMELINE_BAKE_E2E_DIR`). Isolated replay copied only
those three committed blobs from clone
`2000a48ae09b350ca998ec9cd12f5e201f66907c` (unique parent
`59be24326d7480ed2b6dfcbb3756a1c944e5bf4b`) onto dest tip
`178a51fa3c986c8556045dbe5db5b49d8b153cd8` (ADR 0552 + 0553
already present). The clone's uncommitted 37.01 overlay was not
copied and the clone was left untouched. No ADR 0554 existed in
the clone. Dest `timeline_filtergraph.dart` at tip matched the
clone-parent base (`sha256`
`d7e947501005de4b227381058566295e5a65a1ed88f64410a44e4c5a08bddcc6`),
so the clone HEAD blob was applied as a whole. `studio_media_cache_io.dart`
/ `FfmpegRenderExecutor`, `ai_pipeline_render_compiler`,
`freeze_hold`, editor_ui, interchange sources, LICENSE.core,
frozen tests, remainingAcceptance, SQLite `user_version`, and
public counts were left untouched. 37.04–37.05 were not started
or replayed here.

## Decision

1. `TimelineFiltergraphRequest` gains optional
   `videoFilterComplex` / `audioFilterComplex` (`String`,
   default `''`), matching the 37.01 field names.
2. After the timeline main graph is compiled, non-empty bake
   graphs are validated via the 37.01 helper surface
   (`invalidExportBakeSpec` / `insufficientExportBakeSpec`; no
   clamp, no reorder of filter bodies). Valid graphs are pad-
   rewritten: `[0:v]` / `[0:a]` attach at the timeline terminals;
   intermediate pads use `ebv*` / `eba*`; ends remain `[vout]` /
   `[aout]`. Phase 36 domain order and the colorhold
   `format=gbrp,…,format=yuv420p` sandwich are preserved.
3. Empty / blank bake is a no-op: `filterComplex` and argv match
   the no-bake baseline; existing compiler goldens stay unchanged.
4. `fingerprintPayload` always includes the normalized
   `videoFilterComplex` and `audioFilterComplex`, so bake vs
   no-bake (and red vs blue) fingerprints diverge.

## Consequences

Independent verification on dest after copy + this ADR
(`PATH=/workspace/toolchains/flutter/bin:$PATH`, 2026-12-07
Asia/Shanghai):

- `dart analyze packages/studio_media_cache packages/studio_interchange`:
  0 issues
- `dart test packages/studio_media_cache`: **85/85** expected
  (dest baseline after 37.02 was 72 = 65 + 7; +13 splice tests)
- FFmpeg E2E OK under unique
  `STUDIO_P37_TIMELINE_BAKE_E2E_DIR` with `/usr/bin/ffmpeg`
  7.1.5
- Optional Python guardrails: **44/44**

Independently measured E2E locks (record actual dest probes):

- source raw SHA
  `0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f`
- spliced colorhold_red out SHA
  `747ab8af9849da3fda4972d1692e3b4d0f84b4528aad0273a2d668e89ac70fc1`
  (Phase 36 lock), 48 frames, 4147200 B
- fingerprint inequality: none vs red and red vs blue both
  diverge (`EQUAL_NONE_RED=false`, `EQUAL_RED_BLUE=false`)

Redlines: LICENSE.core sha256
`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`
untouched; SQLite `user_version` still 9; public 87-task counts
untouched. Teammate clone
`/workspace/studio-p37-timeline-bake-splice` left at
`2000a48ae09b350ca998ec9cd12f5e201f66907c` with its uncommitted
37.01 overlay unchanged. This commit writes ADR 0554 plus the
three replayed blobs only.
