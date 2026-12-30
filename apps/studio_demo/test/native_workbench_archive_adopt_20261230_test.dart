import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_demo/native_workbench_archive_port.dart';
import 'package:studio_editor_ui/streaming_archive_panel.dart';

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('studio_ga3_adopt_');
  });

  tearDown(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  Map<String, dynamic> buildPackFixture(Directory srcRoot, int seed) {
    final origDir = Directory('${srcRoot.path}/originals')
      ..createSync(recursive: true);
    final proxyDir = Directory('${srcRoot.path}/proxies')
      ..createSync(recursive: true);
    final capDir = Directory('${srcRoot.path}/captions')
      ..createSync(recursive: true);
    final fontDir = Directory('${srcRoot.path}/fonts')
      ..createSync(recursive: true);
    final assetDir = Directory('${srcRoot.path}/assets')
      ..createSync(recursive: true);

    final mediaBytes = Uint8List.fromList(
      List<int>.generate(4096, (i) => (i * 13 + seed) & 0xff),
    );
    final mediaFile = File('${origDir.path}/clip_$seed.mp4')
      ..writeAsBytesSync(mediaBytes);
    final proxyFile = File('${proxyDir.path}/clip_${seed}_proxy.mkv')
      ..writeAsBytesSync(List<int>.generate(1024, (i) => (i + seed) & 0xff));
    final srtFile = File('${capDir.path}/sub_$seed.srt')
      ..writeAsStringSync('1\n00:00:00,000 --> 00:00:02,000\nSeed $seed\n');
    File('${fontDir.path}/custom_$seed.ttf')
        .writeAsBytesSync(<int>[1, 2, 3, seed]);
    File('${assetDir.path}/logo_$seed.png')
        .writeAsBytesSync(<int>[9, 8, 7, seed]);

    return <String, dynamic>{
      'projectRoot': srcRoot.path,
      'media': [
        {
          'id': 'm-$seed',
          'name': 'clip_$seed.mp4',
          'type': 'video',
          'source': {
            'assetId': 'm-$seed',
            'sourceHash': seed.toString().padLeft(64, 'a'),
            'uri': mediaFile.path,
            'durationUs': 2000000,
          },
          'proxies': [
            {
              'mode': 'half',
              'uri': proxyFile.path,
              'width': 960,
              'height': 540,
            },
          ],
        },
      ],
      'captionSidecars': [
        {
          'id': 'cap-$seed',
          'uri': srtFile.path,
          'format': 'srt',
        },
      ],
      'clips': const <Map<String, dynamic>>[],
    };
  }

  group('Group A #3 P1-1 Native tests (R5)', () {
    test(
      'T1: brand-new draft root (non-existent parents) adopts & commits for restart recovery, and rollback cleans created dirs',
      () async {
        final srcProject = Directory('${tempDir.path}/src_a')..createSync();
        final projectJson = buildPackFixture(srcProject, 1);
        final archiveFile = File('${tempDir.path}/bundle_a.zip');
        final unpackedDir = Directory('${tempDir.path}/archives/unpacked');

        final port = NativeWorkbenchArchivePort(
          defaultProjectRoot: '${tempDir.path}/projects',
        );
        final packOut = await port.pack(
          projectJson: projectJson,
          destinationPath: archiveFile.path,
          mode: WorkbenchArchiveUiMode.originals,
          cancelSignal: WorkbenchArchiveCancelSignal(),
          onProgress: (_) {},
        );
        expect(packOut.ok, isTrue);

        final unpackOut = await port.unpack(
          archivePath: archiveFile.path,
          destinationDirectory: unpackedDir.path,
          cancelSignal: WorkbenchArchiveCancelSignal(),
          onProgress: (_) {},
        );
        expect(unpackOut.ok, isTrue);

        // Brand-new draft where BOTH 'projects_new' and 'draft_1' do not exist yet.
        final brandNewDraftRoot = '${tempDir.path}/projects_new/draft_1';
        expect(Directory('${tempDir.path}/projects_new').existsSync(), isFalse);

        final tx = await port.adoptUnpackedDirectory(
          unpackedDirectory: unpackedDir.path,
          targetProjectRoot: brandNewDraftRoot,
        );
        await tx.commit();

        // Simulate restart: all relative media & captions from projectJson exist under draft root.
        final unpackedMedia = (unpackOut.projectJson!['media'] as List<dynamic>).first as Map<String, dynamic>;
        final mediaRelUri = (unpackedMedia['source'] as Map<String, dynamic>)['uri'] as String;
        final unpackedCap = (unpackOut.projectJson!['captionSidecars'] as List<dynamic>).first as Map<String, dynamic>;
        final capRelUri = unpackedCap['uri'] as String;
        expect(File('$brandNewDraftRoot/$mediaRelUri').existsSync(), isTrue);
        expect(File('$brandNewDraftRoot/$capRelUri').existsSync(), isTrue);
        // Non-whitelisted archive metadata files are NOT copied into draft root.
        expect(File('$brandNewDraftRoot/manifest.json').existsSync(), isFalse);
        expect(File('$brandNewDraftRoot/project.json').existsSync(), isFalse);
        // No leftover stage/backup directories.
        final parentEntries = Directory('${tempDir.path}/projects_new')
            .listSync()
            .map((e) => e.path)
            .toList();
        expect(parentEntries.where((p) => p.contains('.adopt_')), isEmpty);

        // Brand-new draft rollback removes newly created draft dir AND newly created parent dir.
        final rollbackParent = Directory('${tempDir.path}/projects_rb');
        final rollbackRoot = '${rollbackParent.path}/draft_rb';
        expect(rollbackParent.existsSync(), isFalse);
        final txRb = await adoptNativeUnpackedArchiveDirectory(
          unpackedDirectory: unpackedDir.path,
          targetProjectRoot: rollbackRoot,
        );
        expect(Directory(rollbackRoot).existsSync(), isTrue);
        await txRb.rollback();
        expect(Directory(rollbackRoot).existsSync(), isFalse);
        expect(rollbackParent.existsSync(), isFalse);
      },
    );

    test(
      'T2: second unpack into shared default unpack dir does not destroy adopted draft A assets',
      () async {
        final srcA = Directory('${tempDir.path}/src_a')..createSync();
        final srcB = Directory('${tempDir.path}/src_b')..createSync();
        final zipA = File('${tempDir.path}/a.zip');
        final zipB = File('${tempDir.path}/b.zip');
        final sharedUnpack = Directory('${tempDir.path}/archives/unpacked');
        final draftARoot = '${tempDir.path}/projects/draft_a';

        final port = NativeWorkbenchArchivePort(
          defaultProjectRoot: '${tempDir.path}/projects',
          activeProjectRootProvider: () => draftARoot,
        );

        expect(
          (await port.pack(
            projectJson: buildPackFixture(srcA, 1),
            destinationPath: zipA.path,
            mode: WorkbenchArchiveUiMode.originals,
            cancelSignal: WorkbenchArchiveCancelSignal(),
            onProgress: (_) {},
          )).ok,
          isTrue,
        );
        expect(
          (await port.pack(
            projectJson: buildPackFixture(srcB, 2),
            destinationPath: zipB.path,
            mode: WorkbenchArchiveUiMode.originals,
            cancelSignal: WorkbenchArchiveCancelSignal(),
            onProgress: (_) {},
          )).ok,
          isTrue,
        );

        // Unpack A -> adopt into draft_a -> commit.
        final unpackA = await port.unpack(
          archivePath: zipA.path,
          destinationDirectory: sharedUnpack.path,
          cancelSignal: WorkbenchArchiveCancelSignal(),
          onProgress: (_) {},
        );
        expect(unpackA.ok, isTrue);
        final mediaARel = (((unpackA.projectJson!['media'] as List<dynamic>).first
            as Map<String, dynamic>)['source'] as Map<String, dynamic>)['uri'] as String;
        final capARel = ((unpackA.projectJson!['captionSidecars'] as List<dynamic>).first
            as Map<String, dynamic>)['uri'] as String;

        final txA = await adoptNativeUnpackedArchiveDirectory(
          unpackedDirectory: sharedUnpack.path,
          targetProjectRoot: draftARoot,
        );
        await txA.commit();
        final expectedBytesA = File('$draftARoot/$mediaARel').readAsBytesSync();

        // Now unpack B into the SAME shared unpack directory (triggers deleteSync on sharedUnpack).
        expect(
          (await port.unpack(
            archivePath: zipB.path,
            destinationDirectory: sharedUnpack.path,
            cancelSignal: WorkbenchArchiveCancelSignal(),
            onProgress: (_) {},
          )).ok,
          isTrue,
        );

        // Draft A assets MUST remain 100% intact!
        expect(File('$draftARoot/$mediaARel').existsSync(), isTrue);
        expect(
          File('$draftARoot/$mediaARel').readAsBytesSync(),
          expectedBytesA,
        );
        expect(File('$draftARoot/$capARel').existsSync(), isTrue);
      },
    );

    test(
      'T3: D7 render_queue.json isolation, byte-for-byte rollback, and whitelist ignoring recovery/',
      () async {
        final bundle = Directory('${tempDir.path}/bundle_dir')..createSync();
        Directory('${bundle.path}/originals').createSync();
        Directory('${bundle.path}/captions').createSync();
        Directory('${bundle.path}/fonts').createSync();
        Directory('${bundle.path}/assets').createSync();
        Directory('${bundle.path}/recovery').createSync();

        File('${bundle.path}/originals/shared.mp4').writeAsBytesSync(<int>[10, 20, 30]);
        File('${bundle.path}/captions/new.srt').writeAsStringSync('new srt');
        File('${bundle.path}/fonts/new.ttf').writeAsBytesSync(<int>[4, 5]);
        File('${bundle.path}/assets/new.png').writeAsBytesSync(<int>[6, 7]);
        File('${bundle.path}/manifest.json').writeAsStringSync('{}');
        File('${bundle.path}/checksums.json').writeAsStringSync('{}');
        File('${bundle.path}/project.json').writeAsStringSync('{}');
        File('${bundle.path}/recovery/autosave.json').writeAsStringSync('MALICIOUS_RECOVERY');

        // Case A: rollback restores old shared.mp4 & old render_queue.json byte-for-byte.
        final targetRb = Directory('${tempDir.path}/target_rb')..createSync();
        Directory('${targetRb.path}/originals').createSync();
        Directory('${targetRb.path}/recovery').createSync();
        final oldBytes = <int>[1, 2, 3, 4, 5];
        const oldQueue = '{"schema":1,"jobs":[{"id":"old-job"}]}';
        const currentRecovery = '{"autosave":"keep-me"}';
        File('${targetRb.path}/originals/shared.mp4').writeAsBytesSync(oldBytes);
        File('${targetRb.path}/render_queue.json').writeAsStringSync(oldQueue);
        File('${targetRb.path}/recovery/autosave.json').writeAsStringSync(currentRecovery);

        final txRb = await adoptNativeUnpackedArchiveDirectory(
          unpackedDirectory: bundle.path,
          targetProjectRoot: targetRb.path,
        );
        // While uncommitted, old render_queue.json is isolated and new file is in place.
        expect(File('${targetRb.path}/render_queue.json').existsSync(), isFalse);
        expect(File('${targetRb.path}/originals/shared.mp4').readAsBytesSync(), <int>[10, 20, 30]);

        await txRb.rollback();
        expect(File('${targetRb.path}/originals/shared.mp4').readAsBytesSync(), oldBytes);
        expect(File('${targetRb.path}/render_queue.json').readAsStringSync(), oldQueue);
        expect(File('${targetRb.path}/captions/new.srt').existsSync(), isFalse);
        expect(File('${targetRb.path}/recovery/autosave.json').readAsStringSync(), currentRecovery);

        // Case B: commit deletes isolated old render_queue.json and preserves recovery/.
        final txCommit = await adoptNativeUnpackedArchiveDirectory(
          unpackedDirectory: bundle.path,
          targetProjectRoot: targetRb.path,
        );
        await txCommit.commit();
        expect(File('${targetRb.path}/render_queue.json').existsSync(), isFalse);
        expect(File('${targetRb.path}/originals/shared.mp4').readAsBytesSync(), <int>[10, 20, 30]);
        expect(File('${targetRb.path}/captions/new.srt').readAsStringSync(), 'new srt');
        expect(File('${targetRb.path}/fonts/new.ttf').readAsBytesSync(), <int>[4, 5]);
        expect(File('${targetRb.path}/assets/new.png').readAsBytesSync(), <int>[6, 7]);
        expect(File('${targetRb.path}/manifest.json').existsSync(), isFalse);
        expect(File('${targetRb.path}/checksums.json').existsSync(), isFalse);
        expect(File('${targetRb.path}/project.json').existsSync(), isFalse);
        expect(File('${targetRb.path}/recovery/autosave.json').readAsStringSync(), currentRecovery);
      },
    );

    test(
      'T4: security boundaries (symlinks, intermediate target symlink, dangling symlink), authoritative guard (/, mixed separators, activeProjectRootProvider), and main.dart static wiring',
      () async {
        final bundle = Directory('${tempDir.path}/sec_bundle')..createSync();
        Directory('${bundle.path}/originals').createSync();
        File('${bundle.path}/originals/a.mp4').writeAsBytesSync(<int>[1, 2]);
        final outsideDir = Directory('${tempDir.path}/outside')..createSync();
        final outsideFile = File('${outsideDir.path}/secret.txt')
          ..writeAsStringSync('secret');

        // 1. Source root is symlink -> rejected.
        final srcLink = Link('${tempDir.path}/src_link')..createSync(bundle.path);
        await expectLater(
          adoptNativeUnpackedArchiveDirectory(
            unpackedDirectory: srcLink.path,
            targetProjectRoot: '${tempDir.path}/dst_1',
          ),
          throwsA(
            isA<StudioException>().having(
              (e) => e.code,
              'code',
              'ARCHIVE_ADOPT_SYMLINK_REJECTED',
            ),
          ),
        );

        // 2. Target inside source -> ARCHIVE_ADOPT_INVALID_TARGET.
        await expectLater(
          adoptNativeUnpackedArchiveDirectory(
            unpackedDirectory: bundle.path,
            targetProjectRoot: '${bundle.path}/nested_target',
          ),
          throwsA(
            isA<StudioException>().having(
              (e) => e.code,
              'code',
              'ARCHIVE_ADOPT_INVALID_TARGET',
            ),
          ),
        );

        // 3. Symlink inside source whitelisted dir -> rejected.
        final innerLink = Link('${bundle.path}/originals/evil.mp4')
          ..createSync(outsideFile.path);
        await expectLater(
          adoptNativeUnpackedArchiveDirectory(
            unpackedDirectory: bundle.path,
            targetProjectRoot: '${tempDir.path}/dst_2',
          ),
          throwsA(
            isA<StudioException>().having(
              (e) => e.code,
              'code',
              'ARCHIVE_ADOPT_SYMLINK_REJECTED',
            ),
          ),
        );
        innerLink.deleteSync();

        // 4. Target intermediate directory is a symlink pointing outside -> rejected, outside untouched!
        final targetWithMidLink = Directory('${tempDir.path}/dst_mid_link')
          ..createSync();
        Link('${targetWithMidLink.path}/originals').createSync(outsideDir.path);
        await expectLater(
          adoptNativeUnpackedArchiveDirectory(
            unpackedDirectory: bundle.path,
            targetProjectRoot: targetWithMidLink.path,
          ),
          throwsA(
            isA<StudioException>().having(
              (e) => e.code,
              'code',
              'ARCHIVE_ADOPT_SYMLINK_REJECTED',
            ),
          ),
        );
        expect(File('${outsideDir.path}/a.mp4').existsSync(), isFalse);
        expect(outsideFile.readAsStringSync(), 'secret');

        // 5. Authoritative guard: /, mixed separators, symlink alias, activeProjectRootProvider, and dangling symlink.
        final activeRoot = Directory('${tempDir.path}/projects/active_d1')
          ..createSync(recursive: true);
        final activeSentinel = File('${activeRoot.path}/sentinel.txt')
          ..writeAsStringSync('do-not-delete');
        final rootAlias = Link('${tempDir.path}/active_alias')
          ..createSync(activeRoot.path);
        final danglingLink = Link('${tempDir.path}/dangling_dest')
          ..createSync('${tempDir.path}/does_not_exist_target');

        expect(
          isNativeArchiveDestinationInUse(
            destinationDirectory: '/',
            activeProjectRoot: activeRoot.path,
          ),
          isTrue,
        );
        expect(
          isNativeArchiveDestinationInUse(
            destinationDirectory: '${activeRoot.path}\\originals',
            activeProjectRoot: activeRoot.path,
          ),
          isTrue,
        );
        expect(
          isNativeArchiveDestinationInUse(
            destinationDirectory: '${rootAlias.path}/sub_not_yet_created',
            activeProjectRoot: activeRoot.path,
          ),
          isTrue,
        );

        final guardedPort = NativeWorkbenchArchivePort(
          defaultProjectRoot: '${tempDir.path}/projects',
          activeProjectRootProvider: () => activeRoot.path,
        );
        final blockedAlias = await guardedPort.unpack(
          archivePath: '${tempDir.path}/unused.zip',
          destinationDirectory: rootAlias.path,
          cancelSignal: WorkbenchArchiveCancelSignal(),
          onProgress: (_) {},
        );
        expect(blockedAlias.ok, isFalse);
        expect(blockedAlias.errorCode, 'ARCHIVE_DESTINATION_IN_USE');
        expect(activeSentinel.existsSync(), isTrue);

        // Dangling symlink is caught inside try and returns ARCHIVE_IO_ERROR (no uncaught exception).
        final danglingOutcome = await guardedPort.unpack(
          archivePath: '${tempDir.path}/unused.zip',
          destinationDirectory: danglingLink.path,
          cancelSignal: WorkbenchArchiveCancelSignal(),
          onProgress: (_) {},
        );
        expect(danglingOutcome.ok, isFalse);
        expect(danglingOutcome.errorCode, 'ARCHIVE_IO_ERROR');

        // 6. Static wiring assertion on apps/studio_demo/lib/main.dart.
        final mainSource = File('lib/main.dart').readAsStringSync();
        expect(mainSource, contains('archivePort: NativeWorkbenchArchivePort('));
        expect(
          mainSource,
          contains('activeProjectRootProvider: () => boundSession?.projectRoot'),
        );
        expect(
          mainSource,
          contains('adoptUnpackedArchive: adoptNativeUnpackedArchiveDirectory'),
        );
      },
    );
  });
}
