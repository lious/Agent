# Increment 4.71 reviews

Timezone: Asia/Shanghai (UTC+8).

## Review 1 — plan binding

s8d and s6b already name official
`stabilityai/stable-audio-open-small` as the V-017 Stable Audio Open
Small candidate, with the official card
`https://huggingface.co/stabilityai/stable-audio-open-small`.
Increment 4.68 live-checked that card as gated (`gated=auto`;
anonymous LICENSE and `model.safetensors` resolve return HTTP 401,
`x-error-code: GatedRepo`) and did not pin fabricated digests or use
an unofficial mirror.

This increment binds a client channel in the existing
`packages/studio_model_install` module:
`GatedDownloadAuthChannel`, `GatedRepoDescriptor`, `HfTokenProvider`,
and `officialV017StableAudioOpenSmallRepo`. The descriptor is
intentionally not an `OfficialModelPackPin`. Official remainingAcceptance
stays exactly:

「4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。」

## Review 2 — acceptance gates

Unit and loopback `HttpServer` tests in
`packages/studio_model_install/test/model_pack_gated_download_test.dart`
verified:

- Missing or blank token fails closed with `GATED_TOKEN_REQUIRED` and
  0 HTTP requests.
- `http://huggingface.co/...`, `https://example.com/...`, and
  loopback HTTP without the insecure-loopback override fail with
  `GATED_AUTH_HOST_DISALLOWED` and 0 HTTP requests. The Bearer token
  is never sent.
- HTTP 401 with `x-error-code: GatedRepo` maps to
  `GATED_AUTH_UNAUTHORIZED` and includes the official `cardUrl`. The
  raw token is absent from `toString`.
- HTTP 403 maps to `GATED_LICENSE_NOT_ACCEPTED` with the official
  `cardUrl` and a redacted exception.
- A 302 from allowlisted `127.0.0.1` to `localhost` (CDN-style
  second hop) sends `Authorization` on hop 1 and strips it on hop 2.
  The payload SHA-256 is verified. The token is absent from the result,
  hops, destination bytes, and exception text.
- A SHA-256 mismatch fails closed with `MODEL_PACK_BAD_SIGNATURE` and
  deletes the destination and `.part` file.
- `officialV017StableAudioOpenSmallRepo.pinnedDigestsReady` is false.
  No `stable-audio` id is added to `officialStudioPackPins`.
  `licenseStatus` remains `unknown` with `allow_with_warning`. No
  grant is minted.

`dart analyze packages/studio_model_install` is clean. The full
`packages/studio_model_install/test/` suite passes. `user_version`
stays 9. `LICENSE.core` is untouched. Counts stay 0 complete / 62
partial / 12 planned / 13 blocked. Weights are not committed.

## Review 3 — non-claims

This increment is the client token channel only. It does not download
or pin official V-017 weights, does not invent file sizes or SHA-256
digests, and does not use an unofficial mirror. It does not mark
V-017 complete or passed; V-017 stays blocked because listening
medians, 44.1 kHz / duration legality, and export completeness were
not invented. It does not rewrite frozen tests, including I-028, the
two I-036 `fts5Enabled` assertions, I-037, or 4.58 / 4.66 / 4.67 /
4.68 / 4.69 / 4.70 untouched-field snapshot tests. It does not invent
an RNNoise pack id, a new SCUNet Studio pack id, or CosyVoice3 /
OpenVoiceV2 pack ids. It does not open a paid API or auto-promote a
missing local model. Typography, XD v1.8, schema v10, and I-004
attach are not started.
