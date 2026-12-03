import 'dart:convert';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

void main() {
  const planner = ProjectArchivePlanner();
  const verifier = ProjectArchiveVerifier();

  group('SHA-256', () {
    test('matches FIPS 180-4 test vectors', () {
      expect(
        sha256Hex(utf8.encode('')),
        'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
      );
      expect(
        sha256Hex(utf8.encode('abc')),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
      expect(
        sha256Hex(
          utf8.encode(
            'abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq',
          ),
        ),
        '248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1',
      );
    });
  });

  group('ProjectArchivePlanner collection', () {
    test('collects media, caption, lut, brand kit, and font assets', () {
      final manifest = planner.plan(
        projectId: 'show-1',
        projectName: 'Pilot',
        mode: ProjectArchiveMode.fullMaster,
        assets: _allKinds(),
      );

      expect(manifest.assets.map((asset) => asset.kind).toSet(), {
        ArchiveAssetKind.media,
        ArchiveAssetKind.caption,
        ArchiveAssetKind.lut,
        ArchiveAssetKind.brandKit,
        ArchiveAssetKind.font,
      });
      expect(manifest.assets, hasLength(5));
      expect(
        manifest.assets.map((asset) => asset.archiveRelativePath).toList(),
        [
          'media/interview.mp4',
          'captions/interview.srt',
          'luts/film.cube',
          'brandkits/acme.json',
          'fonts/Display.ttf',
        ],
      );
      expect(manifest.omitted, isEmpty);
      expect(manifest.mode, ProjectArchiveMode.fullMaster);
      expect(manifest.projectName, 'Pilot');
    });

    test('full master keeps proxies, caches, and unused media', () {
      final manifest = planner.plan(
        projectId: 'show-1',
        mode: ProjectArchiveMode.fullMaster,
        handleMs: 500,
        assets: [
          ..._allKinds(),
          ArchiveAssetSource(
            assetId: 'proxy-1',
            kind: ArchiveAssetKind.media,
            originalPath: '/Users/ada/Cache/interview_proxy.mp4',
            byteLength: 80,
            sha256: _hash('proxy'),
            isProxy: true,
            sourceDurationMs: 10000,
          ),
          ArchiveAssetSource(
            assetId: 'cache-1',
            kind: ArchiveAssetKind.media,
            originalPath: '/Users/ada/Cache/waveforms.bin',
            byteLength: 40,
            sha256: _hash('cache'),
            isCache: true,
          ),
          ArchiveAssetSource(
            assetId: 'b-roll',
            kind: ArchiveAssetKind.media,
            originalPath: '/Users/ada/Movies/broll.mov',
            byteLength: 500,
            sha256: _hash('broll'),
            sourceDurationMs: 8000,
          ),
        ],
      );

      expect(
        manifest.assets.map((asset) => asset.assetId),
        containsAll(['clip-a', 'proxy-1', 'cache-1', 'b-roll']),
      );
      expect(manifest.omitted, isEmpty);
      expect(
        manifest.assets
            .firstWhere((asset) => asset.assetId == 'clip-a')
            .trimWindows,
        isEmpty,
      );
    });
  });

  group('Trim-with-handles', () {
    test('clamps handles, merges adjacent ranges, and strips proxies/caches', () {
      final manifest = planner.plan(
        projectId: 'show-1',
        mode: ProjectArchiveMode.trimmedWithHandles,
        handleMs: 500,
        assets: [
          ArchiveAssetSource(
            assetId: 'clip-a',
            kind: ArchiveAssetKind.media,
            originalPath: '/Users/ada/Movies/interview.mp4',
            byteLength: 1000,
            sha256: _hash('media-a'),
            sourceDurationMs: 10000,
            usages: const [
              SourceUsageInterval(startMs: 0, endMs: 1000),
              SourceUsageInterval(startMs: 1400, endMs: 2000),
              SourceUsageInterval(startMs: 8000, endMs: 9000),
            ],
          ),
          ArchiveAssetSource(
            assetId: 'b-roll',
            kind: ArchiveAssetKind.media,
            originalPath: '/Users/ada/Movies/broll.mov',
            byteLength: 500,
            sha256: _hash('broll'),
            sourceDurationMs: 8000,
          ),
          ArchiveAssetSource(
            assetId: 'caption-a',
            kind: ArchiveAssetKind.caption,
            originalPath: '/Users/ada/Captions/interview.srt',
            byteLength: 12,
            sha256: _hash('caption-a'),
          ),
          ArchiveAssetSource(
            assetId: 'proxy-1',
            kind: ArchiveAssetKind.media,
            originalPath: '/Users/ada/Cache/interview_proxy.mp4',
            byteLength: 80,
            sha256: _hash('proxy'),
            isProxy: true,
            sourceDurationMs: 10000,
            usages: const [SourceUsageInterval(startMs: 0, endMs: 1000)],
          ),
          ArchiveAssetSource(
            assetId: 'cache-1',
            kind: ArchiveAssetKind.lut,
            originalPath: r'C:\Users\ada\Cache\preview.cube',
            byteLength: 40,
            sha256: _hash('cache'),
            isCache: true,
          ),
        ],
      );

      final clip = manifest.assets.singleWhere(
        (asset) => asset.assetId == 'clip-a',
      );
      expect(clip.trimWindows, const [
        // 0-1000 + handle 500 → 0-1500; 1400-2000 + handle → 900-2500;
        // adjacent/overlapping merge to 0-2500. 8000-9000 + handle → 7500-9500.
        ArchiveTrimWindow(trimStartMs: 0, trimEndMs: 2500, handleMs: 500),
        ArchiveTrimWindow(trimStartMs: 7500, trimEndMs: 9500, handleMs: 500),
      ]);
      expect(clip.trimStartMs, isNull);
      expect(clip.trimEndMs, isNull);

      expect(manifest.assets.map((asset) => asset.assetId), [
        'clip-a',
        'caption-a',
      ]);
      expect(
        manifest.omitted.map((item) => '${item.assetId}:${item.reason.name}'),
        ['b-roll:unused', 'proxy-1:proxy', 'cache-1:cache'],
      );
      expect(manifest.strippedBytes, 500 + 80 + 40);
      expect(manifest.stripped.map((item) => item.assetId), [
        'proxy-1',
        'cache-1',
      ]);
    });

    test('clamps a window that would extend past the source duration', () {
      final manifest = planner.plan(
        projectId: 'show-1',
        mode: ProjectArchiveMode.trimmedWithHandles,
        handleMs: 500,
        assets: [
          ArchiveAssetSource(
            assetId: 'tail',
            kind: ArchiveAssetKind.media,
            originalPath: '/Users/ada/Movies/tail.mp4',
            byteLength: 200,
            sha256: _hash('tail'),
            sourceDurationMs: 1200,
            usages: const [SourceUsageInterval(startMs: 900, endMs: 1100)],
          ),
        ],
      );

      final asset = manifest.assets.single;
      expect(asset.trimStartMs, 400);
      expect(asset.trimEndMs, 1200);
      expect(asset.handleMs, 500);
      expect(asset.trimWindows, const [
        ArchiveTrimWindow(trimStartMs: 400, trimEndMs: 1200, handleMs: 500),
      ]);
    });

    test('treats touching windows as adjacent and merges them', () {
      final windows = ProjectArchivePlanner.mergeTrimWindows(
        usages: const [
          SourceUsageInterval(startMs: 0, endMs: 1000),
          SourceUsageInterval(startMs: 1500, endMs: 2000),
        ],
        handleMs: 250,
        sourceDurationMs: 5000,
      );
      expect(windows, const [
        ArchiveTrimWindow(trimStartMs: 0, trimEndMs: 2250, handleMs: 250),
      ]);
    });
  });

  group('Path remapping and safety', () {
    test('remaps Unix and Windows absolute paths and resolves collisions', () {
      final manifest = planner.plan(
        projectId: 'show-1',
        mode: ProjectArchiveMode.fullMaster,
        assets: [
          ArchiveAssetSource(
            assetId: 'unix-a',
            kind: ArchiveAssetKind.media,
            originalPath: '/Users/ada/A/interview.mp4',
            byteLength: 10,
            sha256: _hash('unix-a'),
          ),
          ArchiveAssetSource(
            assetId: 'win-a',
            kind: ArchiveAssetKind.media,
            originalPath: r'C:\Users\ada\B\interview.mp4',
            byteLength: 11,
            sha256: _hash('win-a'),
          ),
          ArchiveAssetSource(
            assetId: 'unc-lut',
            kind: ArchiveAssetKind.lut,
            originalPath: r'\\server\share\color\film.cube',
            byteLength: 12,
            sha256: _hash('unc-lut'),
          ),
          ArchiveAssetSource(
            assetId: 'win-b',
            kind: ArchiveAssetKind.caption,
            originalPath: r'D:\Captions\take.vtt',
            byteLength: 13,
            sha256: _hash('win-b'),
          ),
        ],
      );

      expect(
        {
          for (final asset in manifest.assets)
            asset.assetId: asset.archiveRelativePath,
        },
        {
          'unix-a': 'media/interview.mp4',
          'win-a': 'media/interview_2.mp4',
          'unc-lut': 'luts/film.cube',
          'win-b': 'captions/take.vtt',
        },
      );
    });

    test('resolves collisions deterministically regardless of input order', () {
      ArchiveAssetSource source(String id, String folder) => ArchiveAssetSource(
        assetId: id,
        kind: ArchiveAssetKind.font,
        originalPath: '/Users/ada/$folder/Display.ttf',
        byteLength: 8,
        sha256: _hash(id),
      );

      final first = planner.plan(
        projectId: 'show-1',
        mode: ProjectArchiveMode.fullMaster,
        assets: [source('font-b', 'B'), source('font-a', 'A')],
      );
      final second = planner.plan(
        projectId: 'show-1',
        mode: ProjectArchiveMode.fullMaster,
        assets: [source('font-a', 'A'), source('font-b', 'B')],
      );

      expect(first, second);
      expect(
        {
          for (final asset in first.assets)
            asset.assetId: asset.archiveRelativePath,
        },
        {'font-a': 'fonts/Display.ttf', 'font-b': 'fonts/Display_2.ttf'},
      );
    });

    test(
      'rejects path traversal, drive injection, NUL, and reserved names',
      () {
        Future<void> expectUnsafe(String path) async {
          expect(
            () => planner.plan(
              projectId: 'show-1',
              mode: ProjectArchiveMode.fullMaster,
              assets: [
                ArchiveAssetSource(
                  assetId: 'bad',
                  kind: ArchiveAssetKind.media,
                  originalPath: path,
                  byteLength: 1,
                  sha256: _hash('bad'),
                ),
              ],
            ),
            throwsA(
              isA<ProjectArchiveException>().having(
                (error) => error.code,
                'code',
                ProjectArchiveError.unsafePath,
              ),
            ),
          );
        }

        expectUnsafe('/Users/ada/../etc/passwd');
        expectUnsafe(r'C:\temp\..\Windows\system32\x.mp4');
        expectUnsafe('/Users/ada/Movies/clip.mp4\u0000.bin');
        expectUnsafe('/Users/ada/Movies/CON.mp4');
        expectUnsafe(r'\\server\share\foo\..\secret.cube');
        expectUnsafe('/Users/ada/Movies/clip*.mp4');
        expectUnsafe('/Users/ada/Movies/clip?.mp4');
      },
    );

    test(
      'rejects percent-encoded and backslash traversal in relative paths',
      () {
        expect(
          () => const ProjectArchiveVerifier().verify(
            manifest: _singleAssetManifest(
              relativePath: 'media/%2e%2e/secret.bin',
            ),
            unpacked: const [],
          ),
          returnsNormally,
        );
        final verification = verifier.verify(
          manifest: _singleAssetManifest(
            relativePath: 'media/%2e%2e/secret.bin',
          ),
          unpacked: const [
            UnpackedArchiveFile(
              relativePath: r'media\..\secret.bin',
              byteLength: 4,
            ),
          ],
        );
        expect(
          verification
              .ofKind(ArchiveIssueKind.unsafePath)
              .map((issue) => issue.relativePath),
          containsAll(['media/%2e%2e/secret.bin', r'media\..\secret.bin']),
        );
        expect(verification.passed, isFalse);
      },
    );
  });

  group('Integrity table and canonical JSON', () {
    test('builds a path-sorted integrity table and round-trips JSON', () {
      final manifest = planner.plan(
        projectId: 'show-1',
        projectName: 'Pilot',
        mode: ProjectArchiveMode.fullMaster,
        assets: _allKinds().reversed,
      );

      expect(
        manifest.integrityTable.map((entry) => entry.relativePath).toList(),
        [
          'brandkits/acme.json',
          'captions/interview.srt',
          'fonts/Display.ttf',
          'luts/film.cube',
          'media/interview.mp4',
        ],
      );
      expect(manifest.integrityTable.map((entry) => entry.sha256).toList(), [
        _hash('brand-a'),
        _hash('caption-a'),
        _hash('font-a'),
        _hash('lut-a'),
        _hash('media-a'),
      ]);

      final encoded = manifest.toCanonicalJson();
      final again = ProjectArchiveManifest.parse(encoded);
      expect(again, manifest);
      expect(again.digest, manifest.digest);
      expect(again.toCanonicalJson(), encoded);

      final withDigest = jsonDecode(
        jsonEncode(manifest.toJsonWithDigest()),
      ) as Map<String, dynamic>;
      expect(withDigest['digest'], manifest.digest);
      expect(ProjectArchiveManifest.fromJson(asJsonMap(withDigest)), manifest);
    });

    test('rejects a tampered digest on parse', () {
      final manifest = planner.plan(
        projectId: 'show-1',
        mode: ProjectArchiveMode.fullMaster,
        assets: _allKinds(),
      );
      final json = manifest.toJsonWithDigest();
      json['digest'] = _hash('tampered');
      expect(
        () => ProjectArchiveManifest.fromJson(json),
        throwsA(
          isA<ProjectArchiveException>().having(
            (error) => error.code,
            'code',
            ProjectArchiveError.invalidDocument,
          ),
        ),
      );
    });
  });

  group('ProjectArchiveVerifier', () {
    test('passes a complete unpack when hashes and sizes match', () {
      final manifest = planner.plan(
        projectId: 'show-1',
        mode: ProjectArchiveMode.fullMaster,
        assets: _allKinds(),
      );
      final unpacked = [
        for (final asset in manifest.assets)
          UnpackedArchiveFile(
            relativePath: asset.archiveRelativePath,
            byteLength: asset.byteLength,
            sha256: asset.sha256,
          ),
      ];
      final verification = verifier.verify(
        manifest: manifest,
        unpacked: unpacked,
      );
      expect(verification.passed, isTrue);
      expect(verification.issues, isEmpty);

      final plan = verifier.buildRelinkPlan(
        manifest: manifest,
        verification: verification,
        targetRoot: '/mnt/edit/pack',
      );
      expect(
        plan.actions.every((action) => action.kind == RelinkActionKind.ready),
        isTrue,
      );
      expect(plan.actions.map((action) => action.targetPath), [
        '/mnt/edit/pack/brandkits/acme.json',
        '/mnt/edit/pack/captions/interview.srt',
        '/mnt/edit/pack/fonts/Display.ttf',
        '/mnt/edit/pack/luts/film.cube',
        '/mnt/edit/pack/media/interview.mp4',
      ]);
    });

    test(
      'hashes provided bytes and reports missing, corrupted, and unexpected',
      () {
        final manifest = planner.plan(
          projectId: 'show-1',
          mode: ProjectArchiveMode.fullMaster,
          assets: _allKinds(),
        );
        final unpacked = [
          UnpackedArchiveFile(
            relativePath: 'media/interview.mp4',
            bytes: utf8.encode('wrong-bytes'),
          ),
          const UnpackedArchiveFile(
            relativePath: 'captions/interview.srt',
            byteLength: 12,
            sha256: 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
          ),
          UnpackedArchiveFile(
            relativePath: 'luts/film.cube',
            byteLength: 20,
            sha256: _hash('lut-a'),
          ),
          UnpackedArchiveFile(
            relativePath: 'brandkits/acme.json',
            bytes: utf8.encode('brand-a'),
          ),
          const UnpackedArchiveFile(
            relativePath: 'extra/notes.txt',
            byteLength: 3,
          ),
          // fonts/Display.ttf is missing
        ];

        final verification = verifier.verify(
          manifest: manifest,
          unpacked: unpacked,
        );
        expect(verification.passed, isFalse);
        expect(
          verification.ofKind(ArchiveIssueKind.missing).single.relativePath,
          'fonts/Display.ttf',
        );
        expect(
          verification
              .ofKind(ArchiveIssueKind.corrupted)
              .map((issue) => issue.relativePath),
          ['captions/interview.srt', 'luts/film.cube', 'media/interview.mp4'],
        );
        expect(
          verification.ofKind(ArchiveIssueKind.unexpected).single.relativePath,
          'extra/notes.txt',
        );
      },
    );

    test('builds a deterministic one-click relink plan', () {
      final manifest = planner.plan(
        projectId: 'show-1',
        mode: ProjectArchiveMode.fullMaster,
        assets: _allKinds(),
      );
      final unpacked = [
        UnpackedArchiveFile(
          relativePath: 'media/interview.mp4',
          bytes: utf8.encode('media-a'),
        ),
        UnpackedArchiveFile(
          relativePath: 'luts/film.cube',
          bytes: utf8.encode('wrong'),
        ),
        UnpackedArchiveFile(
          relativePath: 'brandkits/acme.json',
          bytes: utf8.encode('brand-a'),
        ),
        UnpackedArchiveFile(
          relativePath: 'fonts/Display.ttf',
          bytes: utf8.encode('font-a'),
        ),
      ];
      final verification = verifier.verify(
        manifest: manifest,
        unpacked: unpacked,
      );

      final unix = verifier.buildRelinkPlan(
        manifest: manifest,
        verification: verification,
        targetRoot: '/mnt/edit/pack',
      );
      final unixAgain = verifier.verifyAndPlan(
        manifest: manifest,
        unpacked: unpacked,
        targetRoot: '/mnt/edit/pack',
      );
      expect(unix, unixAgain);
      expect(
        {for (final action in unix.actions) action.assetId: action.kind},
        {
          'clip-a': RelinkActionKind.ready,
          'caption-a': RelinkActionKind.needsLocate,
          'lut-a': RelinkActionKind.needsRepair,
          'brand-a': RelinkActionKind.ready,
          'font-a': RelinkActionKind.ready,
        },
      );
      expect(
        unix.actions
            .singleWhere((action) => action.assetId == 'clip-a')
            .targetPath,
        '/mnt/edit/pack/media/interview.mp4',
      );
      expect(
        unix.actions
            .singleWhere((action) => action.assetId == 'caption-a')
            .originalPath,
        '/Users/ada/Captions/interview.srt',
      );

      final windows = verifier.buildRelinkPlan(
        manifest: manifest,
        verification: verification,
        targetRoot: r'D:\Edit\Pack',
      );
      final windowsAgain = verifier.buildRelinkPlan(
        manifest: manifest,
        verification: verification,
        targetRoot: r'D:\Edit\Pack',
      );
      expect(windows, windowsAgain);
      expect(
        windows.actions
            .singleWhere((action) => action.assetId == 'clip-a')
            .targetPath,
        'D:/Edit/Pack/media/interview.mp4',
      );
    });

    test('rejects unsafe manifest entries in the relink plan', () {
      final manifest = _singleAssetManifest(relativePath: '../secret.bin');
      final verification = verifier.verify(
        manifest: manifest,
        unpacked: const [],
      );
      expect(verification.ofKind(ArchiveIssueKind.unsafePath), isNotEmpty);

      final plan = verifier.buildRelinkPlan(
        manifest: manifest,
        verification: verification,
        targetRoot: '/mnt/edit/pack',
      );
      expect(plan.actions, hasLength(1));
      expect(plan.actions.single.kind, RelinkActionKind.rejected);
      expect(plan.actions.single.targetPath, isEmpty);
    });
  });
}

String _hash(String content) => sha256Hex(utf8.encode(content));

/// Shared `asJsonMap` for digest round-trip tests lives in the package
/// via [ProjectArchiveManifest.fromJson]; this keeps a typed map helper.
Map<String, Object?> asJsonMap(Object? value) {
  if (value is! Map) {
    throw ArgumentError('expected a map');
  }
  return {for (final entry in value.entries) '${entry.key}': entry.value};
}

List<ArchiveAssetSource> _allKinds() => [
  _source(
    id: 'clip-a',
    kind: ArchiveAssetKind.media,
    path: '/Users/ada/Movies/interview.mp4',
    content: 'media-a',
    sourceDurationMs: 10000,
    usages: const [SourceUsageInterval(startMs: 1000, endMs: 2000)],
  ),
  _source(
    id: 'caption-a',
    kind: ArchiveAssetKind.caption,
    path: '/Users/ada/Captions/interview.srt',
    content: 'caption-a',
  ),
  _source(
    id: 'lut-a',
    kind: ArchiveAssetKind.lut,
    path: '/Users/ada/LUTs/film.cube',
    content: 'lut-a',
  ),
  _source(
    id: 'brand-a',
    kind: ArchiveAssetKind.brandKit,
    path: '/Users/ada/Brands/acme.json',
    content: 'brand-a',
  ),
  _source(
    id: 'font-a',
    kind: ArchiveAssetKind.font,
    path: '/Users/ada/Fonts/Display.ttf',
    content: 'font-a',
  ),
];

ArchiveAssetSource _source({
  required String id,
  required ArchiveAssetKind kind,
  required String path,
  required String content,
  int? sourceDurationMs,
  List<SourceUsageInterval> usages = const [],
  bool isProxy = false,
  bool isCache = false,
}) {
  final bytes = utf8.encode(content);
  return ArchiveAssetSource(
    assetId: id,
    kind: kind,
    originalPath: path,
    byteLength: bytes.length,
    sha256: sha256Hex(bytes),
    sourceDurationMs: sourceDurationMs,
    usages: usages,
    isProxy: isProxy,
    isCache: isCache,
  );
}

ProjectArchiveManifest _singleAssetManifest({required String relativePath}) {
  final bytes = utf8.encode('media-a');
  return ProjectArchiveManifest(
    projectId: 'tampered',
    mode: ProjectArchiveMode.fullMaster,
    assets: [
      ProjectArchiveAsset(
        assetId: 'bad',
        kind: ArchiveAssetKind.media,
        originalPath: '/Users/ada/Movies/interview.mp4',
        archiveRelativePath: relativePath,
        byteLength: bytes.length,
        sha256: sha256Hex(bytes),
      ),
    ],
  );
}
