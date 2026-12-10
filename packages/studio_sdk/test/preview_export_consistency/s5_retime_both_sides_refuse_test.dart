import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_media/studio_media.dart';
import 'package:studio_sdk/product_shell_program_audio_evaluator.dart';
import 'package:studio_sdk/s1_native_cpu_frame_source.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

/// Design §4.2: open retime only when video and audio share
/// `sourceTime = timelineOffset * rate`. Investigation (this knife):
/// - Video: `TimelineVideoGraph._clipPoint` already computes
///   `sourceStart + (time-start)*rate`; admission/S1 still refuse rate≠1.
/// - Audio: `sm_decode_audio` recipe is contiguous 1:1
///   `{startSample,sampleCount}` only — no rate field; `audio_pipeline`
///   / `prepareAudio` place decoded PCM 1:1; evaluator refuses rate≠1
///   before building segments. Constant-rate source mapping is therefore
///   **not** available on the audio side yet.
/// Keep both sides refusing. Do not open video alone. speed curve out of batch.
void main() {
  test('admitS5 and TimelineVideoGraph still refuse rate≠1', () {
    expect(
      () => admitS5ProgramScope(
        videoTrackCount: 1,
        clipRates: [Q.of(2)],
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

  test(
    'S1NativeCpuFrameSource refuses rate≠1 (video side not opened alone)',
    () async {
      final lib = Platform.environment['STUDIO_MEDIA_LIBRARY'];
      if (lib == null || lib.isEmpty || !File(lib).existsSync()) {
        fail('native libstudio_media.so required');
      }
      final root = Directory.systemTemp.createTempSync('s5-retime-v-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      final clip = File('${root.path}/c.mp4');
      final gen = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-y',
        '-f',
        'lavfi',
        '-i',
        'color=c=red:s=128x72:r=30:d=2',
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
        '-an',
        clip.path,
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
      // rate=2 with unchanged sourceRange → timeline duration = source/2.
      final srDur = Q.fromJson(
        Map<String, dynamic>.from(item['sourceRange']['duration'] as Map),
      );
      final trStart = Q.fromJson(
        Map<String, dynamic>.from(item['timelineRange']['start'] as Map),
      );
      final trDur = srDur / Q.of(2);
      item['timeMap'] = {
        'kind': 'linear',
        'rate': Q.of(2).toJson(),
      };
      item['timelineRange'] = {
        'start': trStart.toJson(),
        'duration': trDur.toJson(),
      };
      video['items'] = [item];
      // Sequence duration must cover the shortened clip.
      final seq = Map<String, dynamic>.from(json['sequences'][0] as Map);
      seq['duration'] = (trStart + trDur).toJson();
      json['sequences'] = [seq];
      final rated = ProjectDocument.fromJson(json);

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
      await expectLater(
        source(
          ProgramCompositorInput(
            snapshot: snapshot,
            deliveryFrameIndex: 0,
            limiterChoice: const ProgramLimiterChoice(enabled: false),
          ),
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'RETIME_RENDER_NOT_IMPLEMENTED',
          ),
        ),
      );
    },
  );

  test(
    'program audio evaluator refuses rate≠1 (audio has no rate mapping)',
    () async {
      final lib = Platform.environment['STUDIO_MEDIA_LIBRARY'];
      if (lib == null || lib.isEmpty || !File(lib).existsSync()) {
        fail('native libstudio_media.so required');
      }
      final root = Directory.systemTemp.createTempSync('s5-retime-a-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      final clip = File('${root.path}/av.mp4');
      final gen = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-y',
        '-f',
        'lavfi',
        '-i',
        'color=c=white:s=128x72:r=30:d=2',
        '-f',
        'lavfi',
        '-i',
        'sine=f=440:sample_rate=48000:d=2',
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
      // Match first video clip timeline end if present.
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
    },
  );
}
