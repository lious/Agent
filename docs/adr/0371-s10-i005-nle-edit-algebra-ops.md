# ADR 0371 — Additive I-005 NLE edit-algebra operations

## Status

Accepted for Increment 4.88 (t213u). Owner grant t170u / t189u / t190u /
t199u / t204u / t205u / t208u and the explicit t213u request to finish
every planning-document item whose code layer can be written now
authorize this increment. Official I-005 stays `partial`. This increment
does not rewrite frozen Increment I-005 sources or tests, does not invent
TrimPlanner or PlanGraph, does not start I-004 attach, does not open
video/caption mute/solo, OS clipboard, auto-close, or mobile gestures,
does not claim an I-007 remapping runtime or V-003 pass, and does not
start typography, XD v1.8, or schema v10.

The official I-005 remainingAcceptance sha256 remains
`020aac0478a449aee3edbd844c804b66ed04b5590dda87e711a957bd47295177`.

## Context

Section 3 of the studio specification already has first-class invertible
commands for split, trim, ripple trim, roll, slip, slide, move, paste
insert/overwrite, lift-by-id, and ripple-delete. What was still missing
as a detached, web-safe algebra — without modifying the frozen
`studio_document` edit core — was a first-class source-bin
`InsertClip` / `OverwriteClip`, a three-point insert/replace resolver,
range lift versus extract, a constant-rate stretch with an explicit
pitch/sync guard, and an atomic multi-op transaction.

Official I-005 remainingAcceptance stays exactly:
第3节每操作正反例通过（未完成：关键帧行、Retime/转场、复合嵌套、视频/字幕mute/solo、syncLock、移动端长按/双指、auto-close、OS剪贴板、Slip/Roll/Slide字段级invert）。0.02s OFF_FRAME_GRID链接偏移已由 Increment 2.82 官方化（视频0秒/音频0.02秒链接，move+1秒后1/1.02；强制只移视频标 allowOutOfSync；unlink 后两 Clip 仍在且不重定位；视频自身移动 0.02 秒仍为 NOT_ON_FRAME；冻结 s3 1/30 秒替代用例未改写）。不发明 TrimPlanner，不开视频/字幕 mute/solo，不发明 OS 剪贴板 / auto-close / 移动端手势，不静默清除其余 remainingAcceptance 标签，不据此把 I-005 标 complete。 UI拖动可实时clamp用于预览、最终命令必须提交被clamp后的精确参数并让用户看见、AI调用默认拒绝而非偷偷修正、越界最终命令无写，已由 Increment 3.02 在 packages/studio_command_clamp_probe 的 CommandClampAdmission 层官方化（SOURCE_OUT_OF_RANGE / TRANSITION_HANDLE_SHORT / COLLISION / SYNC_LOCKED、CLAMPED_PARAMETERS_NOT_VISIBLE、SILENT_CORRECTION_FORBIDDEN；预览 clamp 不写）。不发明 TrimPlanner 或 Flutter 组件树，不重验 Increment 2.82 / 冻结 s3 1/30 秒套件，不静默清除其余 remainingAcceptance 标签，不据此把 I-005 标 complete。 REVISION_CONFLICT / READSET_STALE / FIELD_LOCKED 须保留候选、只有重新 plan 并再次预览才可提交、不能自动重试覆盖写，已由 Increment 3.03 在 packages/studio_conflict_replan_probe 的 ConflictReplanAdmission 层官方化（AUTO_RETRY_OVERWRITE_FORBIDDEN、CANDIDATE_NOT_RETAINED、REPLAN_PREVIEW_REQUIRED）。不发明 TrimPlanner、PlanGraph 或 Flutter 组件树，不重验 Increment 3.02 / 2.82 / 冻结 s3 1/30 秒套件 / I-003 / I-025，不静默清除其余 remainingAcceptance 标签，不据此把 I-005 标 complete。 失败导出/云生成取消不撤销用户已完成剪辑，已由 Increment 3.04 在 packages/studio_job_cancel_probe 的 JobCancelAdmission 层官方化（USER_EDITS_MUST_BE_RETAINED、JOB_CANCEL_KIND_UNKNOWN）。不是 ADR 0028 手势取消、Increment 3.03 / 3.02 或官方 I-024 导出套件的重验。不发明 WorkflowCoordinator 或 I-014 RestoreService，不静默清除其余 remainingAcceptance 标签，不据此把 I-005 标 complete。

Official I-016 remainingAcceptance stays exactly:
目标decode/compose/encode通过；CV/CF只释放一次；取消100轮无pool泄漏；后台到期checkpoint而非假完成。

Official I-017 remainingAcceptance stays exactly:
1080p30样本10次可重开；Surface/JNI引用无泄漏；设备丢失可恢复；编码失败无空成片发布。

Official I-018 remainingAcceptance stays exactly:
NV12路径/CPU copy差异显式；COM线程与Release配对；设备重置后不复用失效纹理；20次seek±1帧。

Official I-019 remainingAcceptance stays exactly:
目标样本导出/音画时钟通过；modifier不匹配显式copy；100轮取消无fd泄漏。

Official I-061 remainingAcceptance stays exactly:
V-026安全/预览fixture通过；未支持扩展不静默丢；归档不拉外链；未纳入版本则任务保持planned而非写ADR充实现。 Increment 3.83 已在 packages/studio_graphics_3d 的 Preview3DPort 层官方化受限预览/变换/图层引用与冻结归档协议（外链自动请求=0、未支持扩展不静默丢弃、归档不拉外链、NeRF/3DGS 关闭），但门禁 V-026=gltf-preview 仍未满足，真实运行时与预览一致性夹具仍未打开，不据此把 I-061 标 complete。

Official V-026 remainingAcceptance stays exactly:
外部URL自动请求=0、100个损坏输入不越界/崩溃、未支持扩展显式拒绝，已由 Increment 2.63 在 packages/studio_gltf_probe 的 UntrustedGltfAdmission 层官方化（EXTERNAL_URL_FORBIDDEN 且 networkRequestCount=0、EXTENSION_UNSUPPORTED 不静默丢弃、未知节点保留在报告中但不执行、100 个损坏输入 DAMAGED_INPUT）。3 份 fixture 预览/归档重开一致仍未打开，不发明 glTF runtime，不宣称 V-026=gltf-preview，不启动 I-061，不打开 NeRF/3DGS，不据此把 V-026 标 complete。

Official I-059 remainingAcceptance stays exactly:
通过V-006数值/观感各自资格；无HDR硬件不标观感实测；缺功能保原参数只读；变更tonemap要用户确认。 Increment 3.84 已在 packages/studio_color_effects 的 ColorEffectsPack / HdrExportProfile 层官方化上述协议（无 HDR 显示器只做数值验证且不声称观感合格、缺功能保原参数只读、变更 tonemap 要用户确认、不得静默截成 8bit 或丢掉 metadata/range），但门禁 V-006=advanced-color 仍未满足，真实运行时与数值/观感实测仍未打开，不据此把 I-059 标 complete。

Official V-006 remainingAcceptance stays exactly:
线性参考CPU/GPU归一误差目标≤0.002、metadata/范围100%保留、无HDR显示器只验证数值且不声称观感合格，已由 Increment 2.69 官方化。旋转只应用一次，已由 Increment 2.89 官方化。 图像 ICC 先变换，已由 Increment 2.91 在 packages/studio_icc_first_probe 的 IccFirstAdmission 层官方化（ICC_TRANSFORM_SKIPPED、ICC_MUST_BE_FIRST；无 profile 的图像不强制 ICC）。 V-006=advanced-color 数值误差与观感资格仍未实测，不发明 ICC/HDR/LUT 运行时，不重验 Increment 2.69 / 2.89，不启动 I-059，不据此把 V-006 标 complete。

Official I-055 remainingAcceptance stays exactly:
中英/RTL测试无截断关键动作；无拖拽也能split/trim/save/export；200%字号与键盘焦点顺序可用。 Increment 3.82 已在 packages/studio_editor_ui 的 LocaleBundle / AccessibilityActionMap / AccessibilityAuditor 层官方化上述协议（中英与 RTL 夹具关键动作不截断、split/trim/save/export 不必拖拽、200% 字号确认/取消仍可点、键盘焦点顺序可用），但真机读屏与用户可用性仍须人工测试，不宣传未验收语言质量，不据此把 I-055 标 complete。 Increment 4.30 已在 SemanticTree 层补齐 12D 片段/图层替代操作组件接口（不必双指拖即可 select/jump/in-out/nudge/lock 与图层上下移/数值变换/修边），但真机读屏、用户可用性与市场化语言质量仍未验收，不宣称 OS 辅助设备通过，不据此把 I-055 标 complete。

Official V-017 remainingAcceptance stays exactly:
4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。

Official V-025 remainingAcceptance stays exactly:
已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。

Official V-024 remainingAcceptance stays exactly:
目标true-peak≤设定ceiling+0.1dB；延迟补偿后相位/长度误差≤1sample；无NaN；同fixture输出误差在冻结容差内。

Official I-060 remainingAcceptance stays exactly:
truepeak/长度达到V-024；同图预览/导出算法一致；preset改变可undo；手调音量不被分析改写。

## Decision

1. Add a new web-safe package `packages/studio_nle_ops` (zero
   `dart:io`) that builds on `ProjectDocument` / `applyEdit` without
   modifying frozen I-005 files. The engine does not extend the sealed
   `EditOperation` type.
2. `NleEngine.apply` implements:
   - `InsertClip`: ripple-insert a source interval, split spanning
     items, shift later content, and fill non-target holes with
     explicit Gap items.
   - `OverwriteClip`: carve `[at, at+L)` on the target track only,
     leaving later content unmoved.
   - `ThreePointEdit`: resolve exactly three of {sourceIn, sourceOut,
     timelineIn, timelineOut} into an insert or replace.
   - `LiftRange` / `ExtractRange`: lift leaves an explicit Gap;
     extract ripple-closes the hole.
   - `RateStretch`: constant positive rational rate, `ripple` or
     `fit`. `preservePitch` is refused
     (`PITCH_PRESERVE_RUNTIME_CLOSED`). Linked clips must stretch
     together or the edit is `SYNC_LOCK_VIOLATION`.
   - `NleBatch`: all-or-nothing; mid-batch failure rolls back and is
     `NLE_BATCH_ABORTED`.
3. Every successful apply returns a compensating `RestoreSlice`
   inverse. `apply(apply(s, op).document, inverse)` restores the
   canonical document hash with integer rational `Q` ticks (no
   floating-point time).
4. Invariants: no negative duration, no overlapping clips on a
   non-compositing lane, source media bounds
   (`CLIP_MEDIA_BOUNDS_EXCEEDED`), locked tracks (`TRACK_LOCKED`),
   locked+syncLock moves (`SYNC_LOCK_VIOLATION`). New assets cannot
   be attached (`I004_ATTACH_NOT_OPENED` is reserved; insert/overwrite
   only reference assets already in the document). Honesty flags
   `i005Claimed`, `i004AttachOpened`, `i007Claimed`,
   `trimPlannerInvented`, and `planGraphInvented` stay false.

## Consequences

- Remaining section-3 insert / overwrite / three-point / lift-vs-extract
  / constant-rate stretch algebra can be exercised on Linux and Web
  without rewriting the frozen edit core.
- I-005 stays partial. Keyframe-row invert, opened Retime/transition
  runtimes, compound-nest runtime completion, mute/solo, OS clipboard,
  mobile gestures, and I-004 attach remain out of scope.
