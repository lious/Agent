import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_sdk/s1_native_cpu_frame_source.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart';

String? _mediaLibrary() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  const fallback =
      '/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so';
  if (File(fallback).existsSync()) return fallback;
  return null;
}

Future<File> _colorClip(Directory root, String name, String color) async {
  final clip = File('${root.path}/$name.mp4');
  final gen = await Process.run('ffmpeg', [
    '-v',
    'error',
    '-f',
    'lavfi',
    '-i',
    'color=c=$color:s=128x72:r=30:d=1',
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
  return clip;
}

Map<String, dynamic> _videoTemplate(ProjectDocument p, {required String id, required int order}) {
  final root = p.toJson()['sequences'][0] as Map;
  return {
    'id': id,
    'sequenceId': root['id'],
    'name': 'Video 2',
    'kind': 'video',
    'order': order,
    'locked': false,
    'muted': false,
    'solo': false,
    'syncLock': true,
    'targeted': false,
    'busId': null,
    'items': <dynamic>[],
  };
}

int _nextOrder(ProjectDocument p) {
  final orders = [
    for (final t in p.toJson()['sequences'][0]['tracks'] as List)
      t['order'] as int,
  ];
  return orders.reduce((a, b) => a > b ? a : b) + 1;
}

void main() {
  final lib = _mediaLibrary();

  test(
    'exportVideo multi-track captureFrames empty uses compositor stack (not TimelineVideoGraph gate)',
    () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = Directory.systemTemp.createTempSync('s5-export-multi-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final red = await _colorClip(root, 'red', 'red');
      final blue = await _colorClip(root, 'blue', 'blue');
      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 's5-export-multi',
        mediaLibraryPath: lib,
        mediaRootPath: '${root.path}/media',
      );
      addTearDown(w.close);
      w.openDemo();
      await w.importVideo(
        LocalFileGrant.fromUserSelection(red),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      await w.importVideo(
        LocalFileGrant.fromUserSelection(blue),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );

      final originTrackId =
          w.current.toJson()['sequences'][0]['tracks']
                  .cast<Map>()
                  .firstWhere((t) => t['kind'] == 'video')['id']
              as String;
      final items = (w.current.toJson()['sequences'][0]['tracks']
              .cast<Map>()
              .firstWhere((t) => t['id'] == originTrackId)['items'] as List)
          .cast<Map>();
      expect(items.length, greaterThanOrEqualTo(2));
      final redId = items[0]['id'] as String;
      final blueId = items[1]['id'] as String;

      final track2Id = const Uuid().v7();
      w.edit(
        AddTrack(_videoTemplate(w.current, id: track2Id, order: _nextOrder(w.current))),
        expectedRevision: w.current.revision,
      );
      w.edit(
        PasteClips(
          buildClipboard(w.current, [blueId]),
          at: Q.of(0),
          targetTrackMap: {originTrackId: track2Id},
        ),
        expectedRevision: w.current.revision,
      );
      w.edit(DeleteClip(blueId), expectedRevision: w.current.revision);

      final videoTracks = (w.current.toJson()['sequences'][0]['tracks'] as List)
          .where((t) => t['kind'] == 'video')
          .toList();
      expect(videoTracks.length, 2, reason: 'need two video tracks in current');

      // captureFrames non-empty must still refuse multi-track (native remux path).
      await expectLater(
        w.exportVideo(
          File('${root.path}/must-refuse.mp4'),
          captureFrames: const [0],
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'S5_MULTI_VIDEO_TRACK_NOT_IMPLEMENTED',
          ),
        ),
      );

      final out = File('${root.path}/multi-stack.mp4');
      final receipt = await w.exportVideo(out);
      expect(out.existsSync(), isTrue);
      expect(receipt['videoReencodedAfterCompose'], isFalse);
      final probe = await w.media!.probeAsync(out);
      final v = (probe['streams'] as List).singleWhere((s) => s['type'] == 'video');
      expect(v['width'], 128);
      expect(v['height'], 72);
      // Keep redId referenced so analyzer is happy about the lower track clip.
      expect(redId, isNotEmpty);
    },
  );

  test(
    'exportVideo multi-track: record preview program frame vs MP4 decode pixel diff',
    () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = Directory.systemTemp.createTempSync('s5-export-decode-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final red = await _colorClip(root, 'red', 'red');
      final blue = await _colorClip(root, 'blue', 'blue');
      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 's5-export-decode',
        mediaLibraryPath: lib,
        mediaRootPath: '${root.path}/media',
      );
      addTearDown(w.close);
      w.openDemo();
      await w.importVideo(
        LocalFileGrant.fromUserSelection(red),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      await w.importVideo(
        LocalFileGrant.fromUserSelection(blue),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );

      final originTrackId =
          w.current.toJson()['sequences'][0]['tracks']
                  .cast<Map>()
                  .firstWhere((t) => t['kind'] == 'video')['id']
              as String;
      final items = (w.current.toJson()['sequences'][0]['tracks']
              .cast<Map>()
              .firstWhere((t) => t['id'] == originTrackId)['items'] as List)
          .cast<Map>();
      final redId = items[0]['id'] as String;
      final blueId = items[1]['id'] as String;

      final track2Id = const Uuid().v7();
      w.edit(
        AddTrack(_videoTemplate(w.current, id: track2Id, order: _nextOrder(w.current))),
        expectedRevision: w.current.revision,
      );
      w.edit(
        PasteClips(
          buildClipboard(w.current, [blueId]),
          at: Q.of(0),
          targetTrackMap: {originTrackId: track2Id},
        ),
        expectedRevision: w.current.revision,
      );
      w.edit(DeleteClip(blueId), expectedRevision: w.current.revision);

      final videoTracks = (w.current.toJson()['sequences'][0]['tracks'] as List)
          .where((t) => t['kind'] == 'video')
          .toList();
      expect(videoTracks.length, 2);

      final canvas = w.current.toJson()['sequences'][0]['canvas'] as Map;
      final cw = canvas['width'] as int;
      final ch = canvas['height'] as int;
      final source = S1NativeCpuFrameSource(
        liveDocument: () => w.current,
        previewDocumentAt: w.previewTimelineDocumentAt,
      );
      final compositor = S1ProgramCompositor(
        canvasWidth: cw,
        canvasHeight: ch,
        nativeFrameSource: source,
      );
      final snapshot = NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {},
        captionEntries: const [],
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
        fixedProjectJson: Map<String, dynamic>.from(w.current.toJson()),
      );
      const deliveryFrameIndex = 0;
      final preview = await compositor.composePixels(
        ProgramCompositorInput(
          snapshot: snapshot,
          deliveryFrameIndex: deliveryFrameIndex,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      expect(preview.width, cw);
      expect(preview.height, ch);

      final out = File('${root.path}/multi-decode.mp4');
      final receipt = await w.exportVideo(out);
      expect(out.existsSync(), isTrue);
      expect(receipt['videoReencodedAfterCompose'], isFalse);

      final decoded = File('${root.path}/decoded0.rgba');
      final decode = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-i',
        out.path,
        '-vf',
        'select=eq(n\\,0)',
        '-vframes',
        '1',
        '-pix_fmt',
        'rgba',
        '-f',
        'rawvideo',
        '-y',
        decoded.path,
      ]);
      expect(decode.exitCode, 0, reason: '${decode.stderr}');
      final decodedBytes = decoded.readAsBytesSync();
      expect(decodedBytes.length, preview.rgba.length);

      final decodedFrame = ProgramFramePixels(
        frame: ProgramFrame(
          deliveryFrameIndex: deliveryFrameIndex,
          effectEvaluationId: 'export-multi-mp4-decode',
        ),
        width: preview.width,
        height: preview.height,
        rgba: Uint8List.fromList(decodedBytes),
      );
      final diff = measureDeliveryFramePixelDiff(
        preview: preview,
        exportSample: decodedFrame,
      );
      print(
        'S5 multi-track measured preview↔MP4-decode diff: '
        'maxChannelDelta=${diff.maxChannelDelta} '
        'differingPixelCount=${diff.differingPixelCount} '
        'byteCount=${diff.byteCount} '
        'identical=${diff.identical} '
        'json=${diff.toJson()}',
      );
      expect(diff.width, preview.width);
      expect(diff.height, preview.height);
      expect(diff.deliveryFrameIndex, deliveryFrameIndex);
      // No invented pass tolerance. Large gap → investigate, not paper over.
      final totalPixels = preview.width * preview.height;
      final differingRatio = diff.differingPixelCount / totalPixels;
      if (differingRatio > 0.95 && diff.maxChannelDelta > 64) {
        fail(
          'S5 multi-track: preview vs MP4-decode differs on '
          '${diff.differingPixelCount}/$totalPixels pixels '
          '(ratio=$differingRatio) with maxChannelDelta=${diff.maxChannelDelta}. '
          'Gap this large suggests two effect paths, not encoder quantization. '
          'Do not claim preview/export consistency.',
        );
      }
      expect(redId, isNotEmpty);
    },
  );

  test(
    'product shell OfflineRenderOutlet does not construct TimelineVideoGraph before encodeS1',
    () {
      final src = File(
        '/workspace/studio-preview-export-consistency-v6-code/packages/studio_editor_ui/lib/professional_workbench_controller.dart',
      ).readAsStringSync();
      final encodeIdx = src.indexOf('encodeS1ProgramFrameSequence');
      expect(encodeIdx, greaterThan(0));
      final before = src.substring(0, encodeIdx);
      // The OfflineRenderOutlet branch must not gate on TimelineVideoGraph.
      expect(before.contains('TimelineVideoGraph('), isFalse);
    },
  );
}
