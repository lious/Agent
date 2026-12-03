import 'dart:convert';

import 'package:json_canonicalizer/json_canonicalizer.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

const hashA =
    'sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const hashB =
    'sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
const hashC =
    'sha256:cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc';

Matcher throwsCode(String code) => throwsA(
  isA<AssetCatalogException>().having((error) => error.code, 'code', code),
);

void expectCanonicalRoundtrip<T>(
  T original,
  T Function(Map<String, Object?> json) fromJson,
  String Function(T value) hashOf,
  Map<String, Object?> Function(T value) toJson,
) {
  final restored = fromJson(toJson(original));
  expect(hashOf(restored), hashOf(original));
  expect(canonicalize(toJson(restored)), canonicalize(toJson(original)));
  expect(restored, equals(original));

  final decoded = Map<String, dynamic>.from(
    jsonDecode(canonicalize(toJson(original))) as Map<String, dynamic>,
  );
  final reordered = {
    for (final key in decoded.keys.toList().reversed) key: decoded[key],
  };
  expect(hashOf(fromJson(reordered)), hashOf(original));
  expect(hashOf(original), startsWith('sha256:'));
  expect(hashOf(original).length, 7 + 64);
}

ProjectMediaDependency dep({
  required String assetId,
  String logicalPath = 'media/clip_01-v2.mov',
  String? contentHash,
  MediaType mediaType = MediaType.video,
  int? durationMs = 10000,
  int? widthPx = 1920,
  int? heightPx = 1080,
  MediaOnlineState onlineState = MediaOnlineState.online,
}) => ProjectMediaDependency(
  assetId: assetId,
  logicalPath: logicalPath,
  contentHash: contentHash,
  mediaType: mediaType,
  durationMs: durationMs,
  widthPx: widthPx,
  heightPx: heightPx,
  onlineState: onlineState,
);

MediaRelinkCandidate cand({
  required String uri,
  MediaRelinkSource source = MediaRelinkSource.local,
  String? contentHash,
  MediaType? mediaType = MediaType.video,
  int? durationMs = 10000,
  int? widthPx = 1920,
  int? heightPx = 1080,
  int? sizeBytes = 4096,
}) => MediaRelinkCandidate(
  uri: uri,
  source: source,
  contentHash: contentHash,
  mediaType: mediaType,
  durationMs: durationMs,
  widthPx: widthPx,
  heightPx: heightPx,
  sizeBytes: sizeBytes,
);

void main() {
  group('Path and content-hash normalization', () {
    test('basename strips query, fragment and trailing separators', () {
      expect(
        mediaResourceBasename('media/clips/clip_01-v2.mov'),
        'clip_01-v2.mov',
      );
      expect(
        mediaResourceBasename(r'C:\Media\Clip 01 v2.mp4'),
        'Clip 01 v2.mp4',
      );
      expect(
        mediaResourceBasename(
          'https://cdn.example.com/media/clip_01-v2.mov?token=abc#t=1',
        ),
        'clip_01-v2.mov',
      );
      expect(
        mediaResourceBasename('file:///tmp/media/clip_01-v2.mov'),
        'clip_01-v2.mov',
      );
    });

    test('normalized stem matches clip_01-v2.mov and Clip 01 v2.mp4', () {
      expect(normalizeMediaFileStem('media/clip_01-v2.mov'), 'clip 01 v2');
      expect(normalizeMediaFileStem('Clip 01 v2.mp4'), 'clip 01 v2');
      expect(normalizeMediaFileStem('CLIP.01-V2.MOV'), 'clip 01 v2');
    });

    test('normalizes sha256 prefixes and raw hex to lowercase', () {
      expect(
        normalizeMediaContentHash(
          'SHA256:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',
        ),
        hashA,
      );
      expect(
        normalizeMediaContentHash(
          'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',
        ),
        hashA,
      );
      expect(normalizeMediaContentHash(''), isNull);
      expect(normalizeMediaContentHash(null), isNull);
      expect(
        () => normalizeMediaContentHash('not-a-hash'),
        throwsCode(AssetCatalogCodes.invalidHash),
      );
      expect(
        () => normalizeMediaContentHash('sha256:abcd'),
        throwsCode(AssetCatalogCodes.invalidHash),
      );
    });
  });

  group('ProjectMediaDependency validation', () {
    test('rejects illegal ids, empty paths and negative dimensions', () {
      expect(
        () => dep(assetId: '', logicalPath: 'a.mov'),
        throwsCode(AssetCatalogCodes.invalidId),
      );
      expect(
        () => dep(assetId: 'clip a', logicalPath: 'a.mov'),
        throwsCode(AssetCatalogCodes.invalidId),
      );
      expect(
        () => dep(assetId: 'clip-a', logicalPath: ''),
        throwsCode(AssetCatalogCodes.invalidPath),
      );
      expect(
        () => dep(assetId: 'clip-a', durationMs: -1),
        throwsCode(AssetCatalogCodes.invalidRange),
      );
      expect(
        () => cand(uri: '/tmp/a.mov', sizeBytes: -8),
        throwsCode(AssetCatalogCodes.invalidRange),
      );
    });
  });

  group('MediaRelinkPlanner matching tiers', () {
    test('Tier 1 content-hash exact hit beats a file-name match', () {
      final plan = MediaRelinkPlanner().plan(
        dependencies: [
          dep(
            assetId: 'clip-a',
            logicalPath: 'media/clip_01-v2.mov',
            contentHash: hashA,
            durationMs: 10000,
          ),
        ],
        candidates: [
          cand(
            uri: '/library/other-name.mp4',
            contentHash: hashA,
            durationMs: 11111,
          ),
          cand(
            uri: '/library/clip_01-v2.mov',
            contentHash: hashB,
            durationMs: 10000,
          ),
        ],
      );

      final entry = plan.entryFor('clip-a')!;
      expect(entry.status, RelinkMatchStatus.matched);
      expect(entry.matchTier, RelinkMatchTier.contentHash);
      expect(entry.matchedCandidate!.uri, '/library/other-name.mp4');
      expect(entry.confidence, 1);
      expect(plan.summary.matchedCount, 1);
      expect(plan.summary.ambiguousCount, 0);
      expect(plan.summary.missingCount, 0);
    });

    test('Tier 2 matches exact basename and duration within tolerance', () {
      final exact = MediaRelinkPlanner().plan(
        dependencies: [
          dep(
            assetId: 'clip-a',
            logicalPath: 'media/clip_01-v2.mov',
            durationMs: 10000,
          ),
        ],
        candidates: [
          cand(uri: '/disk/clip_01-v2.mov', durationMs: 10000),
          cand(uri: '/disk/Clip 01 v2.mp4', durationMs: 10000),
        ],
      );
      final exactEntry = exact.entryFor('clip-a')!;
      expect(exactEntry.status, RelinkMatchStatus.matched);
      expect(exactEntry.matchTier, RelinkMatchTier.fileNameAndDuration);
      expect(exactEntry.matchedCandidate!.uri, '/disk/clip_01-v2.mov');
      expect(exactEntry.confidence, 0.8);

      final tolerant = MediaRelinkPlanner(durationToleranceMs: 40).plan(
        dependencies: [
          dep(
            assetId: 'clip-a',
            logicalPath: 'media/clip_01-v2.mov',
            durationMs: 10000,
          ),
        ],
        candidates: [cand(uri: '/disk/clip_01-v2.mov', durationMs: 10030)],
      );
      expect(
        tolerant.entryFor('clip-a')!.matchTier,
        RelinkMatchTier.fileNameAndDuration,
      );

      final tooFar = MediaRelinkPlanner(durationToleranceMs: 40).plan(
        dependencies: [
          dep(
            assetId: 'clip-a',
            logicalPath: 'media/clip_01-v2.mov',
            durationMs: 10000,
          ),
        ],
        candidates: [cand(uri: '/disk/clip_01-v2.mov', durationMs: 10050)],
      );
      // Exact basename is out of duration tolerance, so Tier 2 does not
      // apply; the same stem can still match at Tier 3 (name only).
      expect(tooFar.entryFor('clip-a')!.status, RelinkMatchStatus.matched);
      expect(
        tooFar.entryFor('clip-a')!.matchTier,
        RelinkMatchTier.normalizedFileName,
      );

      final noNameHit = MediaRelinkPlanner(durationToleranceMs: 40).plan(
        dependencies: [
          dep(
            assetId: 'clip-a',
            logicalPath: 'media/clip_01-v2.mov',
            durationMs: 10000,
          ),
        ],
        candidates: [cand(uri: '/disk/unrelated.mov', durationMs: 10050)],
      );
      expect(noNameHit.entryFor('clip-a')!.status, RelinkMatchStatus.missing);
    });

    test('Tier 2 rejects incompatible media types even with same name', () {
      final plan = MediaRelinkPlanner().plan(
        dependencies: [
          dep(
            assetId: 'clip-a',
            logicalPath: 'media/clip_01-v2.mov',
            durationMs: 10000,
            mediaType: MediaType.video,
          ),
        ],
        candidates: [
          cand(
            uri: '/disk/clip_01-v2.mov',
            durationMs: 10000,
            mediaType: MediaType.audio,
          ),
        ],
      );
      expect(plan.entryFor('clip-a')!.status, RelinkMatchStatus.missing);
    });

    test('Tier 3 matches a normalized file stem across extensions', () {
      final plan = MediaRelinkPlanner().plan(
        dependencies: [
          dep(
            assetId: 'clip-a',
            logicalPath: 'media/clip_01-v2.mov',
            durationMs: 10000,
          ),
        ],
        candidates: [
          cand(
            uri: 'https://cdn.example.com/Clip 01 v2.mp4',
            source: MediaRelinkSource.cloud,
            durationMs: 8888,
          ),
        ],
      );
      final entry = plan.entryFor('clip-a')!;
      expect(entry.status, RelinkMatchStatus.matched);
      expect(entry.matchTier, RelinkMatchTier.normalizedFileName);
      expect(entry.confidence, 0.5);
      expect(
        entry.matchedCandidate!.uri,
        'https://cdn.example.com/Clip 01 v2.mp4',
      );
    });

    test('multiple hits at the winning tier are ambiguous, never silent', () {
      final plan = MediaRelinkPlanner().plan(
        dependencies: [dep(assetId: 'clip-a', contentHash: hashA)],
        candidates: [
          cand(uri: '/b/copy.mov', contentHash: hashA),
          cand(uri: '/a/copy.mov', contentHash: hashA),
        ],
      );
      final entry = plan.entryFor('clip-a')!;
      expect(entry.status, RelinkMatchStatus.ambiguous);
      expect(entry.matchTier, RelinkMatchTier.contentHash);
      expect(entry.matchedCandidate, isNull);
      expect(entry.candidates.map((c) => c.uri), [
        '/a/copy.mov',
        '/b/copy.mov',
      ]);
      expect(plan.conflicts, isNotEmpty);
      expect(plan.conflicts.single.code, AssetCatalogCodes.ambiguousCandidates);
      expect(plan.summary.ambiguousCount, 1);
      expect(plan.summary.matchedCount, 0);
    });

    test('Tier 2 and Tier 3 ambiguities also refuse a silent pick', () {
      final namePlan = MediaRelinkPlanner().plan(
        dependencies: [
          dep(
            assetId: 'clip-a',
            logicalPath: 'media/take.mov',
            durationMs: 2000,
          ),
        ],
        candidates: [
          cand(uri: '/disk2/take.mov', durationMs: 2000),
          cand(uri: '/disk1/take.mov', durationMs: 2000),
        ],
      );
      expect(namePlan.entryFor('clip-a')!.status, RelinkMatchStatus.ambiguous);
      expect(
        namePlan.entryFor('clip-a')!.matchTier,
        RelinkMatchTier.fileNameAndDuration,
      );

      final fuzzyPlan = MediaRelinkPlanner().plan(
        dependencies: [
          dep(assetId: 'clip-a', logicalPath: 'media/take_01.mov'),
        ],
        candidates: [
          cand(uri: '/disk/Take 01.mp4', durationMs: 1),
          cand(uri: '/disk/take-01.mkv', durationMs: 2),
        ],
      );
      expect(fuzzyPlan.entryFor('clip-a')!.status, RelinkMatchStatus.ambiguous);
      expect(
        fuzzyPlan.entryFor('clip-a')!.matchTier,
        RelinkMatchTier.normalizedFileName,
      );
    });

    test('unmatched dependencies are classified missing', () {
      final plan = MediaRelinkPlanner().plan(
        dependencies: [dep(assetId: 'clip-missing', contentHash: hashC)],
        candidates: [cand(uri: '/disk/other.mov', contentHash: hashA)],
      );
      final entry = plan.entryFor('clip-missing')!;
      expect(entry.status, RelinkMatchStatus.missing);
      expect(entry.matchTier, isNull);
      expect(entry.candidates, isEmpty);
      expect(entry.reason, 'no matching candidate');
      expect(plan.summary.missingCount, 1);
    });

    test('shared candidate paths record cross-dependency conflict hints', () {
      final plan = MediaRelinkPlanner().plan(
        dependencies: [
          dep(assetId: 'clip-b', contentHash: hashA),
          dep(assetId: 'clip-a', contentHash: hashA),
        ],
        candidates: [cand(uri: '/shared/master.mov', contentHash: hashA)],
      );
      expect(plan.entryFor('clip-a')!.status, RelinkMatchStatus.matched);
      expect(plan.entryFor('clip-b')!.status, RelinkMatchStatus.matched);
      expect(
        plan.entryFor('clip-a')!.matchedCandidate!.uri,
        '/shared/master.mov',
      );
      expect(plan.conflicts.single.code, AssetCatalogCodes.sharedCandidate);
      expect(plan.conflicts.single.assetIds, ['clip-a', 'clip-b']);
      expect(plan.entryFor('clip-a')!.conflictHints, isNotEmpty);
      expect(plan.entryFor('clip-b')!.conflictHints, isNotEmpty);
      expect(
        plan.entryFor('clip-a')!.conflictHints.single,
        contains('/shared/master.mov'),
      );
    });

    test('planning is deterministic regardless of input order', () {
      final dependencies = [
        dep(assetId: 'clip-b', contentHash: hashB),
        dep(assetId: 'clip-a', contentHash: hashA),
        dep(assetId: 'clip-c', logicalPath: 'media/gone.mov'),
      ];
      final candidates = [
        cand(uri: '/z/b.mov', contentHash: hashB),
        cand(uri: '/a/a.mov', contentHash: hashA),
      ];
      final forward = MediaRelinkPlanner().plan(
        dependencies: dependencies,
        candidates: candidates,
      );
      final reversed = MediaRelinkPlanner().plan(
        dependencies: dependencies.reversed.toList(),
        candidates: candidates.reversed.toList(),
      );
      expect(forward.canonicalHash, reversed.canonicalHash);
      expect(forward.entries.map((e) => e.assetId), [
        'clip-a',
        'clip-b',
        'clip-c',
      ]);
    });

    test('rejects duplicate dependency ids and conflicting candidate URIs', () {
      expect(
        () => MediaRelinkPlanner().plan(
          dependencies: [
            dep(assetId: 'clip-a'),
            dep(assetId: 'clip-a'),
          ],
          candidates: const [],
        ),
        throwsCode(AssetCatalogCodes.duplicateId),
      );
      expect(
        () => MediaRelinkPlanner().plan(
          dependencies: [dep(assetId: 'clip-a')],
          candidates: [
            cand(uri: '/disk/a.mov', contentHash: hashA),
            cand(uri: '/disk/a.mov', contentHash: hashB),
          ],
        ),
        throwsCode(AssetCatalogCodes.duplicateUri),
      );
      final duplicateSame = MediaRelinkPlanner().plan(
        dependencies: [dep(assetId: 'clip-a', contentHash: hashA)],
        candidates: [
          cand(uri: '/disk/a.mov', contentHash: hashA),
          cand(uri: '/disk/a.mov', contentHash: hashA),
        ],
      );
      expect(
        duplicateSame.entryFor('clip-a')!.status,
        RelinkMatchStatus.matched,
      );
    });

    test('rejects a negative duration tolerance', () {
      expect(
        () => MediaRelinkPlanner(durationToleranceMs: -1),
        throwsCode(AssetCatalogCodes.invalidRange),
      );
    });
  });

  group('AssetTagCatalog', () {
    test('normalizes tags, collections, rating bounds and color labels', () {
      final entry = AssetTagEntry(
        assetId: 'clip-a',
        tags: ['hero', '  Hero ', 'interview', 'hero'],
        rating: 5,
        colorLabel: AssetColorLabel.red,
        collections: [' Trailer ', 'trailer', 'Selects'],
        notes: '  keep me  ',
      );
      expect(entry.tags, ['Hero', 'hero', 'interview']);
      expect(entry.collections, ['Selects', 'Trailer', 'trailer']);
      expect(entry.notes, 'keep me');
      expect(entry.hasTag('hero'), isTrue);
      expect(entry.inCollection('Trailer'), isTrue);

      expect(
        () => AssetTagEntry(assetId: 'clip-a', rating: -1),
        throwsCode(AssetCatalogCodes.invalidRating),
      );
      expect(
        () => AssetTagEntry(assetId: 'clip-a', rating: 6),
        throwsCode(AssetCatalogCodes.invalidRating),
      );
      expect(
        () => AssetTagEntry(assetId: 'clip-a', tags: ['']),
        throwsCode(AssetCatalogCodes.invalidTag),
      );
      expect(
        () => AssetTagEntry.fromJson({
          'assetId': 'clip-a',
          'colorLabel': 'pink',
          'collections': const [],
          'notes': null,
          'rating': 0,
          'tags': const [],
        }),
        throwsCode(AssetCatalogCodes.invalidType),
      );
      expect(
        () => AssetTagCatalog(
          entries: [
            AssetTagEntry(assetId: 'clip-a'),
            AssetTagEntry(assetId: 'clip-a', rating: 1),
          ],
        ),
        throwsCode(AssetCatalogCodes.duplicateId),
      );
    });

    test('multi-condition query is deterministic and sorted by assetId', () {
      final catalog = AssetTagCatalog(
        id: 'prod-catalog',
        entries: [
          AssetTagEntry(
            assetId: 'clip-c',
            tags: ['hero', 'interview', 'b-cam'],
            rating: 4,
            colorLabel: AssetColorLabel.yellow,
            collections: ['trailer'],
            notes: 'second select',
          ),
          AssetTagEntry(
            assetId: 'clip-a',
            tags: ['hero', 'interview', 'a-cam'],
            rating: 5,
            colorLabel: AssetColorLabel.red,
            collections: ['trailer'],
            notes: 'opening hero shot',
          ),
          AssetTagEntry(
            assetId: 'clip-b',
            tags: ['hero', 'reject'],
            rating: 5,
            colorLabel: AssetColorLabel.red,
            collections: ['trailer'],
          ),
          AssetTagEntry(
            assetId: 'clip-d',
            tags: ['b-roll'],
            rating: 2,
            colorLabel: AssetColorLabel.blue,
            collections: ['archive'],
          ),
          AssetTagEntry(
            assetId: 'clip-e',
            tags: ['hero', 'interview', 'a-cam'],
            rating: 4,
            colorLabel: AssetColorLabel.red,
            collections: ['trailer'],
            notes: 'offline cut',
          ),
        ],
      );
      final dependencies = [
        dep(assetId: 'clip-a', mediaType: MediaType.video),
        dep(assetId: 'clip-c', mediaType: MediaType.video),
        dep(
          assetId: 'clip-e',
          mediaType: MediaType.video,
          onlineState: MediaOnlineState.offline,
        ),
        dep(assetId: 'clip-d', mediaType: MediaType.image),
      ];

      final hits = catalog.query(
        AssetCatalogQuery(
          requiredTags: ['interview', 'hero'],
          anyTags: ['a-cam', 'b-cam'],
          excludedTags: ['reject'],
          minRating: 3,
          maxRating: 5,
          colorLabels: [AssetColorLabel.red, AssetColorLabel.yellow],
          collection: 'trailer',
          mediaTypes: [MediaType.video],
          onlineStates: [MediaOnlineState.online],
          textQuery: 'hero',
        ),
        dependencies: dependencies,
      );
      expect(hits.map((e) => e.assetId), ['clip-a', 'clip-c']);

      final byText = catalog.query(AssetCatalogQuery(textQuery: 'SELECT'));
      expect(byText.map((e) => e.assetId), ['clip-c']);

      expect(
        () => AssetCatalogQuery(minRating: 4, maxRating: 1),
        throwsCode(AssetCatalogCodes.invalidQuery),
      );
    });
  });

  group('AssetBundleManifest export', () {
    test('joins dependencies, relink outcomes and catalog metadata', () {
      final catalog = AssetTagCatalog(
        id: 'export-catalog',
        entries: [
          AssetTagEntry(
            assetId: 'clip-a',
            tags: ['hero'],
            rating: 5,
            colorLabel: AssetColorLabel.green,
            collections: ['trailer'],
          ),
          AssetTagEntry(
            assetId: 'clip-b',
            tags: ['alternate'],
            rating: 2,
            colorLabel: AssetColorLabel.orange,
          ),
        ],
      );
      final dependencies = [
        dep(
          assetId: 'clip-c',
          logicalPath: 'media/gone.mov',
          contentHash: hashC,
          onlineState: MediaOnlineState.missing,
        ),
        dep(
          assetId: 'clip-a',
          logicalPath: 'media/clip_01-v2.mov',
          contentHash: hashA,
        ),
        dep(assetId: 'clip-b', logicalPath: 'media/take.mov', durationMs: 2000),
      ];
      final plan = MediaRelinkPlanner().plan(
        dependencies: dependencies,
        candidates: [
          cand(uri: '/resolved/hero.mov', contentHash: hashA),
          cand(uri: '/disk1/take.mov', durationMs: 2000),
          cand(uri: '/disk2/take.mov', durationMs: 2000),
        ],
      );

      final manifest = catalog.exportBundleManifest(
        dependencies: dependencies,
        relinkPlan: plan,
        id: 'delivery',
      );

      expect(manifest.entries.map((e) => e.assetId), [
        'clip-a',
        'clip-b',
        'clip-c',
      ]);
      expect(manifest.catalogHash, catalog.canonicalHash);
      expect(manifest.relinkPlanHash, plan.canonicalHash);

      final a = manifest.entries[0];
      expect(a.resolvedUri, '/resolved/hero.mov');
      expect(a.contentHash, hashA);
      expect(a.tags, ['hero']);
      expect(a.rating, 5);
      expect(a.colorLabel, AssetColorLabel.green);
      expect(a.collections, ['trailer']);
      expect(a.missing, isFalse);
      expect(a.ambiguous, isFalse);
      expect(a.relinkStatus, RelinkMatchStatus.matched);
      expect(a.matchTier, RelinkMatchTier.contentHash);

      final b = manifest.entries[1];
      expect(b.resolvedUri, isNull);
      expect(b.ambiguous, isTrue);
      expect(b.missing, isFalse);
      expect(b.relinkStatus, RelinkMatchStatus.ambiguous);
      expect(b.tags, ['alternate']);

      final c = manifest.entries[2];
      expect(c.resolvedUri, isNull);
      expect(c.missing, isTrue);
      expect(c.ambiguous, isFalse);
      expect(c.relinkStatus, RelinkMatchStatus.missing);
      expect(c.tags, isEmpty);
      expect(c.rating, 0);

      expect(manifest.summary.totalCount, 3);
      expect(manifest.summary.resolvedCount, 1);
      expect(manifest.summary.ambiguousCount, 1);
      expect(manifest.summary.missingCount, 1);
      expect(manifest.summary.taggedCount, 2);
    });

    test('without a relink plan keeps logical paths except missing assets', () {
      final catalog = AssetTagCatalog();
      final manifest = catalog.exportBundleManifest(
        dependencies: [
          dep(assetId: 'clip-a', logicalPath: 'media/a.mov'),
          dep(
            assetId: 'clip-b',
            logicalPath: 'media/b.mov',
            onlineState: MediaOnlineState.missing,
          ),
        ],
      );
      expect(manifest.entries[0].resolvedUri, 'media/a.mov');
      expect(manifest.entries[0].missing, isFalse);
      expect(manifest.entries[1].resolvedUri, isNull);
      expect(manifest.entries[1].missing, isTrue);
      expect(manifest.relinkPlanHash, isNull);
    });
  });

  group('Canonical JSON round-trips', () {
    test(
      'dependency, plan, catalog and manifest hashes are key-order stable',
      () {
        final dependency = dep(
          assetId: 'clip-a',
          logicalPath: 'media/clip_01-v2.mov',
          contentHash: hashA,
        );
        expectCanonicalRoundtrip(
          dependency,
          ProjectMediaDependency.fromJson,
          (value) => value.canonicalHash,
          (value) => value.toJson(),
        );

        final candidate = cand(
          uri: '/resolved/hero.mov',
          contentHash: hashA,
          source: MediaRelinkSource.cloud,
        );
        expectCanonicalRoundtrip(
          candidate,
          MediaRelinkCandidate.fromJson,
          (value) => value.canonicalHash,
          (value) => value.toJson(),
        );

        final plan = MediaRelinkPlanner(durationToleranceMs: 0).plan(
          dependencies: [
            dependency,
            dep(
              assetId: 'clip-b',
              logicalPath: 'media/take.mov',
              durationMs: 2000,
            ),
            dep(assetId: 'clip-c', logicalPath: 'media/gone.mov'),
          ],
          candidates: [
            candidate,
            cand(uri: '/disk1/take.mov', durationMs: 2000),
            cand(uri: '/disk2/take.mov', durationMs: 2000),
          ],
        );
        expectCanonicalRoundtrip(
          plan,
          RelinkPlan.fromJson,
          (value) => value.canonicalHash,
          (value) => value.toJson(),
        );

        final catalog = AssetTagCatalog(
          id: 'roundtrip-catalog',
          entries: [
            AssetTagEntry(
              assetId: 'clip-b',
              tags: ['alt'],
              rating: 1,
              colorLabel: AssetColorLabel.gray,
            ),
            AssetTagEntry(
              assetId: 'clip-a',
              tags: ['hero', 'interview'],
              rating: 4,
              colorLabel: AssetColorLabel.purple,
              collections: ['trailer'],
              notes: 'locked',
            ),
          ],
        );
        expectCanonicalRoundtrip(
          catalog,
          AssetTagCatalog.fromJson,
          (value) => value.canonicalHash,
          (value) => value.toJson(),
        );

        final manifest = catalog.exportBundleManifest(
          dependencies: [
            dependency,
            dep(
              assetId: 'clip-b',
              logicalPath: 'media/take.mov',
              durationMs: 2000,
            ),
            dep(assetId: 'clip-c', logicalPath: 'media/gone.mov'),
          ],
          relinkPlan: plan,
          id: 'roundtrip-bundle',
        );
        expectCanonicalRoundtrip(
          manifest,
          AssetBundleManifest.fromJson,
          (value) => value.canonicalHash,
          (value) => value.toJson(),
        );

        expect(plan.canonicalHash, isNot(equals(catalog.canonicalHash)));
        expect(manifest.canonicalHash, isNot(equals(plan.canonicalHash)));
      },
    );
  });
}
