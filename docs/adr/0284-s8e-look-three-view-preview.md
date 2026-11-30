# ADR 0284 — Look / three-view DEV preview component interface

Status: accepted Increment 3.86 plan plus DEV/interface implementation.
Base `82c0dc7cd2c8764410ffc4cca02675c19bcffaff` was clean and matched
origin/feat/studio-foundation-20261125 before editing.
Follow [s8e Look / three-view DEV preview API v1](../studio/spec/s8e-look-three-view-preview-v1.md).

The Studio 美术设计功能规划 asked, after the I-036 schema slice
landed, for Look / three-view / pack preview presentation
constraints. The 3.42 gap audit recorded that this was a genuine
follow-up but had no specified executable preview API, and that
I-004 reference attachment stays unopened. This increment fills
that missing component-interface contract from the already written
s8e / s8j constraints and lands DEV bindings. It does not invent
an unrelated product surface, a semantic-tree widget API, or
finished four-zone FoundationApp chrome.

## Decision

1. Official ReferenceView roles and sources are the only preview
   slots. Classical three-view completeness is `front` + `left` +
   `right`. Missing sides are marked missing.
2. A missing or `syntheticApproved` slot is never presented as a
   real capture. Generated fill-ins are new artifacts and require
   user approval; they cannot overwrite an admitted original.
3. Exact 3D reconstruction, identity pixel lock, face recognition,
   I-004 attach, pack mutation, and ProjectDocument writes are
   refused. `user_version` stays 9.
4. Role-card / scene-marker vocabulary, I-035 / I-055 / I-059 /
   I-061 qualification, and FilmCraft mapping are out of this
   slice. I-036 remains partial.

## Consequences

A later Flutter or I-004 slice may bind these presentation slots
to pixels or project Assets after those surfaces are officially
opened. This increment does not open them, download production
weights, or open a real inference runtime.
