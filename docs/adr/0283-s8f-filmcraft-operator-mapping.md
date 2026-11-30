# ADR 0283 — FilmCraft DEV operator mapping onto Craft proposal slots

Status: accepted Increment 3.85 plan plus DEV/interface implementation.
Base `fde92580800c5c52511c65dcd5bec1e20f639648` was clean and matched
origin/feat/studio-foundation-20261125 before editing.
Follow [Signed Film/Craft DEV operator mapping v1](../studio/spec/s8f-filmcraft-operator-mapping-v1.md).

This increment officializes the already-planned mapping from admitted
s8g FilmCraft `toolId` values onto existing CraftSkillCompiler
proposal slots (ShotDesign, reviewed Command proposals, or existing
DAG tasks). It lands after the 3.72 compile preview, which still
returns empty patch groups and empty commands. The mapping is a
DEV/interface slice: it does not apply a CraftProposal, call
CommandCoordinator, write ProjectDocument, start paid generation,
register a new plugin, or claim production FTS/RAG. `user_version`
stays 9. I-037 remains partial.

## Decision

1. Action and tool must match the official s8g SkillStep pairs.
   A mismatch is `PLAN_INVALID`. An unlisted toolId is
   `UNSUPPORTED_EDIT_TECHNIQUE`.
2. Camera and lighting `proposeShot` steps compile to a soft
   `promptSuggestion` only. Hard physical camera control is not
   claimed.
3. Edit `proposeEdit` steps compile to reviewed command proposals
   only. Bound `EditOperation` instances are not invented here.
4. `generateCandidate` stays a proposal. It does not start paid
   generation and does not auto-promote to a paid cloud job.
5. `runSkill` / `skill.invoke` reuses the existing scheduler and
   compiler. It is not a new executable plugin system.
6. ToolRuntime, Budget, Upload, License, and Portrait gates remain
   required before any later apply and are not marked passed.
7. I-035, I-055, I-059, and I-061 stay planned. V-006, V-020, and
   V-026 stay unmet. Art-page widget APIs stay out of this slice.

## Consequences

A later apply-after-acceptance slice may bind real NLE commands when
clip identities and parameter bindings exist. This increment does not
open that path, download production weights, or open a real inference
runtime.
