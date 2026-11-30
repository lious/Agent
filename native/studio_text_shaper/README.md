# studio_text_shaper native backend (I-010 C.5)

Linux shared library used by `packages/studio_text_shaper`.

- `studio_ot_shape` — FreeType loads the face, FriBidi itemizes
  bidirectional runs, HarfBuzz executes GSUB/GPOS (liga, kern, mark).
- `studio_sdf_gpu_render` — GLES2 SDF/MSDF shader on an EGL pbuffer.
  Stroke, blur, and shadow come from the same distance field.

Build (from this directory):

```sh
./build.sh
```

Requires `libfreetype-dev`, `libharfbuzz-dev`, `libfribidi-dev`,
`libegl-dev`, and `libgles-dev`. The official Dart tests call
`build.sh` when the `.so` is missing. The build output under `build/`
is not committed.

Set `STUDIO_TEXT_SHAPER_LIBRARY` to override the library path.
