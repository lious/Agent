# Signed Film/Craft DEV compile preview/diff v1 (Increment 3.72)

Status: official PLAN plus a DEV/interface implementation slice.
Base 55794673be2cd87ae4e7b985d45ea4c1dae1492f was clean and matched
origin/feat/studio-foundation-20261125 before editing. This binds the
s8f.md execute(compiled) sentence 「先输出preview/diff」 after the official
3.71 DEV load-by-contentHash interface. It is not
CommandCoordinator revision CAS, project application, production
installation, or production FTS/RAG qualification.

## P1 — scope and non-claims

t158u permits officializing this already-planned leftover as a Linux/Web
interface. It does not authorize claiming production FTS/RAG, production
installation, production publisher roots, cross-namespace ShareGrant,
device/model/provider, OS assistive-device, or store-release acceptance.

`FilmSkillRepository.previewCompiled(contentHash)`:

- reuses the official DEV load of already-installed verified packs
- ACL-filters by the current App snapshot namespace (same-namespace only)
- requires `requiredTools ⊆ installedAllowlist ∩ sessionGrant ∩ branchScope`
- returns a closed compile preview: skill identity, the exact admitted
  steps from stored bytes, empty document patch groups, empty commands,
  and inverseKind `restoreSnapshot`
- does not invent new operator mappings from FilmCraft toolIds onto
  CraftSkillCompiler proposals or NLE commands
- does not execute tools, grant tools, enlarge privileges, write
  ProjectDocument, or change user_version (stays 9)
- does not call CommandCoordinator or apply a CraftProposal
- does not treat acknowledgment, a skill signature, or `signed=true` as
  user approval or execution authority
- records that ToolRuntime, Budget, Upload, License, and Portrait gates
  remain required before any later apply, and are not marked passed here
- is an App-owned library API, never a model tool

A missing shelf, or a hash that is not installed, is refused with the
same errors as load. Acknowledgment still installs nothing.
Retrieve still returns knowledge summaries only; load still returns
steps only; this API is the later preview/diff output.

Apply after user acceptance remains a later slice.

## P2 — errors

The same codes as load-by-contentHash:

- `SKILL_IMPORT_INSTALL_REFUSED` — no shelf, or a well-formed hash that
  is not on the shelf
- `SKILL_IMPORT_HASH` — malformed contentHash, or stored bytes no longer
  match
- `SKILL_IMPORT_SCOPE` — namespace mismatch
- `TOOL_NOT_ALLOWED` — a required tool is outside the current grant
  intersection
- `UNSUPPORTED_EDIT_TECHNIQUE` — a step toolId is not on the admitted
  FilmCraft whitelist
- `PLAN_INVALID` — more than 16 steps or a cyclic DAG

## P3 — tests

1. After a verified install, previewCompiled returns the exact admitted
   steps, empty document patch groups, `executionAuthority` false,
   `documentWrites` 0, and `commandCoordinatorInvoked` false.
2. A contentHash from retrieve can be previewed; acknowledgment alone,
   or a repository without a shelf, cannot preview.
3. Unknown or malformed hashes are refused; a corrupt stored envelope is
   not a trusted preview.
4. Cross-namespace snapshot is `SKILL_IMPORT_SCOPE`; missing grants are
   `TOOL_NOT_ALLOWED`.
5. Existing import, install, retrieve, load, and compiler-privilege
   suites still pass; frozen I-036 `fts5Enabled==false` assertions are
   not rewritten.

## P4 — landing

I-037 remains partial. T-4 / the overall program stay unfinished.
fullA6AcceptanceComplete remains true only in the 3.66 contract.
The original remainingScope sentence 「签名包导入与 FTS 召回仍未打开」 is
kept. This DEV preview is not project application, CommandCoordinator
revision CAS, production FTS/RAG, or production installation.
It does not instantiate production FTS/RAG.
