# s12 I-061 DEV Preview3DPort v1 (Increment 3.83)

Status: official PLAN plus a DEV/interface implementation slice.
Base `1c703677d04a364a1329267a911e46dfff156f4e` was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This increment officializes the I-061 product loop that s4a / s12 and
the I-061 work item already name: `Preview3DPort` and a feature
declaration for restricted glTF preview, transform, and layer
reference. It composes the Increment 2.63 `UntrustedGltfAdmission`
and does not rewrite that frozen V-026 suite. This is not a glTF
runtime, not NeRF/3DGS, and not V-026=gltf-preview qualification.

## E1 — scope and non-claims

t170u authorizes completing planned leftovers, including protocol
bindings the official plans already describe. This increment does not
invent an unrelated product surface. It does not download production
weights, invent a real glTF / NeRF / 3DGS runtime, fetch external
archive URLs, mutate ProjectDocument, or mark I-061 or V-026 complete.
Gate `V-026=gltf-preview` remains unmet. I-061 stays planned. Counts
stay 0/62/12/13. user_version stays 9. Increments 3.74–3.82 are not
requalified. I-035 and I-055 stay planned. V-020 stays unmet.

A missing or refused glTF must not block manual editing of other
layers (ADR 0237) and must not be auto-promoted to a paid cloud job
(s8u).

## E2 — DEV product loop

Official paths stay `packages/studio_graphics_3d/lib/preview_3d_port.dart`
and `test/graphics/gltf_preview/`. Synthetic fixtures only.

- `Preview3DPort.admit` reuses `UntrustedGltfAdmission`. External
  http(s)/file/ftp/ws, protocol-relative, and path-traversal URIs
  are `EXTERNAL_URL_FORBIDDEN` with `networkRequestCount = 0`.
  Unsupported `extensionsUsed` / `extensionsRequired` are
  `EXTENSION_UNSUPPORTED` and are not silently dropped. Damaged
  input is `DAMAGED_INPUT` and does not escape or crash.
- `preview` and `referenceLayer` require a prior admission.
  Transforms are numeric. The receipt stages a DEV preview only:
  `runtimeInvented`, `previewConsistencyClaimed`, and
  `v026GltfPreviewClaimed` stay false. Claiming consistency without
  the gate is `V026_GATE_UNMET`.
- `archive` freezes admitted `data:` dependencies and never pulls
  an external URL (`ARCHIVE_EXTERNAL_FETCH`).
- The feature declaration exposes a DEV glTF preview feature. NeRF
  and 3D Gaussian Splatting stay disabled and are
  `UNSUPPORTED_EDIT_TECHNIQUE`.

## E3 — deferred

V-026 preview-consistency fixtures, a real glTF runtime, I-059 HDR
color, art-page widget APIs, and FilmCraft operator mappings remain
out of this slice.
