import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_demo/native_workbench_archive_port.dart';
import 'package:studio_editor_ui/offline_media_relink_panel.dart';
import 'package:studio_editor_ui/streaming_archive_panel.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

Uint8List _bytes(int length, int seed) => Uint8List.fromList(
  List<int>.generate(length, (i) => (i * 31 + seed) & 0xff),
);

String _sha(List<int> bytes) {
  final tmp = File(
    '${Directory.systemTemp.path}/studio_archive_host_sha_${bytes.length}_${bytes.isEmpty ? 0 : bytes.first}_${identityHashCode(bytes)}.bin',
  )..writeAsBytesSync(bytes);
  try {
    final result = Process.runSync('sha256sum', [tmp.path]);
    return (result.stdout as String).split(' ').first.trim();
  } finally {
    tmp.deleteSync();
  }
}

File _write(String path, List<int> bytes) {
  final f = File(path);
  f.parent.createSync(recursive: true);
  f.writeAsBytesSync(bytes);
  return f;
}

Map<String, dynamic> _mediaJson(
  String id,
  String name,
  String uri, {
  String type = 'video',
  List<Map<String, dynamic>> proxies = const [],
}) => <String, dynamic>{
  'id': id,
  'name': name,
  'type': type,
  'source': {
    'assetId': id,
    'sourceHash': 'a' * 64,
    'uri': uri,
    'durationUs': 1000000,
  },
  'proxies': proxies,
};

Map<String, dynamic>? _readManifest(String unpackDir) {
  final f = File('$unpackDir/manifest.json');
  if (!f.existsSync()) return null;
  return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
}

List<String> _unpackedMediaIds(Map<String, dynamic>? projectJson) {
  final media = projectJson?['media'];
  if (media is! List) return const [];
  return [
    for (final m in media)
      if (m is Map) m['id'] as String,
  ];
}

MediaBinEntry _offlineEntry({
  required String id,
  required String name,
  required String hash,
}) => MediaBinEntry(
  source: MediaCacheSource(
    assetId: id,
    sourceHash: hash,
    uri: '/old/root/$name',
    durationUs: 2000000,
    sampleRate: 48000,
    channels: 2,
  ),
  name: name,
  type: MediaBinType.video,
  offline: true,
);

Future<MediaBinEntry> _probeByContent(String path) async {
  final f = File(path);
  final exists = f.existsSync();
  final hash = exists ? _sha(f.readAsBytesSync()) : '0' * 64;
  final name = path.split('/').last;
  return MediaBinEntry(
    source: MediaCacheSource(
      assetId: 'probe-$name',
      sourceHash: hash,
      uri: path,
      durationUs: 2000000,
      sampleRate: 48000,
      channels: 2,
    ),
    name: name,
    type: MediaBinType.video,
    offline: !exists,
  );
}

Widget _host(Widget child, {double width = 1200}) => MaterialApp(
  theme: ThemeData.dark(),
  home: Scaffold(
    body: SingleChildScrollView(
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: width, child: child),
      ),
    ),
  ),
);

Future<void> _settleIo(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump(const Duration(milliseconds: 20));
  }
}

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('studio_archive_host_');
  });

  tearDown(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  ({Directory root, Map<String, dynamic> json, Map<String, File> files})
  buildProject(String name) {
    final root = Directory('${tempDir.path}/$name')..createSync();
    final used = _write('${root.path}/originals/used.mp4', _bytes(4096, 1));
    final usedProxy = _write(
      '${root.path}/proxies/used_proxy.mkv',
      _bytes(1024, 2),
    );
    final unused = _write('${root.path}/originals/unused.mp4', _bytes(3000, 3));
    final unusedProxy = _write(
      '${root.path}/proxies/unused_proxy.mkv',
      _bytes(700, 4),
    );
    final json = <String, dynamic>{
      'projectRoot': root.path,
      'media': [
        _mediaJson(
          'm-used',
          'used.mp4',
          used.path,
          proxies: [
            {
              'mode': 'half',
              'uri': usedProxy.path,
              'width': 960,
              'height': 540,
            },
          ],
        ),
        _mediaJson(
          'm-unused',
          'unused.mp4',
          unused.path,
          proxies: [
            {
              'mode': 'half',
              'uri': unusedProxy.path,
              'width': 960,
              'height': 540,
            },
          ],
        ),
      ],
      'clips': [
        {
          'id': 'c-1',
          'trackId': 'V1',
          'assetId': 'm-used',
          'label': 'used.mp4',
          'startUs': 0,
          'durationUs': 1000000,
        },
      ],
    };
    return (
      root: root,
      json: json,
      files: {
        'used': used,
        'usedProxy': usedProxy,
        'unused': unused,
        'unusedProxy': unusedProxy,
      },
    );
  }

  test('T1: default pack and packWithUnusedAssetOption(includeUnusedAssets: true) keep every asset', () async {
    final p = buildProject('t1');
    final port = NativeWorkbenchArchivePort(
      defaultProjectRoot: '${tempDir.path}/fallback',
    );
    expect(port, isA<WorkbenchArchiveUnusedAssetOptionPort>());
    final optionPort = port as WorkbenchArchiveUnusedAssetOptionPort;

    final legacyZip = '${tempDir.path}/t1_legacy.zip';
    final legacy = await port.pack(
      projectJson: p.json,
      destinationPath: legacyZip,
      mode: WorkbenchArchiveUiMode.originals,
      cancelSignal: WorkbenchArchiveCancelSignal(),
      onProgress: (_) {},
    );
    expect(legacy.ok, isTrue, reason: '${legacy.errorCode}');
    expect(legacy.excludedUnusedAssetCount, 0);
    expect(legacy.excludedUnusedAssetBytes, 0);
    final legacyOut = await port.unpack(
      archivePath: legacyZip,
      destinationDirectory: '${tempDir.path}/t1_legacy_out',
      cancelSignal: WorkbenchArchiveCancelSignal(),
      onProgress: (_) {},
    );
    expect(legacyOut.ok, isTrue);
    expect(
      _unpackedMediaIds(legacyOut.projectJson),
      containsAll(['m-used', 'm-unused']),
    );
    final legacyManifest = _readManifest('${tempDir.path}/t1_legacy_out');
    expect(legacyManifest, isNotNull);
    expect(legacyManifest!.containsKey('excludedUnusedAssetCount'), isFalse);

    final optionZip = '${tempDir.path}/t1_option.zip';
    final option = await optionPort.packWithUnusedAssetOption(
      projectJson: p.json,
      destinationPath: optionZip,
      mode: WorkbenchArchiveUiMode.originals,
      cancelSignal: WorkbenchArchiveCancelSignal(),
      onProgress: (_) {},
      includeUnusedAssets: true,
    );
    expect(option.ok, isTrue, reason: '${option.errorCode}');
    expect(option.excludedUnusedAssetCount, 0);
    expect(option.excludedUnusedAssetBytes, 0);
    final optionOut = await port.unpack(
      archivePath: optionZip,
      destinationDirectory: '${tempDir.path}/t1_option_out',
      cancelSignal: WorkbenchArchiveCancelSignal(),
      onProgress: (_) {},
    );
    expect(
      _unpackedMediaIds(optionOut.projectJson),
      containsAll(['m-used', 'm-unused']),
    );
    expect(
      _readManifest('${tempDir.path}/t1_option_out')!
          .containsKey('excludedUnusedAssetCount'),
      isFalse,
    );

    for (final mode in [
      WorkbenchArchiveUiMode.proxies,
      WorkbenchArchiveUiMode.linked,
    ]) {
      final out = await port.pack(
        projectJson: p.json,
        destinationPath: '${tempDir.path}/t1_${mode.name}.zip',
        mode: mode,
        cancelSignal: WorkbenchArchiveCancelSignal(),
        onProgress: (_) {},
      );
      expect(out.ok, isTrue, reason: '${mode.name}: ${out.errorCode}');
    }
  });

  testWidgets(
    'T2: only-used packing via real native port, closure, runtime paths, stats and guards',
    (tester) async {
      await tester.runAsync(() async {
        final p = buildProject('t2');
        final port = NativeWorkbenchArchivePort(
          defaultProjectRoot: '${tempDir.path}/fallback',
        );
        final optionPort = port as WorkbenchArchiveUnusedAssetOptionPort;

        final root = Directory('${tempDir.path}/t2_closure')..createSync();
        final externalDir = Directory('${tempDir.path}/t2_external')
          ..createSync();
        final fVideo = _write('${root.path}/originals/v.mp4', _bytes(100, 11));
        final fAudio = _write('${root.path}/originals/a.wav', _bytes(110, 12));
        final fPrefab = _write('${root.path}/originals/p.png', _bytes(120, 13));
        final fNested = _write('${root.path}/originals/n.mp4', _bytes(130, 14));
        final fExternal = _write(
          '${externalDir.path}/ext.mp4',
          _bytes(140, 15),
        );
        final fUnused = _write('${root.path}/originals/u.mp4', _bytes(150, 16));
        final fUnusedProxy = _write(
          '${root.path}/proxies/u_proxy.mkv',
          _bytes(160, 17),
        );
        final closureJson = <String, dynamic>{
          'projectRoot': root.path,
          'media': [
            _mediaJson('m-video', 'v.mp4', fVideo.path),
            _mediaJson('m-audio', 'a.wav', fAudio.path, type: 'audio'),
            _mediaJson('m-prefab', 'p.png', fPrefab.path, type: 'image'),
            _mediaJson('m-nested', 'n.mp4', fNested.path),
            _mediaJson('m-ext', 'ext.mp4', 'originals/ext.mp4'),
            _mediaJson(
              'm-unused',
              'u.mp4',
              fUnused.path,
              proxies: [
                {'mode': 'half', 'uri': fUnusedProxy.path},
              ],
            ),
          ],
          'clips': [
            {'id': 'c-v', 'assetId': 'm-video', 'trackType': 'video'},
            {'id': 'c-a', 'assetId': 'm-audio', 'trackType': 'audio'},
            {'id': 'c-e', 'assetId': 'm-ext'},
          ],
          'prefabs': [
            {'id': 'pf-1', 'assetId': 'm-prefab'},
          ],
          'professional': {
            'nleDocument': {
              'sequences': [
                {
                  'id': 'seq-main',
                  'tracks': [
                    {
                      'id': 't-1',
                      'items': [
                        {
                          'id': 'i-1',
                          'source': {'kind': 'sequence', 'id': 'seq-sub'},
                        },
                      ],
                    },
                  ],
                },
                {
                  'id': 'seq-sub',
                  'tracks': [
                    {
                      'id': 't-2',
                      'items': [
                        {
                          'id': 'i-2',
                          'source': {
                            'kind': 'asset',
                            'id': 'asset-placeholder-m-nested',
                          },
                        },
                      ],
                    },
                  ],
                },
              ],
            },
          },
        };
        final beforeJson = jsonEncode(closureJson);
        final closureZip = '${tempDir.path}/t2_closure.zip';
        final closure = await optionPort.packWithUnusedAssetOption(
          projectJson: closureJson,
          destinationPath: closureZip,
          mode: WorkbenchArchiveUiMode.originals,
          cancelSignal: WorkbenchArchiveCancelSignal(),
          onProgress: (_) {},
          runtimeSourcePaths: {'originals/ext.mp4': fExternal.path},
          includeUnusedAssets: false,
        );
        expect(
          closure.ok,
          isTrue,
          reason: '${closure.errorCode} ${closure.errorDetail}',
        );
        expect(closure.excludedUnusedAssetCount, 1);
        expect(closure.excludedUnusedAssetBytes, 150 + 160);
        expect(jsonEncode(closureJson), beforeJson);
        expect(fUnused.existsSync(), isTrue);
        expect(fUnusedProxy.existsSync(), isTrue);
        final closureOutDir = '${tempDir.path}/t2_closure_out';
        final closureOut = await port.unpack(
          archivePath: closureZip,
          destinationDirectory: closureOutDir,
          cancelSignal: WorkbenchArchiveCancelSignal(),
          onProgress: (_) {},
        );
        expect(closureOut.ok, isTrue);
        final ids = _unpackedMediaIds(closureOut.projectJson);
        expect(
          ids,
          containsAll(['m-video', 'm-audio', 'm-prefab', 'm-nested', 'm-ext']),
        );
        expect(ids, isNot(contains('m-unused')));
        final manifest = _readManifest(closureOutDir)!;
        expect(manifest['excludedUnusedAssetCount'], 1);
        expect(manifest['excludedUnusedAssetBytes'], 310);
        final archivedProject = File('$closureOutDir/project.json')
            .readAsStringSync();
        expect(archivedProject, isNot(contains(tempDir.path)));
        expect(
          Directory(closureOutDir)
              .listSync(recursive: true)
              .whereType<File>()
              .where((f) => f.path.contains('/proxies/'))
              .length,
          0,
        );

        // Missing clips list: exclude nothing.
        final noClips = Map<String, dynamic>.of(p.json)..remove('clips');
        final noClipsOut = await optionPort.packWithUnusedAssetOption(
          projectJson: noClips,
          destinationPath: '${tempDir.path}/t2_noclips.zip',
          mode: WorkbenchArchiveUiMode.originals,
          cancelSignal: WorkbenchArchiveCancelSignal(),
          onProgress: (_) {},
          includeUnusedAssets: false,
        );
        expect(noClipsOut.ok, isTrue);
        expect(noClipsOut.excludedUnusedAssetCount, 0);
        final noClipsUnpacked = await port.unpack(
          archivePath: '${tempDir.path}/t2_noclips.zip',
          destinationDirectory: '${tempDir.path}/t2_noclips_out',
          cancelSignal: WorkbenchArchiveCancelSignal(),
          onProgress: (_) {},
        );
        expect(
          _unpackedMediaIds(noClipsUnpacked.projectJson),
          containsAll(['m-used', 'm-unused']),
        );

        // Used asset missing -> ARCHIVE_MISSING_SOURCE.
        p.files['used']!.deleteSync();
        final missing = await optionPort.packWithUnusedAssetOption(
          projectJson: p.json,
          destinationPath: '${tempDir.path}/t2_missing.zip',
          mode: WorkbenchArchiveUiMode.originals,
          cancelSignal: WorkbenchArchiveCancelSignal(),
          onProgress: (_) {},
          includeUnusedAssets: false,
        );
        expect(missing.ok, isFalse);
        expect(missing.errorCode, 'ARCHIVE_MISSING_SOURCE');
        expect(File('${tempDir.path}/t2_missing.zip').existsSync(), isFalse);
      });

      // UI: real native port mounted in StreamingArchivePanel.
      final ui = buildProject('t2_ui');
      final session = DesktopWorkbenchSession()
        ..bindDraft(draftId: 'd-host-t2');
      addTearDown(session.dispose);
      session.projectRoot = ui.root.path;
      session.putMedia(
        MediaBinEntry(
          source: MediaCacheSource(
            assetId: 'm-used',
            sourceHash: _sha(ui.files['used']!.readAsBytesSync()),
            uri: ui.files['used']!.path,
            durationUs: 1000000,
          ),
          name: 'used.mp4',
          type: MediaBinType.video,
        ),
      );
      session.putMedia(
        MediaBinEntry(
          source: MediaCacheSource(
            assetId: 'm-unused',
            sourceHash: _sha(ui.files['unused']!.readAsBytesSync()),
            uri: ui.files['unused']!.path,
            durationUs: 1000000,
          ),
          name: 'unused.mp4',
          type: MediaBinType.video,
        ),
      );
      session.insertClip(assetId: 'm-used', durationUs: 500000);
      final uiZip = '${tempDir.path}/t2_ui.zip';
      await tester.pumpWidget(
        _host(
          StreamingArchivePanel(
            session: session,
            port: NativeWorkbenchArchivePort(defaultProjectRoot: ui.root.path),
            defaultArchivePath: uiZip,
          ),
        ),
      );
      await tester.tap(find.byKey(StreamingArchivePanel.toggleKey));
      await tester.pumpAndSettle();
      expect(
        find.byKey(StreamingArchivePanel.onlyUsedUnsupportedKey),
        findsNothing,
      );
      await tester.tap(find.byKey(StreamingArchivePanel.onlyUsedAssetsKey));
      await tester.pumpAndSettle();
      await tester.runAsync(() => tester.tap(find.byKey(StreamingArchivePanel.packButtonKey)));
      await _settleIo(tester);
      expect(
        find.byKey(StreamingArchivePanel.excludedUnusedKey),
        findsOneWidget,
      );
      expect(find.textContaining('已排除未使用素材 1 个'), findsOneWidget);
      expect(File(uiZip).existsSync(), isTrue);
      final uiOut = await tester.runAsync(
        () =>
            NativeWorkbenchArchivePort(defaultProjectRoot: ui.root.path).unpack(
              archivePath: uiZip,
              destinationDirectory: '${tempDir.path}/t2_ui_out',
              cancelSignal: WorkbenchArchiveCancelSignal(),
              onProgress: (_) {},
            ),
      );
      expect(uiOut!.ok, isTrue);
      expect(_unpackedMediaIds(uiOut.projectJson), contains('m-used'));
      expect(_unpackedMediaIds(uiOut.projectJson), isNot(contains('m-unused')));
      expect(find.byType(Dialog), findsNothing);
    },
  );

  test(
    'T3: cancellation, tampered archive and destination-in-use guards',
    () async {
      final p = buildProject('t3');
      final port = NativeWorkbenchArchivePort(
        defaultProjectRoot: p.root.path,
        activeProjectRootProvider: () => p.root.path,
      );
      final optionPort = port as WorkbenchArchiveUnusedAssetOptionPort;

      final preZip = '${tempDir.path}/t3_pre.zip';
      final pre = await optionPort.packWithUnusedAssetOption(
        projectJson: p.json,
        destinationPath: preZip,
        mode: WorkbenchArchiveUiMode.originals,
        cancelSignal: WorkbenchArchiveCancelSignal()..cancel(),
        onProgress: (_) {},
        includeUnusedAssets: false,
      );
      expect(pre.ok, isFalse);
      expect(pre.errorCode, 'ARCHIVE_CANCELLED');
      expect(File(preZip).existsSync(), isFalse);

      final midSignal = WorkbenchArchiveCancelSignal();
      final midZip = '${tempDir.path}/t3_mid.zip';
      final mid = await optionPort.packWithUnusedAssetOption(
        projectJson: p.json,
        destinationPath: midZip,
        mode: WorkbenchArchiveUiMode.originals,
        cancelSignal: midSignal,
        onProgress: (_) => midSignal.cancel(),
        includeUnusedAssets: false,
      );
      expect(mid.ok, isFalse);
      expect(mid.errorCode, 'ARCHIVE_CANCELLED');
      expect(File(midZip).existsSync(), isFalse);

      final okZip = '${tempDir.path}/t3_ok.zip';
      final ok = await port.pack(
        projectJson: p.json,
        destinationPath: okZip,
        mode: WorkbenchArchiveUiMode.originals,
        cancelSignal: WorkbenchArchiveCancelSignal(),
        onProgress: (_) {},
      );
      expect(ok.ok, isTrue);
      final bytes = File(okZip).readAsBytesSync();
      final tampered = Uint8List.fromList(bytes);
      tampered[tampered.length ~/ 2] ^= 0xff;
      final tamperedPath = '${tempDir.path}/t3_tampered.zip';
      File(tamperedPath).writeAsBytesSync(tampered);
      final tamperedOut = await port.unpack(
        archivePath: tamperedPath,
        destinationDirectory: '${tempDir.path}/t3_tampered_out',
        cancelSignal: WorkbenchArchiveCancelSignal(),
        onProgress: (_) {},
      );
      expect(tamperedOut.ok, isFalse);

      final inUse = await port.unpack(
        archivePath: okZip,
        destinationDirectory: '${p.root.path}/nested_unpack',
        cancelSignal: WorkbenchArchiveCancelSignal(),
        onProgress: (_) {},
      );
      expect(inUse.ok, isFalse);
      expect(inUse.errorCode, 'ARCHIVE_DESTINATION_IN_USE');
    },
  );

  test(
    'T4: native recursive scan is read-only, sorted, link-safe and fail-closed',
    () async {
      final scanRoot = Directory('${tempDir.path}/scan')..createSync();
      final outside = Directory('${tempDir.path}/outside')..createSync();
      final rootBytes = _bytes(1000, 21);
      _write('${scanRoot.path}/root.mp4', rootBytes);
      _write('${scanRoot.path}/a/b/deep.mp4', _bytes(2000, 22));
      _write('${scanRoot.path}/中文目录/中文.mp4', _bytes(3000, 23));
      _write('${outside.path}/secret.mp4', _bytes(10, 24));
      Link('${scanRoot.path}/link_file.mp4')
          .createSync('${outside.path}/secret.mp4');
      Link('${scanRoot.path}/link_dir').createSync(scanRoot.path);
      Link('${scanRoot.path}/dangling.mp4')
          .createSync('${outside.path}/nope.mp4');

      final hashed = await scanLocalDirectoryRecursively(
        scanRoot.path,
        computeSha256: true,
      );
      expect(hashed.map((e) => e.path).toList(), <String>[
        '${scanRoot.path}/a/b/deep.mp4',
        '${scanRoot.path}/root.mp4',
        '${scanRoot.path}/中文目录/中文.mp4',
      ]);
      final rootEntry = hashed.firstWhere((e) => e.path.endsWith('/root.mp4'));
      expect(rootEntry.sha256, 'sha256:${_sha(rootBytes)}');
      expect(rootEntry.bytes, rootBytes.length);
      expect(() => hashed.add(hashed.first), throwsUnsupportedError);

      final unhashed = await scanLocalDirectoryRecursively(
        '  ${scanRoot.path}  ',
        computeSha256: false,
      );
      expect(unhashed.length, 3);
      expect(unhashed.every((e) => e.sha256 == null), isTrue);

      Future<String?> codeOf(Future<Object?> Function() f) async {
        try {
          await f();
          return null;
        } on WorkbenchRelinkException catch (e) {
          return e.code;
        }
      }

      expect(
        await codeOf(
          () => scanLocalDirectoryRecursively('   ', computeSha256: true),
        ),
        'RELINK_SCAN_INVALID_DIRECTORY',
      );
      expect(
        await codeOf(
          () => scanLocalDirectoryRecursively(
            '${tempDir.path}/missing',
            computeSha256: true,
          ),
        ),
        'RELINK_SCAN_NOT_FOUND',
      );
      expect(
        await codeOf(
          () => scanLocalDirectoryRecursively('/', computeSha256: false),
        ),
        'RELINK_SCAN_INVALID_DIRECTORY',
      );
      expect(
        await codeOf(
          () => scanLocalDirectoryRecursivelyCancellable(
            scanRoot.path,
            computeSha256: true,
            isCancelled: () => true,
          ),
        ),
        'RELINK_SCAN_CANCELLED',
      );

      var deep = '${scanRoot.path}/deep';
      for (var i = 0; i < 66; i++) {
        deep = '$deep/d';
      }
      Directory(deep).createSync(recursive: true);
      _write('$deep/too_deep.mp4', const [1]);
      expect(
        await codeOf(
          () => scanLocalDirectoryRecursively(
            scanRoot.path,
            computeSha256: false,
          ),
        ),
        'RELINK_SCAN_LIMIT',
      );

      final flat = await listLocalDirectoryFiles(scanRoot.path);
      expect(flat, <String>['${scanRoot.path}/root.mp4']);
    },
  );

  group('T5/T6 widget flows', () {
    late Directory relinkDir;
    late Uint8List bytesA;
    late Uint8List bytesB;

    setUp(() {
      relinkDir = Directory('${tempDir.path}/relink')..createSync();
      bytesA = _bytes(512, 31);
      bytesB = _bytes(512, 32);
      _write('${relinkDir.path}/sub_a/clip1.mp4', bytesA);
      _write('${relinkDir.path}/sub_b/clip2.mp4', bytesB);
    });

    Future<List<RelinkScanEntry>> realScan(
      String dir, {
      required bool computeSha256,
    }) => scanLocalDirectoryRecursively(dir, computeSha256: computeSha256);

    Future<List<RelinkScanEntry>> realCancellableScan(
      String dir, {
      required bool computeSha256,
      required bool Function() isCancelled,
    }) => scanLocalDirectoryRecursivelyCancellable(
      dir,
      computeSha256: computeSha256,
      isCancelled: isCancelled,
    );

    Future<void> openRecursiveAndSearch(
      WidgetTester tester,
      String directory,
    ) async {
      await tester.tap(
        find.byKey(OfflineMediaRelinkPanel.recursiveRelinkButtonKey),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(OfflineMediaRelinkPanel.pathFieldKey),
        directory,
      );
      await tester.runAsync(() => tester.tap(find.byKey(OfflineMediaRelinkPanel.confirmButtonKey)));
      await _settleIo(tester);
    }

    testWidgets(
      'T5: scoped recursive relink picks directory, previews, unchecks, commits in one undo step',
      (tester) async {
        final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t5');
        addTearDown(session.dispose);
        session.putMedia(
          _offlineEntry(id: 'm1', name: 'clip1.mp4', hash: _sha(bytesA)),
        );
        session.putMedia(
          _offlineEntry(id: 'm2', name: 'clip2.mp4', hash: _sha(bytesB)),
        );

        String? pickResult;
        await tester.pumpWidget(
          _host(
            WorkbenchRelinkHostScope(
              scanner: realScan,
              cancellableScanner: realCancellableScan,
              pickDirectory: () async => pickResult,
              child: OfflineMediaRelinkPanel(
                session: session,
                probe: _probeByContent,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final btn = tester.widget<TextButton>(
          find.byKey(OfflineMediaRelinkPanel.recursiveRelinkButtonKey),
        );
        expect(btn.onPressed, isNotNull);
        await tester.tap(
          find.byKey(OfflineMediaRelinkPanel.recursiveRelinkButtonKey),
        );
        await tester.pumpAndSettle();

        final pickKey = find.byKey(
          const Key('offline-recursive-pick-directory'),
        );
        expect(pickKey, findsOneWidget);
        final pickSize = tester.getSize(pickKey);
        expect(pickSize.height, greaterThanOrEqualTo(48));
        expect(pickSize.width, greaterThanOrEqualTo(48));

        // Closing the picker keeps the input unchanged.
        await tester.enterText(
          find.byKey(OfflineMediaRelinkPanel.pathFieldKey),
          '/typed/path',
        );
        pickResult = null;
        await tester.tap(pickKey);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<TextField>(
                find.byKey(OfflineMediaRelinkPanel.pathFieldKey),
              )
              .controller!
              .text,
          '/typed/path',
        );

        pickResult = relinkDir.path;
        await tester.tap(pickKey);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<TextField>(
                find.byKey(OfflineMediaRelinkPanel.pathFieldKey),
              )
              .controller!
              .text,
          relinkDir.path,
        );

        await tester.runAsync(() => tester.tap(find.byKey(OfflineMediaRelinkPanel.confirmButtonKey)));
        await _settleIo(tester);
        expect(
          find.byKey(OfflineMediaRelinkPanel.recursivePreviewKey),
          findsOneWidget,
        );
        expect(
          find.byKey(OfflineMediaRelinkPanel.recursiveMatchKeyFor('m1')),
          findsOneWidget,
        );
        expect(
          find.byKey(OfflineMediaRelinkPanel.recursiveMatchKeyFor('m2')),
          findsOneWidget,
        );
        expect(session.media.where((e) => e.offline).length, 2);
        final undoBefore = session.undoDepth;

        await tester.tap(
          find.byKey(OfflineMediaRelinkPanel.recursiveIncludeKeyFor('m2')),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(
          () => tester.tap(
            find.byKey(OfflineMediaRelinkPanel.recursiveApplyButtonKey),
          ),
        );
        await _settleIo(tester);

        expect(session.media.firstWhere((e) => e.id == 'm1').offline, isFalse);
        expect(session.media.firstWhere((e) => e.id == 'm2').offline, isTrue);
        expect(session.undoDepth, undoBefore + 1);
        session.undo();
        expect(session.media.firstWhere((e) => e.id == 'm1').offline, isTrue);
        session.redo();
        expect(session.media.firstWhere((e) => e.id == 'm1').offline, isFalse);
        expect(session.media.firstWhere((e) => e.id == 'm2').offline, isTrue);
        expect(find.byType(Dialog), findsNothing);
      },
    );

    testWidgets(
      'T5b: same-name different content stays offline; same-name conflict blocks confirm; explicit scanner wins',
      (tester) async {
        final wrongDir = Directory('${tempDir.path}/wrong')..createSync();
        _write('${wrongDir.path}/x/clip1.mp4', _bytes(512, 99));
        final s1 = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t5b-1');
        addTearDown(s1.dispose);
        s1.putMedia(
          _offlineEntry(id: 'm1', name: 'clip1.mp4', hash: _sha(bytesA)),
        );
        await tester.pumpWidget(
          _host(
            WorkbenchRelinkHostScope(
              scanner: realScan,
              cancellableScanner: realCancellableScan,
              child: OfflineMediaRelinkPanel(
                session: s1,
                probe: _probeByContent,
              ),
            ),
          ),
        );
        await openRecursiveAndSearch(tester, wrongDir.path);
        expect(
          find.byKey(OfflineMediaRelinkPanel.recursiveUnmatchedKeyFor('m1')),
          findsOneWidget,
        );
        expect(s1.media.single.offline, isTrue);

        final s2 = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t5b-2');
        addTearDown(s2.dispose);
        s2.putMedia(
          _offlineEntry(id: 'd1', name: 'clip1.mp4', hash: _sha(bytesA)),
        );
        s2.putMedia(
          _offlineEntry(id: 'd2', name: 'clip1.mp4', hash: _sha(bytesA)),
        );
        await tester.pumpWidget(
          _host(
            WorkbenchRelinkHostScope(
              scanner: realScan,
              cancellableScanner: realCancellableScan,
              child: OfflineMediaRelinkPanel(
                session: s2,
                probe: _probeByContent,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await openRecursiveAndSearch(tester, relinkDir.path);
        expect(
          find.byKey(OfflineMediaRelinkPanel.recursiveMatchKeyFor('d1')),
          findsOneWidget,
        );
        expect(
          find.byKey(OfflineMediaRelinkPanel.recursiveMatchKeyFor('d2')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(OfflineMediaRelinkPanel.recursiveIncludeKeyFor('d2')),
        );
        await tester.pumpAndSettle();
        final s2UndoBefore = s2.undoDepth;
        await tester.runAsync(
          () => tester.tap(
            find.byKey(OfflineMediaRelinkPanel.recursiveApplyButtonKey),
          ),
        );
        await _settleIo(tester);
        expect(s2.media.every((e) => e.offline), isTrue);
        expect(s2.undoDepth, s2UndoBefore);
        expect(find.textContaining('重连冲突'), findsOneWidget);

        var explicitCalls = 0;
        var scopeCalls = 0;
        final s3 = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t5b-3');
        addTearDown(s3.dispose);
        s3.putMedia(
          _offlineEntry(id: 'm1', name: 'clip1.mp4', hash: _sha(bytesA)),
        );
        await tester.pumpWidget(
          _host(
            WorkbenchRelinkHostScope(
              scanner: (dir, {required bool computeSha256}) async {
                scopeCalls++;
                return const <RelinkScanEntry>[];
              },
              cancellableScanner:
                  (
                    dir, {
                    required bool computeSha256,
                    required bool Function() isCancelled,
                  }) async {
                    scopeCalls++;
                    return const <RelinkScanEntry>[];
                  },
              pickDirectory: () async => null,
              child: OfflineMediaRelinkPanel(
                session: s3,
                probe: _probeByContent,
                recursiveDirectoryScanner:
                    (dir, {required bool computeSha256}) async {
                      explicitCalls++;
                      return [
                        RelinkScanEntry(
                          path: '$dir/sub_a/clip1.mp4',
                          sha256: 'sha256:${_sha(bytesA)}',
                        ),
                      ];
                    },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(OfflineMediaRelinkPanel.recursiveRelinkButtonKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('offline-recursive-pick-directory')),
          findsNothing,
        );
        await tester.enterText(
          find.byKey(OfflineMediaRelinkPanel.pathFieldKey),
          relinkDir.path,
        );
        await tester.runAsync(() => tester.tap(find.byKey(OfflineMediaRelinkPanel.confirmButtonKey)));
        await _settleIo(tester);
        expect(explicitCalls, 1);
        expect(scopeCalls, 0);
        expect(
          find.byKey(OfflineMediaRelinkPanel.recursiveMatchKeyFor('m1')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T5c: cancelling a running scan and switching drafts discard results',
      (tester) async {
        final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t5c');
        addTearDown(session.dispose);
        session.putMedia(
          _offlineEntry(id: 'm1', name: 'clip1.mp4', hash: _sha(bytesA)),
        );
        Completer<void>? gate;
        var sawCancel = false;
        Future<List<RelinkScanEntry>> gated(
          String dir, {
          required bool computeSha256,
          required bool Function() isCancelled,
        }) async {
          final g = gate = Completer<void>();
          while (!g.isCompleted) {
            if (isCancelled()) {
              sawCancel = true;
              throw const WorkbenchRelinkException(
                'RELINK_SCAN_CANCELLED',
                '已取消递归搜索，工程未修改',
              );
            }
            await Future<void>.delayed(const Duration(milliseconds: 5));
          }
          return [
            RelinkScanEntry(
              path: '$dir/sub_a/clip1.mp4',
              sha256: 'sha256:${_sha(bytesA)}',
            ),
          ];
        }

        Widget scoped() => _host(
          WorkbenchRelinkHostScope(
            scanner: realScan,
            cancellableScanner: gated,
            child: OfflineMediaRelinkPanel(
              session: session,
              probe: _probeByContent,
            ),
          ),
        );

        Future<void> startScan() async {
          if (find
              .byKey(OfflineMediaRelinkPanel.pathFieldKey)
              .evaluate()
              .isEmpty) {
            await tester.tap(
              find.byKey(OfflineMediaRelinkPanel.recursiveRelinkButtonKey),
            );
            await tester.pumpAndSettle();
          }
          await tester.enterText(
            find.byKey(OfflineMediaRelinkPanel.pathFieldKey),
            relinkDir.path,
          );
          await tester.tap(
            find.byKey(OfflineMediaRelinkPanel.confirmButtonKey),
          );
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 40)),
          );
          await tester.pump();
        }

        await tester.pumpWidget(scoped());
        await startScan();
        expect(gate, isNotNull);

        final cancelBtn = tester.widget<TextButton>(
          find.byKey(OfflineMediaRelinkPanel.cancelButtonKey),
        );
        expect(cancelBtn.onPressed, isNotNull);
        await tester.tap(find.byKey(OfflineMediaRelinkPanel.cancelButtonKey));
        await _settleIo(tester);
        expect(sawCancel, isTrue);
        expect(
          find.byKey(OfflineMediaRelinkPanel.recursivePreviewKey),
          findsNothing,
        );
        expect(find.textContaining('已取消递归搜索'), findsOneWidget);
        expect(session.media.single.offline, isTrue);

        // Draft switch while scanning.
        sawCancel = false;
        gate = null;
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(scoped());
        await tester.pumpAndSettle();
        await startScan();
        expect(gate, isNotNull);
        session.bindDraft(draftId: 'd-t5c-other');
        await _settleIo(tester);
        expect(sawCancel, isTrue);
        expect(
          find.byKey(OfflineMediaRelinkPanel.recursivePreviewKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'T6: locate in timeline, host wiring, unsupported notice and redlines',
      (tester) async {
        final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t6');
        addTearDown(session.dispose);
        session.putMedia(
          _offlineEntry(id: 'm-loc', name: 'clip1.mp4', hash: _sha(bytesA)),
        );
        session.putMedia(
          _offlineEntry(id: 'm-unused', name: 'clip2.mp4', hash: _sha(bytesB)),
        );
        session.scrubTo(1500000);
        session.insertClip(assetId: 'm-loc', durationUs: 400000);
        final clip = session.clips.firstWhere((c) => c.assetId == 'm-loc');
        session.scrubTo(0);

        for (final width in [320.0, 1440.0]) {
          await tester.pumpWidget(
            _host(
              WorkbenchRelinkHostScope(
                scanner: realScan,
                cancellableScanner: realCancellableScan,
                child: OfflineMediaRelinkPanel(
                  session: session,
                  probe: _probeByContent,
                ),
              ),
              width: width,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final locate = find.byKey(
            OfflineMediaRelinkPanel.locateButtonKeyFor('m-loc'),
          );
          expect(locate, findsOneWidget);
          final size = tester.getSize(locate);
          expect(size.height, greaterThanOrEqualTo(48));
          expect(size.width, greaterThanOrEqualTo(48));
        }

        await tester.tap(
          find.byKey(OfflineMediaRelinkPanel.locateButtonKeyFor('m-loc')),
        );
        await tester.pumpAndSettle();
        expect(
          session.clips.firstWhere((c) => c.id == clip.id).selected,
          isTrue,
        );
        expect(session.playheadUs, clip.startUs);
        expect(find.textContaining('已定位到时间线片段'), findsOneWidget);

        await tester.tap(
          find.byKey(OfflineMediaRelinkPanel.locateButtonKeyFor('m-unused')),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('该素材未在当前时间线中使用'), findsOneWidget);

        await tester.pumpWidget(
          _host(
            OfflineMediaRelinkPanel(session: session, probe: _probeByContent),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<TextButton>(
                find.byKey(OfflineMediaRelinkPanel.recursiveRelinkButtonKey),
              )
              .onPressed,
          isNull,
        );
        expect(
          find.byKey(const Key('offline-recursive-relink-unsupported')),
          findsOneWidget,
        );
        expect(
          find.textContaining('当前平台不支持按文件夹递归搜索，可使用单个重新链接'),
          findsOneWidget,
        );
        expect(
          find.byKey(OfflineMediaRelinkPanel.locateButtonKeyFor('m-loc')),
          findsNothing,
        );

        final mainSource = File('lib/main.dart').readAsStringSync();
        expect(mainSource, contains('WorkbenchRelinkHostScope('));
        expect(
          mainSource,
          contains('listDirectoryFiles: listLocalDirectoryFiles'),
        );
        expect(
          mainSource,
          contains('archivePort: NativeWorkbenchArchivePort('),
        );
        expect(
          File('../../packages/studio_editor_ui/lib/media_bin_panel.dart')
              .readAsStringSync(),
          contains('OfflineMediaRelinkPanel('),
        );
        expect(
          File(
            '../../packages/studio_editor_ui/lib/cross_device_project_handoff_panel.dart',
          ).readAsStringSync(),
          contains('OfflineMediaRelinkPanel('),
        );
        final panelSource = File(
          '../../packages/studio_editor_ui/lib/offline_media_relink_panel.dart',
        ).readAsStringSync();
        for (final forbidden in const [
          "import 'dart:io'",
          "import 'dart:ffi'",
          "import 'dart:isolate'",
          "import 'dart:html'",
          'package:flutter/material.dart',
          'showDialog(',
          'AlertDialog',
          'Color(0x',
          'DateTime.now',
          'Timer.',
          '剪映式',
        ]) {
          expect(panelSource, isNot(contains(forbidden)), reason: forbidden);
        }
      },
    );
  });
}
