import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_sdk/s1_native_cpu_frame_source.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

/// Knife: single-track + non-empty captureFrames + no remap + constant linear
/// rate≠1 must take encodeS1 (native target_ticks ignores clip rate).
/// Time-varying source proves sourceTime = timelineOffset * rate.
String? _lib() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  const fallback =
      '/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so';
  return File(fallback).existsSync() ? fallback : null;
}

Map<String, dynamic> _withConstantLinearRate(
  Map<String, dynamic> json, {
  required Q rate,
}) {
  final out = Map<String, dynamic>.from(json);
  final sequences = List<dynamic>.from(out['sequences'] as List);
  final seq = Map<String, dynamic>.from(sequences[0] as Map);
  final tracks = List<dynamic>.from(seq['tracks'] as List);
  Q? end;
  for (var ti = 0; ti < tracks.length; ti++) {
    final t = tracks[ti];
    if (t is! Map || t['kind'] != 'video') continue;
    final track = Map<String, dynamic>.from(t);
    final items = <Map<String, dynamic>>[];
    for (final raw in (track['items'] as List)) {
      final item = Map<String, dynamic>.from(raw as Map);
      final srDur = Q.fromJson(
        Map<String, dynamic>.from(item['sourceRange']['duration'] as Map),
      );
      final trStart = Q.fromJson(
        Map<String, dynamic>.from(item['timelineRange']['start'] as Map),
      );
      final trDur = srDur / rate;
      item['timeMap'] = {'kind': 'linear', 'rate': rate.toJson()};
      item['timelineRange'] = {
        'start': trStart.toJson(),
        'duration': trDur.toJson(),
      };
      items.add(item);
      final clipEnd = trStart + trDur;
      if (end == null || clipEnd > end) end = clipEnd;
    }
    track['items'] = items;
    tracks[ti] = track;
  }
  seq['tracks'] = tracks;
  if (end != null) seq['duration'] = end.toJson();
  sequences[0] = seq;
  out['sequences'] = sequences;
  return out;
}

bool _isRedDominant(Uint8List rgba) {
  final i = (rgba.length ~/ 8) * 4; // near-center sample
  return rgba[i] > rgba[i + 1] && rgba[i] > rgba[i + 2] && rgba[i] > 80;
}

bool _isBlueDominant(Uint8List rgba) {
  final i = (rgba.length ~/ 8) * 4;
  return rgba[i + 2] > rgba[i] && rgba[i + 2] > rgba[i + 1] && rgba[i + 2] > 80;
}

void main() {
  test(
    'exportVideo gate: constant linear rate≠1 forces encodeS1 with non-empty captureFrames',
    () {
      File? sdk;
      for (final path in [
        'lib/studio_sdk.dart',
        'packages/studio_sdk/lib/studio_sdk.dart',
      ]) {
        final f = File(path);
        if (f.existsSync()) {
          sdk = f;
          break;
        }
      }
      expect(sdk, isNotNull);
      final src = sdk!.readAsStringSync();
      final gateAt = src.indexOf('simpleS1UncompressedEncode');
      expect(gateAt, greaterThan(0));
      final gateWindow = src.substring(gateAt, gateAt + 360);
      expect(gateWindow.contains('captureFrames.isEmpty'), isTrue);
      expect(gateWindow.contains('postCompose.needsRemap'), isTrue);
      expect(gateWindow.contains('multiVideoTracks'), isTrue);
      expect(
        gateWindow.contains('hasConstantLinearNonUnitRate'),
        isTrue,
        reason:
            'rate≠1 single-track non-empty captureFrames must OR into encodeS1 gate',
      );
    },
  );

  test(
    'rate=2 single-track captureFrames (no remap) from encodeS1 uncompressed program frames',
    () async {
      final lib = _lib();
      if (lib == null) fail('native libstudio_media.so required');
      final root = Directory.systemTemp.createTempSync('s5-rate-cap-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      // 2s source: first half red, second half blue (time-varying — not solid).
      final clip = File('${root.path}/rb.mp4');
      final gen = await Process.run('ffmpeg', [
        '-v', 'error', '-y',
        '-f', 'lavfi', '-i', 'color=c=red:s=128x72:r=30:d=1',
        '-f', 'lavfi', '-i', 'color=c=blue:s=128x72:r=30:d=1',
        '-filter_complex',
        '[0:v][1:v]concat=n=2:v=1:a=0,'
            'setparams=color_primaries=bt709:color_trc=bt709:'
            'colorspace=bt709:range=limited',
        '-c:v', 'libx264', '-pix_fmt', 'yuv420p',
        '-color_primaries', 'bt709', '-color_trc', 'bt709',
        '-colorspace', 'bt709', '-color_range', 'tv',
        '-an', clip.path,
      ]);
      expect(gen.exitCode, 0, reason: '${gen.stderr}');

      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 's5-rate-cap',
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

      final ratedJson = _withConstantLinearRate(
        Map<String, dynamic>.from(w.current.toJson()),
        rate: Q.of(2),
      );
      final rated = ProjectDocument.fromJson(ratedJson);
      final canvas = ratedJson['sequences'][0]['canvas'] as Map;
      final cw = canvas['width'] as int;
      final ch = canvas['height'] as int;
      final fps = FrameRate(
        ratedJson['sequences'][0]['frameRate']['n'] as int,
        ratedJson['sequences'][0]['frameRate']['d'] as int,
      );
      final count = fps
          .frameIndex(
            Q.fromJson(
              Map<String, dynamic>.from(
                ratedJson['sequences'][0]['duration'] as Map,
              ),
            ),
            Rounding.tiesToEven,
          )
          .toInt();
      expect(count, greaterThan(10));

      // Timeline mid → sourceTime = mid * 2 → second half (blue).
      final midFrame = count ~/ 2;
      // Timeline start → sourceTime 0 → red.
      const startFrame = 0;

      final source = S1NativeCpuFrameSource(
        liveDocument: () => rated,
        previewDocumentAt: w.previewTimelineDocumentAt,
      );
      final compositor = S1ProgramCompositor(
        canvasWidth: cw,
        canvasHeight: ch,
        nativeFrameSource: source.call,
      );
      final snapshot = NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {},
        captionEntries: const [],
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
        fixedProjectJson: ratedJson,
      );

      Future<ProgramFramePixels> previewAt(int frame) => compositor.composePixels(
            ProgramCompositorInput(
              snapshot: snapshot,
              deliveryFrameIndex: frame,
              limiterChoice: const ProgramLimiterChoice(enabled: false),
            ),
          );

      final previewStart = await previewAt(startFrame);
      final previewMid = await previewAt(midFrame);
      expect(
        _isRedDominant(previewStart.rgba),
        isTrue,
        reason:
            'rate=2 frame0 must sample source start (red); '
            'R=${previewStart.rgba[0]} G=${previewStart.rgba[1]} B=${previewStart.rgba[2]}',
      );
      expect(
        _isBlueDominant(previewMid.rgba),
        isTrue,
        reason:
            'rate=2 mid timeline → sourceTime≈1s (blue); '
            'R=${previewMid.rgba[0]} G=${previewMid.rgba[1]} B=${previewMid.rgba[2]}',
      );

      final out = File('${root.path}/rate2-capture.mp4');
      final result = await encodeS1ProgramFrameSequence(
        compositor: compositor,
        snapshot: snapshot,
        frameCount: count,
        outputPath: out.absolute.path,
        fpsNum: fps.n,
        fpsDen: fps.d,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
        captureFrames: [startFrame, midFrame],
      );
      expect(result['videoReencodedAfterCompose'], isFalse);
      final captures = result['preEncoderSamples'] as List;
      expect(captures.length, 2);
      expect(captures[0]['stage'], 'program-rgba-before-first-encode');
      expect(captures[1]['stage'], 'program-rgba-before-first-encode');
      expect(captures[0]['frame'], startFrame);
      expect(captures[1]['frame'], midFrame);

      final capStart = Uint8List.fromList(
        (captures[0]['rgba'] as List).cast<int>(),
      );
      final capMid = Uint8List.fromList(
        (captures[1]['rgba'] as List).cast<int>(),
      );
      expect(_isRedDominant(capStart), isTrue);
      expect(_isBlueDominant(capMid), isTrue);

      // Same delivery frames: preview compositor vs encodeS1 uncompressed captures.
      expect(
        capStart,
        orderedEquals(previewStart.rgba),
        reason: 'encodeS1 capture frame0 must match preview program frame',
      );
      expect(
        capMid,
        orderedEquals(previewMid.rgba),
        reason: 'encodeS1 capture mid must match preview program frame',
      );
    },
  );
}
