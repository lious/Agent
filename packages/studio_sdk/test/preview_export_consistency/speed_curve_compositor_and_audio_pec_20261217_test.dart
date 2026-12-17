import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_media/studio_media.dart';
import 'package:studio_sdk/product_shell_program_audio_evaluator.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import '../support/capture_export_program_pcm.dart';

/// G3 speed-curve compositor + program-audio PEC (plan 2026-12-17).
/// Linux only. Preview/export remain inconsistent overall.

String? _lib() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  const preferred =
      '/workspace/agent-foundation-20261125/native/studio_media/build/libstudio_media.so';
  if (File(preferred).existsSync()) return preferred;
  const fallback =
      '/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so';
  return File(fallback).existsSync() ? fallback : null;
}

ProgramYuv420Pixels _yuvFromCapture(Map cap) => ProgramYuv420Pixels(
      frame: const ProgramFrame(
        deliveryFrameIndex: 0,
        effectEvaluationId: 'encode-s1-pre-encoder',
      ),
      width: cap['width'] as int,
      height: cap['height'] as int,
      y: Uint8List.fromList(List<int>.from(cap['y'] as List)),
      u: Uint8List.fromList(List<int>.from(cap['u'] as List)),
      v: Uint8List.fromList(List<int>.from(cap['v'] as List)),
    );

Future<ProgramFramePixels> _monitorDisplay(
  StudioWorkspace w,
  Map<String, dynamic> d, {
  required int deliveryFrameIndex,
  CaptionCoverageForCaption? coverageForCaption,
}) async {
  final seq = (d['sequences'] as List).first as Map;
  final media = w.media!;
  final compositor = S1ProgramCompositor(
    canvasWidth: seq['canvas']['width'] as int,
    canvasHeight: seq['canvas']['height'] as int,
    coverageForCaption: coverageForCaption,
    nativeFrameSource: S1NativeCpuFrameSource(
      liveDocument: () => w.current,
      previewDocumentAt: w.previewTimelineDocumentAt,
      admitPictureSamplingDocument: w.admitWorkbenchMediaForPictureSampling,
    ).call,
    rgbaToYuv420: media.convertProgramRgbaToYuv420,
    yuv420ToDisplayRgba: media.previewProgramYuv420,
    sequenceFps: FrameRate(seq['frameRate']['n'], seq['frameRate']['d']),
  );
  final yuv = await compositor.composeProgramYuv420(
    ProgramCompositorInput(
      snapshot: NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {},
        captionEntries: captionEntriesFromProjectJson(d),
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
        fixedProjectJson: Map<String, dynamic>.from(d),
      ),
      deliveryFrameIndex: deliveryFrameIndex,
      limiterChoice: const ProgramLimiterChoice(enabled: false),
    ),
  );
  return media.previewProgramYuv420(yuv, maxLongEdge: 0);
}

CaptionCoverageForCaption? _coverageFromEnvFont() {
  final path = Platform.environment['STUDIO_CAPTION_FONT'];
  if (path == null || path.isEmpty || !File(path).existsSync()) return null;
  return coverageForCaptionFromFontBytes(
    fontBytes: File(path).readAsBytesSync(),
    fontRef: 'font:demo-latin',
  );
}

StudioWorkspace _open(Directory root, String lib, String id) =>
    StudioWorkspace.open(
      profile: AppProfile(
        appId: 'studio',
        region: 'local',
        features: {'project.metadata', 'media.local'},
      ),
      databasePath: '${root.path}/$id-db',
      tenantId: 'local',
      workspaceId: id,
      mediaLibraryPath: lib,
      mediaRootPath: '${root.path}/$id-media',
    );

/// 2s source: 1s red + 1s blue, with stereo sine.
Future<File> _redBlueAv(Directory root, {String name = 'rb-av'}) async {
  final clip = File('${root.path}/$name.mp4');
  final r = await Process.run('ffmpeg', [
    '-v', 'error', '-y',
    '-f', 'lavfi', '-i', 'color=c=red:s=128x72:r=30:d=1',
    '-f', 'lavfi', '-i', 'color=c=blue:s=128x72:r=30:d=1',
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
  expect(r.exitCode, 0, reason: '${r.stderr}');
  return clip;
}

/// Ramp 0.5×→1.5× over 2s timeline → sourceDuration = 2 (matches media).
List<SpeedCurvePoint> get _rampPoints => [
      SpeedCurvePoint(Q.of(0), Q.of(1, 2)),
      SpeedCurvePoint(Q.of(2), Q.of(3, 2)),
    ];

Future<String> _importAndCurve(StudioWorkspace w, Directory root) async {
  final clip = await _redBlueAv(root);
  await w.importVideo(
    LocalFileGrant.fromUserSelection(clip),
    expectedRevision: w.current.revision,
    acknowledgeVideoOnly: true,
  );
  final items =
      (w.current.toJson()['sequences'][0]['tracks'][0]['items'] as List)
          .cast<Map>()
          .where((c) => c['source'] != null)
          .toList();
  expect(items, isNotEmpty);
  final clipId = items.first['id'] as String;
  final tr = Q.fromJson(
    Map<String, dynamic>.from(items.first['timelineRange']['duration'] as Map),
  );
  expect(tr, Q.of(2), reason: 'imported clip timeline should be 2s');
  w.setSpeedCurve(
    clipId,
    _rampPoints,
    expectedRevision: w.current.revision,
  );
  expect(speedCurveEffects(w.current.toJson()), hasLength(1));
  expect(
    w.current.toJson()['requiredFeatures'],
    contains(speedCurveRequiredFeature),
  );
  // Mid timeline u=1 → v=0.75 (still in red half); proves curve ≠ average.
  expect(SpeedCurveMap.fromPoints(_rampPoints).sourceAt(Q.of(1)), Q.of(3, 4));
  return clipId;
}

bool _bytesEqual(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

({int firstDiff, int differingSamples}) _pcmDiff(Uint8List a, Uint8List b) {
  final n = a.length < b.length ? a.length : b.length;
  final ba = ByteData.sublistView(a);
  final bb = ByteData.sublistView(b);
  var first = -1;
  var samples = 0;
  final floats = n ~/ 4;
  for (var i = 0; i < floats; i++) {
    final fa = ba.getFloat32(i * 4, Endian.host);
    final fb = bb.getFloat32(i * 4, Endian.host);
    if ((fa - fb).abs() > 0) {
      if (first < 0) first = i;
      samples++;
    }
  }
  if (a.length != b.length && first < 0) first = floats;
  return (firstDiff: first, differingSamples: samples);
}

void main() {
  final lib = _lib();

  test(
    'speed curve: monitor vs encodeS1 preview_pixels 0-diff on ramp frames',
    () async {
      if (lib == null) fail('set STUDIO_MEDIA_LIBRARY to libstudio_media.so');
      final root = Directory.systemTemp.createTempSync('g3-comp-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      final w = _open(root, lib, 'g3-comp');
      addTearDown(w.close);
      w.openDemo();
      await _importAndCurve(w, root);

      // CAPTURE_LIMIT is 4.
      const frames = [0, 15, 30, 45];
      final exported = await w.exportVideo(
        File('${root.path}/out.mp4'),
        captureFrames: frames,
        includeEmbeddedAudio: true,
        includeEmbeddedAudioInProgramAudio: true,
      );
      final samples = exported['preEncoderSamples'] as List;
      expect(samples, hasLength(frames.length));

      for (var i = 0; i < frames.length; i++) {
        final pre = samples[i] as Map;
        final encodeDisplay = w.media!.previewProgramYuv420(
          _yuvFromCapture(pre),
          maxLongEdge: 0,
        );
        final monitorDisplay = await _monitorDisplay(
          w,
          w.current.toJson(),
          deliveryFrameIndex: frames[i],
        );
        expect(
          encodeDisplay.rgba,
          orderedEquals(monitorDisplay.rgba),
          reason: 'frame=${frames[i]}',
        );
      }
    },
  );

  test(
    'speed curve program audio: prepareProgramAudio mix.f32 == export pre-AAC PCM',
    () async {
      if (lib == null) fail('set STUDIO_MEDIA_LIBRARY');
      final root = Directory.systemTemp.createTempSync('g3-audio-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      final w = _open(root, lib, 'g3-audio');
      addTearDown(w.close);
      w.openDemo();
      await _importAndCurve(w, root);

      final clip = (w.current.toJson()['sequences'][0]['tracks'][0]['items']
              as List)
          .cast<Map>()
          .firstWhere((c) => c['source'] != null);
      final fields = officialClipGainForAudioSegment(
        w.current.toJson(),
        Map<String, dynamic>.from(clip),
      );
      expect(fields['speedCurvePoints'], isNotNull);
      expect((fields['speedCurvePoints'] as List).length, 2);

      final media = NativeMedia.open(
        lib,
        Namespace('studio', 'local', 'g3-audio'),
      );
      addTearDown(media.close);
      final evaluator = NativeProductShellProgramAudioEvaluator(
        media: media,
        resolveBlobFile: w.resolveBlob,
      );
      final prepDir = Directory('${root.path}/prep')..createSync();
      final preview = await evaluator.prepareProgramAudio(
        projectDocument: Map<String, dynamic>.from(w.current.toJson()),
        includeEmbeddedAudioInProgramAudio: true,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
        directory: prepDir.path,
      );
      final previewBytes = File(preview.path).readAsBytesSync();
      expect(preview.sampleCount, greaterThan(0));
      expect(previewBytes.length, preview.sampleCount * 8);

      final out = File('${root.path}/export.mp4');
      late Map<String, dynamic> receipt;
      receipt = await w.exportVideo(
        out,
        captureFrames: const [0],
        includeEmbeddedAudio: true,
        includeEmbeddedAudioInProgramAudio: true,
      );
      expect(receipt['audioSamples'], preview.sampleCount);

      final out2 = File('${root.path}/export2.mp4');
      final exportBytes = await captureExportProgramPcm(() async {
        receipt = await w.exportVideo(
          out2,
          captureFrames: const [0],
          includeEmbeddedAudio: true,
          includeEmbeddedAudioInProgramAudio: true,
        );
      }, expectedSamples: preview.sampleCount);

      expect(exportBytes.length, preview.sampleCount * 8);
      expect(
        File('${out2.path}.program48k.f32').existsSync(),
        isFalse,
        reason: 'product must not write destination.program48k.f32',
      );
      expect(receipt.containsKey('programAudioPcmPath'), isFalse);
      expect(
        _bytesEqual(previewBytes, exportBytes),
        isTrue,
        reason: () {
          final d = _pcmDiff(previewBytes, exportBytes);
          return 'preview vs export PCM must be bit-identical under same '
              'speedCurve (firstDiff=${d.firstDiff}, '
              'differing≈${d.differingSamples})';
        }(),
      );
    },
  );

  test(
    'speed curve + captions: font path 0-diff; no font → S1_CAPTIONS_UNSUPPORTED',
    () async {
      if (lib == null) fail('set STUDIO_MEDIA_LIBRARY');
      final root = Directory.systemTemp.createTempSync('g3-cap-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      final w = _open(root, lib, 'g3-cap');
      addTearDown(w.close);
      w.openDemo();
      await _importAndCurve(w, root);
      w.edit(
        SetCaptions(CaptionStore([
          CaptionCue('cap1', TimeRange(Q.of(0), Q.of(1)), 'CURVE'),
        ])),
        expectedRevision: w.current.revision,
      );

      final coverage = _coverageFromEnvFont();
      if (coverage == null) {
        await expectLater(
          () => w.exportVideo(File('${root.path}/refuse.mp4')),
          throwsA(
            isA<StudioException>().having(
              (e) => e.code,
              'code',
              'S1_CAPTIONS_UNSUPPORTED',
            ),
          ),
        );
        return;
      }

      final exported = await w.exportVideo(
        File('${root.path}/cap.mp4'),
        captureFrames: const [15],
      );
      final pre = (exported['preEncoderSamples'] as List).single as Map;
      final encodeDisplay = w.media!.previewProgramYuv420(
        _yuvFromCapture(pre),
        maxLongEdge: 0,
      );
      final monitorDisplay = await _monitorDisplay(
        w,
        w.current.toJson(),
        deliveryFrameIndex: 15,
        coverageForCaption: coverage,
      );
      expect(encodeDisplay.rgba, orderedEquals(monitorDisplay.rgba));
    },
  );

  test(
    'speed curve mutually excludes dissolve / luma wipe / push',
    () async {
      if (lib == null) fail('set STUDIO_MEDIA_LIBRARY');
      final root = Directory.systemTemp.createTempSync('g3-mutex-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      final w = _open(root, lib, 'g3-mutex');
      addTearDown(w.close);
      w.openDemo();

      final a = await _redBlueAv(
        Directory('${root.path}/a')..createSync(),
        name: 'a',
      );
      final b = await _redBlueAv(
        Directory('${root.path}/b')..createSync(),
        name: 'b',
      );
      await w.importVideo(
        LocalFileGrant.fromUserSelection(a),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      await w.importVideo(
        LocalFileGrant.fromUserSelection(b),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      final items =
          (w.current.toJson()['sequences'][0]['tracks'][0]['items'] as List)
              .cast<Map>()
              .where((c) => c['source'] != null)
              .toList();
      expect(items.length, greaterThanOrEqualTo(2));
      final leftId = items[0]['id'] as String;
      final rightId = items[1]['id'] as String;
      final leftDur = Q.fromJson(
        Map<String, dynamic>.from(items[0]['timelineRange']['duration'] as Map),
      );

      // Constant-rate curve (average 1) — still must block transitions.
      w.setSpeedCurve(
        leftId,
        [
          SpeedCurvePoint(Q.of(0), Q.of(1)),
          SpeedCurvePoint(leftDur, Q.of(1)),
        ],
        expectedRevision: w.current.revision,
      );

      expect(
        () => w.setPushTransition(
          leftId,
          rightId,
          Q.of(1, 5),
          Q.of(1, 5),
          expectedRevision: w.current.revision,
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'UNSUPPORTED_EDIT_TECHNIQUE',
          ),
        ),
      );

      if (w.media!.capabilities['lumaWipeCpuV1'] == true) {
        expect(
          () => w.setLumaWipe(
            leftId,
            rightId,
            Q.of(1, 5),
            Q.of(1, 5),
            softness: 0.1,
            expectedRevision: w.current.revision,
          ),
          throwsA(
            isA<StudioException>().having(
              (e) => e.code,
              'code',
              'UNSUPPORTED_EDIT_TECHNIQUE',
            ),
          ),
        );
      }

      expect(
        () => w.setDissolve(
          leftId,
          rightId,
          Q.of(1, 5),
          Q.of(1, 5),
          expectedRevision: w.current.revision,
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'TRANSITION_PROFILE_UNSUPPORTED',
          ),
        ),
      );
    },
  );

  test('SpeedMappingDisplay.curvePointEditing stays refused after data open', () {
    final view = const SpeedMappingDisplay().present();
    expect(view.curvePointEditingOpened, isFalse);
    expect(view.technique('curvePointEditing').presentedAsAvailable, isFalse);
    expect(
      view.technique('curvePointEditing').reasonCode,
      speedCurveEditingNotOpened,
    );
  });
}
