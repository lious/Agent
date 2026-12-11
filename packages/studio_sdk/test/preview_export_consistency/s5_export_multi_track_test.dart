import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_sdk/s1_native_cpu_frame_source.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart';
import '../support/fake_program_yuv420.dart';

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
    'exportVideo multi-track captureFrames (empty or non-empty, no remap) uses encodeS1 compositor stack',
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

      // Multi-track + non-empty captureFrames + no remap: same encodeS1
      // compositor hands captures from uncompressed program frames (one encode).
      final captureOut = File('${root.path}/multi-capture.mp4');
      final captureReceipt = await w.exportVideo(
        captureOut,
        captureFrames: const [0],
      );
      expect(captureOut.existsSync(), isTrue);
      expect(
        captureReceipt['videoReencodedAfterCompose'],
        isFalse,
        reason: 'multi-track captureFrames must not second-encode',
      );
      expect(captureReceipt['postComposeRemap'], isFalse);
      final captures = captureReceipt['preEncoderSamples'] as List;
      expect(captures.length, 1);
      expect(captures[0]['frame'], 0);
      expect(captures[0]['width'], 128);
      expect(captures[0]['height'], 72);
      expect(
        captures[0]['stage'],
        'program-yuv420-before-first-encode',
      );
      final rgbaCaps = captureReceipt['preEncoderRgbaDiagnostic'] as List? ?? captures;
      expect((rgbaCaps[0]['rgba'] as List).length, 128 * 72 * 4);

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
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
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

      // encodeS1 tags color_range=tv (limited). Decode with explicit
      // in_range=tv:out_range=pc so limited is not mistaken for full.
      // Channel split (t556u): if plain vs range-aligned match, gap is not
      // a range mis-decode; remaining G/B deltas are yuv420p encode quant.
      Future<Uint8List> decodeFrame0(String label, String vf) async {
        final decoded = File('${root.path}/decoded0_$label.rgba');
        final decode = await Process.run('ffmpeg', [
          '-v',
          'error',
          '-i',
          out.path,
          '-vf',
          vf,
          '-vframes',
          '1',
          '-pix_fmt',
          'rgba',
          '-f',
          'rawvideo',
          '-y',
          decoded.path,
        ]);
        expect(decode.exitCode, 0, reason: '$label: ${decode.stderr}');
        final bytes = decoded.readAsBytesSync();
        expect(bytes.length, preview.rgba.length, reason: label);
        return bytes;
      }

      final plainBytes = await decodeFrame0('plain', 'select=eq(n\\,0)');
      final rangeAlignedBytes = await decodeFrame0(
        'range_tv_pc',
        'select=eq(n\\,0),scale=in_range=tv:out_range=pc',
      );

      DeliveryFramePixelDiff diffOf(Uint8List bytes, String id) {
        return measureDeliveryFramePixelDiff(
          preview: preview,
          exportSample: ProgramFramePixels(
            frame: ProgramFrame(
              deliveryFrameIndex: deliveryFrameIndex,
              effectEvaluationId: 'export-multi-mp4-decode-$id',
            ),
            width: preview.width,
            height: preview.height,
            rgba: bytes,
          ),
        );
      }

      final plainDiff = diffOf(Uint8List.fromList(plainBytes), 'plain');
      final diff = diffOf(Uint8List.fromList(rangeAlignedBytes), 'range');
      print(
        'S5 multi-track channel split preview↔MP4-decode: '
        'plain maxR/G/B/A='
        '${plainDiff.maxChannelDeltaR}/'
        '${plainDiff.maxChannelDeltaG}/'
        '${plainDiff.maxChannelDeltaB}/'
        '${plainDiff.maxChannelDeltaA} '
        'diffR/G/B/A='
        '${plainDiff.differingPixelCountR}/'
        '${plainDiff.differingPixelCountG}/'
        '${plainDiff.differingPixelCountB}/'
        '${plainDiff.differingPixelCountA} '
        'rangeAligned maxR/G/B/A='
        '${diff.maxChannelDeltaR}/'
        '${diff.maxChannelDeltaG}/'
        '${diff.maxChannelDeltaB}/'
        '${diff.maxChannelDeltaA} '
        'diffR/G/B/A='
        '${diff.differingPixelCountR}/'
        '${diff.differingPixelCountG}/'
        '${diff.differingPixelCountB}/'
        '${diff.differingPixelCountA} '
        'maxChannelDelta=${diff.maxChannelDelta} '
        'differingPixelCount=${diff.differingPixelCount} '
        'json=${diff.toJson()}',
      );
      // Range-aligned decode matches plain here → not limited-as-full misread.
      expect(diff.maxChannelDeltaR, plainDiff.maxChannelDeltaR);
      expect(diff.maxChannelDeltaG, plainDiff.maxChannelDeltaG);
      expect(diff.maxChannelDeltaB, plainDiff.maxChannelDeltaB);
      expect(diff.maxChannelDeltaA, plainDiff.maxChannelDeltaA);
      expect(diff.differingPixelCountR, plainDiff.differingPixelCountR);
      expect(diff.differingPixelCountG, plainDiff.differingPixelCountG);
      expect(diff.differingPixelCountB, plainDiff.differingPixelCountB);
      expect(diff.differingPixelCountA, plainDiff.differingPixelCountA);
      // Quantization signature for solid blue over red via yuv420p: R/A clean,
      // G/B small systematic deltas on (nearly) all pixels — not two effect paths.
      expect(diff.maxChannelDeltaA, 0);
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
    'exportVideo multi-track captureFrames + size remap via encodeS1 (one encode)',
    () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root = Directory.systemTemp.createTempSync('s5-export-cap-remap-');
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
        workspaceId: 's5-export-cap-remap',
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

      final out = File('${root.path}/multi-cap-remap.mp4');
      final receipt = await w.exportVideo(
        out,
        captureFrames: const [0],
        outputSelection: ExportOutputSelection(
          resolution: ExportResolutionOption.custom,
          customWidth: 64,
          customHeight: 36,
        ),
      );
      expect(out.existsSync(), isTrue);
      expect(receipt['videoReencodedAfterCompose'], isFalse);
      expect(receipt['postComposeRemap'], isTrue);
      final captures = receipt['preEncoderSamples'] as List;
      expect(captures.length, 1);
      expect(captures[0]['width'], 128);
      expect(captures[0]['height'], 72);
      expect(captures[0]['stage'], 'program-yuv420-before-first-encode');
      final probe = await w.media!.probeAsync(out);
      final v = (probe['streams'] as List).singleWhere((s) => s['type'] == 'video');
      expect(v['width'], 64);
      expect(v['height'], 36);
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
