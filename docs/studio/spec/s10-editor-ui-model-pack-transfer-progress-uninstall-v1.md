# S10 editor UI model pack transfer progress and uninstall (v1)

Increment 4.76, ADR 0359, t205u item 2. This supplement does not
rewrite remainingAcceptance strings or invent V-017 / V-025 passes.

Official V-017 card:
https://huggingface.co/stabilityai/stable-audio-open-small

Official V-017 remainingAcceptance stays exactly:
4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。

Official V-025 remainingAcceptance stays exactly:
已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。

## Scope

- Web-safe `EditorModelPackTransferController` and structured types
  `ModelPackTransferPhase` (`idle`, `checkingDisk`, `downloading`,
  `paused`, `verifying`, `uninstalling`, `failed`),
  `ModelPackTransferProgress`, and `ModelPackTransferDelegate`
  (`probeAvailableDiskBytes`, `installOrResume`, `cancelTransfer`,
  `uninstallPack`) in `packages/studio_editor_ui`.
- Disk preflight: `requiredDiskBytes = remainingBytes +
  headroomBytes`. Official default headroom is 0. Refuse with
  `MODEL_PACK_DISK_INSUFFICIENT` and 0 transfer bytes when
  `availableDiskBytes < requiredDiskBytes`.
- Resumable progress streamed into `ModelPackManagerPanel`
  (`LinearProgressIndicator`, downloaded / total / resumedFrom
  bytes). Pause / Cancel keep staging; Resume continues from the last
  committed bytes.
- Uninstall of installed / ready packs reports `reclaimedBytes` and
  returns the pack to `notInstalled` without blocking manual editing.
- V-017 stays unpinned and is refused with `GATED_TOKEN_REQUIRED` on
  the ungated install path. Official digests are not invented.
- `WebStudioApp` binds `WebModelPackTransferUnavailableDelegate`
  (`LOCAL_RUNTIME_UNAVAILABLE`). `LinuxModelPackTransferBridge` is
  desktop-only, uses official `studio_model_install` primitives, and
  is tested in `Directory.systemTemp` only.

## Non-goals

Typography, XD v1.8, schema v10, I-004 attach, paid APIs, merging to
`main`, inventing `rnnoise@1.0.0` or unofficial pack ids, rewriting
frozen tests, or deleting `/workspace/studio-model-packs`.
