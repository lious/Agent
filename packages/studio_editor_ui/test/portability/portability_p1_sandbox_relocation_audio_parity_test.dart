import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache_io.dart';
import 'package:studio_sdk/studio_sdk.dart';

String? _envOrNull(String key) {
  final v = Platform.environment[key];
  return (v == null || v.isEmpty) ? null : v;
}

void main() {
  test(
    'P1 sandbox mv relocation preserves media/caption/font resolution and exact audio PCM parity',
    () async {
      final libPath = _envOrNull('STUDIO_MEDIA_LIBRARY');
      final testVideo = _envOrNull('STUDIO_TEST_VIDEO');
      final captionFont = _envOrNull('STUDIO_CAPTION_FONT');
      if (libPath == null || !File(libPath).existsSync()) {
        fail('STUDIO_MEDIA_LIBRARY must point to built libstudio_media.so');
      }
      if (testVideo == null || !File(testVideo).existsSync()) {
        fail('STUDIO_TEST_VIDEO must point to input.mp4');
      }

      final tempBase = Directory.systemTemp.createTempSync(
        'studio_p1_relocate_',
      );
      addTearDown(() {
        if (tempBase.existsSync()) tempBase.deleteSync(recursive: true);
      });

      // Prepare a 1-second video with real 440Hz stereo AAC audio.
      final sourceMedia = File('${tempBase.path}/source_with_audio.mp4');
      final mux = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-i',
        testVideo,
        '-f',
        'lavfi',
        '-i',
        'sine=frequency=440:sample_rate=48000:duration=1',
        '-t',
        '1',
        '-map',
        '0:v:0',
        '-map',
        '1:a:0',
        '-c:v',
        'copy',
        '-c:a',
        'aac',
        '-ac',
        '2',
        '-ar',
        '48000',
        '-y',
        sourceMedia.path,
      ]);
      expect(mux.exitCode, 0, reason: '${mux.stderr}');

      final sandboxA = Directory('${tempBase.path}/sandbox-A/projects/draft-1')
        ..createSync(recursive: true);
      final sandboxStoreA = ProjectSandboxMediaStore(projectRoot: sandboxA.path);

      // Import media into sandboxA/originals/<hash>.mp4 (streaming copy).
      final probed = await FfmpegMediaProbe().inspect(sourceMedia.path);
      final imported = await sandboxStoreA.importMediaEntry(probed);
      expect(imported.source.uri, startsWith('${sandboxA.path}/originals/'));
      expect(File(imported.source.uri).existsSync(), isTrue);

      // Import caption sidecar & font into sandboxA/captions/ and sandboxA/fonts/.
      final srtFile = File('${tempBase.path}/main.srt')
        ..writeAsStringSync('1\n00:00:00,000 --> 00:00:01,000\nHello P1\n');
      final importedCaptionRel = await sandboxStoreA.importAuxiliaryFile(
        srtFile.path,
        directory: 'captions',
      );
      String? importedFontRel;
      if (captionFont != null && File(captionFont).existsSync()) {
        importedFontRel = await sandboxStoreA.importAuxiliaryFile(
          captionFont,
          directory: 'fonts',
        );
      }

      // Build session in sandboxA and serialize draft JSON.
      final sessionA = DesktopWorkbenchSession()..projectRoot = sandboxA.path;
      addTearDown(sessionA.dispose);
      sessionA.putMedia(imported);
      sessionA.putCaptionSidecar(
        WorkbenchCaptionSidecar(
          id: 'cap-main',
          uri: '${sandboxA.path}/$importedCaptionRel',
          format: 'srt',
          hash: 'caption_srt_fixture_hash_0001',
        ),
      );
      if (importedFontRel != null) {
        sessionA.putFontRefUri(
          'font-main',
          '${sandboxA.path}/$importedFontRel',
        );
      }
      sessionA.insertClip(
        trackId: 'V1',
        label: imported.name,
        durationUs: 1000000,
        assetId: imported.id,
        overwrite: true,
      );

      final draftJson = sessionA.toProjectJson();
      expect(
        doc.ProjectAssetResolver.scanProjectJsonForAbsolutePaths(draftJson),
        isEmpty,
      );
      final draftFileA = File('${sandboxA.path}/draft.json')
        ..writeAsStringSync(jsonEncode(draftJson));
      expect(draftFileA.existsSync(), isTrue);

      // Evaluate program audio PCM in sandboxA before relocation.
      final mediaEngine = NativeMedia.open(libPath, Namespace('studio', 'local', 'product-queue-audio'));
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

      final prepDirA = Directory('${tempBase.path}/prep-A')..createSync();
      final pcmA = await evaluator.prepareProgramAudio(
        projectDocument: buildEvalDoc(sessionA),
        includeEmbeddedAudioInProgramAudio: true,
        limiterChoice: const doc.ProgramLimiterChoice(enabled: false),
        directory: prepDirA.path,
      );
      expect(pcmA.sampleCount, greaterThan(0));
      final bytesA = File(pcmA.path).readAsBytesSync();

      // Physically relocate the entire sandbox directory (mv sandbox-A -> sandbox-B-relocated).
      final sandboxBParent = Directory('${tempBase.path}/sandbox-B-relocated/projects')
        ..createSync(recursive: true);
      final sandboxBPath = '${sandboxBParent.path}/draft-1';
      sandboxA.renameSync(sandboxBPath);
      expect(sandboxA.existsSync(), isFalse);
      expect(Directory(sandboxBPath).existsSync(), isTrue);

      // Reopen draft in a brand-new session pointed at sandboxBPath.
      final reloadedJson =
          jsonDecode(File('$sandboxBPath/draft.json').readAsStringSync())
              as Map<String, dynamic>;
      final sessionB = DesktopWorkbenchSession()..projectRoot = sandboxBPath;
      addTearDown(sessionB.dispose);
      expect(sessionB.restoreProjectJson(reloadedJson), isTrue);

      // Active offline detection must report all assets online under sandboxB.
      await sessionB.detectOfflineMedia((uri) => File(uri).exists());
      expect(sessionB.media.single.offline, isFalse);
      expect(
        sessionB.originalMediaBinUriByAssetId[imported.id],
        startsWith('$sandboxBPath/originals/'),
      );
      expect(
        File(sessionB.originalMediaBinUriByAssetId[imported.id]!).existsSync(),
        isTrue,
      );
      expect(
        File(sessionB.captionSidecars.single.uri).existsSync(),
        isTrue,
      );
      if (importedFontRel != null) {
        expect(
          File(sessionB.fontRefUriById['font-main']!).existsSync(),
          isTrue,
        );
      }

      // Evaluate program audio PCM in sandboxB after relocation: exact parity!
      final prepDirB = Directory('${tempBase.path}/prep-B')..createSync();
      final pcmB = await evaluator.prepareProgramAudio(
        projectDocument: buildEvalDoc(sessionB),
        includeEmbeddedAudioInProgramAudio: true,
        limiterChoice: const doc.ProgramLimiterChoice(enabled: false),
        directory: prepDirB.path,
      );
      final bytesB = File(pcmB.path).readAsBytesSync();

      expect(pcmB.sampleCount, pcmA.sampleCount);
      expect(bytesB.length, bytesA.length);
      expect(bytesB, orderedEquals(bytesA));
    },
  );
}
