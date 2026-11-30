# s8e Look / three-view DEV preview API v1 (Increment 3.86)

Status: official PLAN plus a DEV/interface implementation slice.
Base 82c0dc7cd2c8764410ffc4cca02675c19bcffaff was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This fills the missing component-interface contract for the already
written Look / three-view presentation constraints, then lands DEV
bindings. Sources: Studio 美术设计功能规划 (character domain:
「再补 Look/三视图/角色包预览的呈现约束」), s8e / section-31
LookVariant and ReferenceView, s8j (三视图不是精确3D重建), the
12D addendum and ADR 0121 (constraint contract, not finished
four-zone chrome and not a new semantic-tree widget API), the 3.42
gap audit (Look/three-view had no specified executable preview
API; I-004 attach stays unopened), and the 3.67 inventory (do not
invent an unrelated art-page surface).

It is not I-004 AssetRepository attach, not a CharacterPack schema
change, not a FoundationApp four-zone rewrite, not a pixel Flutter
widget tree, and not production inference.

## P1 — scope and non-claims

t154u and t170u permit officializing this already-planned leftover
as a Linux/Web interface. They do not authorize downloading
production weights, opening a real inference, HDR/LUT, or glTF
runtime, or claiming real-device, paid-API, or store-release
acceptance.

`LookThreeViewPreviewApi.preview(look, references)`:

- binds the official s8e ReferenceView roles
  `front`, `left`, `right`, `back`, `threeQuarter`, `fullBody`,
  `expression`, and `wardrobeDetail`
- treats classical three-view completeness as `front` + `left` +
  `right` (s8e 「缺侧面可标缺」). Additional official roles are
  extra slots, not a substitute for a missing side
- marks a missing official side as missing; it never synthesizes a
  view and never presents a missing or `syntheticApproved` slot as
  a real capture (s8e 「不合成后冒充真实采集」)
- presents LookVariant text fields already in the schema (era,
  wardrobe, hairOverride, makeup, stateDescription,
  forbiddenChanges) as presentation values only
- does not duplicate or change CharacterPack / LookVariant /
  ReferenceView schema
- does not attach library reference blobs as project Assets
  (I-004 AssetRepository / RelinkProposal / FileToken stay
  unopened)
- does not write ProjectDocument and does not change
  `user_version` (stays 9)
- does not invent a semantic-tree widget API (12D already refused
  that) and does not rewrite FoundationApp into finished four-zone
  product chrome
- does not run face recognition, open a real inference runtime, or
  download production weights
- does not claim exact 3D reconstruction (s8j) or a pixel identity
  lock (`IDENTITY_SOFT_CONSTRAINT`)

`admitGeneratedFill` may return a *new* `syntheticApproved`
artifact proposal only after explicit user approval. It does not
overwrite an already admitted original reference, does not mutate
the pack, and does not start generation.

Role-card / scene-marker / script-binding visual vocabulary from
the art-design play domain and the crew/LARP design page remain
out of this slice. I-035, I-055, I-059, and I-061 stay planned.
FilmCraft operator mapping is not reopened.

## P2 — errors

- `UNKNOWN_REFERENCE_ROLE` — a role is not on the official s8e
  ReferenceView list
- `LOOK_ID_MISMATCH` — a reference `lookId` does not match the
  previewed Look
- `LOOK_VIEW_MISSING` — a caller asks to treat a missing side as
  present, or to claim three-view completeness while a side is
  missing
- `SYNTHETIC_PRESENTED_AS_CAPTURE` — a missing or
  `syntheticApproved` slot is presented as a real capture
- `SYNTHETIC_FILL_UNAPPROVED` — a generated fill is offered
  without user approval
- `ORIGINAL_REFERENCE_OVERWRITE_FORBIDDEN` — a fill would
  overwrite an already admitted original
- `EXACT_3D_RECONSTRUCTION_UNSUPPORTED` — three-view is claimed
  as exact 3D reconstruction
- `IDENTITY_PIXEL_LOCK_UNSUPPORTED` — identity is claimed as a
  pixel lock
- `I004_ASSET_ATTACH_UNOPENED` — a caller asks to attach the
  preview as a project Asset

## P3 — tests

1. A Look with only `front` is not three-view complete; `left` and
   `right` are marked missing and are not presented as real
   captures.
2. `front` + `left` + `right` is three-view complete, but exact 3D
   reconstruction and identity pixel lock stay refused.
3. `syntheticApproved` is not presented as a real capture.
4. An unapproved generated fill is refused; an approved fill is a
   new artifact proposal, does not overwrite an original, and does
   not mutate the pack or ProjectDocument.
5. I-004 attach is refused. Frozen I-036 `fts5Enabled==false`
   assertions and CharacterPack schema suites are not rewritten.

## P4 — landing

I-036 remains partial. I-004 attach, LoRA training/download, and
production FTS/RAG stay unopened. The I-037 remainingScope
sentence 「签名包导入与 FTS 召回仍未打开」 is kept. Counts stay
0/62/12/13. This DEV preview is not a finished art-page widget
tree and not a store-release or real-device qualification.
