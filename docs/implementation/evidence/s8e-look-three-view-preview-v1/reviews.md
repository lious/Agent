# Increment 3.86 reviews

## Review 1 — plan binding
The Studio 美术设计功能规划 asked, after the I-036 schema slice,
for Look / three-view / pack preview presentation constraints.
s8e already specifies LookVariant, ReferenceView roles
(front/left/right/back/threeQuarter/fullBody/expression/wardrobeDetail),
「缺侧面可标缺」, and 「不合成后冒充真实采集」. s8j says three-view
is not exact 3D reconstruction. The 3.42 audit recorded that this
was a genuine follow-up with no specified executable preview API
and that I-004 attach stays unopened. This increment officializes
that missing component interface and does not rewrite CharacterPack
schema or invent role-card / scene-marker APIs.

## Review 2 — acceptance gates
Classical three-view completeness is front + left + right. A
front-only Look is incomplete; missing sides are marked missing.
syntheticApproved is not presented as a real capture. An
unapproved generated fill is refused; an approved fill is a new
artifact proposal and cannot overwrite an admitted original.
Exact 3D reconstruction, identity pixel lock, and I-004 attach
are refused. documentWrites stays 0.

## Review 3 — non-claims
I-036 stays partial. Counts stay 0/62/12/13. No I-004 attach, no
ProjectDocument write, no production weights, and no real
inference, HDR/LUT, or glTF runtime. user_version stays 9.
I-035, I-055, I-059, and I-061 stay planned. V-006, V-020, and
V-026 stay unmet. Increments 3.74–3.85 are not requalified.
I-037 remainingAcceptance stays empty and the FTS remainingScope
sentence is unchanged. No semantic-tree widget API and no
FoundationApp four-zone rewrite. Role-card / scene-marker
vocabulary stays out of this slice.
