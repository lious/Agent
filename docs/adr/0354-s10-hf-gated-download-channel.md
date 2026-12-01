# ADR 0354 — Client gated-model download channel with a user Hugging Face token

## Status

Accepted for Increment 4.71. Owner grant t170u / t189u / t190u / t199u
and the explicit t203u request 「先把客户端「带用户 HF 令牌下载门控模型」的通道机制写好」
authorize this channel. This increment does not invent official V-017
file digests, does not use an unofficial mirror, does not download
`stabilityai/stable-audio-open-small` weights, and does not mark V-017
passed. Typography, XD v1.8, schema v10, and I-004 attach are not
started. An RNNoise pack id, a new SCUNet Studio pack id, and
CosyVoice3 / OpenVoiceV2 pack ids are not invented.

## Context

s8d / s6b already name official `stabilityai/stable-audio-open-small`
as the V-017 Stable Audio Open Small candidate. Increment 4.68
live-checked the official card: API `gated=auto`, anonymous LICENSE
and weight resolve return HTTP 401 with `x-error-code: GatedRepo`.
Official pins require real upstream size and SHA-256; those must not
be fabricated. The client still needed a fail-closed channel that can
attach a *user-supplied* Hugging Face token when the user has accepted
the official model-card license.

## Decision

1. Add `GatedDownloadAuthChannel`, `GatedRepoDescriptor`,
   `HfTokenProvider`, `GatedDownloadPreflight`, and
   `GatedDownloadErrorCode` in `packages/studio_model_install`.
2. Register `officialV017StableAudioOpenSmallRepo` with
   `cardUrl=https://huggingface.co/stabilityai/stable-audio-open-small`,
   `gated=true`, `licenseAcceptanceRequired=true`, `authScheme=bearer`,
   and `pinnedDigestsReady=false`. Do not add a fake
   `OfficialModelPackPin` to `officialStudioPackPins`.
3. The token is supplied per download through `HfTokenProvider` and is
   never persisted to disk, SQLite, a manifest, audit logs, or
   exception / `toString` output. `redactToken` is the only diagnostic
   helper.
4. Authorization is attached only after a fail-closed HTTPS + host
   allowlist check. The default allowlist is `huggingface.co`.
   Injectable host overrides and `allowInsecureLoopback` exist only for
   loopback unit tests.
5. Authenticated hops use `followRedirects=false`. When a redirect
   leaves the allowlist (Hugging Face Xet / S3 / CDN presigned URLs),
   the `Authorization` header is always stripped.
6. Structured fail-closed codes:
   - missing or blank token: `GATED_TOKEN_REQUIRED` (0 network requests)
   - disallowed scheme or host: `GATED_AUTH_HOST_DISALLOWED` (0 requests)
   - HTTP 401, including `x-error-code: GatedRepo`: `GATED_AUTH_UNAUTHORIZED`
   - HTTP 403 (license not accepted): `GATED_LICENSE_NOT_ACCEPTED`
   Errors carry the official `cardUrl`.
7. When `expectedSha256` is provided, verification is never bypassed.
   A mismatch deletes the partial file. Missing commercial-grant
   evidence stays `unknown` / `allow_with_warning`. No grant is minted.
8. V-017 stays `blocked`. Official remainingAcceptance stays exactly:

「4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。」

   Official remainingAcceptance is unchanged.
   87-task counts stay 0 complete / 62 partial / 12 planned / 13
   blocked. `LICENSE.core` and `user_version=9` stay untouched.

## Consequences

The client can now accept a user token and talk to official gated
Hugging Face hosts without leaking the token or following it onto a
CDN. V-017 remains unpinned and blocked until an authorized fetch
verifies real official digests and the remaining listening / duration
acceptance is actually run.
