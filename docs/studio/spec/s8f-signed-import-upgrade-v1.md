# Signed Film/Craft DEV pinned-upgrade diff v1 (Increment 3.73)

Status: official PLAN plus a DEV/interface implementation slice.
Base 7f846ed48d50a2c345926da62004c57e972b0981 was clean and matched
origin/feat/studio-foundation-20261125 before editing. This binds the
s8f.md sentences 「升级技能须显式diff与再编译」 and
「不能因全局知识库更新重写已经手调的时间线」 after the official 3.72
DEV compile preview/diff. It is not ProjectDocument persistence of
skillId/version/contentHash/params/recipe, not CommandCoordinator
revision CAS, not project application, and not production FTS/RAG
qualification.

## U1 — scope and non-claims

t158u permits officializing this already-planned leftover as a Linux/Web
interface. It does not authorize claiming production FTS/RAG, production
installation, production publisher roots, cross-namespace ShareGrant,
device/model/provider, OS assistive-device, or store-release acceptance.

`FilmSkillRepository.previewUpgrade(pinned, candidateContentHash)`:

- accepts a caller-supplied pinned identity (skillId, version,
  contentHash) that a later project-save slice may persist; this
  increment does not write ProjectDocument or change user_version
  (stays 9)
- does not invent a params/recipe document schema
- ACL-filters an already-installed candidate by the current App
  snapshot namespace (same-namespace only)
- if the candidate contentHash equals the pin, returns a closed diff
  with `requiresExplicitRecompile` false and
  `silentTimelineRewrite` false; the pin itself need not still be on
  the shelf
- if the candidate is a same-skillId installed pack with a different
  contentHash or version, returns a closed diff with
  `requiresExplicitRecompile` true and `silentTimelineRewrite` false
- a later library update must not silently rewrite a pinned
  contentHash or a hand-tuned timeline
- does not apply a CraftProposal, call CommandCoordinator, execute
  tools, enlarge privileges, or treat acknowledgment, a skill
  signature, or `signed=true` as upgrade approval
- does not invent new operator mappings from FilmCraft toolIds onto
  CraftSkillCompiler proposals
- does not mark ToolRuntime, Budget, Upload, License, or Portrait
  gates as passed
- is an App-owned library API, never a model tool

A missing shelf, or a changed candidate hash that is not installed, is
refused. A candidate whose skillId does not match the pin is refused.
Acknowledgment still installs nothing.

Project persistence of the pinned recipe, and apply after an explicit
recompile, remain later slices.

## U2 — errors

- `SKILL_IMPORT_HASH` — malformed pinned or candidate contentHash
- `SKILL_IMPORT_INSTALL_REFUSED` — a changed candidate is not on an
  opt-in shelf
- `SKILL_IMPORT_SCOPE` — namespace mismatch for a changed candidate
- `INVALID_ID` — candidate skillId does not match the pin

## U3 — tests

1. A pin compared with its own contentHash does not require recompile,
   does not rewrite a timeline, and writes no ProjectDocument.
2. A same-skillId installed pack with a different contentHash requires
   explicit recompile; `silentTimelineRewrite` stays false;
   `executionAuthority` is false and `commandCoordinatorInvoked` is
   false.
3. Acknowledgment alone cannot supply a changed candidate; a
   cross-namespace snapshot is `SKILL_IMPORT_SCOPE`; a different
   skillId is `INVALID_ID`.
4. Unknown or malformed candidate hashes are refused.
5. Existing import, install, retrieve, load, preview, and
   compiler-privilege suites still pass; frozen I-036
   `fts5Enabled==false` assertions are not rewritten.

## U4 — landing

I-037 remains partial. T-4 / the overall program stay unfinished.
fullA6AcceptanceComplete remains true only in the 3.66 contract.
The original remainingScope sentence 「签名包导入与 FTS 召回仍未打开」 is
kept. This DEV upgrade diff is not project application,
CommandCoordinator revision CAS, production FTS/RAG, or production
installation.
It does not instantiate production FTS/RAG.
