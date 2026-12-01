# S10 I-061 glTF / 3D preview panel wiring (Increment 4.86)

This supplement binds a web-safe glTF 2.0 inspector, no-silent-
extension-drop and no-external-fetch guards, a triangle budget, and
a deterministic software wireframe to the editor UI. Official I-061
stays `planned`. Official V-026 stays unmet. SQLite `user_version`
stays 9. Frozen Increment 3.83 Preview3DPort and Increment 2.63
UntrustedGltfAdmission sources and tests are not rewritten.

## Scene validation

`GltfSceneValidator` accepts glTF 2.0 JSON (`asset.version` starting
with `2`). Unsupported `extensionsRequired` raise
`GLTF_REQUIRED_EXTENSION_UNSUPPORTED`. Unsupported optional
`extensionsUsed` are admitted with an
`UNSUPPORTED_OPTIONAL_EXTENSION:<name>` warning. URI policy:

- allowed: `data:` URIs and registered local-bundle names
- refused: `http://`, `https://`, `file://`, protocol-relative `//`,
  and `..` path traversal (`GLTF_EXTERNAL_URI_FORBIDDEN`)

`networkRequestCount` is always 0. Node / vertex / triangle budgets
default to 512 / 20000 / 10000 (`GLTF_BUDGET_EXCEEDED`).

## Projection and camera

`SoftwareWireframeRenderer` projects scene triangles and the
bounding box with a deterministic orbit camera (yaw, pitch, zoom,
auto-framing). Coordinates are finite and bit-identical across
runs. Camera presets are undoable and redoable.

Honesty flags stay false: `i061Claimed`, `v026Claimed`,
`gpuPbrRendererQualified`, `externalFetchPerformed`. NeRF and 3DGS
stay closed.

## UI

`Preview3DPanel` shows a 320×240 `CustomPaint` viewport, load
actions for the unit-cube fixture plus required-extension and
external-URI refusals, orbit / zoom / reset / undo controls, and
the honesty badge “code-layer 3D preview / I-061 remains planned”.
It is wired into FoundationApp and WebStudioApp.
