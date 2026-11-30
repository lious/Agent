# Increment 3.85 reviews

## Review 1 — plan binding
s8f already requires SkillCompiler to turn a FilmSkill into
ShotDesign, existing Command proposals, or existing DAG tasks, and
requires action/tool match in the s8g SkillValidator. The official
pairs are proposeShot↔stage.proposeShot, proposeEdit↔project.proposeEdit,
analyze↔media.analyze, generateCandidate↔model.generateCandidate, and
runSkill↔skill.invoke. Increment 3.72 deferred this mapping and kept
previewCompiled empty; this increment officializes the mapping as a
later App-owned API and does not rewrite that frozen preview contract.

## Review 2 — acceptance gates
Camera proposeShot maps to a soft promptSuggestion plus
SOFT_CAMERA_CONTROL, not hard physical camera control. Editing
proposeEdit maps to reviewed command proposals and does not invent
or apply EditOperation instances. generateCandidate does not start
paid generation or auto-promote to a paid cloud job (s8u). runSkill
reuses the existing scheduler and does not register a new plugin.
A mismatched action/tool pair is PLAN_INVALID. ToolRuntime, Budget,
Upload, License, and Portrait gates remain required and are not
marked passed. documentWrites stays 0.

## Review 3 — non-claims
I-037 stays partial. Counts stay 0/62/12/13. No production FTS/RAG,
no CommandCoordinator apply, no ProjectDocument write, no production
weights, and no real inference, HDR/LUT, or glTF runtime.
user_version stays 9. I-035, I-055, I-059, and I-061 stay planned.
V-006, V-020, and V-026 stay unmet. Increments 3.74–3.84 are not
requalified. I-037 remainingAcceptance stays empty and the FTS
remainingScope sentence is unchanged. Art-page widget APIs stay out
of this slice.
