# ADR 0382 — Current-draft live preview and professional timeline

Increment 4.99

Status: accepted; final focused verification passed.

## Decision

Use the existing session as the single reversible editing and persistence
boundary. Compose 4.98 live renderer widgets into the default desktop shell,
not a second demo document. Introduce `ProTimelineEditor` as a Web-safe painter
and pointer front end; transient drag state is local and only the release
mutates session history. Reuse 4.97 JSON storage delegates.

PCM peaks are measured input data, never clip-name-derived decoration.
Filmstrips are explicit deterministic reference tiles, not decoded frames.
Unavailable media stays unavailable. Expose measured peak injection at the
shell boundary without introducing native imports into editor/Web libraries.

## Consequences

Existing drafts remain readable. Clip IDs, media IDs and source offsets survive
history. New timeline/keyframe state follows draft save and restore. Theme and
reduced-motion policy remain inherited. Media decoding, source-duration upper
bounds, and a production media-import PCM bridge remain outside this change;
these limitations must not be reported as shipped decoded-media functionality.

Specification: ../studio/spec/s1-live-preview-and-pro-timeline-v1.md


## Final parent verification (2026-12-03, Asia/Shanghai)

- `flutter analyze packages/studio_prefab_assets packages/studio_editor_ui apps/studio_demo apps/studio_web`: **0 issues**, exit 0.
- Focused editor suite: **174/174**, including all **17 new 4.99** tests and
  the 157 existing 4.90–4.98 focused regressions (including 32 live-preview tests).
- Full prefab suite: **31/31**; full desktop suite: **41/41**; full Web suite:
  **16/16**. Total Flutter tests in this verification: **262/262**.
- Python guardrails 4.99 / 4.97 / 4.96 / 4.94 / 4.93 / 4.92 / 4.91:
  **30/30**, exit 0.
- Web debug build (`/tmp/studio-web-build-4.99`) and desktop Linux debug build:
  **exit 0**. Build outputs remain ignored/untracked, not commit content.
- License SHA-256:
  `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`.
- SQLite migration maximum remains `userVersion = 9`; public counts remain
  `0/62/12/13`, XD `0/8/1/1`. No existing/frozen tests, ledgers, manifest,
  native code, FoundationApp implementation, or WebStudioApp signature changed.
- New/changed product libraries and Web app import no `dart:io`. Two historical
  editor-package native imports (`studio_editor_ui.dart` and
  `resource_preservation_panel.dart`) already existed and are not Web entry
  dependencies; do not describe the entire historical editor package as IO-free.
- `git diff --check`: clean. No model weights or build outputs staged.

### Regression diagnosis

The log `new-tests2.log` contained one failing test, not two: the hub-to-preview
integration test already passed. The keyboard test sent N before its title field
had acquired focus; the test now explicitly focuses that field, settles, and
asserts `isTextEditingFocus()` before asserting N/M suppression. All original
core assertions remain. Added a measured/missing-PCM widget regression, which
also exposed that the standalone timeline was not subscribed to session changes;
`ProTimelineEditor` now listens directly so mute/solo/gain updates repaint.

With PCM, the painter receives measured maxima (asserted values `.1/.7/.99`) and
mute state. Without PCM it displays “未生成 PCM 波形” and creates no waveform
painter. No synthetic source audio was added. Filmstrip tiles remain explicitly
non-decoded reference visuals. No claim is made about unfiltered legacy editor
tests requiring a native media fixture environment, or a new media decoder.

Detailed command logs are retained at `/workspace/pro-timeline-notes/final-*.log`.
