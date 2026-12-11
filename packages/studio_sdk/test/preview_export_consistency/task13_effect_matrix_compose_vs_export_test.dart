import 'dart:io';
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_sdk/s1_native_cpu_frame_source.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart';

import '../dissolve_fixture.dart';
import '../support/fake_program_yuv420.dart';

/// Task 13 effect matrix: same delivery frame, composePixels ↔ exportVideo
/// captureFrames (`program-yuv420-before-first-encode`).
/// Does not claim product preview/export consistency.
/// Captions / Web / schema widen excluded per user.

String? _mediaLibrary() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  const rebuilt =
      '/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so';
  if (File(rebuilt).existsSync()) return rebuilt;
  return null;
}

const _inputMp4 =
    '/workspace/studio-preview-export-consistency-v6-code/artifacts/local-video/input.mp4';

void _rewriteStoredSnapshot(String dbPath, ProjectDocument doc) {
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

void _rewriteProject(String dbPath, String projectId, ProjectDocument doc) {
  final db = sqlite3.open(dbPath);
  try {
    db.execute('PRAGMA foreign_keys=OFF');
    db.execute(
      'INSERT OR IGNORE INTO snapshots(ns,hash,json) SELECT ns, ?, ? FROM project_heads WHERE project_id=?',
      [doc.hash, doc.canonicalJson, projectId],
    );
    db.execute(
      'UPDATE project_heads SET snapshot_hash=? WHERE project_id=?',
      [doc.hash, projectId],
    );
  } finally {
    db.dispose();
  }
}

({int firstDiff, int maxDelta, int differingPixels}) _diffStats(
  Uint8List a,
  Uint8List b,
) {
  var first = -1;
  var maxDelta = 0;
  var pixels = 0;
  final n = a.length < b.length ? a.length : b.length;
  for (var i = 0; i < n; i++) {
    final d = (a[i] - b[i]).abs();
    if (d != 0) {
      if (first < 0) first = i;
      if (d > maxDelta) maxDelta = d;
      if (i % 4 == 0) pixels++;
    }
  }
  if (a.length != b.length && first < 0) first = n;
  return (firstDiff: first, maxDelta: maxDelta, differingPixels: pixels);
}

Future<File> _genColorClip(
  Directory root,
  String name,
  String color, {
  String size = '320x180',
  int seconds = 1,
  bool withAudio = false,
}) async {
  final f = File('${root.path}/$name.mp4');
  final args = <String>[
    '-v',
    'error',
    '-f',
    'lavfi',
    '-i',
    'color=c=$color:s=$size:r=30:d=$seconds',
  ];
  if (withAudio) {
    args.addAll([
      '-f',
      'lavfi',
      '-i',
      'sine=frequency=440:sample_rate=48000:duration=$seconds',
    ]);
  }
  args.addAll([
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
  ]);
  if (withAudio) {
    args.addAll(['-c:a', 'aac', '-shortest']);
  } else {
    args.add('-an');
  }
  args.addAll(['-y', f.path]);
  final r = await Process.run('ffmpeg', args);
  if (r.exitCode != 0) throw StateError('${r.stderr}');
  return f;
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

Future<({
  bool equal,
  String detail,
  int width,
  int height,
})> _compareComposeVsExport(
  StudioWorkspace w, {
  required int deliveryFrameIndex,
  ExportOutputSelection outputSelection = const ExportOutputSelection.raw(),
  bool includeEmbeddedAudio = false,
}) async {
  final canvas = w.current.toJson()['sequences'][0]['canvas'] as Map;
  final cw = canvas['width'] as int;
  final ch = canvas['height'] as int;
  final compositor = S1ProgramCompositor(
    canvasWidth: cw,
    canvasHeight: ch,
    nativeFrameSource: S1NativeCpuFrameSource(
      liveDocument: () => w.current,
      previewDocumentAt: w.previewTimelineDocumentAt,
    ).call,
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );
  final preview = await compositor.composePixels(
    ProgramCompositorInput(
      snapshot: NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {},
        captionEntries: const [],
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: includeEmbeddedAudio,
        fixedProjectJson: Map<String, dynamic>.from(w.current.toJson()),
      ),
      deliveryFrameIndex: deliveryFrameIndex,
      limiterChoice: const ProgramLimiterChoice(enabled: false),
    ),
  );

  final out = File(
    '${Directory.systemTemp.createTempSync('matrix-out-').path}/out.mp4',
  );
  final receipt = await w.exportVideo(
    out,
    captureFrames: [deliveryFrameIndex],
    outputSelection: outputSelection,
    includeEmbeddedAudio: includeEmbeddedAudio,
    includeEmbeddedAudioInProgramAudio: includeEmbeddedAudio,
  );
  final yuvSamples = receipt['preEncoderSamples'] as List? ?? const [];
  final samples = receipt['preEncoderRgbaDiagnostic'] as List? ?? const [];
  if (yuvSamples.isEmpty || samples.isEmpty) {
    return (
      equal: false,
      detail: 'no preEncoderSamples/diagnostic; keys=${receipt.keys.toList()}',
      width: cw,
      height: ch,
    );
  }
  final yuvStage = (yuvSamples.first as Map)['stage'] as String?;
  if (yuvStage != 'program-yuv420-before-first-encode') {
    return (
      equal: false,
      detail: 'stage=$yuvStage (want program-yuv420-before-first-encode)',
      width: cw,
      height: ch,
    );
  }
  final sample = samples.first as Map;
  final sw = sample['width'] as int;
  final sh = sample['height'] as int;
  final rgba = Uint8List.fromList((sample['rgba'] as List).cast<int>());
  final preEncode = ProgramFramePixels(
    frame: ProgramFrame(
      deliveryFrameIndex: deliveryFrameIndex,
      effectEvaluationId: 'export-preEncoder',
    ),
    width: sw,
    height: sh,
    rgba: rgba,
  );
  final ok = sameDeliveryFramePixels(
    preview: preview,
    exportSample: preEncode,
  );
  if (ok) {
    return (equal: true, detail: 'byte-equal ${sw}x$sh', width: sw, height: sh);
  }
  final stats = _diffStats(preview.rgba, preEncode.rgba);
  return (
    equal: false,
    detail:
        'DIFF firstByte=${stats.firstDiff} maxDelta=${stats.maxDelta} '
        'diffPixels≈${stats.differingPixels} '
        'preview=${preview.width}x${preview.height} export=${sw}x$sh '
        'reenc=${receipt['videoReencodedAfterCompose']} remap=${receipt['postComposeRemap']}',
    width: sw,
    height: sh,
  );
}

String _firstClipId(StudioWorkspace w) =>
    w.current.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;

Map<String, dynamic> _twoVideoTracks(Map<String, dynamic> json) {
  final d = Map<String, dynamic>.from(json);
  final seq = Map<String, dynamic>.from((d['sequences'] as List).first as Map);
  final tracks = (seq['tracks'] as List)
      .map((t) => Map<String, dynamic>.from(t as Map))
      .toList();
  final videoIdx = tracks.indexWhere((t) => t['kind'] == 'video');
  final video = Map<String, dynamic>.from(tracks[videoIdx]);
  final items = (video['items'] as List)
      .map((i) => Map<String, dynamic>.from(i as Map))
      .toList();
  final lower = Map<String, dynamic>.from(video);
  final upper = Map<String, dynamic>.from(video);
  final upperId = const Uuid().v7();
  final lowerItem = Map<String, dynamic>.from(items[0]);
  final upperItem = Map<String, dynamic>.from(items[1]);
  for (final item in [lowerItem, upperItem]) {
    final tr = Map<String, dynamic>.from(item['timelineRange'] as Map);
    tr['start'] = {'n': '0', 'd': 1};
    item['timelineRange'] = tr;
    final sr = Map<String, dynamic>.from(item['sourceRange'] as Map);
    sr['start'] = {'n': '0', 'd': 1};
    item['sourceRange'] = sr;
  }
  lowerItem['trackId'] = lower['id'];
  upperItem['trackId'] = upperId;
  lower['items'] = [lowerItem];
  lower['order'] = 0;
  upper['id'] = upperId;
  upper['items'] = [upperItem];
  upper['order'] = 1;
  tracks[videoIdx] = lower;
  tracks.insert(videoIdx + 1, upper);
  seq['tracks'] = tracks;
  // Sequence duration must cover overlapping clips.
  final d0 = Q.fromJson(
    Map<String, dynamic>.from(lowerItem['timelineRange']['duration'] as Map),
  );
  final d1 = Q.fromJson(
    Map<String, dynamic>.from(upperItem['timelineRange']['duration'] as Map),
  );
  seq['duration'] = (d0 > d1 ? d0 : d1).toJson();
  d['sequences'] = [seq];
  return d;
}

final _matrixRows = <String>[];

void _row(String name, String result, String note) {
  _matrixRows.add('| $name | $result | $note |');
  // ignore: avoid_print
  print('MATRIX: $name => $result · $note');
}

void main() {
  final lib = _mediaLibrary();

  tearDownAll(() {
    // ignore: avoid_print
    print('\n## Effect matrix (composePixels ↔ export captureFrames)\n');
    // ignore: avoid_print
    print('| case | result | note |');
    // ignore: avoid_print
    print('| --- | --- | --- |');
    for (final r in _matrixRows) {
      // ignore: avoid_print
      print(r);
    }
  });

  test('matrix requires native library', () {
    expect(lib, isNotNull, reason: 'set STUDIO_MEDIA_LIBRARY to rebuilt .so');
    expect(File(_inputMp4).existsSync(), isTrue);
  });

  Future<void> runCase(
    String name,
    Future<void> Function(Directory root, StudioWorkspace w) setup, {
    int deliveryFrameIndex = 0,
    ExportOutputSelection outputSelection = const ExportOutputSelection.raw(),
    String Function(StudioWorkspace w)? reopenAfterRewrite,
    bool includeEmbeddedAudio = false,
  }) async {
    if (lib == null) {
      _row(name, 'SKIP', 'no libstudio_media.so');
      return;
    }
    final root = Directory.systemTemp.createTempSync('matrix-$name-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    try {
      var w = _open(root, 'matrix-$name', lib);
      addTearDown(w.close);
      w.openDemo();
      await setup(root, w);
      if (reopenAfterRewrite != null) {
        final wsId = reopenAfterRewrite(w);
        try {
          w.close();
        } catch (_) {}
        w = _open(root, wsId, lib);
        addTearDown(w.close);
        w.openDemo();
      }
      final r = await _compareComposeVsExport(
        w,
        deliveryFrameIndex: deliveryFrameIndex,
        outputSelection: outputSelection,
        includeEmbeddedAudio: includeEmbeddedAudio,
      );
      _row(name, r.equal ? 'EQUAL' : 'DIFF', r.detail);
      expect(r.equal, isTrue, reason: '$name: ${r.detail}');
    } catch (e, st) {
      _row(name, 'ERROR', '$e');
      // ignore: avoid_print
      print('$name stack: $st');
      rethrow;
    }
  }

  test('baseline: plain import of input.mp4', () async {
    await runCase('baseline_input_mp4', (root, w) async {
      await w.importVideo(
        LocalFileGrant.fromUserSelection(File(_inputMp4)),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
    });
  });

  test('transform2d static', () async {
    await runCase('transform2d', (root, w) async {
      await w.importVideo(
        LocalFileGrant.fromUserSelection(File(_inputMp4)),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      w.setClipTransform(
        _firstClipId(w),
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
    });
  });

  test('transform2d keyframes', () async {
    await runCase('transform2d_keyframes', (root, w) async {
      await w.importVideo(
        LocalFileGrant.fromUserSelection(File(_inputMp4)),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      final id = _firstClipId(w);
      w.setClipTransform(
        id,
        {...identityTransform2d},
        expectedRevision: w.current.revision,
      );
      w.setTransformKeyframe(
        id,
        Q.of(0),
        'translateX',
        0,
        expectedRevision: w.current.revision,
      );
      w.setTransformKeyframe(
        id,
        Q.of(1, 2),
        'translateX',
        80,
        expectedRevision: w.current.revision,
      );
    }, deliveryFrameIndex: 5);
  });

  test('opacity keyframes', () async {
    await runCase('opacity_keyframes', (root, w) async {
      await w.importVideo(
        LocalFileGrant.fromUserSelection(File(_inputMp4)),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      final id = _firstClipId(w);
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
    }, deliveryFrameIndex: 10);
  });

  test('crop', () async {
    await runCase('crop', (root, w) async {
      await w.importVideo(
        LocalFileGrant.fromUserSelection(File(_inputMp4)),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      w.setClipCrop(
        _firstClipId(w),
        {...identityCrop, 'left': 0.1, 'top': 0.1, 'right': 0.9, 'bottom': 0.9},
        expectedRevision: w.current.revision,
      );
    });
  });

  test('colorBasic', () async {
    await runCase('colorBasic', (root, w) async {
      await w.importVideo(
        LocalFileGrant.fromUserSelection(File(_inputMp4)),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      w.setClipColorBasic(
        _firstClipId(w),
        {
          ...identityColorBasic,
          'exposureStops': 0.4,
          'contrast': 1.2,
          'saturation': 0.7,
        },
        expectedRevision: w.current.revision,
      );
    });
  });

  test('dissolve', () async {
    await runCase('dissolve', (root, w) async {
      await installDissolveFixture(w, root);
      final clips =
          w.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
      w.setDissolve(
        clips[0]['id'] as String,
        clips[1]['id'] as String,
        Q.of(1, 5),
        Q.of(1, 5),
        expectedRevision: w.current.revision,
      );
    }, deliveryFrameIndex: 30); // around cut at 1s @30fps
  });

  test('luma_wipe', () async {
    await runCase('luma_wipe', (root, w) async {
      await installDissolveFixture(w, root);
      if (w.media!.capabilities['lumaWipeCpuV1'] != true) {
        throw StateError('lumaWipeCpuV1 unavailable');
      }
      final clips =
          w.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
      w.setLumaWipe(
        clips[0]['id'] as String,
        clips[1]['id'] as String,
        Q.of(1, 5),
        Q.of(1, 5),
        softness: 0.1,
        expectedRevision: w.current.revision,
      );
    }, deliveryFrameIndex: 30);
  });

  test('multi_track_stack', () async {
    await runCase(
      'multi_track_stack',
      (root, w) async {
        final red = await _genColorClip(root, 'red', 'red');
        final blue = await _genColorClip(root, 'blue', 'blue');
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
        final two = ProjectDocument.fromJson(_twoVideoTracks(w.current.toJson()));
        final pid = w.current.projectId;
        w.close();
        _rewriteProject('${root.path}/db', pid, two);
      },
      reopenAfterRewrite: (w) => 'matrix-multi_track_stack',
    );
  });

  test('linear_rate_2x', () async {
    await runCase('linear_rate_2x', (root, w) async {
      await w.importVideo(
        LocalFileGrant.fromUserSelection(File(_inputMp4)),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      final video = (w.current.toJson()['sequences'][0]['tracks'] as List)
          .cast<Map>()
          .firstWhere((t) => t['kind'] == 'video');
      final clipId = (video['items'] as List).cast<Map>().first['id'] as String;
      final payload = buildClipboard(w.current, [clipId]);
      final body = Map<String, dynamic>.from(payload.toJson())..remove('hash');
      final clips = <Map<String, dynamic>>[];
      const rate = 2;
      for (final raw in body['clips'] as List) {
        final item = Map<String, dynamic>.from(raw as Map);
        final srDur = Q.fromJson(
          Map<String, dynamic>.from(item['sourceRange']['duration'] as Map),
        );
        final trStart = Q.fromJson(
          Map<String, dynamic>.from(item['timelineRange']['start'] as Map),
        );
        final r = Q.of(rate);
        final trDur = srDur / r;
        item['timeMap'] = {'kind': 'linear', 'rate': r.toJson()};
        item['timelineRange'] = {
          'start': trStart.toJson(),
          'duration': trDur.toJson(),
        };
        clips.add(item);
      }
      body['clips'] = clips;
      final rated = ClipboardPayload.fromJson({
        ...body,
        'hash': contentHash(body),
      });
      w.edit(DeleteClip(clipId, ripple: true), expectedRevision: w.current.revision);
      w.edit(PasteClips(rated, at: Q.of(0)), expectedRevision: w.current.revision);
    }, deliveryFrameIndex: 5);
  });

  test('piecewise_retime', () async {
    await runCase(
      'piecewise_retime',
      (root, w) async {
        await w.importVideo(
          LocalFileGrant.fromUserSelection(File(_inputMp4)),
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
        for (final t in tracks) {
          if (t['kind'] != 'video') continue;
          final items = (t['items'] as List)
              .map((i) => Map<String, dynamic>.from(i as Map))
              .toList();
          for (final item in items) {
            final dur = Q.fromJson(
              Map<String, dynamic>.from(
                item['timelineRange']['duration'] as Map,
              ),
            );
            final half = dur / Q.of(2);
            final quarter = dur / Q.of(4);
            item['timeMap'] = {
              'kind': 'piecewise',
              'knots': [
                {'u': Q.of(0).toJson(), 'v': Q.of(0).toJson()},
                {'u': half.toJson(), 'v': quarter.toJson()},
                {'u': dur.toJson(), 'v': dur.toJson()},
              ],
              'interpolation': 'linear',
            };
          }
          t['items'] = items;
        }
        seq['tracks'] = tracks;
        json['sequences'] = [seq];
        final mutated = ProjectDocument.fromJson(json);
        w.close();
        _rewriteStoredSnapshot('${root.path}/db', mutated);
      },
      reopenAfterRewrite: (w) => 'matrix-piecewise_retime',
      deliveryFrameIndex: 10,
    );
  });

  test('image_still_asset', () async {
    await runCase(
      'image_still_asset',
      (root, w) async {
        final png = File('${root.path}/still.png');
        final gen = await Process.run('ffmpeg', [
          '-v', 'error',
          '-f', 'lavfi',
          '-i', 'color=c=green:s=64x64:d=1',
          '-frames:v', '1',
          '-y', png.path,
        ]);
        if (gen.exitCode != 0) throw StateError('${gen.stderr}');
        final pngBytes = png.readAsBytesSync();
        final pngHash = rawBytesHash(pngBytes);
        final seed = await _genColorClip(root, 'seed', 'red', size: '64x64');
        await w.importVideo(
          LocalFileGrant.fromUserSelection(seed),
          expectedRevision: w.current.revision,
          acknowledgeVideoOnly: true,
        );
        await w.putVerifiedBlob(pngHash, pngBytes);
        final raw = w.current.toJson();
        final assets = (raw['assets'] as List).cast<Map>();
        final imageAsset = assets.last;
        final assetId = imageAsset['id'] as String;
        imageAsset['kind'] = 'image';
        imageAsset['streams'] = <dynamic>[];
        imageAsset['name'] = 'still.png';
        imageAsset['originalBlobHash'] = pngHash;
        imageAsset['contentFingerprint'] = pngHash;
        final blobs = List<dynamic>.from(raw['blobs'] as List? ?? const []);
        blobs.add({
          'bytes': '${pngBytes.length}',
          'hash': pngHash,
          'mime': 'image/png',
          'packagePath': 'originals/${pngHash.substring(7)}',
          'role': 'original',
        });
        raw['blobs'] = blobs;
        final seq = (raw['sequences'] as List).first as Map;
        seq['duration'] = {'n': '1', 'd': 10};
        for (final track in seq['tracks'] as List) {
          if (track is! Map || track['kind'] != 'video') continue;
          for (final item in (track['items'] as List)) {
            if (item is! Map) continue;
            final source = item['source'];
            if (source is! Map || source['id'] != assetId) continue;
            source['streamId'] = null;
            item['timelineRange'] = {
              'start': {'n': '0', 'd': 1},
              'duration': {'n': '1', 'd': 10},
            };
            item['sourceRange'] = {
              'start': {'n': '0', 'd': 1},
              'duration': {'n': '1', 'd': 10},
            };
            item['timeMap'] = {
              'kind': 'linear',
              'rate': {'n': '1', 'd': 1},
            };
          }
        }
        final mutated = ProjectDocument.fromJson(raw);
        w.close();
        _rewriteStoredSnapshot('${root.path}/db', mutated);
      },
      reopenAfterRewrite: (w) => 'matrix-image_still_asset',
    );
  });

  test('source_size_ne_canvas', () async {
    await runCase(
      'source_size_ne_canvas',
      (root, w) async {
        final small = await _genColorClip(
          root,
          'small',
          'yellow',
          size: '160x90',
        );
        await w.importVideo(
          LocalFileGrant.fromUserSelection(small),
          expectedRevision: w.current.revision,
          acknowledgeVideoOnly: true,
        );
        // Enlarge canvas so source ≠ canvas.
        final json = Map<String, dynamic>.from(w.current.toJson());
        final seq = Map<String, dynamic>.from(
          (json['sequences'] as List).first as Map,
        );
        final canvas = Map<String, dynamic>.from(seq['canvas'] as Map);
        canvas['width'] = 320;
        canvas['height'] = 180;
        seq['canvas'] = canvas;
        json['sequences'] = [seq];
        final mutated = ProjectDocument.fromJson(json);
        w.close();
        _rewriteStoredSnapshot('${root.path}/db', mutated);
      },
      reopenAfterRewrite: (w) => 'matrix-source_size_ne_canvas',
    );
  });

  test('export_size_remap', () async {
    await runCase(
      'export_size_remap',
      (root, w) async {
        await w.importVideo(
          LocalFileGrant.fromUserSelection(File(_inputMp4)),
          expectedRevision: w.current.revision,
          acknowledgeVideoOnly: true,
        );
      },
      outputSelection: ExportOutputSelection(
        resolution: ExportResolutionOption.custom,
        customWidth: 160,
        customHeight: 90,
      ),
    );
  });

  test('export_fps_remap', () async {
    await runCase(
      'export_fps_remap',
      (root, w) async {
        await w.importVideo(
          LocalFileGrant.fromUserSelection(File(_inputMp4)),
          expectedRevision: w.current.revision,
          acknowledgeVideoOnly: true,
        );
      },
      outputSelection: ExportOutputSelection(
        frameRate: ExportFrameRateOption.fps24,
      ),
    );
  });

  test('playhead_past_end_last_frame', () async {
    // Design 3.11#1: monitor clamps to last delivery frame; export does not
    // encode past sequence. Compare last delivery frame both sides.
    await runCase(
      'playhead_past_end_last_frame',
      (root, w) async {
        final short = await _genColorClip(root, 'short', 'cyan', seconds: 1);
        await w.importVideo(
          LocalFileGrant.fromUserSelection(short),
          expectedRevision: w.current.revision,
          acknowledgeVideoOnly: true,
        );
      },
      deliveryFrameIndex: 29, // last of 1s@30fps (0..29)
    );
  });

  test('with_program_audio', () async {
    await runCase(
      'with_program_audio',
      (root, w) async {
        // input.mp4 has no audio — construct A/V; ack video-only then enable
        // program embedded audio on both outlets.
        final av = await _genColorClip(
          root,
          'av',
          'magenta',
          seconds: 1,
          withAudio: true,
        );
        await w.importVideo(
          LocalFileGrant.fromUserSelection(av),
          expectedRevision: w.current.revision,
          acknowledgeVideoOnly: true,
        );
      },
      includeEmbeddedAudio: true,
    );
  });
}
