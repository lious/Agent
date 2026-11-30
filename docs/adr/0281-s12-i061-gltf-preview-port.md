# ADR 0281 — I-061 DEV Preview3DPort and glTF feature declaration

Status: accepted Increment 3.83 plan plus DEV/interface implementation.
Base `1c703677d04a364a1329267a911e46dfff156f4e` was clean and matched
origin/feat/studio-foundation-20261125 before editing.
Follow [s12 I-061 DEV Preview3DPort v1](../studio/spec/s12-i061-gltf-preview-port-v1.md).

This increment officializes the already-named I-061 Preview3DPort on
`packages/studio_graphics_3d/lib/preview_3d_port.dart`: admit a local
glTF through the V-026 untrusted-resource gate, stage a DEV preview
and layer transform, and freeze a self-contained archive that never
fetches external URLs. It does not invent a glTF runtime, does not
open NeRF/3DGS, does not claim V-026=gltf-preview, and does not mark
I-061 complete. Gate `V-026=gltf-preview` remains unmet, so I-061
stays planned.
