# ADR 0374 — Creation hub, desktop workbench shell, and platform UX

## Status

Accepted for Increment 4.91 (t222u / t223u). This increment lands a
CapCut-inspired creation hub, a responsive four-zone desktop
workbench shell, an explicit `StudioPlatformUxProfile` for macOS,
Linux, Web desktop, and mobile compact, and the official three-way
placement of every Increment 4.72–4.89 feature entry. It does not
rewrite `FoundationApp` or `WebStudioApp` constructors, does not
tile the twelve editor panels on the home screen, does not mark
I-055 / I-061 / I-035 complete, and does not claim store, paid-API,
or real-device acceptance.

## Context

Desktop and Web product entries previously opened a single-project
command workbench with every 4.72–4.89 panel stacked in one scroll
view. Users asked for a CapCut-like creation home, desktop keyboard
and mouse interaction on macOS / Linux / desktop Web, and a clear
plan for how existing feature entries are placed across platforms.

## Decision

1. **Three-layer creation home** (`CreationHubScreen`). The top layer
   is the hero CTA 「开始创作（视频剪辑）」 with parallel 「图像编辑与擦除」
   and 「AI 脚本成片」, plus a compact / collapsible set of four
   official scene wizards (`marketing` / `display` / `story` /
   `script`). The mid layer holds high-frequency creation shortcuts
   (智能字幕, 音频分离与响度, 抠图与局部擦除, 画质/HDR 色彩, 模板玩法)
   that create or open a draft and jump to the matching workbench
   drawer. The body is the real drafts box (search, filter, create,
   rename, duplicate, delete, double-click to open). Settings,
   diagnostics, and compliance panels are never tiled on the home
   screen.

2. **`StudioPlatformUxProfile`** models four UX kinds:
   - `macOSDesktop`: Command modifier, desktop splitters / right-click
     / wheel, local draft directory and local model / hardware
     capabilities visible in the settings center.
   - `linuxDesktop`: Control modifier, the same desktop pointer
     contract, local model-pack and hardware-codec probe entries
     visible in the settings center.
   - `webDesktop`: modifier follows the host (Command on macOS Web,
     Control otherwise), a clear 「浏览器草稿（IndexedDB）」 banner and
     a cross-device handoff entry; native-only capabilities (local
     weight download / hardware passthrough) are stowed in the
     settings center with an honest Web-boundary note and are not
     shown as inert buttons on the home screen.
   - `mobileCompact` (iOS / Android or width < 720): bottom
     navigation (创作 / 草稿 / 模板 / 设置), large touch CTAs, hidden
     shortcut badges and mouse splitters.

3. **Official placement matrix** (see
   `docs/studio/spec/s1-creation-hub-and-desktop-interaction-v1.md`):
   - Creation hub: new project, scene wizards, high-frequency
     shortcuts, drafts, templates.
   - Workbench drawer (on-demand, never twelve panels tiled): AI
     execution, audio loudness, HDR color, 3D preview, QA / erase,
     collaborative conflict.
   - Settings and capability center (top / side 「设置与能力」): model
     packs, hardware codec diagnostics, subscription, cloud quota,
     locale / RTL / a11y, release-compliance preflight.

4. **Desktop workbench shell** (`DesktopWorkbenchShell`) provides a
   four-zone layout (media / preview / tool drawer / timeline) with
   draggable splitters, playhead scrubbing, clip selection and
   context menus, undo / redo, and the macOS / Linux / Web desktop
   shortcut map in `desktop_interaction.dart`. Single-key shortcuts
   do not fire while an `EditableText` is focused. Wide (≥1280),
   medium (960–1279), narrow (720–959), and compact (<720) widths
   must not overflow.

5. `apps/studio_demo` and `apps/studio_web` `main()` now launch
   `StudioDesktopShellApp`. `FoundationApp` and `WebStudioApp`
   constructors and frozen tests are unchanged. All new libraries
   are web-safe and do not import `dart:io`.

## Non-claims and frozen leftovers

Official I-025 remainingAcceptance stays exactly:
恢复最后durable编辑；导出通过I-024。

Official I-008 remainingAcceptance stays exactly:
静态图/图片文档 Clip 的 streamId=null、合成 [0, Clip.duration) 静态采样域与线性 1x、不得用视频 availableRange 规则拒绝静态图，已由 Increment 2.96 在 packages/studio_still_image_clip_probe 的 StillImageClipAdmission 层官方化（SOURCE_STREAM_MISMATCH、VIDEO_AVAILABLE_RANGE_ON_STILL、STATIC_SOURCE_DOMAIN_INVALID）。 Ken Burns 仍以 ADR 0108 的 transform 关键帧为准，不在本切片重验。 未注册插件与 V-003 仍未打开；project_semantics 中 Asset.kind=image 的视频流 availableRange 查找尚未按本协议改写。不据此把 I-008 标 complete。 Increment 2.98 已在 project_semantics.dart 修复 Asset.kind=image 且 streamId=null 的 clip 不再被视频流 availableRange 查找拒绝；非空 streamId 仍为 SOURCE_STREAM_MISMATCH。 local_admission 写路径的流查找与非音频资源的 VIDEO_STREAM_REQUIRED 尚未改写。 不重验 Increment 2.96 / ADR 0108 / 冻结 I-008 套件，不据此把 I-008 标 complete。 Increment 2.99 已在 local_admission.dart 修复写路径：Asset.kind=image 且 streamId=null 的 clip 不再被流查找或 VIDEO_STREAM_REQUIRED 拒绝；非空 streamId 仍为 SOURCE_STREAM_MISMATCH。 就绪且非外链的 image 资源不再在 kind 门禁上 FEATURE_NOT_IMPLEMENTED。 不重验 Increment 2.96 / 2.98 / ADR 0108 / 冻结 I-008 套件，不据此把 I-008 标 complete。

Official I-055 remainingAcceptance stays exactly:
中英/RTL测试无截断关键动作；无拖拽也能split/trim/save/export；200%字号与键盘焦点顺序可用。 Increment 3.82 已在 packages/studio_editor_ui 的 LocaleBundle / AccessibilityActionMap / AccessibilityAuditor 层官方化上述协议（中英与 RTL 夹具关键动作不截断、split/trim/save/export 不必拖拽、200% 字号确认/取消仍可点、键盘焦点顺序可用），但真机读屏与用户可用性仍须人工测试，不宣传未验收语言质量，不据此把 I-055 标 complete。 Increment 4.30 已在 SemanticTree 层补齐 12D 片段/图层替代操作组件接口（不必双指拖即可 select/jump/in-out/nudge/lock 与图层上下移/数值变换/修边），但真机读屏、用户可用性与市场化语言质量仍未验收，不宣称 OS 辅助设备通过，不据此把 I-055 标 complete。

Official I-061 remainingAcceptance stays exactly:
V-026安全/预览fixture通过；未支持扩展不静默丢；归档不拉外链；未纳入版本则任务保持planned而非写ADR充实现。 Increment 3.83 已在 packages/studio_graphics_3d 的 Preview3DPort 层官方化受限预览/变换/图层引用与冻结归档协议（外链自动请求=0、未支持扩展不静默丢弃、归档不拉外链、NeRF/3DGS 关闭），但门禁 V-026=gltf-preview 仍未满足，真实运行时与预览一致性夹具仍未打开，不据此把 I-061 标 complete。

Official I-035 remainingAcceptance stays exactly:
已正确镜头重新付费生成=0；锁字幕改动=0；低置信不自动通过；修复次数/付费不超批准上限。 Increment 3.81 已在 packages/studio_quality 的 QaService / RepairPlanner / ReviewSession 层官方化上述协议（passedShotsPaidRegenerated=0、lockedCaptionsRewritten=0、低置信不得 auto-pass、默认最多 2 轮、未批准付费报价 APPROVAL_REQUIRED、定位不明转人工），但门禁 V-020=qa 仍未满足，真实模型判断与像素审片 UI 仍未打开，不据此把 I-035 标 complete。

Official I-045 remainingAcceptance stays exactly:
锁mask/字幕不变、中断从最近有效chunk续、推断区域标记、10段时序QA达V-012否则不得自动接受，已由 Increment 2.66 在 packages/studio_video_tools 的 VideoEraseSession 层官方化（MASK_LOCK_CONFLICT、FIELD_LOCKED、从 lastValidChunk 续跑、推断区标记且不是恢复事实、V012_GATE_UNMET、逐帧 LaMa 不得称为稳定时序补全、缺合格包 MODEL_ABI_UNVERIFIED、近静态重建需同意）。V-012=temporal-inpaint 门禁、ProPainter/LaMa/E2FGVI 运行时、以及自动上轨仍未打开，不发明时序补全引擎，不重验 I-044 / I-043，不据此把 I-045 标 complete。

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

Official V-026 remainingAcceptance stays exactly:
外部URL自动请求=0、100个损坏输入不越界/崩溃、未支持扩展显式拒绝，已由 Increment 2.63 在 packages/studio_gltf_probe 的 UntrustedGltfAdmission 层官方化（EXTERNAL_URL_FORBIDDEN 且 networkRequestCount=0、EXTENSION_UNSUPPORTED 不静默丢弃、未知节点保留在报告中但不执行、100 个损坏输入 DAMAGED_INPUT）。3 份 fixture 预览/归档重开一致仍未打开，不发明 glTF runtime，不宣称 V-026=gltf-preview，不启动 I-061，不打开 NeRF/3DGS，不据此把 V-026 标 complete。

Official I-059 remainingAcceptance stays exactly:
通过V-006数值/观感各自资格；无HDR硬件不标观感实测；缺功能保原参数只读；变更tonemap要用户确认。 Increment 3.84 已在 packages/studio_color_effects 的 ColorEffectsPack / HdrExportProfile 层官方化上述协议（无 HDR 显示器只做数值验证且不声称观感合格、缺功能保原参数只读、变更 tonemap 要用户确认、不得静默截成 8bit 或丢掉 metadata/range），但门禁 V-006=advanced-color 仍未满足，真实运行时与数值/观感实测仍未打开，不据此把 I-059 标 complete。

Official V-006 remainingAcceptance stays exactly:
线性参考CPU/GPU归一误差目标≤0.002、metadata/范围100%保留、无HDR显示器只验证数值且不声称观感合格，已由 Increment 2.69 官方化。旋转只应用一次，已由 Increment 2.89 官方化。 图像 ICC 先变换，已由 Increment 2.91 在 packages/studio_icc_first_probe 的 IccFirstAdmission 层官方化（ICC_TRANSFORM_SKIPPED、ICC_MUST_BE_FIRST；无 profile 的图像不强制 ICC）。 V-006=advanced-color 数值误差与观感资格仍未实测，不发明 ICC/HDR/LUT 运行时，不重验 Increment 2.69 / 2.89，不启动 I-059，不据此把 V-006 标 complete。

Official V-024 remainingAcceptance stays exactly:
目标true-peak≤设定ceiling+0.1dB；延迟补偿后相位/长度误差≤1sample；无NaN；同fixture输出误差在冻结容差内。

Official I-060 remainingAcceptance stays exactly:
truepeak/长度达到V-024；同图预览/导出算法一致；preset改变可undo；手调音量不被分析改写。

Official V-017 remainingAcceptance stays exactly:
4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。

Official V-025 remainingAcceptance stays exactly:
已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。

Official 87-task counts stay 0 complete / 62 partial / 12 planned /
13 blocked. Official XD counts stay 0 / 8 / 1 / 1. SQLite
`user_version` stays 9. `LICENSE.core` is not modified.
