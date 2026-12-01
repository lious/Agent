# ADR 0356 — Editor AI workbench action execution wiring

## Status

Accepted for Increment 4.73. Owner grant t170u / t189u / t190u / t199u
and the explicit t204u request 「继续往编辑器业务层/UI 接线」 authorize
this editor-layer wiring. This increment does not invent official
V-017 file digests, does not claim commercial license clearance, does
not mark any validation task passed, and does not start typography,
XD v1.8, schema v10, or I-004 attach.

## Context

Increment 4.72 added `EditorModelCatalogController` and
`ModelPackManagerPanel`. Official pins already cover twelve local
packs, and `officialV017StableAudioOpenSmallRepo` stays unpinned.
The workbench could show readiness and a gated token field, but it
could not execute an AI capability after preflight. `studio_editor_ui.dart`
imports `dart:io`, so Web must keep importing only web-safe libraries.
Verified Linux runtimes for Whisper and Demucs already exist in
`studio_audio_tools` and must stay desktop-only.

The frozen Increment 4.71 guardrail reads the official V-017 card URL
from `gated_download.dart`. After the 4.72 type split that URL lived
only in `gated_types.dart`. This increment restores a concise doc
comment in `gated_download.dart` and does not rewrite that frozen
test.

## Decision

1. Add a web-safe action layer in
   `packages/studio_editor_ui/lib/ai_workbench_actions.dart`:
   `EditorAiActionController`, `EditorAiActionRunner`,
   `EditorAiActionRequest`, `EditorAiActionOutcome`,
   `EditorAiActionStatus`, and `AiWorkbenchActionPanel`. That library
   does not import `dart:io` or `studio_audio_tools`.
2. The controller runs catalog preflight before any runner call.
   Missing, unready, or gated packs refuse immediately with
   `MODEL_NOT_INSTALLED`, `MODEL_PACK_NOT_READY`, or
   `GATED_TOKEN_REQUIRED` and zero runner invocations. Manual editing
   stays available.
3. A missing or unconfigured platform runner fails closed with
   `LOCAL_RUNTIME_UNAVAILABLE`. The controller never pretends
   inference ran and never auto-uploads to a paid cloud.
4. A ready pack plus a configured runner transitions
   `idle -> running -> succeeded / failed / canceled`, records a
   structured non-secret outcome (summary, artifact path, elapsed ms,
   `networkRequestCount: 0`, honest `unknown` /
   `allow_with_warning` license notice), and exposes retry / clear /
   cancel. Execution is single-flight.
5. `apps/studio_demo` binds `LinuxEditorAiActionRunner` for at least
   `whisper-base@1.0.0` (ASR subtitles) and `demucs-htdemucs@1.0.0`
   (stem split) through the verified Linux bridges, hydrates installed
   official packs to `ready`, and passes the runner into
   `FoundationApp`. `apps/studio_web` must not import that desktop
   file and instead passes `LocalRuntimeUnavailableRunner`.
6. 87-task counts stay 0 / 62 / 12 / 13. Official V-017 remainingAcceptance stays exactly:

「4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。」

   RemainingAcceptance strings stay verbatim. Frozen tests and `LICENSE.core` are not rewritten.
   `user_version` stays 9.

## Consequences

The editor can refuse or run a local AI action honestly. V-017 remains
unpinned and blocked. Binding remaining Linux runtimes, or a desktop
`GatedDownloadAuthChannel` after the user supplies a token, are later
increments.
