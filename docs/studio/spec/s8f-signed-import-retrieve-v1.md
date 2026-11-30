# Signed Film/Craft DEV shelf retrieve v1 (Increment 3.70)

Status: official PLAN plus a DEV/interface implementation slice.
Base 1b207458f5167f69fc1606292d137ec1c9eb9886 was clean and matched
origin/feat/studio-foundation-20261125 before editing. This binds the
`retrieve(query)` leftover in [s8f.md](s8f.md) after the official 3.69 DEV
SkillShelf install interface. It is not production FTS/RAG qualification
and does not rewrite frozen I-036 `fts5Enabled==false` assertions.

## R1 — scope and non-claims

t158u permits officializing this already-planned leftover as a Linux/Web
interface. It does not authorize claiming production FTS/RAG, production
installation, production publisher roots, cross-namespace ShareGrant,
device/model/provider, OS assistive-device, or store-release acceptance.

Retrieve:

- reads only already-installed verified packs from an opt-in SkillShelf
- ACL-filters by the current App snapshot namespace (same-namespace only)
- capability/rights-filters so a hit is returned only when
  `requiredTools ⊆ installedAllowlist ∩ sessionGrant ∩ branchScope`
- matches literal title, tags, narrativeUses, counterExamples, and skillId
- returns at most three knowledge summaries
- bounds returned UTF-8 summary bytes to 1200
- does not grant execution authority, install content, enlarge privileges,
  write ProjectDocument, or change user_version (stays 9)
- does not create or query an FTS5 index, `craft_fts`, or character-library
  store, and does not flip frozen I-036 `fts5Enabled==false` assertions
- is an App-owned library API, never a model tool or ApprovalReceipt

A missing shelf returns an empty list. Acknowledgment still installs nothing.
Retrieve does not install.

## R2 — query and matching

`SkillRetrieveQuery` may carry a literal `text` (max 256 UTF-16 code units)
and at most 8 exact `tags` (each max 128). No regex, glob, or locale case
folding is applied. If `tags` is non-empty, every query tag must be an
exact element of the pack `tags`. If `text` is non-empty, it must be a
literal substring of skillId, title, a tag, a narrativeUse, or a
counterExample. An empty query matches every ACL- and rights-passing
record. A query that exceeds these bounds is `SKILL_IMPORT_LIMIT`.

## R3 — reopen of installed bytes

For each shelf record, retrieve re-reads the stored envelope, checks
`envelopeSha256` and `contentHash`, and parses `film-skill.json` from those
exact bytes. A hash mismatch or parse failure drops that record and does
not yield a hit; other records may still be returned. Retrieve does not
re-verify signatures and does not re-trust unsigned bytes (unsigned packs
cannot be installed). Namespace is taken from the current snapshot, not
from caller-supplied pack fields.

## R4 — ranking, top3, and the 1200-byte bound

Hits are ranked by a closed integer score, then `skillId`, `version`, and
`contentHash` ascending:

- +2 for each exact query-tag match
- +1 if `text` is a substring of `title`
- +1 if `text` is a substring of skillId, any tag, narrativeUse, or
  counterExample

At most three hits are returned. Each hit is a closed knowledge summary
(`skillId`, `version`, `contentHash`, `title`, `tags`, `narrativeUses`,
`counterExamples`) with `executionAuthority=false` and no steps or tool
grants. The UTF-8 encoding of the JSON array of returned summaries must
be ≤ 1200 bytes. If adding the next hit would exceed that bound, it is
omitted. If a single first hit would exceed 1200, only the identity
fields `skillId`, `version`, and `contentHash` are returned for that hit.
This 1200-byte cap is the official initial tokenizer budget; it is not a
production tokenizer or RAG engine.

## R5 — tests

1. A verified installed pack is retrieved by title or tag; acknowledgment
   alone, or a repository without a shelf, returns no hits.
2. Cross-namespace snapshot and missing-tool grants filter a pack out.
3. At most three hits are returned, in the official rank order.
4. Returned summaries stay within the 1200-byte UTF-8 bound.
5. A shelf record whose stored bytes no longer match `envelopeSha256` is
   dropped and is not a trusted hit.
6. Existing import, acknowledgment, and install suites still pass; frozen
   I-036 `fts5Enabled==false` assertions are not rewritten.

## R6 — landing

I-037 remains partial. T-4 / the overall program stay unfinished.
fullA6AcceptanceComplete remains true only in the 3.66 contract.
The original remainingScope sentence 「签名包导入与 FTS 召回仍未打开」 is
kept. This DEV shelf recall does not close production FTS/RAG.
