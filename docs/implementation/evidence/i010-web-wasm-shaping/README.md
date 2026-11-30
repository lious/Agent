# Increment C.6 evidence — I-010 Web/WASM OpenType shaping engine

Frozen selected evidence for captions-side Increment C.6 (a wasm32
FreeType + HarfBuzz + FriBidi engine attached to the already-landed
Dart text-shaping contract). Parent
`50f2eddc462d716a42f693d8deea96ff17cda058`. Aggregate SHA256
`eed49397f650b6e73caaea48b0856893518fd3912d488f06d7cb989d2ebf38d9`
(sha256 of sorted `digest  path\n` lines of sourceSha256).

This increment adds 13 new official tests in
`packages/studio_text_shaper/test/text/shaping/i010_web_wasm_shaping_test.dart`
(13 passed / 0 failed). `dart analyze packages/studio_text_shaper`
exits 0. Official 87-item counts, C.1–C.3, Increment C.5, Increment
C.4, Increment 2.94 / 2.95, markers, and I-036 2.04 / 2.08 / 2.13
evidence hashes are not mixed into this new-count and are not
rewritten. Frozen C.4 (13) and C.5 (13) tests were re-run and still
passed; they are not counted as new.

I-010 stays partial. Source-interval crop and MP4/preview burn-in stay
closed. Determinism is claimed only for the same inputs and the same
recorded WASM/engine versions, not for bit-identical GPU raster,
lossless arbitrary ASS effects, or a headed-browser / real-device
admission. Official tests compiled the wasm module with Emscripten
3.1.69 and exercised it through the Node host that loads the same
JS+wasm a browser would load. `dart compile js` of the ffi-free web
barrel succeeded on this box.
