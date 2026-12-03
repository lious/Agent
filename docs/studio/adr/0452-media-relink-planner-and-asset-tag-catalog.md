# ADR 0452 — Media relink planner and asset tag catalog

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 17.04

## Context

Phase 17 targets batch production and asset management. Offline or
relocated media must be reattached without silently picking the wrong
file, and project assets need a deterministic tag / collection catalog
plus a packable bundle manifest. The work belongs in
`packages/studio_document`, stays Web-safe (no `dart:io`, no dart2js-
unsupported 64-bit integer literals), and must not claim a reserved
ADR number in the originating clone or touch the default workbench
(reserved for Increment 17.05).

## Decision

1. **`MediaRelinkPlanner`** accepts `ProjectMediaDependency` records
   and `MediaRelinkCandidate` rows and returns a `RelinkPlan`. Matching
   is strictly tiered and stops at the first non-empty tier:

   - Tier 1 `contentHash` — exact SHA-256 hit
   - Tier 2 `fileNameAndDuration` — identical basename and duration
     within a non-negative millisecond tolerance (default `0`), and
     compatible media types
   - Tier 3 `normalizedFileName` — alphanumeric-folded file stem
     across extensions

   A unique hit at the winning tier is `matched`. Two or more hits at
   that tier are `ambiguous` and are never silently assigned. Zero
   hits are `missing`. When two matched dependencies claim the same
   candidate URI, the plan records an `ASSET_RELINK_SHARED_CANDIDATE`
   conflict hint on both entries. Planning is deterministic regardless
   of input order. Duplicate dependency ids, conflicting candidate
   URIs, and a negative duration tolerance are rejected with stable
   `AssetCatalogCodes` / `AssetCatalogException`.

2. **`AssetTagCatalog`** stores immutable `AssetTagEntry` rows with
   de-duplicated sorted tags, collection membership, star ratings
   `0..5`, and `AssetColorLabel` marks. **`AssetCatalogQuery`** applies
   multi-condition filters (tags, collections, rating range, color,
   favorites, media type, online state) and returns results sorted by
   `assetId`. **`exportBundleManifest`** joins catalog metadata with
   optional `RelinkPlan` outcomes into an `AssetBundleManifest` whose
   logical paths stay unchanged except for missing assets.

   Relink plans, catalogs, and manifests use schema ids
   `studio.relinkPlan.v1`, `studio.assetCatalog.v1`, and
   `studio.assetBundleManifest.v1`. Documents have lexicographic JSON
   key order and a stable `canonicalHash` (`sha256:…`) that survives
   key reordering.

## Consequences

- `packages/studio_document/lib/` stays zero `dart:io`. New
  `lib/src/asset_catalog/` sources contain no `0x7fff…` or `1 << 63`
  literals. The only `studio_document.dart` change is one appended
  `export 'src/asset_catalog/asset_catalog.dart';`.
- This is a document-layer planner and catalog. It does not open
  files on disk, copy media, rewrite project URIs in the store, or
  wire chrome into the default workbench (reserved for Increment
  17.05).
- Independent verification after isolated replay of
  `/workspace/studio-p17-asset-relink-tags` @
  `8173d3cc8a2b22df2706e2549552fb518e511657` (2026-12-03,
  Asia/Shanghai):

  - `dart analyze packages/studio_document`: 0 issues
  - `dart test packages/studio_document`: **750/750** (existing 730 +
    20 new `asset_relink_and_catalog_test.dart` cases)
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**
  - Zero `import 'dart:io'` and zero JS-unsafe int64-max literals
    under `packages/studio_document/lib/src/asset_catalog/`
  - Redlines held: `LICENSE.core` sha256
    `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
    SQLite `user_version = 9`, public 87-task counts `0/62/12/13`,
    XD `0/8/1/1`. The source clone was left untouched.
