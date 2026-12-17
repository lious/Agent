import 'dart:convert';
import 'dart:math' as math;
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
/// sample audit (f32le stereo **frames** = bytes/8, lag search, trailing-pad
/// characterization). Runtime prints prepFrames/decFrames/frameDelta/bestLag.
/// +128 on the 1s@48k fixture is AAC 1024-frame trailing pad (near silence),
/// not priming shift and not a stereo-as-frames counting bug. Wide sanity
/// thresholds are NOT「声音已一致」. Not monitor playback.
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
      // Frame = one stereo sample pair (8 bytes). Not「声音已一致」.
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
      expect(prepBytes.length % 8, 0, reason: 'prepare is stereo f32 frames');
      expect(decBytes.length % 8, 0, reason: 'decoded must be stereo f32 frames');
      final prepBd = ByteData.sublistView(prepBytes);
      final decBd = ByteData.sublistView(decBytes);
      // Stereo frame count — NOT treating interleaved floats as frames.
      final prepFrames = prepBytes.length ~/ 8;
      final decFrames = decBytes.length ~/ 8;
      expect(prepFrames, previewEval.sampleCount);
      expect(prepFrames * 2, prepBytes.length ~/ 4,
          reason: 'prep float count is 2× stereo frames (L/R), not frame count');
      final frameDelta = decFrames - prepFrames;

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

      // Required runtime print — comments alone were not visible in prior runs.
      // ignore: avoid_print
      print(
        'AUDIO_PCM_AUDIT prepFrames=$prepFrames decFrames=$decFrames '
        'frameDelta=$frameDelta bestLag=$bestLag bestMean=$bestMean',
      );

      expect(
        frameDelta.abs(),
        lessThanOrEqualTo(2048),
        reason:
            'prepFrames=$prepFrames decFrames=$decFrames frameDelta=$frameDelta '
            'bestLag=$bestLag',
      );
      // This 1s@48k fixture: export AAC pads to next 1024-sample frame.
      // ceil(48000/1024)*1024 - 48000 = 128. Not AAC priming (Skip Samples
      // already removed by decoder) and not a stereo-as-frames counting bug.
      final aacFramePad = ((prepFrames + 1023) ~/ 1024) * 1024 - prepFrames;
      expect(
        frameDelta,
        aacFramePad,
        reason:
            'prepFrames=$prepFrames decFrames=$decFrames frameDelta=$frameDelta '
            'aacFramePad=$aacFramePad — expect trailing AAC frame pad',
      );
      expect(
        bestLag,
        0,
        reason:
            'bestLag=$bestLag bestMean=$bestMean frameDelta=$frameDelta; '
            'not encoder priming shift on this sine',
      );

      // Characterize the extra dec frames after prepFrames.
      expect(decFrames, greaterThan(prepFrames));
      var signalSumSq = 0.0;
      var tailSumSq = 0.0;
      var tailPeak = 0.0;
      var signalPeak = 0.0;
      for (var i = 0; i < prepFrames; i++) {
        for (var c = 0; c < 2; c++) {
          final v = decBd.getFloat32(i * 8 + c * 4, Endian.little).abs();
          signalSumSq += v * v;
          if (v > signalPeak) signalPeak = v;
        }
      }
      for (var i = prepFrames; i < decFrames; i++) {
        for (var c = 0; c < 2; c++) {
          final v = decBd.getFloat32(i * 8 + c * 4, Endian.little).abs();
          tailSumSq += v * v;
          if (v > tailPeak) tailPeak = v;
        }
      }
      final signalRmsVal = math.sqrt(signalSumSq / (prepFrames * 2));
      final tailRmsVal = math.sqrt(tailSumSq / (frameDelta * 2));
      // ignore: avoid_print
      print(
        'AUDIO_PCM_TAIL signalPeak=$signalPeak signalRms=$signalRmsVal '
        'tailPeak=$tailPeak tailRms=$tailRmsVal '
        'tailFrames=$frameDelta (near-silence AAC pad if tail << signal)',
      );
      expect(
        tailPeak,
        lessThan(signalPeak * 0.05),
        reason:
            'trailing $frameDelta frames are near-silence pad, not content; '
            'tailPeak=$tailPeak signalPeak=$signalPeak',
      );
      expect(
        tailRmsVal,
        lessThan(signalRmsVal * 0.05),
        reason:
            'trailing pad rms << signal; tailRms=$tailRmsVal '
            'signalRms=$signalRmsVal — do not trim content samples',
      );

      // Lag-0 compare on prepare length only (= after dropping trailing pad).
      // Same numeric window as min(prep,dec); recorded explicitly as
      // afterTrailingPadDrop. Does NOT claim consistency.
      final nFloat = prepFrames * 2;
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
      final afterPadDropMaxAbs = maxAbs;
      final afterPadDropMeanAbs = meanAbs;
      // ignore: avoid_print
      print(
        'AUDIO_PCM_AFTER_TRAILING_PAD_DROP maxAbs=$afterPadDropMaxAbs '
        'meanAbs=$afterPadDropMeanAbs (NOT consistency; AAC lossy; '
        'prepFrames=$prepFrames decFrames=$decFrames frameDelta=$frameDelta '
        'bestLag=$bestLag)',
      );
      // Sanity ceilings only — maxAbs<1 / meanAbs<0.25 do NOT mean consistent.
      expect(
        maxAbs,
        lessThan(1.0),
        reason:
            'sanity maxAbs=$maxAbs (NOT consistency; prepFrames=$prepFrames '
            'decFrames=$decFrames frameDelta=$frameDelta bestLag=$bestLag)',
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
            '(f32le prepare confirmed; trailing AAC pad; not consistent)',
      );
    },
  );
}

