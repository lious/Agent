# ADR 0370 — Hardware codec port UI wiring

## Status

Accepted for Increment 4.87 (t213u). Owner grant t170u / t189u / t190u /
t199u / t204u / t205u / t208u and the explicit t213u request to finish
every planning-document item whose code layer can be written now
authorize this increment. Official I-016, I-017, I-018, and I-019 stay
`planned`. This increment does not rewrite the frozen Increment 4.78
`packages/studio_hw_codec_ports` sources or tests, does not mark
commercial LGPL compliance as passed, does not invent a hardware path
on a host without a usable render node, and does not start typography,
XD v1.8, schema v10, or I-004 attach.

## Context

Increment 4.78 already officialized a web-safe `HwCodecPort` plus
`FfmpegLgplPolicy` (default `requireLgplOnly: true`,
`HW_CODEC_GPL_FORBIDDEN` on a GPL FFmpeg) and four thin platform
bridges (Apple VideoToolbox, Android MediaCodec, Windows D3D11/MF,
Linux VAAPI/PipeWire), together with a desktop-only
`LinuxFfmpegHostProbe`. Those contracts needed a settings / export
diagnostics panel in `studio_editor_ui`, a live Linux probe on the
desktop app, and an honest Web-safe unavailable-probe delegate, without
importing `dart:io` into the shared panel or `apps/studio_web`.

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

1. Reuse Increment 4.78 types from the web-safe barrel
   `studio_hw_codec_ports.dart`. Do not modify frozen 4.78 sources or
   tests. The IO probe stays behind `studio_hw_codec_ports_io.dart`
   and is imported only by `apps/studio_demo`.
2. Add a web-safe `EditorHwCodecController` and
   `HwCodecDiagnosticsPanel` in `packages/studio_editor_ui` (zero
   `dart:io`). The default commercial gate is `requireLgplOnly: true`
   and surfaces `HW_CODEC_GPL_FORBIDDEN` for a GPL inventory. Turning
   the gate off shows an explicit “dev-only / non-commercial” warning
   banner. `commercialCompliancePassed` always stays false.
3. Platform inspect covers Apple (`I-016`), Android (`I-017`),
   Windows (`I-018`), and Linux (`I-019`) contract bridges and shows
   `executionPath` (`hardware` vs `cpuFallback`), `fallbackReason`,
   resource-ledger leak count after close, and the selected codec.
   On a Linux or Web host, Apple / Android / Windows rows stay
   contract-only (“not this host”). Honesty flags `i016Claimed`–
   `i019Claimed` stay false. The badge reads “code-layer HW codec
   ports / I-016..I-019 remain planned”.
4. `apps/studio_demo` injects `LinuxHwCodecProbeDelegate` (wraps
   `LinuxFfmpegHostProbe`; the process runner is injectable so tests
   stay deterministic). `apps/studio_web` injects
   `WebHwCodecProbeDelegate`, which reports that the browser cannot
   inspect VideoToolbox, MediaCodec, D3D11, or VAAPI.

## Consequences

- Linux desktop can show a live FFmpeg / VAAPI-node probe and the
  four-platform contract diagnostics inside the editor.
- Web stays `dart:io`-free and does not pretend a hardware probe ran.
- I-016–I-019 remain planned. Commercial LGPL compliance is never
  marked passed by this UI.
