# Increment 4.72 reviews

Timezone: Asia/Shanghai (UTC+8).

## Review 1 — plan binding

t204u asked to continue wiring into the editor business layer and UI.
The official twelve pack pins already live in `officialStudioPackPins`,
and Increment 4.71 already registered
`officialV017StableAudioOpenSmallRepo` with `pinnedDigestsReady=false`.
The Linux workbench shell is `FoundationApp` in `studio_editor_ui`,
which `apps/studio_demo` mounts. `apps/studio_web` already depends on
`studio_editor_ui` but only imports web-safe files such as
`project_inspector.dart`, because the FoundationApp barrel imports
`dart:io`.

This increment adds a web-safe catalog barrel,
`EditorModelCatalogController`, and `ModelPackManagerPanel`, mounts it in `FoundationApp` and
`WebStudioApp`, and leaves official remainingAcceptance exactly:

「4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。」

## Review 2 — acceptance gates

Controller and widget tests in
`packages/studio_editor_ui/test/model_pack_manager_ui_test.dart`
verified:

- Twelve official pinned packs plus one V-017 row with
  `pinnedDigestsReady=false`, honest `unknown` /
  `allow_with_warning` license banners, and no commercial grant
  claim.
- Capability preflight returns `MODEL_NOT_INSTALLED` for a missing
  pack, `MODEL_PACK_NOT_READY` for installed-but-not-ready, and
  `GATED_TOKEN_REQUIRED` for local SFX gated, while
  `manualEditingAvailable` stays true.
- The token field uses `obscureText: true`. An empty submit shows
  `GATED_TOKEN_REQUIRED` and the official card URL.
- Scripted 401 / 403 attempts show `GATED_AUTH_UNAUTHORIZED` and
  `GATED_LICENSE_NOT_ACCEPTED` with the official card URL. The raw
  token is absent from visible error text, the cleared field,
  `controller.toString()`, and `snapshot()`.

`model_pack_manager.dart` and `studio_model_install_catalog.dart` do
not import `dart:io`. `LICENSE.core` is untouched. Counts stay 0
complete / 62 partial / 12 planned / 13 blocked. V-017 stays blocked.
Weights and tokens are not committed.

## Review 3 — non-claims

This increment is editor catalog and gated-token wiring only. It does
not download or pin official V-017 weights, does not invent file
digests, and does not bind `GatedDownloadAuthChannel` inside the
web-safe panel. It does not rewrite frozen tests, including I-028,
I-036, I-037, or 4.58–4.71 untouched-field snapshot tests. It does not
invent an RNNoise pack id, a new SCUNet Studio pack id, or CosyVoice3
/ OpenVoiceV2 pack ids. It does not open a paid API, auto-promote a
missing local model, or start typography / XD v1.8 / schema v10 /
I-004 attach. Finished workbench chrome is not claimed.
