# s10-editor-desktop-full-runtime-gated-wiring-v1

Increment 4.74 plan supplement. Timezone: Asia/Shanghai (UTC+8). This
is not a V-017 or V-025 pass and not finished product chrome.

## Binding

- Desktop runner: `LinuxEditorAiActionRunner` in `apps/studio_demo/lib/linux_ai_action_runner.dart`
- Desktop gated bridge: `apps/studio_demo/lib/linux_gated_download_bridge.dart`
- Web-safe action layer: `packages/studio_editor_ui/lib/ai_workbench_actions.dart`
- Catalog / capabilities: `packages/studio_editor_ui/lib/model_pack_manager.dart`
- ADR: 0357
- Evidence: `docs/implementation/evidence/s10-editor-desktop-full-runtime-gated-wiring-v1/`
- Mounts: `FoundationApp` via `apps/studio_demo/lib/main.dart`; Web keeps
  `LocalRuntimeUnavailableRunner` and no desktop imports

Official remainingAcceptance stays exactly:

V-017: 「4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。」

V-025: 「已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。」

The official V-017 card remains
`https://huggingface.co/stabilityai/stable-audio-open-small`.

## Desktop capability map

- ASR subtitles: `whisper-base@1.0.0` / `WhisperCppLinuxRuntime`
- Audio stem split: `demucs-htdemucs@1.0.0` / `HtdemucsLinuxRuntime`
- Image smart mask: `mobilesam-vit-t@1.0.0` / `MobileSamLinuxRuntime`
- Image cutout: `birefnet-general@1.0.0` / `BirefnetLinuxRuntime`
- Image inpaint: `lama-big@1.0.0` / `LamaLinuxRuntime`
- Super-resolution: `realesrgan-x4plus@1.0.0` / `RealesrganLinuxRuntime`
- Video mask tracking: `sam2.1-hiera-tiny@1.0.0` / `Sam21LinuxRuntime`
- TTS: `kokoro-82m@1.0.0` / `KokoroLinuxRuntime`
- Voice clone: `cosyvoice2-0.5b@1.0.0` / `CosyVoiceLinuxRuntime`
- Local Agent: `qwen3-1.7b@1.0.0` / `QwenLinuxRuntime`
- Local music: `acestep-1.5@1.0.0` / `yue2-3b@1.0.0` (`engine=yue2` selects YuE2)
- Offline multimodal ingest: V-025 capability `offlineMultimodalIngest` / `MultimodalIngestLinuxRunner`
- Local SFX gated: V-017 remains `GATED_TOKEN_REQUIRED`

Outcomes record `networkRequestCount: 0`,
`licenseStatus: unknown`, `licenseDisposition: allow_with_warning`,
and keep manual editing available. Bindings honor cancellation.

## Gated token callback

Desktop `LinuxGatedDownloadBridge` implements `GatedTokenAttemptPort`.
The token is supplied per attempt, never stored, redacted in
diagnostics, and attached only on allowlisted hops. Fail-closed codes:
`GATED_TOKEN_REQUIRED`, `GATED_AUTH_UNAUTHORIZED`,
`GATED_LICENSE_NOT_ACCEPTED`, plus the official card URL. A successful
official probe does not set `pinnedDigestsReady=true` or mint a grant.

`apps/studio_web` and the web-safe editor libraries do not import
`dart:io` or the desktop helper files.

## Non-claims

- V-017 stays blocked and unpinned; V-025 stays planned
- Frozen tests are not rewritten
- `LICENSE.core` and `user_version=9` stay untouched
- No RNNoise / new SCUNet / CosyVoice3 / OpenVoiceV2 pack ids
- No paid API and no auto-promote of a missing local model
- No invented listening, IoU, or held-out medians
