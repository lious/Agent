# s10-editor-ui-model-catalog-gated-wiring-v1

Increment 4.72 plan supplement. Timezone: Asia/Shanghai (UTC+8). This
is not a V-017 pass and not finished product chrome.

## Binding

- Dart UI: `packages/studio_editor_ui/lib/model_pack_manager.dart`
- Controller: `EditorModelCatalogController`
- Panel: `ModelPackManagerPanel`
- Web-safe catalog: `package:studio_model_install/studio_model_install_catalog.dart`
- ADR: 0355
- Evidence: `docs/implementation/evidence/s10-editor-ui-model-catalog-gated-wiring-v1/`
- Mounts: `FoundationApp` (studio_demo) and `WebStudioApp` (studio_web)

Official V-017 remainingAcceptance stays exactly:

「4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。」

## Catalog

Twelve official pinned packs, in order: `whisper-base@1.0.0`,
`demucs-htdemucs@1.0.0`, `realesrgan-x4plus@1.0.0`, `kokoro-82m@1.0.0`,
`cosyvoice2-0.5b@1.0.0`, `mobilesam-vit-t@1.0.0`,
`sam2.1-hiera-tiny@1.0.0`, `birefnet-general@1.0.0`, `lama-big@1.0.0`,
`qwen3-1.7b@1.0.0`, `acestep-1.5@1.0.0`, `yue2-3b@1.0.0`, plus gated
`officialV017StableAudioOpenSmallRepo` with `pinnedDigestsReady=false`.
License banners stay `unknown` / `allow_with_warning` when no
commercial grant is recorded.

## Capability preflight

ASR subtitles, audio stem split, image smart mask / cutout / inpaint,
super-resolution, video mask tracking, TTS, voice clone, Local Agent,
local music generation (ACE-Step 1.5 + YuE2-3B), and local SFX gated.
Refusals are `MODEL_NOT_INSTALLED`, `MODEL_PACK_NOT_READY`, or
`GATED_TOKEN_REQUIRED`. Manual editing is never blocked.

## Gated token UI

- `obscureText: true`
- Official card URL
  `https://huggingface.co/stabilityai/stable-audio-open-small`
- Empty token: `GATED_TOKEN_REQUIRED`
- 401: `GATED_AUTH_UNAUTHORIZED` + card URL
- 403: `GATED_LICENSE_NOT_ACCEPTED` + card URL
- Raw token never appears in visible error text, controller snapshots,
  or `toString`

The panel library and the catalog barrel do not import `dart:io`.

## Non-claims

- V-017 stays blocked and unpinned
- Frozen tests are not rewritten
- `LICENSE.core` and `user_version=9` stay untouched
- No RNNoise / new SCUNet / CosyVoice3 / OpenVoiceV2 pack ids
- No paid API and no auto-promote of a missing local model
