# Signed Film/Craft DEV shelf load-by-contentHash v1 (Increment 3.71)

Status: official PLAN plus a DEV/interface implementation slice.
Base 47f2f0b6a663d6dbe59598560028500231dce082 was clean and matched
origin/feat/studio-foundation-20261125 before editing. This binds the
s8f.md sentence 「完整白名单步骤由确定性compiler按contentHash加载」 after
the official 3.70 DEV retrieve interface. It is not project application,
CommandCoordinator revision CAS, production installation, or production
FTS/RAG qualification.

## L1 — scope and non-claims

t158u permits officializing this already-planned leftover as a Linux/Web
interface. It does not authorize claiming production FTS/RAG, production
installation, production publisher roots, cross-namespace ShareGrant,
device/model/provider, OS assistive-device, or store-release acceptance.

`FilmSkillRepository.loadWhitelistedSteps(contentHash)`:

- loads only an already-installed verified pack from an opt-in SkillShelf
- accepts only the installed `contentHash`; the caller cannot supply
  envelope bytes, signatures, or substituted steps
- ACL-filters by the current App snapshot namespace (same-namespace only)
- requires `requiredTools ⊆ installedAllowlist ∩ sessionGrant ∩ branchScope`
- returns a closed list of already-admitted FilmCraft steps (id, action,
  toolId, dependsOn, argumentsTemplateHash, outputSchemaHash,
  budgetPolicy=inheritOnly)
- re-checks that every toolId is in the official admitted FilmCraft
  whitelist and that the DAG has at most 16 steps and no cycles
- does not execute steps, grant tools, enlarge privileges, write
  ProjectDocument, or change user_version (stays 9)
- does not treat acknowledgment, a skill signature, or `signed=true` as
  user approval or execution authority
- does not call CommandCoordinator or apply a CraftProposal
- InversePatch kind, when later compile paths emit one, stays
  `restoreSnapshot`
- is an App-owned library API, never a model tool

A missing shelf, or a hash that is not installed, is refused.
Acknowledgment still installs nothing. Retrieve still returns knowledge
summaries only; this API is the later deterministic step load.

## L2 — errors

- `SKILL_IMPORT_INSTALL_REFUSED` — no shelf, or no install hold for a
  well-formed hash that is not on the shelf
- `SKILL_IMPORT_HASH` — malformed contentHash, stored bytes no longer
  match, or the installed record's contentHash disagrees
- `SKILL_IMPORT_SCOPE` — namespace mismatch
- `TOOL_NOT_ALLOWED` — a required tool is outside the current grant
  intersection (already-admitted s8f execute code)
- `UNSUPPORTED_EDIT_TECHNIQUE` — a step toolId is not on the admitted
  FilmCraft whitelist
- `PLAN_INVALID` — more than 16 steps or a cyclic DAG

## L3 — tests

1. After a verified install, load by the installed contentHash returns
   the exact admitted steps; `executionAuthority` is false and
   `documentWrites` is 0.
2. A contentHash from retrieve can be loaded; acknowledgment alone, or a
   repository without a shelf, cannot load.
3. Unknown or malformed hashes are refused; a corrupt stored envelope is
   not a trusted load.
4. Cross-namespace snapshot is `SKILL_IMPORT_SCOPE`; missing grants are
   `TOOL_NOT_ALLOWED`.
5. Existing import, install, retrieve, and compiler-privilege suites
   still pass; frozen I-036 `fts5Enabled==false` assertions are not
   rewritten.

## L4 — landing

I-037 remains partial. T-4 / the overall program stay unfinished.
fullA6AcceptanceComplete remains true only in the 3.66 contract.
The original remainingScope sentence 「签名包导入与 FTS 召回仍未打开」 is
kept. This DEV load is not production FTS/RAG, production installation,
or project-apply qualification.
