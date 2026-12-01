# Increment 4.74 reviews

Timezone: Asia/Shanghai (UTC+8).

## Review 1 — plan binding

t204u asked to continue wiring into the editor business layer and UI.
Increment 4.73 already exposed `EditorAiActionController` and bound
Whisper plus Demucs in `apps/studio_demo`. The remaining verified
Linux runtimes and `MultimodalIngestLinuxRunner` already existed and
were not a reason to invent new pack ids. The official V-017 card
remains `https://huggingface.co/stabilityai/stable-audio-open-small`.

This increment expands `LinuxEditorAiActionRunner` to all twelve
official packs plus V-025 ingest, adds `offlineMultimodalIngest` to
the web-safe catalog, binds `LinuxGatedDownloadBridge` as the desktop
`GatedDownloadAuthChannel` callback, and leaves official
remainingAcceptance exactly:

V-017: 「4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。」

V-025: 「已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。」

## Review 2 — acceptance gates

`apps/studio_demo/test/linux_ai_action_runner_test.dart` and the
updated `ai_workbench_action_ui_test.dart` verified:

- Scripted bindings cover all twelve official pack capabilities plus
  V-025 ingest, with `networkRequestCount=0`, honest
  `unknown` / `allow_with_warning` license notices, and manual
  editing available. YuE2 is a distinct `engine=yue2` route.
- Direct V-017 execution stays `GATED_TOKEN_REQUIRED` with
  `pinnedDigestsReady=false`.
- Official missing-input paths refuse with `AI_ACTION_INPUT_REQUIRED`
  without starting live inference. Official V-025 ingest of a local
  fixture records `paidParseCount=0` and
  `vlVisualInferenceClaimed=false`.
- The desktop gated bridge fails closed with zero HTTP requests when
  the token is blank; 401 / 403 surface
  `GATED_AUTH_UNAUTHORIZED` / `GATED_LICENSE_NOT_ACCEPTED`, the
  official card URL, and redacted diagnostics. An authorized loopback
  probe does not pin digests, persist the token, or mint a grant.
- The workbench shows an `offlineMultimodalIngest` run control.

`ai_workbench_actions.dart` and `model_pack_manager.dart` do not
import `dart:io`. `apps/studio_web` does not import the desktop
helpers. `LICENSE.core` is untouched. Counts stay 0 complete / 62
partial / 12 planned / 13 blocked. V-017 stays blocked. V-025 stays
planned. Weights and tokens are not committed.

## Review 3 — non-claims

This increment is desktop runtime and gated-callback wiring only. It
does not download or pin official V-017 weights, does not invent file
digests, and does not bind `GatedDownloadAuthChannel` inside web-safe
editor libraries. It does not rewrite frozen tests, including I-028,
I-036, I-037, or 4.58–4.73 untouched-field snapshot tests. It does not
invent an RNNoise pack id, a new SCUNet Studio pack id, or CosyVoice3
/ OpenVoiceV2 pack ids. It does not open a paid API, auto-promote a
missing local model, or start typography / XD v1.8 / schema v10 /
I-004 attach. Human listening or IoU medians are not invented. A
successful official probe is not a V-017 pass.
