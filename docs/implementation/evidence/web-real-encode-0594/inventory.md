# ADR 0594 — Real WebCodecs + mediabunny encode evidence

- Timezone: Asia/Shanghai
- Spike: `tools/spikes/web_media/run_real_encode.mjs` (puppeteer-core + Chrome)
- Result: `spike-passed.json` — ok=true, byteLength=3740, ftyp present,
  codec=avc1.42001e, muxer=mediabunny@1.66.5, encoder=WebCodecs.VideoEncoder,
  frameCount=6, **formal60sClaimed=false**, **reviewClaimed=false**
- Fixture: `tiny-avc-webcodecs-mediabunny.mp4` (also under
  `packages/studio_web_media/test/fixtures/` and `apps/studio_web/test/fixtures/`)
- JS: `apps/studio_web/web/studio_web_encode.mjs` + vendored mediabunny 1.66.5
- Dart: `WebEncodePipeline` / `BrowserJsWebEncodePipeline` / executor wire-up
- Note: harness may log a benign 404 for an unused static asset; encode still ok
