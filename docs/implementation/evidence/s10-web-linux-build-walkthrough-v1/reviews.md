# Reviews — S10 Web / Linux build walkthrough v1

Official V-017 card:
https://huggingface.co/stabilityai/stable-audio-open-small

Official V-017 remainingAcceptance stays exactly:
4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。

Official V-025 remainingAcceptance stays exactly:
已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。

## Review 1 — plan binding

Increment 4.77 binds a real `flutter build web` in `apps/studio_web`
and a real `flutter build linux --debug` in `apps/studio_demo`, after
cleaning the leftover `pending_result_idb.dart` JS interop check
(`isA<JSString>()` instead of `is! JSString`). Web stays
`dart:io`-free. Build outputs stay uncommitted. This review does not
invent V-017 digests or mark V-017 / V-025 passed.

## Review 2 — acceptance gates

`flutter analyze` over the four named targets reports no issues.
`apps/studio_web` `flutter test` passed 15 tests on the VM target and
27 tests on `--platform chrome`. `packages/studio_editor_ui` and
`apps/studio_demo` required unit tests stayed green. `build-report.json`
records web exit code 0 (`main.dart.js` 2,979,714 bytes) and Linux
debug exit code 0 (`bundle/studio_demo` 47,016 bytes plus
`libflutter_linux_gtk.so` 43,442,920 bytes). 87-task counts stay
0 / 62 / 12 / 13.

## Review 3 — non-claims

This increment does not claim commercial license clearance, does not
auto-promote a missing pack to a paid cloud job, does not rewrite
frozen remainingAcceptance strings, and does not start typography,
XD v1.8, schema v10, or I-004 attach. Official V-017 stays unpinned
and blocked. V-025 stays planned. A Flutter Wasm dry-run notice is
not treated as a shipped `--wasm` build. t205u items 1, 2, and 3
are complete; further work needs an explicit owner request.
