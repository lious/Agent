# ADR 0355 — Editor workbench wiring for official packs and gated HF token entry

## Status

Accepted for Increment 4.72. Owner grant t170u / t189u / t190u / t199u
and the explicit t204u request 「继续往编辑器业务层/UI 接线」 authorize
this editor-layer wiring. This increment does not invent official
V-017 file digests, does not claim commercial license clearance, does
not mark any validation task passed, and does not start typography,
XD v1.8, schema v10, or I-004 attach.

## Context

Increment 4.71 added `GatedDownloadAuthChannel` in
`studio_model_install`. Official pins already cover twelve local
packs, and `officialV017StableAudioOpenSmallRepo` stays unpinned.
The Linux `FoundationApp` workbench and the Web preview both already
mount inspector-style panels, but they did not yet project pack
readiness or the gated token preflight into the editor business layer
or UI. `studio_editor_ui.dart` imports `dart:io`, so Web must keep
importing only web-safe libraries, as it already does for
`project_inspector.dart`.

## Decision

1. Split web-safe catalog types into
   `studio_model_install_catalog.dart` / `gated_types.dart` (no
   `dart:io`). Official pins, pack ids, license assessment, and the
   V-017 descriptor can be imported from Flutter Web.
2. Add `EditorModelCatalogController` and `ModelPackManagerPanel` in
   `packages/studio_editor_ui/lib/model_pack_manager.dart`. That
   library does not import `dart:io`.
3. The controller projects all twelve official pinned packs plus the
   gated V-017 row (`pinnedDigestsReady=false`), honest
   `licenseStatus=unknown` / `allow_with_warning` banners, and
   deterministic capability preflight. Missing, unready, or gated
   packs refuse with `MODEL_NOT_INSTALLED`, `MODEL_PACK_NOT_READY`, or
   `GATED_TOKEN_REQUIRED`. Manual editing stays available.
4. A user-supplied Hugging Face token is accepted per attempt, cleared
   from the obscured text field immediately, never stored in
   snapshots, and redacted from diagnostics. Structured 401 / 403
   codes carry the official card URL.
5. Mount `ModelPackManagerPanel` in the existing `FoundationApp`
   workbench list (therefore `apps/studio_demo`) and in
   `apps/studio_web` beside `ProjectInspectorPanel`.
6. 87-task counts stay 0 / 62 / 12 / 13. Official V-017 remainingAcceptance stays exactly:

「4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。」

   RemainingAcceptance strings stay verbatim. Frozen tests and `LICENSE.core` are not rewritten.
   `user_version` stays 9.

## Consequences

The editor now shows official pack readiness and a fail-closed gated
token entry. V-017 remains unpinned and blocked. Binding a real
`GatedDownloadAuthChannel` on a desktop host, and later pinning real
V-017 digests after the user supplies a token, are later increments.
