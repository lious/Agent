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
/// sample audit (f32le, frame counts, lag search). Wide sanity thresholds are
/// NOT「声音已一致」. Not a claim that the product monitor already played.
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
      // prepareAudio writes host-little f32 stereo interleaved (mix.f32).
      expect(
        Endian.host,
        Endian.little,
        reason: 'prepareAudio refuses non-little (PCM_ENDIAN_UNSUPPORTED)',
      );
      final pcm = File(previewEval.path).readAsBytesSync();
      expect(
        pcm.length,
        previewEval.sampleCount * 8,
        reason:
            'prepare PCM must be f32 stereo interleaved: '
            'sampleCount*8 bytes (2 ch * 4 bytes)',
      );
      var peak = 0.0;
      final bd = ByteData.sublistView(pcm);
      for (var i = 0; i + 4 <= pcm.length; i += 4) {
        final v = bd.getFloat32(i, Endian.little).abs();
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

      // Decode export AAC → f32le stereo 48k and audit vs prepare PCM.
      // Honest limits: sample counts need not match (AAC trailing pads);
      // wide maxAbs/meanAbs thresholds are sanity only — NOT「声音已一致」.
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
      expect(decBytes.length % 8, 0, reason: 'decoded must be stereo f32 frames');
      final prepBd = ByteData.sublistView(prepBytes);
      final decBd = ByteData.sublistView(decBytes);
      final prepFrames = prepBytes.length ~/ 8;
      final decFrames = decBytes.length ~/ 8;
      expect(prepFrames, previewEval.sampleCount);
      // Observed on this 1s sine fixture: decFrames = prepFrames + 128.
      // Do not treat equal length as required; record the delta.
      final frameDelta = decFrames - prepFrames;
      expect(
        frameDelta.abs(),
        lessThanOrEqualTo(2048),
        reason:
            'prepFrames=$prepFrames decFrames=$decFrames delta=$frameDelta '
            '(AAC pad/delay residue; not identical sample counts)',
      );

      double meanAbsAtLag(int lagFrames) {
        final n = prepFrames < (decFrames - lagFrames)
            ? prepFrames
            : (decFrames - lagFrames);
        if (n < 1000) return 999.0;
        var sum = 0.0;
        var count = 0;
        for (var i = 0; i < n; i++) {
          for (var c = 0; c < 2; c++) {
            final a = prepBd.getFloat32(i * 8 + c * 4, Endian.little);
            final b =
                decBd.getFloat32((i + lagFrames) * 8 + c * 4, Endian.little);
            sum += (a - b).abs();
            count++;
          }
        }
        return sum / count;
      }

      var bestLag = 0;
      var bestMean = meanAbsAtLag(0);
      for (var lag = 1; lag <= 2048; lag++) {
        if (decFrames - lag < 1000) break;
        final m = meanAbsAtLag(lag);
        if (m < bestMean) {
          bestMean = m;
          bestLag = lag;
        }
      }
      // Negative lag: prepare delayed relative to decode start.
      for (var lag = 1; lag <= 512; lag++) {
        final n =
            prepFrames - lag < decFrames ? prepFrames - lag : decFrames;
        if (n < 1000) break;
        var sum = 0.0;
        var count = 0;
        for (var i = 0; i < n; i++) {
          for (var c = 0; c < 2; c++) {
            final a =
                prepBd.getFloat32((i + lag) * 8 + c * 4, Endian.little);
            final b = decBd.getFloat32(i * 8 + c * 4, Endian.little);
            sum += (a - b).abs();
            count++;
          }
        }
        final m = sum / count;
        if (m < bestMean) {
          bestMean = m;
          bestLag = -lag;
        }
      }
      // This fixture's best lag is 0 — no fixed AAC priming shift improves
      // meanAbs. Length still differs (delta frames). Not「已对齐」.
      expect(
        bestLag,
        0,
        reason:
            'bestLag=$bestLag bestMean=$bestMean frameDelta=$frameDelta; '
            'fixed delay search did not beat lag 0 on this sine',
      );

      // Lag-0 compare on the shorter length only (historical knife metric).
      final nFloat = (prepFrames < decFrames ? prepFrames : decFrames) * 2;
      expect(nFloat, greaterThan(1000));
      var maxAbs = 0.0;
      var sumAbs = 0.0;
      for (var i = 0; i < nFloat; i++) {
        final a = prepBd.getFloat32(i * 4, Endian.little);
        final b = decBd.getFloat32(i * 4, Endian.little);
        final d = (a - b).abs();
        if (d > maxAbs) maxAbs = d;
        sumAbs += d;
      }
      final meanAbs = sumAbs / nFloat;
      // Sanity ceilings only — maxAbs<1 / meanAbs<0.25 do NOT mean consistent.
      expect(
        maxAbs,
        lessThan(1.0),
        reason:
            'sanity maxAbs=$maxAbs (NOT consistency; prepFrames=$prepFrames '
            'decFrames=$decFrames delta=$frameDelta bestLag=$bestLag)',
      );
      expect(
        meanAbs,
        lessThan(0.25),
        reason:
            'sanity meanAbs=$meanAbs (NOT consistency; AAC lossy; '
            'not monitor playback)',
      );
      expect(
        peak,
        greaterThan(0.001),
        reason:
            'prep peak=$peak; lag0 maxAbs=$maxAbs meanAbs=$meanAbs '
            'bestLag=$bestLag frameDelta=$frameDelta '
            '(f32le prepare confirmed; counts not equal; not consistent)',
      );
    },
  );
}
