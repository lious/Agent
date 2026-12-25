import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_demo/native_workbench_archive_port.dart';
import 'package:studio_editor_ui/streaming_archive_panel.dart';

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('studio_x4_archive_port_');
  });

  tearDown(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  Map<String, dynamic> buildFixtureProject(Directory projectRoot) {
    final origDir = Directory('${projectRoot.path}/originals')
      ..createSync(recursive: true);
    final proxyDir = Directory('${projectRoot.path}/proxies')
      ..createSync(recursive: true);
    final capDir = Directory('${projectRoot.path}/captions')
      ..createSync(recursive: true);

    final sharedBytes = Uint8List.fromList(
      List<int>.generate(64 * 1024, (i) => (i * 17 + 3) & 0xff),
    );
    final mediaA = File('${origDir.path}/clip_a.mp4')
      ..writeAsBytesSync(sharedBytes);
    final mediaB = File('${origDir.path}/clip_b_dup.mp4')
      ..writeAsBytesSync(sharedBytes);
    final proxyA = File('${proxyDir.path}/clip_a_proxy.mkv')
      ..writeAsBytesSync(List<int>.generate(8 * 1024, (i) => i & 0xff));
    final srt = File('${capDir.path}/main.srt')
      ..writeAsStringSync('1\n00:00:00,000 --> 00:00:01,000\nHello X4\n');

    return <String, dynamic>{
      'projectRoot': projectRoot.path,
      'media': [
        {
          'id': 'm-1',
          'name': 'clip_a.mp4',
          'type': 'video',
          'source': {
            'assetId': 'm-1',
            'sourceHash': 'a' * 64,
            'uri': mediaA.path,
            'durationUs': 1000000,
          },
          'proxies': [
            {
              'mode': 'half',
              'uri': proxyA.path,
              'width': 960,
              'height': 540,
            },
          ],
        },
        {
          'id': 'm-2',
          'name': 'clip_b_dup.mp4',
          'type': 'video',
          'source': {
            'assetId': 'm-2',
            'sourceHash': 'b' * 64,
            'uri': mediaB.path,
            'durationUs': 1000000,
          },
          'proxies': const [],
        },
      ],
      'captionSidecars': [
        {
          'id': 'cap-1',
          'uri': srt.path,
          'format': 'srt',
          'hash': 'cap_hash_x4',
        },
      ],
      'clips': [
        {
          'id': 'c-1',
          'trackId': 'V1',
          'assetId': 'm-1',
          'label': 'clip_a.mp4',
          'startUs': 0,
          'durationUs': 1000000,
        },
      ],
    };
  }

  test(
    'T1: listLocalDirectoryFiles returns sorted regular files and handles missing dirs safely',
    () async {
      final dir = Directory('${tempDir.path}/relink_dir')..createSync();
      File('${dir.path}/z_clip.mp4').writeAsBytesSync(const [1, 2, 3]);
      File('${dir.path}/a_clip.mp4').writeAsBytesSync(const [4, 5, 6]);
      Directory('${dir.path}/nested_subdir').createSync();
      File('${dir.path}/nested_subdir/ignored.mp4')
          .writeAsBytesSync(const [7, 8]);

      final files = await listLocalDirectoryFiles(dir.path);
      expect(files, <String>[
        '${dir.path}/a_clip.mp4',
        '${dir.path}/z_clip.mp4',
      ]);

      final missing = await listLocalDirectoryFiles('${tempDir.path}/no_such');
      expect(missing, isEmpty);
    },
  );

  test(
    'T2: NativeWorkbenchArchivePort packs and unpacks originals, proxies, and linked modes with progress and dedup',
    () async {
      final projectRoot = Directory('${tempDir.path}/proj_t2')..createSync();
      final projectJson = buildFixtureProject(projectRoot);
      final port = NativeWorkbenchArchivePort(
        defaultProjectRoot: '${tempDir.path}/fallback_root',
      );

      for (final mode in WorkbenchArchiveUiMode.values) {
        final zipPath = '${tempDir.path}/bundle_${mode.name}.zip';
        final unpackDir = '${tempDir.path}/unpacked_${mode.name}';
        final packProgress = <WorkbenchArchiveUiProgress>[];
        final unpackProgress = <WorkbenchArchiveUiProgress>[];

        final packOutcome = await port.pack(
          projectJson: projectJson,
          destinationPath: zipPath,
          mode: mode,
          cancelSignal: WorkbenchArchiveCancelSignal(),
          onProgress: packProgress.add,
        );

        expect(packOutcome.ok, isTrue, reason: 'mode=${mode.name} failed: ${packOutcome.errorCode} ${packOutcome.errorDetail}');
        expect(packOutcome.outputPath, zipPath);
        expect(File(zipPath).existsSync(), isTrue);
        expect(packProgress, isNotEmpty);
        if (mode == WorkbenchArchiveUiMode.originals) {
          expect(packOutcome.deduplicatedCount, greaterThanOrEqualTo(1));
        }

        final unpackOutcome = await port.unpack(
          archivePath: zipPath,
          destinationDirectory: unpackDir,
          cancelSignal: WorkbenchArchiveCancelSignal(),
          onProgress: unpackProgress.add,
        );

        expect(unpackOutcome.ok, isTrue, reason: 'unpack mode=${mode.name} failed: ${unpackOutcome.errorCode}');
        expect(unpackOutcome.outputPath, unpackDir);
        expect(unpackOutcome.projectJson, isNotNull);
        expect(unpackOutcome.projectJson!['clips'], isA<List<dynamic>>());
        expect(unpackProgress, isNotEmpty);
      }
    },
  );

  test(
    'T3: NativeWorkbenchArchivePort fails closed on tampered archive checksum and missing source',
    () async {
      final projectRoot = Directory('${tempDir.path}/proj_t3')..createSync();
      final projectJson = buildFixtureProject(projectRoot);
      final port = NativeWorkbenchArchivePort(
        defaultProjectRoot: projectRoot.path,
      );

      final zipPath = '${tempDir.path}/valid.zip';
      final packOutcome = await port.pack(
        projectJson: projectJson,
        destinationPath: zipPath,
        mode: WorkbenchArchiveUiMode.originals,
        cancelSignal: WorkbenchArchiveCancelSignal(),
        onProgress: (_) {},
      );
      expect(packOutcome.ok, isTrue);

      // Tamper bytes inside the zip payload.
      final bytes = File(zipPath).readAsBytesSync();
      final tampered = Uint8List.fromList(bytes);
      final flipIdx = tampered.length ~/ 2;
      tampered[flipIdx] = tampered[flipIdx] ^ 0xff;
      final tamperedPath = '${tempDir.path}/tampered.zip';
      File(tamperedPath).writeAsBytesSync(tampered);

      final unpackDir = '${tempDir.path}/tampered_out';
      final unpackOutcome = await port.unpack(
        archivePath: tamperedPath,
        destinationDirectory: unpackDir,
        cancelSignal: WorkbenchArchiveCancelSignal(),
        onProgress: (_) {},
      );
      expect(unpackOutcome.ok, isFalse);
      expect(
        unpackOutcome.errorCode,
        anyOf('ARCHIVE_CHECKSUM_MISMATCH', 'ARCHIVE_DAMAGED'),
      );
      expect(Directory(unpackDir).existsSync(), isFalse);

      // Missing required original source -> ARCHIVE_MISSING_SOURCE.
      final missingJson = <String, dynamic>{
        'projectRoot': projectRoot.path,
        'media': [
          {
            'id': 'm-missing',
            'name': 'gone.mp4',
            'type': 'video',
            'source': {
              'assetId': 'm-missing',
              'sourceHash': 'c' * 64,
              'uri': '${projectRoot.path}/originals/does_not_exist.mp4',
              'durationUs': 1000000,
            },
            'proxies': const [],
          },
        ],
      };
      final missingZip = '${tempDir.path}/missing.zip';
      final missingOutcome = await port.pack(
        projectJson: missingJson,
        destinationPath: missingZip,
        mode: WorkbenchArchiveUiMode.originals,
        cancelSignal: WorkbenchArchiveCancelSignal(),
        onProgress: (_) {},
      );
      expect(missingOutcome.ok, isFalse);
      expect(missingOutcome.errorCode, 'ARCHIVE_MISSING_SOURCE');
      expect(File(missingZip).existsSync(), isFalse);
    },
  );

  test(
    'T4: NativeWorkbenchArchivePort respects cooperative cancellation without partial output',
    () async {
      final projectRoot = Directory('${tempDir.path}/proj_t4')..createSync();
      final projectJson = buildFixtureProject(projectRoot);
      final port = NativeWorkbenchArchivePort(
        defaultProjectRoot: projectRoot.path,
      );

      final cancelSignal = WorkbenchArchiveCancelSignal()..cancel();
      final zipPath = '${tempDir.path}/cancelled.zip';
      final outcome = await port.pack(
        projectJson: projectJson,
        destinationPath: zipPath,
        mode: WorkbenchArchiveUiMode.originals,
        cancelSignal: cancelSignal,
        onProgress: (_) {},
      );

      expect(outcome.ok, isFalse);
      expect(outcome.errorCode, 'ARCHIVE_CANCELLED');
      expect(File(zipPath).existsSync(), isFalse);
    },
  );

  test(
    'T5: Static wiring and redline guard for apps/studio_demo/lib/main.dart and adapter',
    () {
      final mainSource = File('lib/main.dart').readAsStringSync();
      final adapterSource =
          File('lib/native_workbench_archive_port.dart').readAsStringSync();

      expect(mainSource, contains('listDirectoryFiles: listLocalDirectoryFiles'));
      expect(mainSource, contains('archivePort: NativeWorkbenchArchivePort('));
      expect(mainSource, contains('defaultArchivePath:'));
      expect(mainSource, contains('defaultUnpackDirectory:'));

      for (final forbidden in [
        'showDialog(',
        'AlertDialog',
        'showModalBottomSheet',
        'syncLock',
      ]) {
        expect(adapterSource, isNot(contains(forbidden)));
      }
    },
  );
}
