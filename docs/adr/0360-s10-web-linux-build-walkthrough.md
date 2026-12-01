# ADR 0360 — Web and Linux build walkthrough

## Status

Accepted for Increment 4.77 (t205u item 3). Owner grant t170u / t189u /
t190u / t199u / t204u and the explicit t205u request to execute items
1, 2, and 3 in order authorize this increment. This increment does not
invent official V-017 file digests, does not claim commercial license
clearance, does not mark any validation task passed, and does not
start typography, XD v1.8, schema v10, or I-004 attach.

## Context

Increments 4.75 and 4.76 closed AI writeback and official pack
transfer UI. `apps/studio_web` still carried a pre-existing analyzer
info finding in `pending_result_idb.dart` (`is! JSString` against a
JS interop value). Item 3 asked for a real `flutter build web` and
Linux desktop build, plus cleanup of that leftover warning.
https://huggingface.co/stabilityai/stable-audio-open-small stays the
official V-017 card and remains unpinned (`pinnedDigestsReady = false`).

Official V-017 remainingAcceptance stays exactly:
4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。

Official V-025 remainingAcceptance stays exactly:
已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。

## Decision

1. Replace the `value is! JSString` runtime check in
   `apps/studio_web/lib/pending_result_idb.dart` with the official
   `dart:js_interop` `isA<JSString>()` pattern already used in
   `rtc_peer.dart`. IndexedDB cursor behavior is unchanged: a
   non-string stored value still fails with
   `PENDING_RESULT_INTEGRITY`. `apps/studio_web` stays `dart:io`-free.
2. Run a real `flutter build web` in `apps/studio_web` and a real
   `flutter build linux --debug` in `apps/studio_demo`. Record exact
   commands, exit codes, durations, and artifact sizes in
   `build-report.json`. Do not commit `build/` outputs.
3. If a Linux build had failed only for missing host packages, the
   report would record the exact missing dependency and would not
   invent a pass. On this host the Linux toolchain (clang, cmake,
   ninja, pkg-config, GTK3) was present and the debug bundle built
   successfully.

## Consequences

`flutter analyze` over `packages/studio_editor_ui`,
`packages/studio_model_install`, `apps/studio_demo`, and
`apps/studio_web` reports no issues. 87-task counts stay 0 / 62 / 12
/ 13. V-017 stays blocked; V-025 stays planned. t205u items 1, 2,
and 3 are complete. Further work waits on an explicit owner request.
