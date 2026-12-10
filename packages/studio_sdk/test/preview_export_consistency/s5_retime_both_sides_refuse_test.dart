import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_media/studio_media.dart';
import 'package:studio_sdk/product_shell_program_audio_evaluator.dart';
import 'package:studio_sdk/s1_native_cpu_frame_source.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

/// Design §4.2: constant linear rate — video graph and program-audio prepare
/// share `sourceTime = timelineOffset * rate`. Piecewise / speed curve still
/// refused. Not a claim that preview-export are fully consistent.
String? _lib() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  const fallback =
      '/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so';
  return File(fallback).existsSync() ? fallback : null;
}

void main() {
  test('admitS5 allows rate=2 (linear)', () {
    expect(
      () => admitS5ProgramScope(
        videoTrackCount: 1,
        clipRates: [Q.of(2)],
      ),
      returnsNormally,
    );
  });

  test(
    'S1NativeCpuFrameSource accepts rate=2 and samples sourceTime=timeline*rate',
    () async {
      final lib = _lib();
      if (lib == null) fail('native libstudio_media.so required');
      final root = Directory.systemTemp.createTempSync('s5-retime-v-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      final clip = File('${root.path}/c.mp4');
      final gen = await Process.run('ffmpeg', [
        '-v', 'error', '-y',
        '-f', 'lavfi',
        '-i', 'color=c=red:s=128x72:r=30:d=2',
        '-vf',
        'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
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
        workspaceId: 's5-retime-v',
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

      final json = w.current.toJson();
      final tracks = json['sequences'][0]['tracks'] as List;
      final video = tracks.cast<Map>().firstWhere((t) => t['kind'] == 'video');
      final item = Map<String, dynamic>.from(
        (video['items'] as List).first as Map,
      );
      final srDur = Q.fromJson(
        Map<String, dynamic>.from(item['sourceRange']['duration'] as Map),
      );
      final trStart = Q.fromJson(
        Map<String, dynamic>.from(item['timelineRange']['start'] as Map),
      );
      final trDur = srDur / Q.of(2);
      item['timeMap'] = {'kind': 'linear', 'rate': Q.of(2).toJson()};
      item['timelineRange'] = {
        'start': trStart.toJson(),
        'duration': trDur.toJson(),
      };
      video['items'] = [item];
      final seq = Map<String, dynamic>.from(json['sequences'][0] as Map);
      seq['duration'] = (trStart + trDur).toJson();
      json['sequences'] = [seq];
      final rated = ProjectDocument.fromJson(json);

      // Graph maps timeline mid → source mid*rate.
      final graph = TimelineVideoGraph(rated);
      final mid = trStart + trDur / Q.of(2);
      final point = graph.sample(mid);
      expect(point.sourceTime, Q.fromJson(Map<String, dynamic>.from(item['sourceRange']['start'] as Map)) + (mid - trStart) * Q.of(2));

      final source = S1NativeCpuFrameSource(
        liveDocument: () => rated,
        previewDocumentAt: w.previewTimelineDocumentAt,
      );
      final snapshot = NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {},
        captionEntries: const [],
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
        fixedProjectJson: Map<String, dynamic>.from(rated.toJson()),
      );
      final frame = await source(
        ProgramCompositorInput(
          snapshot: snapshot,
          deliveryFrameIndex: 0,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      expect(frame.width, greaterThan(0));
      expect(frame.height, greaterThan(0));
      expect(frame.rgba.length, frame.width * frame.height * 4);
    },
  );

  test(
    'program audio evaluator accepts rate=2 and remaps waveform by same formula',
    () async {
      final lib = _lib();
      if (lib == null) fail('native libstudio_media.so required');
      final root = Directory.systemTemp.createTempSync('s5-retime-a-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      final clip = File('${root.path}/av.mp4');
      final gen = await Process.run('ffmpeg', [
        '-v', 'error', '-y',
        '-f', 'lavfi',
        '-i', 'color=c=white:s=128x72:r=30:d=2',
        '-f', 'lavfi',
        '-i', 'sine=f=440:sample_rate=48000:d=2',
        '-vf',
        'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
        '-c:v', 'libx264', '-pix_fmt', 'yuv420p',
        '-color_primaries', 'bt709', '-color_trc', 'bt709',
        '-colorspace', 'bt709', '-color_range', 'tv',
        '-c:a', 'aac', '-ar', '48000', '-ac', '2',
        '-shortest', clip.path,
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
        workspaceId: 's5-retime-a',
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

      final json = Map<String, dynamic>.from(w.current.toJson());
      final tracks = json['sequences'][0]['tracks'] as List;
      for (final t in tracks) {
        if (t is! Map || t['kind'] != 'video') continue;
        final items = (t['items'] as List).cast<Map>();
        if (items.isEmpty) continue;
        final item = Map<String, dynamic>.from(items.first);
        final srDur = Q.fromJson(
          Map<String, dynamic>.from(item['sourceRange']['duration'] as Map),
        );
        final trStart = Q.fromJson(
          Map<String, dynamic>.from(item['timelineRange']['start'] as Map),
        );
        final trDur = srDur / Q.of(2);
        item['timeMap'] = {'kind': 'linear', 'rate': Q.of(2).toJson()};
        item['timelineRange'] = {
          'start': trStart.toJson(),
          'duration': trDur.toJson(),
        };
        t['items'] = [item];
      }
      final seq = Map<String, dynamic>.from(json['sequences'][0] as Map);
      seq['duration'] = (json['sequences'][0]['tracks'] as List)
              .cast<Map>()
              .where((t) => t['kind'] == 'video')
              .expand((t) => (t['items'] as List).cast<Map>())
              .map(
                (i) =>
                    Q.fromJson(Map<String, dynamic>.from(i['timelineRange']['start'] as Map)) +
                    Q.fromJson(Map<String, dynamic>.from(i['timelineRange']['duration'] as Map)),
              )
              .fold<Q?>(null, (a, b) => a == null || b > a ? b : a)
              ?.toJson() ??
          seq['duration'];
      json['sequences'] = [seq];

      final media = NativeMedia.open(
        lib,
        Namespace('studio', 'local', 's5-retime-a'),
      );
      addTearDown(media.close);
      final evaluator = NativeProductShellProgramAudioEvaluator(
        media: media,
        resolveBlobFile: w.resolveBlob,
      );
      final prepDir = Directory('${root.path}/prep')..createSync();
      final eval = await evaluator.prepareProgramAudio(
        projectDocument: json,
        includeEmbeddedAudioInProgramAudio: true,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
        directory: prepDir.path,
      );
      expect(eval.sampleCount, greaterThan(1000));
      final bytes = File(eval.path).readAsBytesSync();
      expect(bytes.length, eval.sampleCount * 8);
      final prep = Float32List(eval.sampleCount * 2);
      final bd = ByteData.sublistView(bytes);
      var peak = 0.0;
      for (var i = 0; i < eval.sampleCount * 2; i++) {
        final v = bd.getFloat32(i * 4, Endian.little);
        prep[i] = v;
        if (v.abs() > peak) peak = v.abs();
      }
      expect(peak, greaterThan(0.001), reason: 'rate=2 prepare must not be silence');

      // Independent check: decode source PCM via same prepareAudio/sm_decode
      // path (rate=1 identity), then mapConstantRateStereoPcm(rate=2).
      final video = (json['sequences'][0]['tracks'] as List)
          .cast<Map>()
          .firstWhere((t) => t['kind'] == 'video');
      final item = Map<String, dynamic>.from(
        (video['items'] as List).cast<Map>().first,
      );
      final assetId = item['source']['id'] as String;
      final asset = (json['assets'] as List)
          .cast<Map>()
          .firstWhere((a) => a['id'] == assetId);
      final srcFile = await w.resolveBlob(asset['originalBlobHash'] as String);
      final fact = await media.probeAsync(srcFile);
      final audios = (fact['streams'] as List)
          .where((st) => st['type'] == 'audio')
          .toList();
      expect(audios, isNotEmpty);
      final raw = audios.single as Map;
      final origin =
          Q(BigInt.parse(raw['startPTS'] as String), BigInt.one) *
          Q.of(raw['timeBase']['n'] as int, raw['timeBase']['d'] as int);
      final decodeCount = sampleIndex(
        Q.fromJson(
          Map<String, dynamic>.from(item['sourceRange']['duration'] as Map),
        ),
        48000,
        Rounding.tiesToEven,
      ).toInt();
      final destCount = sampleIndex(
        Q.fromJson(
          Map<String, dynamic>.from(item['timelineRange']['duration'] as Map),
        ),
        48000,
        Rounding.tiesToEven,
      ).toInt();
      final srcPrepDir = Directory('${root.path}/src-prep')..createSync();
      final srcEval = await media.prepareAudioAsync({
        'directory': srcPrepDir.path,
        'sampleCount': decodeCount,
        'segments': [
          {
            'path': srcFile.absolute.path,
            'streamIndex': raw['index'],
            'destStart': 0,
            'sampleCount': decodeCount,
            'startSample': sampleIndex(
              origin +
                  Q.fromJson(
                    Map<String, dynamic>.from(
                      item['sourceRange']['start'] as Map,
                    ),
                  ),
              48000,
              Rounding.tiesToEven,
            ).toInt(),
            'busId': (json['sequences'][0] as Map)['masterBusId'],
            'rate': Q.of(1).toJson(),
          },
        ],
        'buses': json['audioBuses'],
        'masterId': (json['sequences'][0] as Map)['masterBusId'],
        'limiterChoice': {'enabled': false},
      });
      final srcBytes = File(srcEval['path'] as String).readAsBytesSync();
      expect(srcBytes.length, decodeCount * 8);
      final srcPcm = Float32List(decodeCount * 2);
      final srcBd = ByteData.sublistView(srcBytes);
      for (var i = 0; i < srcPcm.length; i++) {
        srcPcm[i] = srcBd.getFloat32(i * 4, Endian.little);
      }
      final mapped = mapConstantRateStereoPcm(
        source: srcPcm,
        destFrames: destCount,
        rate: Q.of(2),
      );
      final compareN =
          destCount < eval.sampleCount ? destCount : eval.sampleCount;
      var maxAbs = 0.0;
      var sumAbs = 0.0;
      var mappedPeak = 0.0;
      for (var i = 0; i < compareN * 2; i++) {
        final d = (prep[i] - mapped[i]).abs();
        if (d > maxAbs) maxAbs = d;
        sumAbs += d;
        if (mapped[i].abs() > mappedPeak) mappedPeak = mapped[i].abs();
      }
      final meanAbs = sumAbs / (compareN * 2);
      // ignore: avoid_print
      print(
        'AUDIO_RATE2_FORMULA compareN=$compareN maxAbs=$maxAbs meanAbs=$meanAbs '
        'prepPeak=$peak mappedPeak=$mappedPeak',
      );
      expect(mappedPeak, greaterThan(0.001));
      // Same decoder + same formula: expect near-exact (bus/gain unity).
      expect(
        meanAbs,
        lessThan(1e-5),
        reason: 'prepare must equal mapConstantRateStereoPcm on same source PCM',
      );
      expect(maxAbs, lessThan(1e-4));
    },
  );

  test('program audio evaluator refuses non-linear timeMap kind', () async {
    final lib = _lib();
    if (lib == null) fail('native libstudio_media.so required');
    final root = Directory.systemTemp.createTempSync('s5-retime-pw-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    final clip = File('${root.path}/av.mp4');
    final gen = await Process.run('ffmpeg', [
      '-v', 'error', '-y',
      '-f', 'lavfi', '-i', 'color=c=blue:s=128x72:r=30:d=1',
      '-f', 'lavfi', '-i', 'sine=f=440:sample_rate=48000:d=1',
      '-c:v', 'libx264', '-pix_fmt', 'yuv420p',
      '-c:a', 'aac', '-ar', '48000', '-ac', '2', '-shortest', clip.path,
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
      workspaceId: 's5-retime-pw',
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
    final json = Map<String, dynamic>.from(w.current.toJson());
    final tracks = json['sequences'][0]['tracks'] as List;
    for (final t in tracks) {
      if (t is! Map || t['kind'] != 'video') continue;
      final items = (t['items'] as List).cast<Map>();
      if (items.isEmpty) continue;
      final item = Map<String, dynamic>.from(items.first);
      final dur = Q.fromJson(
        Map<String, dynamic>.from(item['timelineRange']['duration'] as Map),
      );
      // Bypass ProjectDocument schema: evaluator takes raw map.
      item['timeMap'] = {
        'kind': 'piecewise',
        'rate': Q.of(1).toJson(),
        'knots': [
          {'u': Q.of(0).toJson(), 'v': Q.of(0).toJson()},
          {'u': dur.toJson(), 'v': dur.toJson()},
        ],
        'interpolation': 'linear',
      };
      t['items'] = [item];
    }
    final media = NativeMedia.open(
      lib,
      Namespace('studio', 'local', 's5-retime-pw'),
    );
    addTearDown(media.close);
    final evaluator = NativeProductShellProgramAudioEvaluator(
      media: media,
      resolveBlobFile: w.resolveBlob,
    );
    final prepDir = Directory('${root.path}/prep')..createSync();
    await expectLater(
      evaluator.prepareProgramAudio(
        projectDocument: json,
        includeEmbeddedAudioInProgramAudio: true,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
        directory: prepDir.path,
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'RETIME_RENDER_NOT_IMPLEMENTED',
        ),
      ),
    );
  });
}
