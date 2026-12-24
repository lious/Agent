import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/creation_drafts_storage.dart';
import 'package:studio_editor_ui/draft_json_encoder.dart';
import 'package:studio_editor_ui/draft_save_scheduler.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache_io.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:studio_store/project_archive.dart';
import 'package:studio_store/streaming_project_archive.dart';

final class _CountingDraftsStorage implements CreationDraftsStorage {
  String? value;
  int writeCount = 0;
  final List<String> writes = <String>[];

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String json) async {
    writeCount++;
    value = json;
    writes.add(json);
  }
}

String? _envOrNull(String key) {
  final v = Platform.environment[key];
  return (v == null || v.isEmpty) ? null : v;
}

void main() {
  test('encodeDraftsJsonAsync offloads large draft JSON encoding to background Isolate.run', () async {
    final largeEnvelope = <String, dynamic>{
      'schema': 1,
      'drafts': [
        {
          'id': 'd-large',
          'title': 'Large Draft',
          'kind': 'video',
          'updatedAt': DateTime.utc(2026, 12, 24).toIso8601String(),
          'project': {
            'clips': [
              for (var i = 0; i < 100; i++)
                {'id': 'c-$i', 'trackId': 'V1', 'label': 'clip-$i', 'startUs': i * 1000, 'durationUs': 1000},
            ],
          },
        },
      ],
    };
    final encoded = await encodeDraftsJsonAsync(largeEnvelope, forceIsolate: true);
    final decoded = jsonDecode(encoded) as Map<String, dynamic>;
    expect(decoded['schema'], 1);
    expect(((decoded['drafts'] as List).single as Map)['project']['clips'], hasLength(100));
  });

  test('DraftSaveScheduler coalesces rapid edits, skips view-only unchanged fingerprints, and blocks uncommitted edit sessions', () async {
    var docVersion = 0;
    var uncommitted = false;
    final written = <String>[];

    final scheduler = DraftSaveScheduler(
      idle: const Duration(milliseconds: 60),
      maximum: const Duration(milliseconds: 180),
      snapshotDocument: () {
        if (uncommitted) return null;
        return DraftSaveSnapshot(
          fingerprint: 'v$docVersion',
          payload: {'version': docVersion},
        );
      },
      encodePayload: (payload) async => 'encoded:$payload',
      writeEncoded: (json) async {
        written.add(json);
      },
    );

    // 1. 15 rapid document edits within idle window -> 1 coalesced write!
    for (var i = 1; i <= 15; i++) {
      docVersion = i;
      scheduler.markChanged();
    }
    expect(written, isEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 110));
    expect(written.length, 1);
    expect(written.single, contains('15'));
    expect(scheduler.coalescedCount, greaterThanOrEqualTo(14));

    // 2. Repeated notifications with same committed fingerprint (playhead/selection) -> 0 writes!
    for (var i = 0; i < 10; i++) {
      scheduler.markChanged();
    }
    await Future<void>.delayed(const Duration(milliseconds: 110));
    expect(written.length, 1);
    expect(scheduler.skippedUnchangedCount, greaterThanOrEqualTo(1));

    // 3. Uncommitted edit session active -> 0 writes even on flush!
    uncommitted = true;
    docVersion = 99;
    scheduler.markChanged();
    await scheduler.flush();
    expect(written.length, 1);
    expect(scheduler.skippedUncommittedCount, greaterThanOrEqualTo(1));

    // 4. Commit edit session -> flush writes committed version 99!
    uncommitted = false;
    scheduler.markChanged();
    await scheduler.flush();
    expect(written.length, 2);
    expect(written.last, contains('99'));

    scheduler.dispose();
  });

  testWidgets('StudioDesktopShellApp debounces edits, ignores playhead scrubbing, respects uncommitted edit session, and flushes on lifecycle pause', (tester) async {
    final storage = _CountingDraftsStorage();
    final key = GlobalKey<StudioDesktopShellAppState>();
    await tester.pumpWidget(
      StudioDesktopShellApp(
        key: key,
        storage: storage,
        saveDebounceIdle: const Duration(milliseconds: 150),
        saveDebounceMax: const Duration(milliseconds: 500),
        useBackgroundJsonEncode: false,
      ),
    );
    await tester.pumpAndSettle();

    final state = key.currentState!;
    final draft = state.drafts.create(title: 'P2 去抖测试');
    await state.openWorkbench(draft);
    await state.flushSave();
    final baselineWrites = storage.writeCount;

    // Playhead scrubbing 20 times must NOT trigger any draft write!
    for (var i = 1; i <= 20; i++) {
      state.session.scrubTo(i * 100000);
    }
    await tester.pump(const Duration(milliseconds: 250));
    expect(storage.writeCount, baselineWrites);

    // 10 rapid clip insertions coalesce into 1 single write after idle debounce.
    for (var i = 0; i < 10; i++) {
      state.session.insertClip(label: 'clip-$i');
    }
    expect(storage.writeCount, baselineWrites);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    expect(storage.writeCount, baselineWrites + 1);
    expect(storage.value, contains('clip-9'));

    // Uncommitted edit session preview must NOT be persisted.
    state.session.hasUncommittedEditSession = true;
    state.session.insertClip(label: 'preview-only-uncommitted');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    expect(storage.writeCount, baselineWrites + 1);
    expect(storage.value, isNot(contains('preview-only-uncommitted')));

    // Committing & pausing app lifecycle flushes immediately.
    state.session.hasUncommittedEditSession = false;
    state.session.insertClip(label: 'committed-final');
    state.didChangeAppLifecycleState(AppLifecycleState.paused);
    await tester.pump();
    expect(storage.value, contains('committed-final'));

    await tester.pumpWidget(const SizedBox());
  });

  test('P2 end-to-end streaming archive pack -> unpack to new random dir -> audio PCM byte-for-byte parity', () async {
    final libPath = _envOrNull('STUDIO_MEDIA_LIBRARY');
    final testVideo = _envOrNull('STUDIO_TEST_VIDEO');
    final captionFont = _envOrNull('STUDIO_CAPTION_FONT');
    if (libPath == null || !File(libPath).existsSync()) {
      fail('STUDIO_MEDIA_LIBRARY must point to built libstudio_media.so');
    }
    if (testVideo == null || !File(testVideo).existsSync()) {
      fail('STUDIO_TEST_VIDEO must point to input.mp4');
    }

    final tempBase = Directory.systemTemp.createTempSync('studio_p2_e2e_archive_');
    addTearDown(() {
      if (tempBase.existsSync()) tempBase.deleteSync(recursive: true);
    });

    // Mux 1s video with 440Hz stereo AAC audio.
    final sourceMedia = File('${tempBase.path}/source_audio.mp4');
    final mux = await Process.run('ffmpeg', [
      '-v', 'error',
      '-i', testVideo,
      '-f', 'lavfi', '-i', 'sine=frequency=440:sample_rate=48000:duration=1',
      '-t', '1',
      '-map', '0:v:0', '-map', '1:a:0',
      '-c:v', 'copy', '-c:a', 'aac', '-ac', '2', '-ar', '48000',
      '-y', sourceMedia.path,
    ]);
    expect(mux.exitCode, 0, reason: '${mux.stderr}');

    final sandboxA = Directory('${tempBase.path}/sandbox-A/project-1')
      ..createSync(recursive: true);
    final sandboxStoreA = ProjectSandboxMediaStore(projectRoot: sandboxA.path);

    final probed = await FfmpegMediaProbe().inspect(sourceMedia.path);
    final imported = await sandboxStoreA.importMediaEntry(probed);
    final srtFile = File('${tempBase.path}/sub.srt')
      ..writeAsStringSync('1\n00:00:00,000 --> 00:00:01,000\nP2 Archive Subtitle\n');
    final captionRel = await sandboxStoreA.importAuxiliaryFile(
      srtFile.path,
      directory: 'captions',
    );
    String? fontRel;
    if (captionFont != null && File(captionFont).existsSync()) {
      fontRel = await sandboxStoreA.importAuxiliaryFile(
        captionFont,
        directory: 'fonts',
      );
    }

    final sessionA = DesktopWorkbenchSession()..projectRoot = sandboxA.path;
    addTearDown(sessionA.dispose);
    sessionA.putMedia(imported);
    sessionA.putCaptionSidecar(
      WorkbenchCaptionSidecar(
        id: 'cap-main',
        uri: '${sandboxA.path}/$captionRel',
        format: 'srt',
        hash: 'p2_cap_hash_001',
      ),
    );
    if (fontRel != null) {
      sessionA.putFontRefUri('font-main', '${sandboxA.path}/$fontRel');
    }
    sessionA.insertClip(
      trackId: 'V1',
      label: imported.name,
      durationUs: 1000000,
      assetId: imported.id,
      overwrite: true,
    );

    // Evaluate program audio PCM before archiving.
    final mediaEngine = NativeMedia.open(
      libPath,
      Namespace('studio', 'local', 'product-queue-audio'),
    );
    addTearDown(mediaEngine.close);
    final evaluator = NativeProductShellProgramAudioEvaluator(media: mediaEngine);
    Map<String, dynamic> buildEvalDoc(DesktopWorkbenchSession s) {
      final raw = Map<String, dynamic>.from(
        jsonDecode(jsonEncode(s.professional.nleDocument.toJson())) as Map,
      );
      doc.patchProductShellAssetExternalLocators(
        raw,
        uriByAssetId: s.originalMediaBinUriByAssetId,
      );
      return raw;
    }

    final scratchA = Directory('${tempBase.path}/pcm-A')..createSync();
    final evalA = await evaluator.prepareProgramAudio(
      projectDocument: buildEvalDoc(sessionA),
      includeEmbeddedAudioInProgramAudio: true,
      limiterChoice: const doc.ProgramLimiterChoice(enabled: false),
      directory: scratchA.path,
    );
    expect(evalA.sampleCount, greaterThan(0));
    final pcmA = File(evalA.path).readAsBytesSync();
    expect(pcmA.length, greaterThan(0));

    // Streaming pack into archive zip.
    final archiveZip = File('${tempBase.path}/project_p2.studio.zip');
    final streamer = StreamingProjectArchive(chunkSize: 64 * 1024);
    final packed = await streamer.packWorkbenchBundle(
      projectJson: sessionA.toProjectJson(),
      projectRoot: sandboxA.path,
      destination: archiveZip,
      mode: ArchiveExportMode.originals,
    );
    expect(archiveZip.existsSync(), isTrue);
    expect(packed.metrics.throughputMiBPerSec, greaterThan(0));

    // Delete original sandbox to prove zero fallback to old paths!
    sandboxA.deleteSync(recursive: true);

    // Streaming unpack to brand new random directory.
    final unpackedDir = Directory('${tempBase.path}/brand-new-device-dir');
    final unpacked = await streamer.unpackWorkbenchBundle(archiveZip, unpackedDir);
    expect(
      doc.ProjectAssetResolver.scanProjectJsonForAbsolutePaths(unpacked.projectJson),
      isEmpty,
    );

    // Reopen in fresh DesktopWorkbenchSession bound to unpackedDir.
    final sessionB = DesktopWorkbenchSession()..projectRoot = unpackedDir.path;
    addTearDown(sessionB.dispose);
    expect(sessionB.restoreProjectJson(unpacked.projectJson), isTrue);
    await sessionB.detectOfflineMedia((uri) => File(uri).exists());
    expect(sessionB.media.single.offline, isFalse);
    expect(File(sessionB.media.single.source.uri).existsSync(), isTrue);
    expect(File(sessionB.captionSidecars.single.uri).existsSync(), isTrue);
    if (fontRel != null) {
      expect(File(sessionB.fontRefUriById['font-main']!).existsSync(), isTrue);
    }

    // Evaluate program audio PCM after unpack and assert byte-for-byte parity!
    final scratchB = Directory('${tempBase.path}/pcm-B')..createSync();
    final evalB = await evaluator.prepareProgramAudio(
      projectDocument: buildEvalDoc(sessionB),
      includeEmbeddedAudioInProgramAudio: true,
      limiterChoice: const doc.ProgramLimiterChoice(enabled: false),
      directory: scratchB.path,
    );
    final pcmB = File(evalB.path).readAsBytesSync();
    expect(evalB.sampleCount, evalA.sampleCount);
    expect(pcmB, orderedEquals(pcmA));
  });
}
