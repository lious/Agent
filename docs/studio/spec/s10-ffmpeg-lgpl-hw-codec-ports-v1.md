# S10 FFmpeg LGPL hardware codec ports (v1)

Increment 4.78, ADR 0361, t208u. This supplement does not rewrite
remainingAcceptance strings, does not invent V-017 / V-025 passes,
and does not change I-016, I-017, I-018, or I-019 off `planned`.

Official V-017 card:
https://huggingface.co/stabilityai/stable-audio-open-small

Official V-017 remainingAcceptance stays exactly:
4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。

Official V-025 remainingAcceptance stays exactly:
已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。

Official I-016 remainingAcceptance stays exactly:
目标decode/compose/encode通过；CV/CF只释放一次；取消100轮无pool泄漏；后台到期checkpoint而非假完成。

Official I-017 remainingAcceptance stays exactly:
1080p30样本10次可重开；Surface/JNI引用无泄漏；设备丢失可恢复；编码失败无空成片发布。

Official I-018 remainingAcceptance stays exactly:
NV12路径/CPU copy差异显式；COM线程与Release配对；设备重置后不复用失效纹理；20次seek±1帧。

Official I-019 remainingAcceptance stays exactly:
目标样本导出/音画时钟通过；modifier不匹配显式copy；100轮取消无fd泄漏。

## Scope

- Dedicated `packages/studio_hw_codec_ports` (not folded into
  `studio_export` or `studio_codec_probe`). Web-safe
  `studio_hw_codec_ports.dart` has no `dart:io`. Live probing lives
  in `studio_hw_codec_ports_io.dart`.
- `FfmpegLgplPolicy` / `FfmpegBuildProbeParser` parse
  `ffmpeg -buildconf`, `ffmpeg -hwaccels`, and `ffmpeg -encoders`.
  `requireLgplOnly: true` refuses `--enable-gpl` and `libx264` /
  `libx265` / `libxvid` with `HW_CODEC_GPL_FORBIDDEN`.
- Official hardware names (`h264_videotoolbox`, `hevc_videotoolbox`,
  `h264_mediacodec`, `hevc_mediacodec`, `h264_mf`, `hevc_mf`,
  `h264_vaapi`, `hevc_vaapi`) and LGPL fallbacks (`libopenh264`,
  `libvpx`, `libvpx-vp9`, `mpeg4`) use explicit `executionPath`.
- Four thin bridges plus `HwResourceLedger` cover the I-016–I-019
  *contract* checks that can be unit-tested without a device.
- `LinuxFfmpegHostProbe` actually runs on this host and writes
  `linux-ffmpeg-probe.json`.

## Non-goals

Real-device qualification of I-016–I-019, typography, XD v1.8,
schema v10, I-004 attach, paid APIs, merging to `main`, inventing
unofficial pack ids, rewriting frozen tests, or deleting
`/workspace/studio-model-packs`.
