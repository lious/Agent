# S10 Web / Linux build walkthrough (v1)

Increment 4.77, ADR 0360, t205u item 3. This supplement does not
rewrite remainingAcceptance strings or invent V-017 / V-025 passes.

Official V-017 card:
https://huggingface.co/stabilityai/stable-audio-open-small

Official V-017 remainingAcceptance stays exactly:
4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。

Official V-025 remainingAcceptance stays exactly:
已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。

## Scope

- Clean the leftover `apps/studio_web` analyzer info in
  `pending_result_idb.dart` by using `isA<JSString>()` instead of
  `is! JSString`, without changing IndexedDB semantics and without
  importing `dart:io`.
- Run `flutter analyze packages/studio_editor_ui
  packages/studio_model_install apps/studio_demo apps/studio_web`
  and require "No issues found!".
- Run a real `flutter build web` in `apps/studio_web` and a real
  `flutter build linux --debug` in `apps/studio_demo`. Record
  commands, exit codes, durations, and key artifact sizes in
  `docs/implementation/evidence/s10-web-linux-build-walkthrough-v1/build-report.json`.
- Run `apps/studio_web` tests (`flutter test`, plus
  `flutter test --platform chrome` for `@TestOn('browser')` files).
- Do not commit `build/` artifacts. Do not invent a Linux pass if
  the only failure is a missing host package.

## Non-goals

Typography, XD v1.8, schema v10, I-004 attach, paid APIs, merging to
`main`, inventing unofficial pack ids, rewriting frozen tests, or
deleting `/workspace/studio-model-packs`.
