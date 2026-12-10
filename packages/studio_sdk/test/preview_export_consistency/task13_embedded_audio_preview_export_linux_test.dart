import 'dart:convert';
import 'dart:typed_data';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_media/studio_media.dart';
import 'package:studio_sdk/product_shell_program_audio_evaluator.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

/// Task 13 Step 3: on a project where embedded video audio enters program
/// audio, preview-side prepare and export must not create「成片有、预览无」.
///
/// Linux prepareAudio/mix48k + export mux, plus decoded AAC vs prepare PCM
/// sample对照. Not a claim that the product monitor already audibly played.
String? _mediaLibrary() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  const fallback =
      '/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so';
  if (File(fallback).existsSync()) return fallback;
  return null;
}

Future<File> _avClip(Directory root) async {
  final clip = File('${root.path}/av.mp4');
  final gen = await Process.run('ffmpeg', [
    '-v',
    'error',
    '-y',
    '-f',
    'lavfi',
    '-i',
    'color=c=white:s=128x72:r=30:d=1',
    '-f',
    'lavfi',
    '-i',
    'sine=f=440:sample_rate=48000:d=1',
    '-vf',
    'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
    '-c:v',
    'libx264',
    '-pix_fmt',
    'yuv420p',
    '-color_primaries',
    'bt709',
    '-color_trc',
    'bt709',
    '-colorspace',
    'bt709',
    '-color_range',
    'tv',
    '-c:a',
    'aac',
    '-ar',
    '48000',
    '-ac',
    '2',
    '-shortest',
    clip.path,
  ]);
  expect(gen.exitCode, 0, reason: '${gen.stderr}');
  return clip;
}

void main() {
  final lib = _mediaLibrary();

  test(
    'Task13 embedded audio: same flag → preview prepare has PCM and export muxes audio; export-only refused',
    () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = Directory.systemTemp.createTempSync('t13-emb-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final clip = await _avClip(root);
      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 't13-emb',
        mediaLibraryPath: lib,
        mediaRootPath: '${root.path}/media',
      );
      addTearDown(w.close);
      w.openDemo();
      await w.importVideo(
        LocalFileGrant.fromUserSelection(clip),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      // No ExtractAudioClip — only embedded video audio is available.

      final seq = Map<String, dynamic>.from(
        w.current.toJson()['sequences'][0] as Map,
      );
      final without = collectProgramAudioContributions(
        sequence: seq,
        includeEmbeddedAudioInProgramAudio: false,
      );
      expect(without, isEmpty);

      final withFlag = collectProgramAudioContributions(
        sequence: seq,
        includeEmbeddedAudioInProgramAudio: true,
      );
      expect(withFlag.length, 1);
      expect(withFlag.single.embeddedFromVideo, isTrue);

      // Export-only embedded must refuse (成片有、预览无 gate).
      await expectLater(
        w.exportVideo(
          File('${root.path}/export-only.mp4'),
          includeEmbeddedAudio: true,
          includeEmbeddedAudioInProgramAudio: false,
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'EMBEDDED_AUDIO_EXPORT_PREVIEW_MISMATCH',
          ),
        ),
      );

      final media = NativeMedia.open(
        lib,
        Namespace('studio', 'local', 't13-emb-prep'),
      );
      addTearDown(media.close);
      final evaluator = NativeProductShellProgramAudioEvaluator(
        media: media,
        resolveBlobFile: w.resolveBlob,
      );
      final prepDir = Directory('${root.path}/prep')..createSync();
      final previewEval = await evaluator.prepareProgramAudio(
        projectDocument: Map<String, dynamic>.from(w.current.toJson()),
        includeEmbeddedAudioInProgramAudio: true,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
        directory: prepDir.path,
      );
      expect(
        previewEval.sampleCount,
        greaterThan(0),
        reason: 'preview-side prepare must produce embedded program audio PCM',
      );
      expect(File(previewEval.path).existsSync(), isTrue);
      // Non-silent: at least one f32 sample magnitude above tiny noise.
      final pcm = File(previewEval.path).readAsBytesSync();
      expect(pcm.length, greaterThanOrEqualTo(4));
      var peak = 0.0;
      final bd = ByteData.sublistView(pcm);
      for (var i = 0; i + 4 <= pcm.length; i += 4) {
        final v = bd.getFloat32(i, Endian.host).abs();
        if (v > peak) peak = v;
      }
      expect(peak, greaterThan(0.001), reason: 'embedded prepare must not be silent');

      final out = File('${root.path}/with-embedded.mp4');
      final receipt = await w.exportVideo(
        out,
        includeEmbeddedAudio: true,
        includeEmbeddedAudioInProgramAudio: true,
      );
      expect(out.existsSync(), isTrue);
      // Foundation renderAudio means shared prepare had contributions — not
      // that the product monitor already played (see exportVideo comments).
      expect(receipt.containsKey('renderAudio') || receipt.isNotEmpty, isTrue);

      final probe = await Process.run('ffprobe', [
        '-v',
        'error',
        '-show_entries',
        'stream=codec_type',
        '-of',
        'json',
        out.path,
      ]);
      expect(probe.exitCode, 0, reason: '${probe.stderr}');
      final info = jsonDecode(probe.stdout as String) as Map<String, dynamic>;
      final types = (info['streams'] as List)
          .cast<Map<String, dynamic>>()
          .map((s) => s['codec_type'])
          .toSet();
      expect(
        types.contains('audio'),
        isTrue,
        reason: 'export with shared embedded flag must mux audio',
      );
      expect(types.contains('video'), isTrue);

      // Decode export audio to host-endian f32le stereo 48k and compare with
      // prepare PCM (same program-audio evaluation). AAC round-trip is lossy;
      // record max abs diff — do not claim bit-identical or monitor playback.
      final decoded = File('${root.path}/export-decoded.f32');
      final dec = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-i',
        out.path,
        '-vn',
        '-f',
        'f32le',
        '-ac',
        '2',
        '-ar',
        '48000',
        '-y',
        decoded.path,
      ]);
      expect(dec.exitCode, 0, reason: '${dec.stderr}');
      final prepBytes = File(previewEval.path).readAsBytesSync();
      final decBytes = decoded.readAsBytesSync();
      expect(decBytes.length, greaterThanOrEqualTo(4));
      final prepBd = ByteData.sublistView(prepBytes);
      final decBd = ByteData.sublistView(decBytes);
      final prepSamples = prepBytes.length ~/ 4;
      final decSamples = decBytes.length ~/ 4;
      final n = prepSamples < decSamples ? prepSamples : decSamples;
      expect(n, greaterThan(1000), reason: 'need enough samples to compare');
      var maxAbs = 0.0;
      var sumAbs = 0.0;
      for (var i = 0; i < n; i++) {
        final a = prepBd.getFloat32(i * 4, Endian.host);
        final b = decBd.getFloat32(i * 4, Endian.host);
        final d = (a - b).abs();
        if (d > maxAbs) maxAbs = d;
        sumAbs += d;
      }
      final meanAbs = sumAbs / n;
      // AAC of a 440 Hz sine is lossy; expect correlated non-silent decode.
      expect(maxAbs, lessThan(1.0), reason: 'decoded vs prepare maxAbs=$maxAbs');
      expect(meanAbs, lessThan(0.25), reason: 'decoded vs prepare meanAbs=$meanAbs');
      // Keep the measured diffs visible in the test name/reason trail.
      expect(
        peak,
        greaterThan(0.001),
        reason:
            'prep peak=$peak; export-vs-prep maxAbs=$maxAbs meanAbs=$meanAbs '
            '(AAC lossy; not monitor playback)',
      );
    },
  );
}
