# ADR 0597 — H.264 + AAC Web encode evidence

- Timezone: Asia/Shanghai
- Spike: `tools/spikes/web_media/run_real_encode.mjs`
- Result: `spike-passed.json` — ok, byteLength≈9503, ftyp, audioCodec=mp4a.40.2,
  hasAudioTrack=true, encoder=`WebCodecs.VideoEncoder+prebaked-AAC-mux`
  (Chrome AudioEncoder lacks AAC on this host; packets muxed via mediabunny),
  **formal60sClaimed=false**, **reviewClaimed=false**
- Fixture: `tiny-avc-aac-webcodecs-mediabunny.mp4`
- Prebaked packets: `apps/studio_web/web/vendor/prebaked-aac-packets.mjs`
  (extracted once from a tiny AAC MP4; runtime path is mediabunny mux, not ffmpeg.wasm)
- Multi-input: refused with `WEB_ENCODE_MULTI_INPUT_DEMUX_UNSUPPORTED`
