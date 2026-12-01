# Reviews — S10 FFmpeg LGPL hardware codec ports v1

Official V-017 card:
https://huggingface.co/stabilityai/stable-audio-open-small

Official V-017 remainingAcceptance stays exactly:
4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。

Official V-025 remainingAcceptance stays exactly:
已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。

## Review 1 — plan binding

Increment 4.78 adds `packages/studio_hw_codec_ports` with
`FfmpegLgplPolicy`, `FfmpegBuildProbeParser`, `HwCodecPort`,
`HwResourceLedger`, and four thin bridges:
`AppleVideoToolboxBridge`, `AndroidMediaCodecBridge`,
`WindowsD3d11MfBridge`, and `LinuxVaapiPipeWireBridge`. The web-safe
barrel does not import `dart:io`. `LinuxFfmpegHostProbe` is isolated
in the IO library. This review does not invent V-017 digests or mark
I-016–I-019 or V-017 / V-025 passed.

## Review 2 — acceptance gates

Unit tests cover LGPL/GPL buildconf policy (`HW_CODEC_GPL_FORBIDDEN`
for `--enable-gpl` / `libx264`), explicit CPU fallback with a
`fallbackReason`, Apple CV/CF single-release and 100-round cancel
plus `BACKGROUND_CHECKPOINT_SAVED`, Android 10-reopen / device-lost
recovery / zero empty publishes, Windows NV12 vs CPU copy, COM
Release pairing, and `D3D11_DEVICE_RESET_STALE_TEXTURE`, and Linux
modifier-mismatch copy plus 100-round 0-fd-leak. The live host probe
recorded a GPL-configured FFmpeg and no `/dev/dri/renderD*` node.
87-task counts stay 0 / 62 / 12 / 13. I-016–I-019 stay planned.

## Review 3 — non-claims

This increment does not claim commercial license clearance for the
host FFmpeg, does not treat listed `h264_vaapi` / `hevc_vaapi`
encoders as a usable hardware path on this VM, does not run the
official I-016–I-019 device acceptance adapters, does not rewrite
frozen remainingAcceptance strings, and does not start typography,
XD v1.8, schema v10, or I-004 attach. Official V-017 stays unpinned
and blocked. V-025 stays planned.
