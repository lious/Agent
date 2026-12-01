# ADR 0357 — Desktop Linux full-runtime and gated-channel workbench wiring

## Status

Accepted for Increment 4.74. Owner grant t170u / t189u / t190u / t199u
and the explicit t204u request 「继续往编辑器业务层/UI 接线」 authorize
this editor-layer wiring. This increment does not invent official
V-017 file digests, does not claim commercial license clearance, does
not mark any validation task passed, and does not start typography,
XD v1.8, schema v10, or I-004 attach.

## Context

Increment 4.73 added a web-safe `EditorAiActionController` and bound
only Whisper ASR and Demucs stem split in `apps/studio_demo`. The
remaining verified Linux runtimes already existed in feature packages:
MobileSAM, BiRefNet, LaMa, RealESRGAN, SAM 2.1, Kokoro, CosyVoice2,
Qwen3, ACE-Step, YuE2, and the V-025 `MultimodalIngestLinuxRunner`.
The desktop workbench also still lacked a `GatedDownloadAuthChannel`
callback for the catalog token field. `studio_editor_ui` action and
catalog libraries, and `apps/studio_web`, must stay `dart:io`-free.

## Decision

1. Expand `LinuxEditorAiActionRunner` so every official workbench
   capability has a desktop Linux binding, with injectable
   `LinuxAiCapabilityBinding` hooks for deterministic unit tests that
   do not require `STUDIO_MEDIA_LIBRARY` or live inference.
2. Add the V-025 `offlineMultimodalIngest` capability to
   `officialEditorAiCapabilities`. It does not invent a thirteenth
   official pack id. Official VL visual inference is not claimed.
3. Keep V-017 honestly gated: runner and catalog refusals use
   `GATED_TOKEN_REQUIRED`, `pinnedDigestsReady` stays false, and no
   unofficial mirror or fabricated digest is introduced. The official
   card remains https://huggingface.co/stabilityai/stable-audio-open-small.
4. Bind `LinuxGatedDownloadBridge` in `apps/studio_demo` as the
   desktop `GatedTokenAttemptPort`. It forwards a per-attempt token
   into `GatedDownloadAuthChannel`, strips Bearer on cross-host
   redirects, redacts the token, and surfaces official 401 / 403
   codes plus the official card URL. A successful official probe does
   not pin digests or mint a grant.
5. `apps/studio_web` must not import `linux_ai_action_runner.dart` or
   `linux_gated_download_bridge.dart`.
6. 87-task counts stay 0 / 62 / 12 / 13. Official remainingAcceptance
   strings stay exactly:

V-017: 「4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。」

V-025: 「已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。」

   Frozen tests and `LICENSE.core` are not rewritten. `user_version`
   stays 9.

## Consequences

The desktop workbench can reach every already-verified local runtime
and can probe a user-supplied Hugging Face token without pretending
V-017 is pinned. Binding real V-017 digests still requires an
authorized official fetch after the user accepts the model license.
Human listening, IoU, and held-out medians are not invented.
