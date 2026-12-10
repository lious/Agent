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
/// Behavioral path must call real [StudioWorkspace.exportVideo].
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

ClipboardPayload _ratedClipboard(
  ProjectDocument project,
  String clipId, {
  required Q rate,
}) {
  final payload = buildClipboard(project, [clipId]);
  final body = Map<String, dynamic>.from(payload.toJson())..remove('hash');
  final clips = <Map<String, dynamic>>[];
  for (final raw in body['clips'] as List) {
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
    clips.add(item);
  }
  body['clips'] = clips;
  return ClipboardPayload.fromJson({...body, 'hash': contentHash(body)});
}

void _applyConstantLinearRateToWorkspace(
  StudioWorkspace w, {
  required Q rate,
}) {
  final video = (w.current.toJson()['sequences'][0]['tracks'] as List)
      .cast<Map>()
      .firstWhere((t) => t['kind'] == 'video');
  final items = (video['items'] as List).cast<Map>();
  expect(items, isNotEmpty);
  final clipId = items.first['id'] as String;
  final payload = _ratedClipboard(w.current, clipId, rate: rate);
  w.edit(
    DeleteClip(clipId, ripple: true),
    expectedRevision: w.current.revision,
  );
  w.edit(
    PasteClips(payload, at: Q.of(0)),
    expectedRevision: w.current.revision,
  );
  final after = (w.current.toJson()['sequences'][0]['tracks'] as List)
      .cast<Map>()
      .firstWhere((t) => t['kind'] == 'video');
  final rated = (after['items'] as List).cast<Map>().singleWhere(
        (c) => c['source'] != null,
      );
  expect(
    Q.fromJson(Map<String, dynamic>.from(rated['timeMap']['rate'] as Map)),
    rate,
  );
}

bool _isRedDominant(Uint8List rgba) {
  final i = (rgba.length ~/ 8) * 4; // near-center sample
  return rgba[i] > rgba[i + 1] && rgba[i] > rgba[i + 2] && rgba[i] > 80;
}

bool _isBlueDominant(Uint8List rgba) {
  final i = (rgba.length ~/ 8) * 4;
  return rgba[i + 2] > rgba[i] && rgba[i + 2] > rgba[i + 1] && rgba[i + 2] > 80;
}

Future<File> _redBlueClip(Directory root, {required bool withAudio}) async {
  final clip = File('${root.path}/rb${withAudio ? '-av' : ''}.mp4');
  final args = <String>[
    '-v', 'error', '-y',
    '-f', 'lavfi', '-i', 'color=c=red:s=128x72:r=30:d=1',
    '-f', 'lavfi', '-i', 'color=c=blue:s=128x72:r=30:d=1',
  ];
  if (withAudio) {
    args.addAll([
      '-f', 'lavfi', '-i', 'sine=f=440:sample_rate=48000:d=2',
      '-filter_complex',
      '[0:v][1:v]concat=n=2:v=1:a=0,'
          'setparams=color_primaries=bt709:color_trc=bt709:'
          'colorspace=bt709:range=limited[v]',
      '-map', '[v]', '-map', '2:a',
      '-c:v', 'libx264', '-pix_fmt', 'yuv420p',
      '-color_primaries', 'bt709', '-color_trc', 'bt709',
      '-colorspace', 'bt709', '-color_range', 'tv',
      '-c:a', 'aac', '-ar', '48000', '-ac', '2', '-shortest',
      clip.path,
    ]);
  } else {
    args.addAll([
      '-filter_complex',
      '[0:v][1:v]concat=n=2:v=1:a=0,'
          'setparams=color_primaries=bt709:color_trc=bt709:'
          'colorspace=bt709:range=limited',
      '-c:v', 'libx264', '-pix_fmt', 'yuv420p',
      '-color_primaries', 'bt709', '-color_trc', 'bt709',
      '-colorspace', 'bt709', '-color_range', 'tv',
      '-an', clip.path,
    ]);
  }
  final gen = await Process.run('ffmpeg', args);
  expect(gen.exitCode, 0, reason: '${gen.stderr}');
  return clip;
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

      final clip = await _redBlueClip(root, withAudio: false);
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

      final midFrame = count ~/ 2;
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

  test(
    'exportVideo rate=2 single-track captureFrames uses encodeS1 program-rgba '
    '(real exportVideo call)',
    () async {
      final lib = _lib();
      if (lib == null) fail('native libstudio_media.so required');
      final root = Directory.systemTemp.createTempSync('s5-rate-export-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final clip = await _redBlueClip(root, withAudio: false);
      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 's5-rate-export',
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
      _applyConstantLinearRateToWorkspace(w, rate: Q.of(2));

      final json = Map<String, dynamic>.from(w.current.toJson());
      final canvas = json['sequences'][0]['canvas'] as Map;
      final cw = canvas['width'] as int;
      final ch = canvas['height'] as int;
      final fps = FrameRate(
        json['sequences'][0]['frameRate']['n'] as int,
        json['sequences'][0]['frameRate']['d'] as int,
      );
      final count = fps
          .frameIndex(
            Q.fromJson(
              Map<String, dynamic>.from(
                json['sequences'][0]['duration'] as Map,
              ),
            ),
            Rounding.tiesToEven,
          )
          .toInt();
      expect(count, greaterThan(10));
      final midFrame = count ~/ 2;
      const startFrame = 0;

      final rated = w.current;
      final compositor = S1ProgramCompositor(
        canvasWidth: cw,
        canvasHeight: ch,
        nativeFrameSource: S1NativeCpuFrameSource(
          liveDocument: () => rated,
          previewDocumentAt: w.previewTimelineDocumentAt,
        ).call,
      );
      final snapshot = NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {},
        captionEntries: const [],
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
        fixedProjectJson: json,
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
      expect(_isRedDominant(previewStart.rgba), isTrue);
      expect(_isBlueDominant(previewMid.rgba), isTrue);

      final out = File('${root.path}/export-rate2-capture.mp4');
      final receipt = await w.exportVideo(
        out,
        captureFrames: [startFrame, midFrame],
      );
      expect(out.existsSync(), isTrue);
      expect(receipt['videoReencodedAfterCompose'], isFalse);
      expect(receipt['postComposeRemap'], isFalse);
      final captures = receipt['preEncoderSamples'] as List;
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
      expect(
        capStart,
        orderedEquals(previewStart.rgba),
        reason: 'exportVideo capture frame0 must match preview program frame',
      );
      expect(
        capMid,
        orderedEquals(previewMid.rgba),
        reason: 'exportVideo capture mid must match preview program frame',
      );
    },
  );

  test(
    'exportVideo rate=1 single-track captureFrames stays native '
    'actual-yuv420-before-encoder',
    () async {
      final lib = _lib();
      if (lib == null) fail('native libstudio_media.so required');
      final root = Directory.systemTemp.createTempSync('s5-rate1-export-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final clip = await _redBlueClip(root, withAudio: false);
      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 's5-rate1-export',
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
      final rate = Q.fromJson(
        Map<String, dynamic>.from(
          ((w.current.toJson()['sequences'][0]['tracks'] as List)
                      .cast<Map>()
                      .firstWhere((t) => t['kind'] == 'video')['items']
                  as List)
              .cast<Map>()
              .first['timeMap']['rate'] as Map,
        ),
      );
      expect(rate, Q.of(1));

      final out = File('${root.path}/export-rate1-capture.mp4');
      final receipt = await w.exportVideo(out, captureFrames: const [0]);
      expect(receipt['videoReencodedAfterCompose'], isFalse);
      expect(receipt['postComposeRemap'], isFalse);
      final captures = receipt['preEncoderSamples'] as List;
      expect(captures.length, 1);
      expect(
        captures[0]['stage'],
        'actual-yuv420-before-encoder',
        reason: 'rate=1 single-track non-empty capture without remap stays native',
      );
    },
  );

  test(
    'exportVideo rate=2 muxes program PCM; decoded AAC vs preview prepare '
    '(AAC pad distinct; not formula self-compare)',
    () async {
      final lib = _lib();
      if (lib == null) fail('native libstudio_media.so required');
      final root = Directory.systemTemp.createTempSync('s5-rate-audio-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final clip = await _redBlueClip(root, withAudio: true);
      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 's5-rate-audio',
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
      _applyConstantLinearRateToWorkspace(w, rate: Q.of(2));

      final media = NativeMedia.open(
        lib,
        Namespace('studio', 'local', 's5-rate-audio'),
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
      expect(previewEval.sampleCount, greaterThan(1000));
      final prepBytes = File(previewEval.path).readAsBytesSync();
      expect(prepBytes.length, previewEval.sampleCount * 8);

      final out = File('${root.path}/export-rate2-audio.mp4');
      final receipt = await w.exportVideo(
        out,
        captureFrames: const [0],
        includeEmbeddedAudio: true,
        includeEmbeddedAudioInProgramAudio: true,
      );
      expect(out.existsSync(), isTrue);
      expect(receipt['videoReencodedAfterCompose'], isFalse);
      expect(
        (receipt['preEncoderSamples'] as List).single['stage'],
        'program-rgba-before-first-encode',
      );
      expect(receipt['audio'], 'aac');
      expect(receipt['audioSamples'], previewEval.sampleCount);

      final decoded = File('${root.path}/export-decoded.f32');
      final dec = await Process.run('ffmpeg', [
        '-v', 'error', '-i', out.path,
        '-vn', '-f', 'f32le', '-ac', '2', '-ar', '48000',
        '-y', decoded.path,
      ]);
      expect(dec.exitCode, 0, reason: '${dec.stderr}');
      final decBytes = decoded.readAsBytesSync();
      expect(decBytes.length % 8, 0);
      final prepFrames = prepBytes.length ~/ 8;
      final decFrames = decBytes.length ~/ 8;
      final frameDelta = decFrames - prepFrames;
      // AAC 1024-frame pad: ceil(N/1024)*1024 - N for this fixture.
      final expectedPad = ((prepFrames + 1023) ~/ 1024) * 1024 - prepFrames;
      // ignore: avoid_print
      print(
        'EXPORTVIDEO_RATE2_AUDIO prepFrames=$prepFrames decFrames=$decFrames '
        'frameDelta=$frameDelta expectedPad=$expectedPad '
        'audioSamples=${receipt['audioSamples']}',
      );
      expect(
        frameDelta,
        expectedPad,
        reason: 'decoded AAC longer by trailing 1024-aligned pad, not content',
      );

      final prepBd = ByteData.sublistView(prepBytes);
      final decBd = ByteData.sublistView(decBytes);
      final compareN = prepFrames;
      var maxAbs = 0.0;
      var sumAbs = 0.0;
      var signalPeak = 0.0;
      var tailPeak = 0.0;
      for (var i = 0; i < compareN * 2; i++) {
        final a = prepBd.getFloat32(i * 4, Endian.little);
        final b = decBd.getFloat32(i * 4, Endian.little);
        final d = (a - b).abs();
        if (d > maxAbs) maxAbs = d;
        sumAbs += d;
        if (a.abs() > signalPeak) signalPeak = a.abs();
      }
      for (var i = compareN; i < decFrames; i++) {
        for (var c = 0; c < 2; c++) {
          final v = decBd.getFloat32(i * 8 + c * 4, Endian.little).abs();
          if (v > tailPeak) tailPeak = v;
        }
      }
      final meanAbs = sumAbs / (compareN * 2);
      // ignore: avoid_print
      print(
        'EXPORTVIDEO_RATE2_AUDIO_PCM compareN=$compareN maxAbs=$maxAbs '
        'meanAbs=$meanAbs signalPeak=$signalPeak tailPeak=$tailPeak',
      );
      expect(signalPeak, greaterThan(0.001));
      expect(
        tailPeak,
        lessThan(signalPeak * 0.05),
        reason: 'AAC trailing pad must be near-silent vs signal',
      );
      // Lossy AAC vs prepare: record numbers; do NOT claim preview=export match
      // from same-formula self-compare. Wide sanity only.
      expect(maxAbs, lessThan(1.0));
      expect(meanAbs, lessThan(0.25));
    },
  );
}
