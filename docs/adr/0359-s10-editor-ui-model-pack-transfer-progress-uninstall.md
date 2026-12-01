# ADR 0359 — Model pack transfer progress, disk preflight, and uninstall

## Status

Accepted for Increment 4.76 (t205u item 2). Owner grant t170u / t189u /
t190u / t199u / t204u and the explicit t205u request to execute items
1, 2, and 3 in order authorize this increment. This increment does not
invent official V-017 file digests, does not claim commercial license
clearance, does not mark any validation task passed, and does not
start typography, XD v1.8, schema v10, or I-004 attach.

## Context

Increment 4.75 wrote succeeded workbench AI outcomes back into the
official `ProjectDocument` as a single undoable transaction. The
catalog panel still listed packs as static status rows: it had no
resumable download progress, no disk-space preflight, and no uninstall
path that reports reclaimed bytes. Official store code already uses
`MODEL_PACK_DISK_INSUFFICIENT` and sliced staging resume.
https://huggingface.co/stabilityai/stable-audio-open-small stays the
official V-017 card and remains unpinned (`pinnedDigestsReady = false`).

Official V-017 remainingAcceptance stays exactly:
4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。

Official V-025 remainingAcceptance stays exactly:
已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。

## Decision

1. Add a web-safe `EditorModelPackTransferController`,
   `ModelPackTransferPhase`, `ModelPackTransferProgress`, and
   `ModelPackTransferDelegate` in
   `packages/studio_editor_ui/lib/model_pack_transfer.dart`. The
   library does not import `dart:io`.
2. Disk-space preflight runs before any `installOrResume` call.
   `requiredDiskBytes = remainingBytes + headroomBytes`. The default
   headroom is `0`, matching the official store rule
   (`availableBytes < remaining`). Insufficient space fails closed
   with the canonical `MODEL_PACK_DISK_INSUFFICIENT` code and 0 bytes
   transferred on that attempt.
3. `ModelPackManagerPanel` shows a disk-space banner, per-pack
   Install / Resume / Pause / Cancel / Uninstall controls (48×48 touch
   targets), and a `LinearProgressIndicator` with resumed-byte status
   while a transfer is active or paused. Pause and Cancel keep staging
   resumable. A failed install never marks the pack ready.
4. Uninstall of an installed or ready pack calls `uninstallPack`,
   transitions status to `notInstalled`, records `reclaimedBytes`,
   refreshes available disk, and leaves manual editing unblocked. A
   failed uninstall keeps the previous installed state.
5. V-017 (`officialV017StableAudioOpenSmallRepo`, catalog id
   `v017-stable-audio-open-small`) cannot be installed through the
   ungated official pin path and refuses with `GATED_TOKEN_REQUIRED`.
   Official digests are not fabricated.
6. `WebStudioApp` stays `dart:io`-free and binds
   `WebModelPackTransferUnavailableDelegate`, which reports
   `LOCAL_RUNTIME_UNAVAILABLE` and never claims local disk access.
7. Desktop-only `LinuxModelPackTransferBridge` in
   `apps/studio_demo/lib/linux_model_pack_transfer_bridge.dart` binds
   the delegate to the official `studio_model_install` store /
   staging / uninstall pipeline and a real filesystem disk probe.
   Tests use `Directory.systemTemp.createTempSync` only and must never
   delete `/workspace/studio-model-packs`. The bridge is never
   imported by `apps/studio_web`.

## Consequences

Manual editing stays available when a pack is missing, a transfer
fails, or the Web runtime is unavailable. 87-task counts stay 0 / 62
/ 12 / 13. V-017 stays blocked; V-025 stays planned. Item 3 (Web /
Linux build walkthrough) follows.
