# ADR 0556 — Phase 37 default workbench bake-apply assembly

- Status: Accepted
- Date: 2026-12-07 (Asia/Shanghai)
- Increment: 37.05

## Context

Phase 36 (ADR 0551) planned finisher bake graphs into the render
queue inspector 「成片精修烘焙」 and pinned
`finisherBakeVideo` / `finisherBakeAudio` into job fingerprints.
Phase 37.01–37.04 (ADR 0552–0555) taught
`RenderExecutionRequest.videoFilterComplex` /
`audioFilterComplex`, FFmpeg executor apply, timeline splice, and
`-map` honesty. The workbench `_executeStarted` path still built
`RenderExecutionRequest` without copying those graphs, so a
started job could fingerprint as baked while the executor saw
empty filter complexes.

Increment 37.05 is parent workbench assembly on dest tip
`7fa20b168db329f48f32045eae1f8b6bd6f0fdb9` (ADR 0555). No teammate
clone. No new tabs; `desktop_workbench_shell.dart` and prefab
overflow untouched. p20–p35 mixer/inspector titles and p35
prefixes preserved. `ai_pipeline_render_compiler` and
`freeze_hold` untouched. I-023 / I-010 / I-060 / V-024 left open.

## Decision

1. In `ProfessionalWorkbenchController._executeStarted`, before
   `renderExecutor.execute`, resolve:
   - `videoFilterComplex` from
     `started.pinnedParameters['finisherBakeVideo']`, falling
     back to live `finisherBakeVideoFilterGraph`
   - `audioFilterComplex` from
     `started.pinnedParameters['finisherBakeAudio']`, falling
     back to live `finisherBakeAudioFilterGraph`
2. Pass both into `RenderExecutionRequest` (37.01 contract
   fields). Prefer pinned so a queued job keeps the bake it was
   enqueued with if the inspector later changes.
3. Do not hand-write a second copy of `smartblur=` /
   `colorhold=` / `tpad=` / `dynaudnorm=` / `apad=` semantics in
   the UI layer; consume Phase 36 planned graphs only. Do not
   rearrange Phase 36 domain order or split the colorhold gbrp
   sandwich.
4. Web continues to use `UnavailableRenderExecutor` (no local
   encode). Directed tests use a capturing fake executor with
   `supportsLocalEncode == true` that records the request and
   returns a synthetic result without encoding.
5. Planning binds filled inside this scope: prefer pinned over
   live session graphs; empty string when bake is fully off.

## Consequences

Independent verification on dest after this ADR
(`PATH=/workspace/toolchains/flutter/bin:$PATH`, 2026-12-07
Asia/Shanghai):

- `flutter analyze packages/studio_editor_ui apps/studio_web apps/studio_demo`:
  0 issues
- Directed workbench suite from `packages/studio_editor_ui`
  (test/workbench, test/professional, test/prefab,
  `test/phase10_workflow_workbench_test.dart`,
  phase11–37 assembly tests,
  `proxy_prerender_workbench_test.dart`,
  `qa_erase_workbench_panel_test.dart`,
  `ai_workbench_action_ui_test.dart`): **311/311**
  (36.05 baseline 307 + Phase 37 cases)
- `flutter test` in `apps/studio_web`: **16/16**
- `/workspace/phase6-ui-609-notes/.pyguards/bin/pytest tools/tests/test_s10_*guardrail*.py -q`:
  **44/44**
- Web debug build (`apps/studio_web`) and Linux
  `apps/studio_demo` debug build: exit 0

Fake-executor assertions: same `ExportPreset.h264`, default bake
on → non-empty `videoFilterComplex` (contains smartblur /
colorhold / tpad, ends `[vout]`) and non-empty
`audioFilterComplex` (dynaudnorm + `apad=pad_dur=`, ends
`[aout]`); bake all domains off → empty graphs and different
fingerprint; pinned graphs win over later inspector mutation.

Redlines: LICENSE.core sha256
`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`
untouched; SQLite `user_version` still 9; public 87-task counts
`0/62/12/13` (XD `0/8/1/1`) untouched; zero new `dart:io` in
`packages/studio_editor_ui/lib/` or `apps/studio_web/lib/`; no
`0x7fffffffffffffff` / `1 << 63`; frozen
`remainingAcceptance` / frozen tests untouched. p36/p37 clones
left untouched. Phase 38 not started.
