# Signed Film/Craft durable-installation interface v1 (Increment 3.68)

Status: official PLAN supplement only. Implementation is specified here and
is not landed in this increment.
Base 501d6859ed9a634562270f05d374b9594f4a250a was clean and matched
origin/feat/studio-foundation-20261125 before editing. This completes the
"later durable installation" binding left open by
[signed import v1](s8f-signed-import-v1.md) S4:212–216 after official A6
preview/acknowledgment. It is not production installation qualification,
and it does not rewrite frozen Increments 3.31–3.67.

## I1 — scope and non-claims

t158u permits officializing this already-planned leftover as a Linux/Web-capable
interface. It does not authorize claiming production publisher roots,
production FTS/RAG, durable production installation, device/model/provider,
OS assistive-device, or store-release acceptance.

The bound interface:

- persists an already-verified, already-acknowledged pack onto an opt-in
  SkillShelf
- does not enlarge installedAllowlist, sessionGrant or branchScope
- does not mint ApprovalReceipt or grant tool-execution authority
- does not write ProjectDocument or change user_version (stays 9)
- does not instantiate a production FTS path or rewrite the frozen I-036
  `fts5Enabled==false` assertions
- does not create a ShareGrant or accept cross-namespace transfer
- does not invent art-page widget APIs or default-entrypoint file-picker wiring
- does not automatically install from preview acknowledgment

A memory shelf or a local directory shelf used in tests is a DEV durability
interface, not a production library, store, or publisher-root deployment.

## I2 — acknowledgment still installs nothing

Preview acknowledgment remains a separate, one-use, non-authorizing record
([s8f-signed-import-v1.md](s8f-signed-import-v1.md) S4:209–216,
[s10.md](s10.md) SkillPackage row: signature or user confirmation does not
enlarge privileges). Acknowledgment cannot grant tools, change scope, install
content, or become tool approval.

Installation requires a later explicit App-UI install gesture from
`ImportUserActionPort.explicitInstallConsent`, never a model tool, boolean
flag, or echoed ID. The install gesture is one-use and port-bound like the
preview gesture, and is a distinct type from the preview acknowledgment
gesture. The UI/LLM still may not supply substituted envelope bytes,
signatures, or claims; the App retains the exact already-validated bytes.

## I3 — eligibility

An install-eligible hold is created only when all of the following hold:

1. A SkillShelf was supplied to the repository at construction (opt-in).
   Existing callers without a shelf keep today's import/ack behavior and
   retain no post-ack bytes.
2. Acknowledgment succeeded.
3. `trustState` is `verified`. `unsignedUntrusted` may remain an untrusted
   knowledge preview and cannot be installed as verified. `needsReview` still
   cannot be acknowledged, so it cannot be installed.
4. The pack namespace still equals the current App snapshot namespace
   (the v1 profile continues to reject cross-namespace transfer rather than
   creating a ShareGrant).
5. At install time, the current snapshot still passes the same policy, clock,
   epoch, scope, and verified-signer eligibility checks used for
   acknowledgment. Stale/expired/changed policy or scope is
   `SKILL_IMPORT_PREVIEW_STALE` (or `SKILL_IMPORT_SCOPE` for a namespace
   mismatch). Missing hold, unsigned pack, or absent shelf is
   `SKILL_IMPORT_INSTALL_REFUSED`.

At most 16 install-eligible holds are retained per repository, independent
of the 16 pending-preview bound. Discard of a previewId drops any matching
install hold. Successful install consumes the hold.

## I4 — shelf record

The shelf stores one immutable record plus the exact envelope bytes:

- `installId` (fresh App-generated opaque nonce, at least 128 bits)
- `envelopeSha256`, `payloadHash`, `contentHash`, `permissionDiffHash`
- `namespace` `{appId,tenantId,workspaceId}`
- `policyEpoch`, `trustState` (must be `verified`)
- `skillId`, `version`

A directory shelf writes those fields as a closed JSON sidecar and the raw
envelope beside it, and refuses path-alias installIds. Reopening a shelf
re-reads bytes and checks `envelopeSha256`; a hash mismatch is
`SKILL_IMPORT_HASH` and does not yield a trusted record. Revalidation against
the current App policy is a separate check, never a silent re-trust.

Identical envelope bytes may be installed idempotently (return the existing
record). Conflicting bytes for an existing `contentHash` are refused. The
shelf is not an FTS index, CAS document, or project extension writer.
`portableSkillHashes` Project.extensions wiring stays a later slice.

The install result reports `documentWrites=0` for the project document,
`executionAuthority=false`, and `privilegeEnlarged=false`.

`DirectorySkillShelf` must live in a `dart:io` file that the Web export does
not import. The portable `SkillShelf` / `MemorySkillShelf` contract has no
`dart:io`.

## I5 — tests required of the later implementation slice

Before the interface is accepted, test separately (DEV, no production claim):

1. Verified preview + acknowledgment + explicit install persists exact
   envelope bytes and hashes; a new repository reopening the same directory
   shelf reloads the same record.
2. Acknowledgment alone, with or without a shelf, writes no shelf record.
3. Unsigned packs cannot be installed as verified, even after acknowledgment.
4. Install is refused without a shelf, without a hold, with a reused or
   foreign-port gesture, after discard, or after a stale policy/scope/clock.
5. Cross-namespace snapshot change at install time is refused.
6. Install does not add tools or change allowlist/grants/scope.
7. Existing import/acknowledgment suites still pass; frozen I-036
   `fts5Enabled==false` assertions are not rewritten.

## I6 — why this increment lands the binding only

Implementation was drafted against this plan and independently passed an
`installer_test.dart` (8) plus existing `importer_test.dart` suite on this
host. It is not committed. Landing any `packages/` (or `apps/`, `native/`,
`fixtures/`, `pubspec.lock`) edit would fail these frozen official tests,
which run `git diff --name-only` against earlier increment SHAs and require
an empty runtime-tree result:

- `tools/tests/test_signed_import_a6_audit.py` `test_historical_contracts_and_license_were_not_rewritten` diffs `0d1c66a8dacafc085681f47bdecb56fce7b206c2` (Increment 3.65)
- `tools/tests/test_signed_import_residual_inventory.py` `test_no_runtime_tree_edits_and_license_untouched` diffs `4f8f0996ab9c228585f3878c638276662d3f12fe` (Increment 3.66)
- `tools/tests/test_signed_import_combined.py` diffs `113ea94fd84106d5d624f9885fe3dc530a2c8d15` (Increment 3.64)
- `tools/tests/test_signed_import_combined_plan.py` diffs `79109119861569d1b32093f8ba2f0ad67f7ba58d` (Increment 3.63)

Those suites also correctly require LICENSE.core and historical contracts to
stay byte-identical. This increment does not rewrite those tests, requalify
Increments 3.31–3.67, or invent a runtime home outside `packages/`. The
recommended next increment implements this binding only after an official
amendment of those increment-local runtime-tree assertions, without dropping
the LICENSE.core or historical-contract hash checks.

## I7 — landing

I-037 remains partial. T-4 / the overall program stay unfinished.
fullA6AcceptanceComplete remains true only in the 3.66 contract.
No production FTS/RAG, production publisher roots, paid API, user Mac/XS,
schema v10, or main merge is opened.
