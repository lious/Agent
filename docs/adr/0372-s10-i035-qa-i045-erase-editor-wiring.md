# ADR 0372 — I-035 QA loop and I-045 erase-session editor wiring

## Status

Accepted for Increment 4.89 (t213u), the final batch of the approved
ten-increment code roadmap. Official I-035 stays `planned`. Official
I-045 stays `partial`. This increment does not rewrite frozen
Increment 3.81 QaService / RepairPlanner / ReviewSession sources or
tests, does not rewrite frozen Increment 2.64 EraseLayerSession or
Increment 2.66 VideoEraseSession sources or tests, does not call
`EraseLayerSession.proposeSmartMask`, does not auto-pass QA findings,
does not rewrite locked or manual captions, does not auto-accept an
erase result, does not claim V-020 or V-012, and does not start
typography, XD v1.8, schema v10, or I-004 attach.

## Context

I-035 already has a DEV QaService loop in `packages/studio_quality`,
but the editor still needed a deterministic, web-safe workbench that
can inspect a timeline/caption/audio/export snapshot, emit explicit
fix proposals, and apply an accepted proposal in one undoable
transaction — without auto-pass or locked-caption mutation. I-045
already has VideoEraseSession / EraseLayerSession contracts, but the
editor still needed a guarded review surface for brush / polygon /
smart-mask region proposals, locked-tile protection, and
side-by-side accept/reject.

Official I-035 remainingAcceptance stays exactly:
已正确镜头重新付费生成=0；锁字幕改动=0；低置信不自动通过；修复次数/付费不超批准上限。 Increment 3.81 已在 packages/studio_quality 的 QaService / RepairPlanner / ReviewSession 层官方化上述协议（passedShotsPaidRegenerated=0、lockedCaptionsRewritten=0、低置信不得 auto-pass、默认最多 2 轮、未批准付费报价 APPROVAL_REQUIRED、定位不明转人工），但门禁 V-020=qa 仍未满足，真实模型判断与像素审片 UI 仍未打开，不据此把 I-035 标 complete。

Official I-045 remainingAcceptance stays exactly:
锁mask/字幕不变、中断从最近有效chunk续、推断区域标记、10段时序QA达V-012否则不得自动接受，已由 Increment 2.66 在 packages/studio_video_tools 的 VideoEraseSession 层官方化（MASK_LOCK_CONFLICT、FIELD_LOCKED、从 lastValidChunk 续跑、推断区标记且不是恢复事实、V012_GATE_UNMET、逐帧 LaMa 不得称为稳定时序补全、缺合格包 MODEL_ABI_UNVERIFIED、近静态重建需同意）。V-012=temporal-inpaint 门禁、ProPainter/LaMa/E2FGVI 运行时、以及自动上轨仍未打开，不发明时序补全引擎，不重验 I-044 / I-043，不据此把 I-045 标 complete。

Official I-043 remainingAcceptance stays exactly:
8种方向/裁剪padding往返误差≤0.5源像素、原件不变、人工锁mask不被再推理覆盖、接受1次事务可undo，已由 Increment 2.64 在 packages/studio_image_editor 的 CoordinateMapper / EraseLayerSession 层官方化（官方 ROI 金样 600,300→512,256、MASK_LOCK_CONFLICT、MASK_SOURCE_CHANGED、alpha-only 不调用 inpaint、undo 不删原件、晚到取消不写用户图层、GROUNDING_UNAVAILABLE、二元 mask 不是 matting、未核实智能包不得冒充经典 inpaint）。V-011=image-erase 门禁、MobileSAM/LaMa/OpenCV 运行时、以及选区 UI 仍未打开，不发明自动分割或真实 inpaint 引擎，不据此把 I-043 标 complete。 Increment 3.77 已官方化相关 Studio pack id，并把已有入口接到共享 studio_model_install 模块：缺包为 MODEL_NOT_INSTALLED（与 MODEL_ABI_UNVERIFIED 区分）；手动编辑仍可；不得自动转为付费云任务。使用合成夹具，不打开真实推理运行时，不宣称对应 V 项通过。不据此把该任务标 complete。 Increment 3.79 已把已有入口接到就绪门：已安装但未就绪为 MODEL_PACK_NOT_READY；缺包仍为 MODEL_NOT_INSTALLED。使用合成夹具，不打开真实推理，不宣称对应 V 项通过。不据此把该任务标 complete。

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

1. Add a new web-safe package `packages/studio_qa_loop` (zero
   `dart:io`) rather than rewriting `studio_quality` or
   `studio_image_editor`.
2. `QaCheckCoordinator` evaluates a `QaTimelineSnapshot` for
   black-frame and gap detection, caption overlap / safe-margin /
   duration bounds, loudness-ceiling violations, and missing media
   links. It emits `QaIssue` items and `QaFixProposal` suggestions.
   `autoPass()` is `QA_AUTO_PASS_FORBIDDEN`. Accept without
   `userAccepted: true` is `QA_UNGATED_AUTO_ACCEPT_FORBIDDEN`.
   A proposal that would rewrite a locked or manual caption is
   `QA_LOCKED_CAPTION_PROTECTED`. Accepted fixes apply in one
   undoable transaction with a before/after audit log. Missing-media
   acceptance does not invent an I-004 attach.
3. `EraseSessionEngine` stages brush, polygon, or smart-mask region
   proposals. It does not invoke
   `EraseLayerSession.proposeSmartMask`. Locked tiles are
   `ERASE_LOCKED_REGION_PROTECTED`. Accept requires an explicit
   side-by-side review (`ERASE_REVIEW_REQUIRED`) and
   `userAccepted: true` (`ERASE_UNGATED_AUTO_ACCEPT_FORBIDDEN`).
   Commit is a single undoable transaction. Honesty flags
   `i035Claimed`, `i045Claimed`, `i043Claimed`, `autoPassEnabled`,
   `v020Passed`, and `v012Passed` stay false.
4. Wire `EditorQaLoopController`, `EditorEraseSessionController`, and
   `QaAndEraseWorkbenchPanel` (badge: “code-layer QA & erase wiring /
   I-035 planned, I-045 partial”) into FoundationApp and WebStudioApp.

## Consequences

- Editors can exercise the QA proposal loop and a guarded erase
  review on Linux and Web without opening a real QA model, pixel
  review MOS, or inpaint runtime.
- I-035 stays planned. I-045 stays partial. Frozen QA and erase
  contracts are unchanged.
