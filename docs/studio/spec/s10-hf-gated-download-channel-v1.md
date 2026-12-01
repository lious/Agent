# s10-hf-gated-download-channel-v1

Increment 4.71 plan supplement for the client gated-model download
channel. Timezone: Asia/Shanghai (UTC+8). This is not a V-017 pass.

## Binding

- Task: `V-017` 「Stable Audio Small离线短SFX/loop」
- Official card: `https://huggingface.co/stabilityai/stable-audio-open-small`
- Dart package: `packages/studio_model_install`
- Types: `GatedRepoDescriptor`, `GatedDownloadAuthChannel`,
  `HfTokenProvider`, `GatedDownloadPreflight`, `GatedDownloadErrorCode`,
  `GatedDownloadException`
- Official descriptor: `officialV017StableAudioOpenSmallRepo`
- ADR: 0354
- Evidence: `docs/implementation/evidence/s10-hf-gated-download-channel-v1/`

Official remainingAcceptance stays exactly:

「4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。」

s8d / s6b already name official `stabilityai/stable-audio-open-small`.
Increment 4.68 recorded the anonymous `GatedRepo` HTTP 401. This
increment does not invent file digests or use an unofficial mirror.

## Channel rules

- Token is supplied dynamically per download via `HfTokenProvider`.
  It is never persisted to disk, SQLite, a manifest, audit logs, or
  exception / diagnostic text.
- Default host allowlist is `huggingface.co`. HTTPS is required except
  for an injectable loopback override used only in unit tests.
- `followRedirects=false` on every hop. `Authorization: Bearer <token>`
  is attached only on allowlisted hops and is stripped when a redirect
  leaves the allowlist (Xet / S3 / CDN).
- Fail-closed codes: `GATED_TOKEN_REQUIRED`,
  `GATED_AUTH_HOST_DISALLOWED`, `GATED_AUTH_UNAUTHORIZED`,
  `GATED_LICENSE_NOT_ACCEPTED`. 401 / 403 errors include the official
  `cardUrl`.
- `expectedSha256`, when provided, is always verified. A mismatch
  deletes the partial file.
- `pinnedDigestsReady` stays `false`. `licenseStatus` stays `unknown`
  with `allow_with_warning`. `grantRef` stays null.

## Tests

`packages/studio_model_install/test/model_pack_gated_download_test.dart`
covers missing/blank token, scheme/host refusal, 401, 403, cross-host
redirect Authorization stripping plus SHA-256 verify, digest mismatch
cleanup, token redaction, and the honest V-017 descriptor.

Frozen tests, including I-028, I-036, I-037, and 4.58 / 4.66 / 4.67 /
4.68 / 4.69 / 4.70 untouched-field snapshot tests, are not rewritten.

## Non-claims

- V-017 stays `blocked`. Official remainingAcceptance is not rewritten.
- Official weights are not downloaded or committed in this increment.
- `LICENSE.core` stays untouched. `user_version` stays 9.
- Do not invent an RNNoise pack id, a SCUNet Studio pack id, or
  CosyVoice3 / OpenVoiceV2 pack ids.
- Do not open a paid API or auto-promote a missing local model.
