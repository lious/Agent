# S10 hardware codec port UI wiring (Increment 4.87)

This supplement binds Increment 4.78 `HwCodecPort`, `FfmpegLgplPolicy`,
and the four-platform thin bridges to the editor UI. Official I-016,
I-017, I-018, and I-019 stay `planned`. SQLite `user_version` stays 9.
Frozen Increment 4.78 sources and tests are not rewritten.

## Policy and probe

`EditorHwCodecController` defaults to `requireLgplOnly: true`. A GPL
FFmpeg inventory is refused with `HW_CODEC_GPL_FORBIDDEN`. Switching
to `requireLgplOnly: false` is a development-only mode and shows a
“dev-only / non-commercial” banner. `commercialCompliancePassed` is
always false.

`HwCodecHostProbeDelegate` returns a `HwCodecProbeSnapshot`. Widget
tests use `SimulatedHwCodecProbeDelegate` (canned inventory, no
process spawn). `apps/studio_demo` injects
`LinuxHwCodecProbeDelegate` (`studio_hw_codec_ports_io.dart`, live
Linux `ffmpeg` / `/dev/dri` probe, injectable runner).
`apps/studio_web` injects `WebHwCodecProbeDelegate` (hardware probe
unavailable; zero `dart:io`).

## Platform inspect

The panel can inspect Apple VideoToolbox, Android MediaCodec, Windows
D3D11/MF, and Linux VAAPI/PipeWire contract bridges. Each diagnostic
shows `executionPath` (`hardware` vs `cpuFallback`), `fallbackReason`, ledger leak count after
close (`0` expected), and the selected codec (`h264`, `hevc`, `vp9`,
or the official encoder name). On a host that is not that platform,
the row stays a contract-only CPU-fallback diagnostic and does not
claim a real-device pass.

## UI

`HwCodecDiagnosticsPanel` is wired into FoundationApp and
WebStudioApp. The honesty badge is “code-layer HW codec ports /
I-016..I-019 remain planned”.
