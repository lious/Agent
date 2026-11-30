# Signed Film/Craft DEV operator mapping v1 (Increment 3.85)

Status: official PLAN plus a DEV/interface implementation slice.
Base fde92580800c5c52511c65dcd5bec1e20f639648 was clean and matched
origin/feat/studio-foundation-20261125 before editing. This binds the
already-planned s8f.md compile product and s8g SkillValidator
「action与tool匹配」 rule after the official 3.72 DEV compile
preview/diff. It is not CommandCoordinator revision CAS, project
application, production installation, or production FTS/RAG
qualification.

## P1 — scope and non-claims

t154u and t170u permit officializing this already-planned leftover as
a Linux/Web interface. They do not authorize claiming production
FTS/RAG, production installation, production publisher roots,
cross-namespace ShareGrant, device/model/provider, OS assistive-device,
or store-release acceptance, and they do not authorize downloading
production weights or opening a real inference runtime.

`FilmSkillRepository.mapCompiledOperators(contentHash)`:

- reuses the official DEV load and grant intersection of
  `previewCompiled` / `loadWhitelistedSteps`
- maps each already-admitted FilmCraft `toolId` onto an existing
  CraftSkillCompiler proposal slot, as s8f already describes:
  SkillCompiler turns a FilmSkill into ShotDesign, existing Command
  proposals, or existing DAG tasks
- enforces the official action/tool pairs from the s8g SkillStep
  schema and SkillValidator 「action与tool匹配」:
  - `proposeShot` ↔ `stage.proposeShot` → `shotDesignPatchGroups`
  - `proposeEdit` ↔ `project.proposeEdit` → `editPatchGroups`
    (reviewed command proposals only)
  - `analyze` ↔ `media.analyze` → analysis reports, not document
    patches or NLE commands
  - `generateCandidate` ↔ `model.generateCandidate` → candidate
    proposals; does not start paid generation and does not
    auto-promote to a paid cloud job (s8u)
  - `runSkill` ↔ `skill.invoke` → reuse of the existing DAG
    Scheduler / CraftSkillCompiler, not a new executable plugin
- camera and lighting families map `proposeShot` to a soft
  `promptSuggestion` only (s8f: 相机技能可只产生软prompt). This is
  not hard physical camera control and does not invent a new I-008
  plugin. A camera `proposeShot` records `SOFT_CAMERA_CONTROL`
- editing and transition families map `proposeEdit` to reviewed
  command *proposals* only (s8f: 剪辑技能只产生受审commands). This
  increment does not invent bound clip-id `EditOperation` instances
  or apply them
- a mismatched action/tool pair is `PLAN_INVALID`
- an unlisted `toolId` is `UNSUPPORTED_EDIT_TECHNIQUE`
- does not invent new operator implementations, shaders, FFmpeg
  filter strings, or EffectRegistry plugins
- does not execute tools, grant tools, enlarge privileges, write
  ProjectDocument, or change `user_version` (stays 9)
- does not call CommandCoordinator or apply a CraftProposal
- does not treat acknowledgment, a skill signature, or `signed=true`
  as user approval or execution authority
- records that ToolRuntime, Budget, Upload, License, and Portrait
  gates remain required before any later apply, and are not marked
  passed here
- leaves the frozen 3.72 `previewCompiled` contract unchanged: that
  API still returns empty document patch groups and empty commands
- is an App-owned library API, never a model tool

A missing shelf, or a hash that is not installed, is refused with the
same errors as load and preview. Acknowledgment still installs
nothing. Apply after user acceptance remains a later slice.

I-035, I-055, I-059, and I-061 stay planned. V-006, V-020, and V-026
stay unmet. Art-page widget APIs remain out of this slice.

## P2 — errors

The same codes as load/preview, plus the mapping-specific uses
already admitted by those codes:

- `SKILL_IMPORT_INSTALL_REFUSED` — no shelf, or a well-formed hash
  that is not on the shelf
- `SKILL_IMPORT_HASH` — malformed contentHash, or stored bytes no
  longer match
- `SKILL_IMPORT_SCOPE` — namespace mismatch
- `TOOL_NOT_ALLOWED` — a required tool is outside the current grant
  intersection
- `UNSUPPORTED_EDIT_TECHNIQUE` — a step toolId is not on the admitted
  FilmCraft whitelist
- `PLAN_INVALID` — more than 16 steps, a cyclic DAG, or an
  action/tool pair that does not match the official s8g table

## P3 — tests

1. After a verified install, `mapCompiledOperators` maps each official
   pair onto the matching proposal slot, with `executionAuthority`
   false, `documentWrites` 0, `commandCoordinatorInvoked` false, and
   `paidGenerationStarted` false.
2. `camera_craft` + `proposeShot` yields a `promptSuggestion` and
   `SOFT_CAMERA_CONTROL`, not physical camera control and not an NLE
   command list.
3. `editing_craft` + `proposeEdit` yields reviewed command proposals
   in `editPatchGroups` and does not invent or apply `EditOperation`
   instances.
4. `generateCandidate` does not start paid generation or auto-promote
   to a paid cloud job.
5. A mismatched action/tool pair is `PLAN_INVALID`; an unknown toolId
   is `UNSUPPORTED_EDIT_TECHNIQUE`.
6. Frozen `previewCompiled` still returns empty patch groups and
   empty commands. Existing import, install, retrieve, load, preview,
   upgrade, and compiler-privilege suites still pass; frozen I-036
   `fts5Enabled==false` assertions are not rewritten.

## P4 — landing

I-037 remains partial. T-4 / the overall program stay unfinished.
fullA6AcceptanceComplete remains true only in the 3.66 contract.
The original remainingScope sentence 「签名包导入与 FTS 召回仍未打开」
is kept. This DEV mapping is not project application,
CommandCoordinator revision CAS, production FTS/RAG, or production
installation. Counts stay 0/62/12/13.
