# s10-editor-ui-ai-action-runner-wiring-v1

Increment 4.73 plan supplement. Timezone: Asia/Shanghai (UTC+8). This
is not a V-017 pass and not finished product chrome.

## Binding

- Dart UI / controller: `packages/studio_editor_ui/lib/ai_workbench_actions.dart`
- Controller: `EditorAiActionController`
- Runner: `EditorAiActionRunner`
- Request / outcome / status: `EditorAiActionRequest`, `EditorAiActionOutcome`, `EditorAiActionStatus`
- Panel: `AiWorkbenchActionPanel`
- Catalog: `EditorModelCatalogController` / `ModelPackManagerPanel`
- Desktop runner: `apps/studio_demo/lib/linux_ai_action_runner.dart`
- Web runner: `LocalRuntimeUnavailableRunner`
- ADR: 0356
- Evidence: `docs/implementation/evidence/s10-editor-ui-ai-action-runner-wiring-v1/`
- Mounts: `FoundationApp` (studio_demo) and `WebStudioApp` (studio_web)

Official V-017 remainingAcceptance stays exactly:

「4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。」

The official V-017 card remains
`https://huggingface.co/stabilityai/stable-audio-open-small`. A concise
doc comment in `gated_download.dart` keeps that card URL visible to
the frozen Increment 4.71 guardrail. That frozen test is not rewritten.

## Preflight then execute

Capabilities: ASR subtitles `whisper-base@1.0.0`, audio stem split
`demucs-htdemucs@1.0.0`, image smart mask / cutout / inpaint
`mobilesam-vit-t@1.0.0` + `birefnet-general@1.0.0` + `lama-big@1.0.0`,
super-resolution `realesrgan-x4plus@1.0.0`, video mask tracking
`sam2.1-hiera-tiny@1.0.0`, TTS / voice clone `kokoro-82m@1.0.0` /
`cosyvoice2-0.5b@1.0.0`, Local Agent `qwen3-1.7b@1.0.0`, local music
`acestep-1.5@1.0.0` / `yue2-3b@1.0.0`, gated SFX V-017.

- Missing / unready / gated: `MODEL_NOT_INSTALLED`,
  `MODEL_PACK_NOT_READY`, or `GATED_TOKEN_REQUIRED`, with 0 runner
  invocations.
- Web / unconfigured: `LOCAL_RUNTIME_UNAVAILABLE`. No pretended
  inference and no auto-upload.
- Ready pack + configured runner: `idle -> running -> succeeded /
  failed / canceled`, `networkRequestCount: 0`, license
  `unknown` / `allow_with_warning`, retry / clear / cancel,
  single-flight.
- Manual editing stays available.

## Desktop and Web

`LinuxEditorAiActionRunner` binds Whisper and Demucs only, lives in
`apps/studio_demo`, and is never imported by `apps/studio_web`.
`ai_workbench_actions.dart` does not import `dart:io`.

## Non-claims

- V-017 stays blocked and unpinned
- Frozen tests are not rewritten
- `LICENSE.core` and `user_version=9` stay untouched
- No RNNoise / new SCUNet / CosyVoice3 / OpenVoiceV2 pack ids
- No paid API and no auto-promote of a missing local model
