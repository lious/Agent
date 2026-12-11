# Native local-video development adapter

Actual libavformat/libavcodec/libswscale/libswresample C++20 implementation, not FFmpegKit or a subprocess wrapper.
This CPU-only Linux slice is NOT the full hardware MediaPort, AVIO capability sandbox, device AudioSink/presentation clock,
full RenderGraph/timeline playback/proxy, or release distribution. Offline PCM→Dart AudioBus→AAC export is implemented; see [ADR0009](../../docs/adr/0009-bounded-offline-audio-and-aac.md). See [ADR 0002](../../docs/adr/0002-local-video-vertical-slice.md).

Prerequisites (Debian/Ubuntu development packages; installing is an explicit local setup step):
`libavformat-dev libavcodec-dev libavutil-dev libswscale-dev libswresample-dev nlohmann-json3-dev cmake ninja-build g++ pkg-config ffmpeg`.

```sh
cmake -S native/studio_media -B /tmp/studio-media-native -G Ninja
cmake --build /tmp/studio-media-native
ctest --test-dir /tmp/studio-media-native --output-on-failure
```

C ABI responses own UTF-8 strings; caller must sm_string_free exactly once. Opaque handles are namespace
bound. close/cancel invalidates the current epoch, work owns its engine until it unwinds. Per-engine
concurrent operations return RESOURCE_BUSY, never share decode state. Exceptions cannot cross C ABI.
Export only writes a new staging path; caller verifies, publishes atomically, and removes partial stages.
Do not give untrusted model output direct access to this internal local-path interface.

Linux probe used system FFmpeg 7.1.x, libavformat61.7.103/avcodec61.19.101/avutil59.39.100/swscale8.3.100,
GCC14.2, nlohmann3.11.3. Runtime configuration is in capabilities / verification evidence. The system
libx264 configuration is GPL-enabled. No bundled FFmpeg binary or redistribution authorization is supplied.

Offline audio: `sm_decode_audio` writes a NEW private48k/stereo float region (<=120s),
standard1/2channel layouts, actual SWR null-input drain, timestamps/finite samples/
coverage gates and bounded600s decode history. Caller runs Dart AudioBus in1024frame
blocks, then includes PCM in the original render recipe. Native AAC LC metadata and
MP4 mux preserve actual priming/packet durations; no guessed sample subtraction.
`sm_encoded_audio_samples` is only a cancellation diagnostic of submitted AAC input,
NEVER a device presentation clock. Per-export explicit source-audio opt-in is NOT
persistent AudioClip/link-group semantics. All original full-task limits remain.

`python3 tools/acceptance/run_audio_qualification.py --native-library /tmp/studio-media-native/libstudio_media.so --report artifacts/audio.json`
executes actual60s1080p30 flash/pulse qualification. Tests may invoke FFmpeg CLI for
synthetic inputs/independent measurements; application execution never shells out.

## Web / wasm preview slice (development)

Same `src/studio_media.cpp` program-compose path (`sm_preview`), not a simplified compositor and not WebCodecs/ffmpeg.wasm.

1. Install emsdk under `/workspace/toolchains/emsdk` (cloud box only).
2. `native/studio_media/tool/build_ffmpeg_wasm.sh` → `/workspace/toolchains/ffmpeg-wasm-7.1.1` (h264/mp4 decode + swscale; **no libx264**).
3. `native/studio_media/tool/build_wasm_preview.sh` → `native/studio_media/build-wasm/sm_preview_wasm.{js,wasm}`.
4. Verify: `node build-wasm/sm_preview_wasm.js /abs/input.mp4 0/1 /tmp/out.rgba` (NODERAWFS).

Flutter Web still loads media via `dart:io` `DynamicLibrary` on desktop only; wasm is not wired into `packages/studio_media` yet. Pulse is compile-time off. Do not mark Web acceptance passed.

### Modular wasm + MEMFS (browser-shaped FS)

- `native/studio_media/wasm/build.sh` → `wasm/build/studio_media.{js,wasm}` (`MODULARIZE`, `FORCE_FILESYSTEM`).
- `native/studio_media/wasm/studio_media_wasm_host.js` mounts media with `FS.writeFile` (MEMFS), then calls `sm_preview` / `sm_export`.
- Optional GPL slice: `tool/build_ffmpeg_wasm_x264.sh` + `/workspace/toolchains/x264-wasm` (does **not** change `LICENSE.core`).
- Dart: `package:studio_web_media/wasm_studio_media.dart` (`WasmStudioMedia`). Official checks: `packages/studio_web_media/test/wasm_studio_media_memfs_node_test.dart` under Node. A real browser page load is still required before claiming browser verification.

PNG still-image decode in the wasm FFmpeg slice is still off (zlib wrapper); MP4/H.264 product path does not require it.
