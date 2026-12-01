# ADR 0361 — FFmpeg LGPL unified hardware codec ports

## Status

Accepted for Increment 4.78 (t208u). Owner grant t170u / t189u / t190u /
t199u / t204u / t205u and the explicit t208u request for an
"FFmpeg LGPL 统一硬件端口层 + 四端薄桥接接口" authorize this
increment. This increment does not invent official V-017 file digests,
does not claim commercial license clearance, does not mark I-016,
I-017, I-018, or I-019 complete or partial, and does not start
typography, XD v1.8, schema v10, or I-004 attach.

## Context

I-016–I-019 remain the official Apple VideoToolbox, Android
MediaCodec, Windows D3D11/MF, and Linux VAAPI/PipeWire hardware
ports. They stay `planned` because real-device decode/compose/encode,
driver qualification, and 20-seek frame accuracy cannot be claimed
from this cloud box. A reusable LGPL policy layer and four thin
bridge *contracts* can still be written so a later device cycle does
not invent a second downloader or silently ship GPL-tainted FFmpeg.
https://huggingface.co/stabilityai/stable-audio-open-small stays the
official V-017 card and remains unpinned.

Official V-017 remainingAcceptance stays exactly:
4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。

Official V-025 remainingAcceptance stays exactly:
已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。

Existing `packages/studio_export` and `packages/studio_codec_probe`
are DEV-PURE policy packages and are not real FFmpeg runtimes; this
layer is therefore a dedicated `packages/studio_hw_codec_ports`
package. Web-safe types live in `studio_hw_codec_ports.dart` with no
`dart:io`. The live process probe lives in
`studio_hw_codec_ports_io.dart`.

## Decision

1. Add `FfmpegBuildProbeParser` and `FfmpegLgplPolicy`
   (`requireLgplOnly: true` by default). `--enable-gpl` and GPL-only
   encoders (`libx264`, `libx265`, `libxvid`, …) fail closed with
   `HW_CODEC_GPL_FORBIDDEN`. Official hardware encoder names and
   LGPL software fallbacks (`libopenh264`, `libvpx`, `libvpx-vp9`,
   `mpeg4`) are selected with an explicit `executionPath` of
   `hardware` or `cpuFallback` and a `fallbackReason`. A CPU copy is
   never reported as a hardware path.
2. `HwCodecPort` plus `HwResourceLedger` enforce single-release
   handles, reject double-free, and support 100-round cancel leak
   checks across the four thin bridges:
   - `AppleVideoToolboxBridge` (I-016): iOS/iPadOS uses native
     AVFoundation/VideoToolbox/CoreAudio and must not statically
     link FFmpeg LGPL; CV/CF single-release; background expiration
     records `BACKGROUND_CHECKPOINT_SAVED` and never fake-completes.
   - `AndroidMediaCodecBridge` (I-017): MediaCodec/Surface/JNI/
     AAudio handle guard, 10-reopen lifecycle, device-lost recovery,
     and fail-closed encode (`EMPTY_EXPORT_PUBLISH_FORBIDDEN`).
   - `WindowsD3d11MfBridge` (I-018): explicit NV12 vs CPU copy, COM
     thread affinity + `Release()` pairing, and
     `D3D11_DEVICE_RESET_STALE_TEXTURE` after a device reset.
   - `LinuxVaapiPipeWireBridge` (I-019): explicit DMA-BUF modifier
     mismatch CPU copy, 100-round cancel 0-fd-leak, plus a live
     `LinuxFfmpegHostProbe`.
3. A real host probe on this box records honest results in
   `linux-ffmpeg-probe.json`. The observed Debian FFmpeg is
   GPL-configured and `/dev/dri/renderD*` is absent; VAAPI encoders
   listed by `ffmpeg -encoders` are not claimed usable.

## Consequences

I-016–I-019 stay `planned`. 87-task counts stay 0 / 62 / 12 / 13.
V-017 stays blocked; V-025 stays planned. A later real-device cycle
must re-run official acceptance adapters and must ship an LGPL-only
FFmpeg (or iOS native) rather than this host's GPL package.
