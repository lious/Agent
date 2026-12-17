import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_sdk/studio_sdk.dart';
import '../support/fake_program_yuv420.dart';

/// Task13: product queue enqueue/runQueuedJob real MP4 ↔ monitor composePixels.
///
/// Decodes the job output file (not encodeS1+captureFrames). Records byte-equal
/// or maxChannelDelta + differingPixelCount — no invented pass threshold.
/// Does not claim preview=export. No product side-effect files/receipt fields.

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
  print('PRODUCT_QUEUE_REAL: $name => $result · $note');
}

final class _LocalEncodeOk implements RenderJobExecutor {
  @override
  String get capabilityNote => 'test local encode ok';

  @override
  bool get supportsLocalEncode => true;

  @override
  Future<RenderExecutionResult> execute(RenderExecutionRequest request) async {
    throw StateError('S1 path must not fall through to trim/concat executor');
  }

  @override
  Future<void> cancel(String jobId) async {}
}

void _rewrite(String dbPath, ProjectDocument project) {
  final db = sqlite3.open(dbPath);
  try {
    db.execute('PRAGMA foreign_keys=OFF');
    db.execute(
      'INSERT OR IGNORE INTO snapshots(ns,hash,json) SELECT ns, ?, ? FROM project_heads',
      [project.hash, project.canonicalJson],
    );
    db.execute('UPDATE project_heads SET snapshot_hash=?', [project.hash]);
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

String _firstVideoClipId(ProjectDocument project) {
  for (final t in project.toJson()['sequences'][0]['tracks'] as List) {
    if (t is Map && t['kind'] == 'video') {
      final items = t['items'] as List;
      if (items.isNotEmpty) return items.first['id'] as String;
    }
  }
  throw StateError('no video clip');
}

String _firstAssetId(ProjectDocument project) {
  final assets = project.toJson()['assets'] as List;
  if (assets.isEmpty) throw StateError('no assets');
  return assets.first['id'] as String;
}

/// Shorten timeline to ~1s so encode stays fast (input.mp4 is 3s).
ProjectDocument _shortenToOneSecond(ProjectDocument project) {
  final json = Map<String, dynamic>.from(project.toJson());
  final seq = Map<String, dynamic>.from(
    (json['sequences'] as List).first as Map,
  );
  final tracks = (seq['tracks'] as List)
      .map((t) => Map<String, dynamic>.from(t as Map))
      .toList();
  final one = doc.Q.of(1);
  for (final t in tracks) {
    final items = (t['items'] as List)
        .map((i) => Map<String, dynamic>.from(i as Map))
        .toList();
    for (final item in items) {
      if (item['timelineRange'] == null) continue;
      item['timelineRange'] = {
        'start': doc.Q.of(0).toJson(),
        'duration': one.toJson(),
      };
      if (item['sourceRange'] != null) {
        final sr = Map<String, dynamic>.from(item['sourceRange'] as Map);
        sr['start'] = doc.Q.of(0).toJson();
        sr['duration'] = one.toJson();
        item['sourceRange'] = sr;
      }
    }
    t['items'] = items;
  }
  seq['tracks'] = tracks;
  seq['duration'] = one.toJson();
  json['sequences'] = [seq];
  return ProjectDocument.fromJson(json);
}

Future<Uint8List> _decodeDeliveryFrameRgba({
  required String mp4Path,
  required int deliveryFrameIndex,
  required int width,
  required int height,
  required String outPath,
}) async {
  final decode = await Process.run('ffmpeg', [
    '-v',
    'error',
    '-i',
    mp4Path,
    '-vf',
    'select=eq(n\\,$deliveryFrameIndex),scale=$width:$height:flags=neighbor',
    '-vframes',
    '1',
    '-pix_fmt',
    'rgba',
    '-f',
    'rawvideo',
    '-y',
    outPath,
  ]);
  expect(decode.exitCode, 0, reason: '${decode.stderr}');
  return File(outPath).readAsBytesSync();
}

Future<({
  StudioWorkspace w,
  DesktopWorkbenchSession session,
  doc.S1ProgramCompositor compositor,
  Map<String, dynamic> projectJson,
  int canvasW,
  int canvasH,
  int fpsN,
  int fpsD,
})> _wireProduct({
  required Directory root,
  required String lib,
  required String workspaceId,
  required File mediaFile,
  required Future<StudioWorkspace> Function(Directory root, String lib)
      setupWorkspace,
  bool includeEmbeddedAudio = false,
}) async {
  final w = await setupWorkspace(root, lib);
  final session = DesktopWorkbenchSession();
  session.professional.renderOutputDirectory = '${root.path}/out';
  Directory(session.professional.renderOutputDirectory!).createSync();
  session.professional.programAudioScratchDirectory = '${root.path}/pcm';
  Directory(session.professional.programAudioScratchDirectory!).createSync();
  session.professional.renderExecutor = _LocalEncodeOk();

  session.professional.bindNleDocument(w.current);
  // Default session already binds workbenchProgramDocument → nleDocument.

  final assetId = _firstAssetId(w.current);
  final hash = (w.current.toJson()['assets'] as List)
      .cast<Map>()
      .firstWhere((a) => a['id'] == assetId)['contentFingerprint'] as String? ??
      'sha256:product-queue-test';
  session.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: assetId.startsWith('asset-')
            ? assetId.substring(6)
            : assetId,
        sourceHash: hash.startsWith('sha256:') ? hash.substring(7) : hash,
        uri: Uri.file(mediaFile.absolute.path).toString(),
        durationUs: 1000000,
      ),
      name: 'input',
      type: MediaBinType.video,
    ),
  );
  // Also pin the document asset id form (with/without asset- prefix).
  if (!assetId.startsWith('asset-')) {
    session.putMedia(
      MediaBinEntry(
        source: MediaCacheSource(
          assetId: assetId,
          sourceHash: hash.startsWith('sha256:') ? hash.substring(7) : hash,
          uri: Uri.file(mediaFile.absolute.path).toString(),
          durationUs: 1000000,
        ),
        name: 'input-doc',
        type: MediaBinType.video,
      ),
    );
  }

  final d = Map<String, dynamic>.from(session.professional.nleDocument.toJson());
  final seq = d['sequences'][0] as Map;
  final canvas = seq['canvas'] as Map;
  final cw = canvas['width'] as int;
  final ch = canvas['height'] as int;
  final fpsN = (seq['frameRate'] as Map)['n'] as int;
  final fpsD = (seq['frameRate'] as Map)['d'] as int;

  final compositor = doc.S1ProgramCompositor(
    canvasWidth: cw,
    canvasHeight: ch,
    nativeFrameSource: S1NativeCpuFrameSource(
      liveDocument: () => session.professional.nleDocument,
      previewDocumentAt: w.previewTimelineDocumentAt,
      admitPictureSamplingDocument: w.admitWorkbenchMediaForPictureSampling,
    ).call,
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );
  session.professional.programCompositor = compositor;
  session.professional.includeEmbeddedAudioInProgramAudio =
      includeEmbeddedAudio;

  if (includeEmbeddedAudio) {
    final media = NativeMedia.open(
      lib,
      Namespace('studio', 'local', 'product-queue-audio'),
    );
    // Closed in tearDown by caller via w.close path — keep on session via
    // evaluator lifetime for the test body.
    session.professional.programAudioEvaluator =
        NativeProductShellProgramAudioEvaluator(
      media: media,
      resolveBlobFile: w.resolveBlob,
      resolveAssetUri: (id) {
        final raw = id.startsWith('asset-') ? id.substring(6) : id;
        return session.originalMediaBinUriByAssetId[id] ??
            session.originalMediaBinUriByAssetId[raw];
      },
    );
  }

  return (
    w: w,
    session: session,
    compositor: compositor,
    projectJson: d,
    canvasW: cw,
    canvasH: ch,
    fpsN: fpsN,
    fpsD: fpsD,
  );
}

Future<void> _comparePicture({
  required String name,
  required Future<StudioWorkspace> Function(Directory root, String lib) setup,
  int deliveryFrameIndex = 0,
}) async {
  final lib = _lib();
  if (lib == null) {
    _row(name, 'SKIP', 'no libstudio_media.so');
    return;
  }
  expect(File(_inputMp4).existsSync(), isTrue);

  final root = Directory.systemTemp.createTempSync('pq-pic-$name-');
  addTearDown(() {
    try {
      root.deleteSync(recursive: true);
    } catch (_) {}
  });

  final wired = await _wireProduct(
    root: root,
    lib: lib,
    workspaceId: name,
    mediaFile: File(_inputMp4),
    setupWorkspace: setup,
  );
  addTearDown(wired.w.close);
  addTearDown(wired.session.dispose);

  final snapshot = doc.NormalizedTimelineSnapshot(
    mediaVersionsByClipId: const {},
    captionEntries: doc.captionEntriesFromProjectJson(wired.projectJson),
    captionFonts: [
      for (final f
          in (wired.projectJson['captionFonts'] as List? ?? const []))
        f.toString(),
    ],
    clipGainsByClipId: const {},
    includeEmbeddedAudioInProgramAudio: false,
    fixedProjectJson: wired.projectJson,
  );

  final monitor = await wired.compositor.composePixels(
    doc.ProgramCompositorInput(
      snapshot: snapshot,
      deliveryFrameIndex: deliveryFrameIndex,
      limiterChoice: const doc.ProgramLimiterChoice(enabled: false),
    ),
  );

  final id = wired.session.professional.enqueue(ExportPreset.h264);
  await wired.session.professional.runQueuedJob(id);
  final result = wired.session.professional.jobResults[id];
  expect(result, isNotNull, reason: '$name: jobResults missing');
  expect(
    File(result!.outputPath).existsSync(),
    isTrue,
    reason: '$name: product queue must write output file',
  );
  expect(
    result.encoderNote,
    contains('OfflineRenderOutlet'),
    reason: '$name: must take S1 OfflineRenderOutlet path',
  );

  // Compare at canvas size (ExportOutputSelection.raw — no size/fps remap).
  final decodedBytes = await _decodeDeliveryFrameRgba(
    mp4Path: result.outputPath,
    deliveryFrameIndex: deliveryFrameIndex,
    width: wired.canvasW,
    height: wired.canvasH,
    outPath: '${root.path}/decoded$deliveryFrameIndex.rgba',
  );
  expect(
    decodedBytes.length,
    monitor.rgba.length,
    reason:
        '$name: decoded length must match canvas ${wired.canvasW}x${wired.canvasH}',
  );

  final decodedFrame = doc.ProgramFramePixels(
    frame: doc.ProgramFrame(
      deliveryFrameIndex: deliveryFrameIndex,
      effectEvaluationId: 'product-queue-mp4-decode',
    ),
    width: monitor.width,
    height: monitor.height,
    rgba: Uint8List.fromList(decodedBytes),
  );
  final diff = doc.measureDeliveryFramePixelDiff(
    preview: monitor,
    exportSample: decodedFrame,
  );

  final note =
      'delivery=$deliveryFrameIndex compareAt=canvas ${wired.canvasW}x${wired.canvasH} '
      'fps=${wired.fpsN}/${wired.fpsD} (raw outputSelection; no size/fps remap) '
      'maxChannelDelta=${diff.maxChannelDelta} '
      'differingPixelCount=${diff.differingPixelCount} '
      'identical=${diff.identical} via enqueue/runQueuedJob decode';

  if (diff.identical) {
    _row(name, 'BYTE_EQUAL', note);
  } else {
    _row(name, 'NOT_BYTE_EQUAL', note);
  }
  // Do not invent a pass threshold. Test only asserts the product path ran
  // and produced a comparable frame; numbers are the evidence.
  expect(monitor.width, wired.canvasW);
  expect(monitor.height, wired.canvasH);
}

void main() {
  tearDownAll(() {
    // ignore: avoid_print
    print('\n## Product queue real-media decode (monitor ↔ job output MP4)\n');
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

  test('baseline input.mp4 via product queue', () async {
    await _comparePicture(
      name: 'baseline_queue',
      setup: (root, lib) async {
        final w = _open(root, 'baseline', lib);
        w.openDemo();
        await w.importVideo(
          LocalFileGrant.fromUserSelection(File(_inputMp4)),
          expectedRevision: w.current.revision,
          acknowledgeVideoOnly: true,
        );
        final shortened = _shortenToOneSecond(w.current);
        w.close();
        _rewrite('${root.path}/db', shortened);
        final w2 = _open(root, 'baseline', lib);
        w2.openDemo();
        return w2;
      },
    );
  });

  test('transform2d via product queue', () async {
    await _comparePicture(
      name: 'transform2d_queue',
      setup: (root, lib) async {
        final w = _open(root, 'xform', lib);
        w.openDemo();
        await w.importVideo(
          LocalFileGrant.fromUserSelection(File(_inputMp4)),
          expectedRevision: w.current.revision,
          acknowledgeVideoOnly: true,
        );
        w.setClipTransform(
          _firstVideoClipId(w.current),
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
        final shortened = _shortenToOneSecond(w.current);
        w.close();
        _rewrite('${root.path}/db', shortened);
        final w2 = _open(root, 'xform', lib);
        w2.openDemo();
        return w2;
      },
    );
  });

  test('opacity via product queue', () async {
    await _comparePicture(
      name: 'opacity_queue',
      setup: (root, lib) async {
        final w = _open(root, 'opacity', lib);
        w.openDemo();
        await w.importVideo(
          LocalFileGrant.fromUserSelection(File(_inputMp4)),
          expectedRevision: w.current.revision,
          acknowledgeVideoOnly: true,
        );
        w.setClipOpacity(
          _firstVideoClipId(w.current),
          0.55,
          expectedRevision: w.current.revision,
        );
        final shortened = _shortenToOneSecond(w.current);
        w.close();
        _rewrite('${root.path}/db', shortened);
        final w2 = _open(root, 'opacity', lib);
        w2.openDemo();
        return w2;
      },
    );
  });

  test('multi-track via product queue', () async {
    await _comparePicture(
      name: 'multitrack_queue',
      setup: (root, lib) async {
        var w = _open(root, 'multi', lib);
        w.openDemo();
        await w.importVideo(
          LocalFileGrant.fromUserSelection(File(_inputMp4)),
          expectedRevision: w.current.revision,
          acknowledgeVideoOnly: true,
        );
        // Second import for upper track source.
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
        final vIdx = tracks.indexWhere((t) => t['kind'] == 'video');
        final video = Map<String, dynamic>.from(tracks[vIdx]);
        final items = (video['items'] as List)
            .map((i) => Map<String, dynamic>.from(i as Map))
            .toList();
        expect(items.length, greaterThanOrEqualTo(2));
        final lower = Map<String, dynamic>.from(video);
        final upper = Map<String, dynamic>.from(video);
        final upperId = 'track-upper-v';
        final aItem = Map<String, dynamic>.from(items[0]);
        final bItem = Map<String, dynamic>.from(items[1]);
        for (final item in [aItem, bItem]) {
          item['timelineRange'] = {
            'start': doc.Q.of(0).toJson(),
            'duration': doc.Q.of(1).toJson(),
          };
          if (item['sourceRange'] != null) {
            final sr = Map<String, dynamic>.from(item['sourceRange'] as Map);
            sr['start'] = doc.Q.of(0).toJson();
            sr['duration'] = doc.Q.of(1).toJson();
            item['sourceRange'] = sr;
          }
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
        seq['duration'] = doc.Q.of(1).toJson();
        json['sequences'] = [seq];
        final mutated = ProjectDocument.fromJson(json);
        w.close();
        _rewrite('${root.path}/db', mutated);
        w = _open(root, 'multi', lib);
        w.openDemo();
        return w;
      },
    );
  });

  test('product queue export audio vs monitor prepareProgramAudio', () async {
    final lib = _lib();
    if (lib == null) {
      _row('audio_queue', 'SKIP', 'no libstudio_media.so');
      return;
    }

    final root = Directory.systemTemp.createTempSync('pq-audio-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });

    // input.mp4 has no audio stream — remux with sine for this case only.
    final withAudio = File('${root.path}/input-with-sine.mp4');
    final mux = await Process.run('ffmpeg', [
      '-v',
      'error',
      '-i',
      _inputMp4,
      '-f',
      'lavfi',
      '-i',
      'sine=frequency=440:sample_rate=48000:duration=3',
      '-c:v',
      'copy',
      '-c:a',
      'aac',
      '-shortest',
      '-y',
      withAudio.path,
    ]);
    expect(mux.exitCode, 0, reason: '${mux.stderr}');
    _row(
      'audio_fixture',
      'DOCUMENTED',
      'input.mp4 has no audio; remuxed with sine AAC for product-queue audio case',
    );

    final wired = await _wireProduct(
      root: root,
      lib: lib,
      workspaceId: 'audio',
      mediaFile: withAudio,
      includeEmbeddedAudio: true,
      setupWorkspace: (root, lib) async {
        final w = _open(root, 'audio', lib);
        w.openDemo();
        await w.importVideo(
          LocalFileGrant.fromUserSelection(withAudio),
          expectedRevision: w.current.revision,
          acknowledgeVideoOnly: true,
        );
        final shortened = _shortenToOneSecond(w.current);
        w.close();
        _rewrite('${root.path}/db', shortened);
        final w2 = _open(root, 'audio', lib);
        w2.openDemo();
        return w2;
      },
    );
    addTearDown(wired.w.close);
    addTearDown(wired.session.dispose);
    final evaluator = wired.session.professional.programAudioEvaluator;
    expect(evaluator, isNotNull);

    // Monitor path: same prepareProgramAudio the product export uses.
    final project = Map<String, dynamic>.from(
      wired.session.professional.nleDocument.toJson(),
    );
    doc.patchProductShellAssetExternalLocators(
      project,
      uriByAssetId: {
        for (final e in Map<String, String>.from(
          wired.session.originalMediaBinUriByAssetId,
        ).entries)
          e.key: e.value,
      },
    );
    final prepDir = Directory('${root.path}/monitor-prep')..createSync();
    final previewEval = await evaluator!.prepareProgramAudio(
      projectDocument: project,
      includeEmbeddedAudioInProgramAudio: true,
      limiterChoice: const doc.ProgramLimiterChoice(enabled: false),
      directory: prepDir.path,
    );
    expect(previewEval.sampleCount, greaterThan(0));

    final id = wired.session.professional.enqueue(ExportPreset.h264);
    await wired.session.professional.runQueuedJob(id);
    final result = wired.session.professional.jobResults[id];
    expect(result, isNotNull);
    expect(File(result!.outputPath).existsSync(), isTrue);

    final decoded = File('${root.path}/export-decoded.f32');
    final dec = await Process.run('ffmpeg', [
      '-v',
      'error',
      '-i',
      result.outputPath,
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
    expect(prepBytes.length % 8, 0);
    expect(decBytes.length % 8, 0);
    final prepBd = ByteData.sublistView(prepBytes);
    final decBd = ByteData.sublistView(decBytes);
    final prepFrames = prepBytes.length ~/ 8;
    final decFrames = decBytes.length ~/ 8;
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

    var maxAbs = 0.0;
    var sumSq = 0.0;
    var cmpCount = 0;
    final nCmp = prepFrames < decFrames ? prepFrames : decFrames;
    for (var i = 0; i < nCmp; i++) {
      for (var c = 0; c < 2; c++) {
        final a = prepBd.getFloat32(i * 8 + c * 4, Endian.little);
        final b = decBd.getFloat32(i * 8 + c * 4, Endian.little);
        final d = (a - b).abs();
        if (d > maxAbs) maxAbs = d;
        sumSq += d * d;
        cmpCount++;
      }
    }
    final rms = cmpCount == 0 ? 0.0 : math.sqrt(sumSq / cmpCount);

    final note =
        'prepFrames=$prepFrames decFrames=$decFrames frameDelta=$frameDelta '
        'bestLag=$bestLag bestMeanAbs=$bestMean maxAbs=$maxAbs rms=$rms '
        'AAC loss recorded — not treated as effect diff; not claimed equal';
    _row('audio_queue', 'MEASURED', note);
    // ignore: avoid_print
    print('PRODUCT_QUEUE_AUDIO $note');

    expect(prepFrames, greaterThan(0));
    expect(decFrames, greaterThan(0));
    // No equality claim; assert only that both sides produced signal.
  }, timeout: const Timeout(Duration(minutes: 3)));
}
