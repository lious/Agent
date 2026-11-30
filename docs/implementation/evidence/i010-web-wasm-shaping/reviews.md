# Increment C.6 reviews

These are corrections and honest bounds recorded while landing the
Web/WASM engine, not a claim that I-010 is complete.

1. **The wasm module is a real compile of the C.5 `studio_ot_shape`
   contract.** Pinned FreeType 2.13.3, HarfBuzz 10.2.0, and FriBidi
   1.0.16 are statically built with Emscripten 3.1.69 and linked with
   the existing C shaper plus a small JSON bridge. Official tests
   check the `.wasm` magic bytes and the recorded `engineId` suffix
   `wasm32`. The path must not silently fall back to the Linux `.so`
   or to the C.4 cmap+metrics shaper.

2. **FriBidi is statically linked in this slice.** C.5 dynamically
   linked the system LGPL library. The wasm32 module cannot do that,
   so the SBOM records a static link, the pinned tarball as
   corresponding source, and `native/studio_text_shaper/wasm/build.sh`
   as the relink path. `LICENSE.core` is not modified. s7b stays a
   candidate only.

3. **Official Web exercise on this box is Node plus dart2js, not a
   headed browser.** The Node host loads the same JS+wasm a browser
   would load, and `dart compile js` of
   `packages/studio_text_shaper/web/i010_wasm_driver.dart` succeeded.
   That is not a real-device or hardware-GPU admission.

4. **`studio.glyphRun.v2` is bound to the recorded engine id.** The
   wasm hash is therefore not required to equal the Linux C.5 hash for
   the same text; official tests assert the glyph ids match and the
   hashes differ because of the `wasm32` tag.

5. **VM default construction stays on the Linux native engine.**
   `OpenTypeTextShaper(registry)` is unchanged for existing C.5
   callers. Official C.6 tests inject `OpenTypeWasmEngine`.

Increment C.5 / C.4 / 2.94 / 2.95 frozen admissions, C.1–C.3 hashes,
and closed I-010 crop / burn-in work were not rewritten during these
fixes.
