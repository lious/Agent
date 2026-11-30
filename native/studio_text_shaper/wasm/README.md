# studio_text_shaper Web/WASM backend (I-010 C.6)

wasm32 build of the same `studio_ot_shape` contract used by the Linux
C.5 `.so`. FreeType loads the face and remains the owner of outlines
and flattening; HarfBuzz executes GSUB/GPOS (liga, kern, mark); FriBidi
itemizes bidirectional runs. The GLES2 path is not part of this slice.

Build (from this directory):

```sh
./build.sh
```

The official Dart tests call `build.sh` when the wasm module is
missing. Output under `build/` is not committed. Fetched tarballs and
the wasm prefix live under `deps/` / `prefix-wasm32/` unless
`STUDIO_WASM_DEPS` points at a cache (for example
`/workspace/toolchains/wasm-ot-deps`).

Requires `emcc` (Emscripten), `cmake`, `meson`, `ninja`, `wget` or
`curl`, and `node`. Pinned sources and hashes are in
`pinned-sources.txt`. FriBidi is **statically** linked into the wasm
module (LGPL-2.1-or-later); the relink path is this build script plus
the pinned tarball. See
`docs/implementation/third-party/freetype-harfbuzz-fribidi-wasm.md`.

Set `STUDIO_TEXT_SHAPER_WASM_JS` to override the generated JS glue path.
The Node/Web host is `studio_ot_wasm_host.js`.
