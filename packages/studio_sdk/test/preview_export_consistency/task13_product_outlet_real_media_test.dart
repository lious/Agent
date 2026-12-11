import 'dart:io';
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_interchange/studio_interchange.dart' hide FrameRate;
import 'package:studio_sdk/s1_native_cpu_frame_source.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' hide Namespace;
import '../support/fake_program_yuv420.dart';

/// Task13 real-media: monitor composePixels ↔ product OfflineRenderOutlet shape
/// (encodeS1ProgramFrameSequence + S1NativeCpuFrameSource) pre-encode RGBA.
///
/// Product `runQueuedJob` does not pass `captureFrames` and returns no
/// `preEncoderSamples` (verified by source test). This suite uses the same
/// encodeS1 API/compositor/snapshot the controller uses, with `captureFrames`
/// only in the test call — no product side-effect file/receipt. Not a claim
/// that preview already equals export.

String? _lib() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  const rebuilt =
      '/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so';
  return File(rebuilt).existsSync() ? rebuilt : null;
}

const _inputMp4 =
    '/workspace/studio-preview-export-consistency-v6-code/artifacts/local-video/input.mp4';

final _rows = <String>[];
void _row(String name, String result, String note) {
  _rows.add('| $name | $result | $note |');
  // ignore: avoid_print
  print('PRODUCT_OUTLET_REAL: $name => $result · $note');
}

void _rewrite(String dbPath, ProjectDocument doc) {
  final db = sqlite3.open(dbPath);
  try {
    db.execute('PRAGMA foreign_keys=OFF');
    db.execute(
      'INSERT OR IGNORE INTO snapshots(ns,hash,json) SELECT ns, ?, ? FROM project_heads',
      [doc.hash, doc.canonicalJson],
    );
    db.execute('UPDATE project_heads SET snapshot_hash=?', [doc.hash]);
  } finally {
    db.dispose();
  }
}

StudioWorkspace _open(Directory root, String id, String lib) =>
    StudioWorkspace.open(
      profile: AppProfile(
        appId: 'studio',
        region: 'local',
        features: {'project.metadata', 'media.local'},
      ),
      databasePath: '${root.path}/db',
      tenantId: 'local',
      workspaceId: id,
      mediaLibraryPath: lib,
      mediaRootPath: '${root.path}/media',
    );

bool _rgbaEqual(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

String _firstVideoClipId(StudioWorkspace w) {
  for (final t in w.current.toJson()['sequences'][0]['tracks'] as List) {
    if (t is Map && t['kind'] == 'video') {
      final items = t['items'] as List;
      if (items.isNotEmpty) return items.first['id'] as String;
    }
  }
  throw StateError('no video clip');
}

Future<void> _compare(
  String name,
  Future<StudioWorkspace> Function(Directory root, String lib) setup, {
  int deliveryFrameIndex = 0,
}) async {
  final lib = _lib();
  if (lib == null) {
    _row(name, 'SKIP', 'no libstudio_media.so');
    return;
  }
  final root = Directory.systemTemp.createTempSync('product-outlet-$name-');
  addTearDown(() {
    try {
      root.deleteSync(recursive: true);
    } catch (_) {}
  });
  final w = await setup(root, lib);
  addTearDown(w.close);

  final d = Map<String, dynamic>.from(w.current.toJson());
  final seq = d['sequences'][0] as Map;
  final canvas = seq['canvas'] as Map;
  final cw = canvas['width'] as int;
  final ch = canvas['height'] as int;
  final fpsN = (seq['frameRate'] as Map)['n'] as int;
  final fpsD = (seq['frameRate'] as Map)['d'] as int;
  final dur = Q.fromJson(Map<String, dynamic>.from(seq['duration'] as Map));
  // Delivery-frame count: same tiesToEven grid as product OfflineRenderOutlet.
  final fpsDoc = FrameRate(fpsN, fpsD); // studio_document via export
  var frameCount = fpsDoc.frameIndex(dur, Rounding.tiesToEven).toInt();
  if (frameCount < 1) frameCount = 1;
  if (frameCount > 120000) frameCount = 120000;

  final compositor = S1ProgramCompositor(
    canvasWidth: cw,
    canvasHeight: ch,
    nativeFrameSource: S1NativeCpuFrameSource(
      liveDocument: () => w.current,
      previewDocumentAt: w.previewTimelineDocumentAt,
      admitPictureSamplingDocument: w.admitWorkbenchMediaForPictureSampling,
    ).call,
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );

  final snapshot = NormalizedTimelineSnapshot(
    mediaVersionsByClipId: const {},
    captionEntries: captionEntriesFromProjectJson(d),
    captionFonts: [
      for (final f in (d['captionFonts'] as List? ?? const [])) f.toString(),
    ],
    clipGainsByClipId: const {},
    includeEmbeddedAudioInProgramAudio: false,
    fixedProjectJson: d,
  );

  final monitor = await compositor.composePixels(
    ProgramCompositorInput(
      snapshot: snapshot,
      deliveryFrameIndex: deliveryFrameIndex,
      limiterChoice: const ProgramLimiterChoice(enabled: false),
    ),
  );

  final out = File('${root.path}/product-shaped.mp4');
  final encoded = await encodeS1ProgramFrameSequence(
    compositor: compositor,
    snapshot: snapshot,
    frameCount: frameCount,
    outputPath: out.path,
    fpsNum: fpsN,
    fpsDen: fpsD,
    limiterChoice: const ProgramLimiterChoice(enabled: false),
    programAudioPlan: planProductShellProgramAudio(
      includeEmbeddedAudioInProgramAudio: false,
      limiterChoice: const ProgramLimiterChoice(enabled: false),
      previewCanPlayProgramAudio: false,
    ),
    captureFrames: [deliveryFrameIndex],
    preset: ExportPreset.h264,
  );

  final samples = encoded['preEncoderRgbaDiagnostic'] as List? ??
      encoded['preEncoderSamples'] as List? ?? const [];
  if (samples.isEmpty) {
    _row(name, 'GAP', 'encodeS1 returned no preEncoderSamples');
    fail('$name: no preEncoderSamples');
    return;
  }
  final sample = samples.first as Map;
  expect(sample['stage'], 'program-rgba-before-first-encode');
  expect(
    (encoded['preEncoderSamples'] as List).first['stage'],
    'program-yuv420-before-first-encode',
  );
  final rgba = Uint8List.fromList((sample['rgba'] as List).cast<int>());
  final equal = monitor.width == sample['width'] &&
      monitor.height == sample['height'] &&
      _rgbaEqual(monitor.rgba, rgba);
  if (equal) {
    _row(
      name,
      'EQUAL',
      'delivery=$deliveryFrameIndex ${monitor.width}x${monitor.height}; '
      'encodeS1+captureFrames(test-only). Product runQueuedJob has no '
      'preEncoderSamples.',
    );
  } else {
    _row(
      name,
      'DIFF',
      'bytes mon=${monitor.rgba.length} enc=${rgba.length}',
    );
    expect(equal, isTrue, reason: '$name monitor vs product-shaped preEncoder');
  }
}

void main() {
  tearDownAll(() {
    // ignore: avoid_print
    print('\n## Product-shaped outlet real media\n');
    // ignore: avoid_print
    print('| case | result | note |');
    // ignore: avoid_print
    print('| --- | --- | --- |');
    for (final r in _rows) {
      // ignore: avoid_print
      print(r);
    }
  });

  test('library and input present', () {
    expect(_lib(), isNotNull);
    expect(File(_inputMp4).existsSync(), isTrue);
  });

  test('product OfflineRenderOutlet does not pass captureFrames', () {
    final src = File(
      'packages/studio_editor_ui/lib/professional_workbench_controller.dart',
    ).readAsStringSync();
    final encodeIdx = src.indexOf('encodeS1ProgramFrameSequence(');
    expect(encodeIdx, greaterThan(0));
    final slice = src.substring(encodeIdx, encodeIdx + 1400);
    expect(
      slice.contains('captureFrames'),
      isFalse,
      reason:
          'Product OfflineRenderOutlet encodeS1 call has no captureFrames; '
          'pre-encode RGBA cannot be read from runQueuedJob without a product '
          'side-effect. Real-media compares use encodeS1+captureFrames in test.',
    );
    _row(
      'product_no_captureFrames',
      'DOCUMENTED',
      'runQueuedJob encodeS1 has no captureFrames/preEncoderSamples',
    );
  });

  test('baseline input.mp4', () async {
    await _compare('baseline_input_mp4', (root, lib) async {
      final w = _open(root, 'baseline', lib);
      w.openDemo();
      await w.importVideo(
        LocalFileGrant.fromUserSelection(File(_inputMp4)),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      return w;
    });
  });

  test('transform2d', () async {
    await _compare('transform2d', (root, lib) async {
      final w = _open(root, 'xform', lib);
      w.openDemo();
      await w.importVideo(
        LocalFileGrant.fromUserSelection(File(_inputMp4)),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      w.setClipTransform(
        _firstVideoClipId(w),
        {
          ...identityTransform2d,
          'translateX': 40,
          'translateY': -20,
          'scaleX': 1.15,
          'scaleY': 1.15,
          'rotationDeg': 8,
        },
        expectedRevision: w.current.revision,
      );
      return w;
    });
  });

  test('opacity_keyframes', () async {
    await _compare(
      'opacity_keyframes',
      (root, lib) async {
        final w = _open(root, 'opacity', lib);
        w.openDemo();
        await w.importVideo(
          LocalFileGrant.fromUserSelection(File(_inputMp4)),
          expectedRevision: w.current.revision,
          acknowledgeVideoOnly: true,
        );
        final id = _firstVideoClipId(w);
        w.setClipOpacity(id, 1.0, expectedRevision: w.current.revision);
        w.setOpacityKeyframe(
          id,
          Q.of(0),
          1.0,
          expectedRevision: w.current.revision,
        );
        w.setOpacityKeyframe(
          id,
          Q.of(1),
          0.25,
          expectedRevision: w.current.revision,
        );
        return w;
      },
      deliveryFrameIndex: 10,
    );
  });

  test('multi_video_track', () async {
    await _compare('multi_video_track', (root, lib) async {
      var w = _open(root, 'multi', lib);
      w.openDemo();
      final a = File('${root.path}/a.mp4');
      final b = File('${root.path}/b.mp4');
      for (final e in [(a, 'red'), (b, 'blue')]) {
        final r = await Process.run('ffmpeg', [
          '-v', 'error', '-y',
          '-f', 'lavfi', '-i', 'color=c=${e.$2}:s=160x90:r=30:d=1',
          '-vf',
          'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
          '-c:v', 'libx264', '-pix_fmt', 'yuv420p',
          '-color_primaries', 'bt709', '-color_trc', 'bt709',
          '-colorspace', 'bt709', '-color_range', 'tv',
          '-an', e.$1.path,
        ]);
        expect(r.exitCode, 0, reason: '${r.stderr}');
      }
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
      final json = Map<String, dynamic>.from(w.current.toJson());
      final seq = Map<String, dynamic>.from(
        (json['sequences'] as List).first as Map,
      );
      final tracks = (seq['tracks'] as List)
          .map((t) => Map<String, dynamic>.from(t as Map))
          .toList();
      final vIdx = tracks.indexWhere((t) => t['kind'] == 'video');
      final video = Map<String, dynamic>.from(tracks[vIdx]);
      final items = (video['items'] as List)
          .map((i) => Map<String, dynamic>.from(i as Map))
          .toList();
      expect(items.length, greaterThanOrEqualTo(2));
      final lower = Map<String, dynamic>.from(video);
      final upper = Map<String, dynamic>.from(video);
      final upperId = const Uuid().v7();
      final aItem = Map<String, dynamic>.from(items[0]);
      final bItem = Map<String, dynamic>.from(items[1]);
      for (final item in [aItem, bItem]) {
        item['timelineRange'] = {
          'start': Q.of(0).toJson(),
          'duration': Q.of(1).toJson(),
        };
      }
      aItem['trackId'] = lower['id'];
      bItem['trackId'] = upperId;
      lower['items'] = [aItem];
      lower['order'] = 0;
      upper['id'] = upperId;
      upper['items'] = [bItem];
      upper['order'] = 1;
      tracks[vIdx] = lower;
      tracks.insert(vIdx + 1, upper);
      seq['tracks'] = tracks;
      seq['duration'] = Q.of(1).toJson();
      json['sequences'] = [seq];
      final mutated = ProjectDocument.fromJson(json);
      w.close();
      _rewrite('${root.path}/db', mutated);
      w = _open(root, 'multi', lib);
      w.openDemo();
      return w;
    });
  });
}
