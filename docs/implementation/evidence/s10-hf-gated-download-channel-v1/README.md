# Increment 4.71 evidence — Hugging Face gated download channel

Timezone: Asia/Shanghai (UTC+8).

This directory records the client channel that can attach a
user-supplied Hugging Face token to official gated-model downloads.
It does not contain weights, tokens, or fabricated V-017 digests.

This is not a V-017 pass. `officialV017StableAudioOpenSmallRepo`
reports `pinnedDigestsReady=false`. V-017 stays `blocked`.

## Artifacts

- `contract.json` — increment contract and non-claims
- `reviews.md` — three reviews (plan binding, acceptance gates,
  non-claims)

## Dart

`GatedDownloadAuthChannel` in `packages/studio_model_install`, tested
by `test/model_pack_gated_download_test.dart`.
