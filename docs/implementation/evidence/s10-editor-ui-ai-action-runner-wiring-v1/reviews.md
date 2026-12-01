# Increment 4.73 reviews

Timezone: Asia/Shanghai (UTC+8).

## Review 1 — plan binding

t204u asked to continue wiring into the editor business layer and UI.
Increment 4.72 already mounted `EditorModelCatalogController` and
`ModelPackManagerPanel` in `FoundationApp` and `WebStudioApp`. Verified
Linux runtimes for `whisper-base@1.0.0` and `demucs-htdemucs@1.0.0`
already exist in `studio_audio_tools`. The official V-017 card remains
`https://huggingface.co/stabilityai/stable-audio-open-small`. The
frozen Increment 4.71 guardrail still reads that card URL from
`gated_download.dart`; this increment restores a concise doc comment
there and does not rewrite that test.

This increment adds `EditorAiActionController`, `EditorAiActionRunner`,
and `AiWorkbenchActionPanel`, mounts them in `FoundationApp` and
`WebStudioApp`, binds a desktop-only Linux runner in `apps/studio_demo`,
and leaves official remainingAcceptance exactly:

「4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。」

## Review 2 — acceptance gates

Controller and widget tests in
`packages/studio_editor_ui/test/ai_workbench_action_ui_test.dart`
verified:

- Missing, unready, and gated packs refuse immediately with
  `MODEL_NOT_INSTALLED`, `MODEL_PACK_NOT_READY`, or
  `GATED_TOKEN_REQUIRED` and zero runner invocations, while
  `manualEditingAvailable` stays true.
- A ready pack with `LocalRuntimeUnavailableRunner` fails closed with
  `LOCAL_RUNTIME_UNAVAILABLE`, `networkRequestCount=0`, and no
  pretended inference.
- A ready pack with a configured runner transitions
  `idle -> running -> succeeded`, records a non-secret artifact
  summary, elapsed ms, and an `unknown` / `allow_with_warning`
  license warning, then clear returns the panel to idle.
- Cancel stops a running action. A runner exception is recorded as
  failed and retry remains available. Manual editing stays unblocked.

`ai_workbench_actions.dart` does not import `dart:io`.
`apps/studio_web` does not import `linux_ai_action_runner.dart`.
`LICENSE.core` is untouched. Counts stay 0 complete / 62 partial /
12 planned / 13 blocked. V-017 stays blocked. Weights and tokens are
not committed.

## Review 3 — non-claims

This increment is editor action-execution wiring only. It does not
download or pin official V-017 weights, does not invent file digests,
and does not bind `GatedDownloadAuthChannel` inside the web-safe
editor libraries. It does not rewrite frozen tests, including I-028,
I-036, I-037, or 4.58–4.72 untouched-field snapshot tests. It does not
invent an RNNoise pack id, a new SCUNet Studio pack id, or CosyVoice3
/ OpenVoiceV2 pack ids. It does not open a paid API, auto-promote a
missing local model, or start typography / XD v1.8 / schema v10 /
I-004 attach. Finished workbench chrome is not claimed. Human listening
or IoU medians are not invented.
