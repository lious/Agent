import 'dart:io';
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

/// Diagnose product-queue MP4 decode vs monitor vs exportVideo vs source.
///
/// Does not invent a pass threshold. Does not claim preview=export.
/// Does not change product encoder settings.

String? _lib() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  const rebuilt =
      '/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so';
  return File(rebuilt).existsSync() ? rebuilt : null;
}

const _inputMp4 =
    '/workspace/studio-preview-export-consistency-v6-code/artifacts/local-video/input.mp4';

final class _LocalEncodeOk implements RenderJobExecutor {
  @override
  String get capabilityNote => 'test local encode ok';
  @override
  bool get supportsLocalEncode => true;
  @override
  Future<RenderExecutionResult> execute(RenderExecutionRequest request) async {
    throw StateError('S1 path must not fall through');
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

Future<Uint8List> _decodeFrame0({
  required String path,
  required int w,
  required int h,
  required String outPath,
}) async {
  final r = await Process.run('ffmpeg', [
    '-v',
    'error',
    '-i',
    path,
    '-vf',
    'select=eq(n\\,0),scale=$w:$h:flags=neighbor',
    '-vframes',
    '1',
    '-pix_fmt',
    'rgba',
    '-f',
    'rawvideo',
    '-y',
    outPath,
  ]);
  expect(r.exitCode, 0, reason: '${r.stderr}');
  return File(outPath).readAsBytesSync();
}

doc.DeliveryFramePixelDiff _diffBytes({
  required Uint8List a,
  required Uint8List b,
  required int w,
  required int h,
  required String labelA,
  required String labelB,
}) {
  expect(a.length, b.length, reason: '$labelA vs $labelB length');
  final pa = doc.ProgramFramePixels(
    frame: const doc.ProgramFrame(
      deliveryFrameIndex: 0,
      effectEvaluationId: 'a',
    ),
    width: w,
    height: h,
    rgba: a,
  );
  final pb = doc.ProgramFramePixels(
    frame: const doc.ProgramFrame(
      deliveryFrameIndex: 0,
      effectEvaluationId: 'b',
    ),
    width: w,
    height: h,
    rgba: b,
  );
  return doc.measureDeliveryFramePixelDiff(preview: pa, exportSample: pb);
}

double _meanAbs(Uint8List a, Uint8List b) {
  var sum = 0.0;
  for (var i = 0; i < a.length; i++) {
    sum += (a[i] - b[i]).abs();
  }
  return sum / a.length;
}

void _printDiff(String name, doc.DeliveryFramePixelDiff d, double meanAbs) {
  // ignore: avoid_print
  print(
    'DIAG $name identical=${d.identical} maxChannelDelta=${d.maxChannelDelta} '
    'differingPixelCount=${d.differingPixelCount} meanAbs=$meanAbs '
    'wxh=${d.width}x${d.height}',
  );
}

void main() {
  test(
    'diag: monitor vs exportVideo vs product-queue vs source vs reencode',
    () async {
      final lib = _lib();
      expect(lib, isNotNull);
      expect(File(_inputMp4).existsSync(), isTrue);

      final root = Directory.systemTemp.createTempSync('pq-diag-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      // Shared shortened workspace project.
      var w = _open(root, 'diag', lib!);
      w.openDemo();
      await w.importVideo(
        LocalFileGrant.fromUserSelection(File(_inputMp4)),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      final shortened = _shortenToOneSecond(w.current);
      w.close();
      _rewrite('${root.path}/db', shortened);
      w = _open(root, 'diag', lib);
      w.openDemo();
      addTearDown(w.close);

      final d = Map<String, dynamic>.from(w.current.toJson());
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
          liveDocument: () => w.current,
          previewDocumentAt: w.previewTimelineDocumentAt,
          admitPictureSamplingDocument: w.admitWorkbenchMediaForPictureSampling,
        ).call,
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );

      final snapshot = doc.NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {},
        captionEntries: doc.captionEntriesFromProjectJson(d),
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
        fixedProjectJson: d,
      );

      final monitor = await compositor.composePixels(
        doc.ProgramCompositorInput(
          snapshot: snapshot,
          deliveryFrameIndex: 0,
          limiterChoice: const doc.ProgramLimiterChoice(enabled: false),
        ),
      );

      // Source input.mp4 frame 0 at canvas size.
      final srcBytes = await _decodeFrame0(
        path: _inputMp4,
        w: cw,
        h: ch,
        outPath: '${root.path}/src0.rgba',
      );
      final monSrc = _diffBytes(
        a: monitor.rgba,
        b: srcBytes,
        w: cw,
        h: ch,
        labelA: 'monitor',
        labelB: 'source',
      );
      _printDiff('monitor_vs_source', monSrc, _meanAbs(monitor.rgba, srcBytes));

      // A) exportVideo (Foundation) — same encodeS1 path, no captureFrames.
      final evOut = File('${root.path}/exportVideo.mp4');
      final receipt = await w.exportVideo(evOut);
      expect(evOut.existsSync(), isTrue);
      // ignore: avoid_print
      print(
        'DIAG exportVideo receipt keys=${receipt.keys.toList()} '
        'videoReencodedAfterCompose=${receipt['videoReencodedAfterCompose']}',
      );
      final evDec = await _decodeFrame0(
        path: evOut.path,
        w: cw,
        h: ch,
        outPath: '${root.path}/ev0.rgba',
      );

      // B) product queue enqueue/runQueuedJob
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      session.professional.renderOutputDirectory = '${root.path}/out';
      Directory(session.professional.renderOutputDirectory!).createSync();
      session.professional.programAudioScratchDirectory = '${root.path}/pcm';
      Directory(session.professional.programAudioScratchDirectory!).createSync();
      session.professional.renderExecutor = _LocalEncodeOk();
      session.professional.bindNleDocument(w.current);
      final assetId = (w.current.toJson()['assets'] as List).first['id'] as String;
      final hash = (w.current.toJson()['assets'] as List).first['contentFingerprint']
              as String? ??
          'sha256:diag';
      session.putMedia(
        MediaBinEntry(
          source: MediaCacheSource(
            assetId: assetId,
            sourceHash: hash.startsWith('sha256:') ? hash.substring(7) : hash,
            uri: Uri.file(File(_inputMp4).absolute.path).toString(),
            durationUs: 1000000,
          ),
          name: 'input',
          type: MediaBinType.video,
        ),
      );
      session.professional.programCompositor = doc.S1ProgramCompositor(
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
      final jobId = session.professional.enqueue(ExportPreset.h264);
      await session.professional.runQueuedJob(jobId);
      final job = session.professional.jobResults[jobId];
      expect(job, isNotNull);
      expect(File(job!.outputPath).existsSync(), isTrue);
      // ignore: avoid_print
      print(
        'DIAG productQueue encoderNote=${job.encoderNote} path=${job.outputPath}',
      );
      final pqDec = await _decodeFrame0(
        path: job.outputPath,
        w: cw,
        h: ch,
        outPath: '${root.path}/pq0.rgba',
      );

      // Probe profiles/bitrates.
      for (final labeled in [
        ('source', _inputMp4),
        ('exportVideo', evOut.path),
        ('productQueue', job.outputPath),
      ]) {
        final probe = await Process.run('ffprobe', [
          '-v',
          'error',
          '-select_streams',
          'v:0',
          '-show_entries',
          'stream=codec_name,profile,level,bit_rate,width,height',
          '-of',
          'json',
          labeled.$2,
        ]);
        // ignore: avoid_print
        print('DIAG ffprobe_${labeled.$1} ${probe.stdout}');
      }

      final monEv = _diffBytes(
        a: monitor.rgba,
        b: evDec,
        w: cw,
        h: ch,
        labelA: 'monitor',
        labelB: 'exportVideo',
      );
      final monPq = _diffBytes(
        a: monitor.rgba,
        b: pqDec,
        w: cw,
        h: ch,
        labelA: 'monitor',
        labelB: 'productQueue',
      );
      final evPq = _diffBytes(
        a: evDec,
        b: pqDec,
        w: cw,
        h: ch,
        labelA: 'exportVideo',
        labelB: 'productQueue',
      );
      _printDiff('monitor_vs_exportVideo', monEv, _meanAbs(monitor.rgba, evDec));
      _printDiff('monitor_vs_productQueue', monPq, _meanAbs(monitor.rgba, pqDec));
      _printDiff('exportVideo_vs_productQueue', evPq, _meanAbs(evDec, pqDec));

      // C) encodeS1 + captureFrames: pre-encode RGBA vs monitor (should match).
      final dur = doc.Q.fromJson(
        Map<String, dynamic>.from(seq['duration'] as Map),
      );
      var frameCount =
          doc.FrameRate(fpsN, fpsD).frameIndex(dur, doc.Rounding.tiesToEven).toInt();
      if (frameCount < 1) frameCount = 1;
      final capOut = File('${root.path}/capture.mp4');
      final encoded = await doc.encodeS1ProgramFrameSequence(
        compositor: compositor,
        snapshot: snapshot,
        frameCount: frameCount,
        outputPath: capOut.path,
        fpsNum: fpsN,
        fpsDen: fpsD,
        limiterChoice: const doc.ProgramLimiterChoice(enabled: false),
        programAudioPlan: doc.planProductShellProgramAudio(
          includeEmbeddedAudioInProgramAudio: false,
          limiterChoice: const doc.ProgramLimiterChoice(enabled: false),
          previewCanPlayProgramAudio: false,
        ),
        captureFrames: const [0],
        preset: ExportPreset.h264,
      );
      final samples = encoded['preEncoderRgbaDiagnostic'] as List? ??
          encoded['preEncoderSamples'] as List? ?? const [];
      expect(samples, isNotEmpty);
      final sample = samples.first as Map;
      expect(sample['stage'], 'program-rgba-before-first-encode');
      final pre = Uint8List.fromList((sample['rgba'] as List).cast<int>());
      final monPre = _diffBytes(
        a: monitor.rgba,
        b: pre,
        w: cw,
        h: ch,
        labelA: 'monitor',
        labelB: 'preEncoder',
      );
      _printDiff('monitor_vs_preEncoder', monPre, _meanAbs(monitor.rgba, pre));
      expect(
        monPre.identical,
        isTrue,
        reason: 'pre-encode program frame must match monitor (same compositor)',
      );

      final capDec = await _decodeFrame0(
        path: capOut.path,
        w: cw,
        h: ch,
        outPath: '${root.path}/cap0.rgba',
      );
      final monCap = _diffBytes(
        a: monitor.rgba,
        b: capDec,
        w: cw,
        h: ch,
        labelA: 'monitor',
        labelB: 'encodeS1decode',
      );
      _printDiff(
        'monitor_vs_encodeS1_decode',
        monCap,
        _meanAbs(monitor.rgba, capDec),
      );

      // D) Test-only: re-encode monitor RGBA with product S1 x264 args, decode.
      // Product args: libx264 veryfast main yuv420p bt709 (no -b:v / no -crf).
      final rawMon = File('${root.path}/monitor.rgba')
        ..writeAsBytesSync(monitor.rgba);
      final reencDefault = File('${root.path}/reenc-s1-default.mp4');
      final enc1 = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-f',
        'rawvideo',
        '-pix_fmt',
        'rgba',
        '-s',
        '${cw}x$ch',
        '-r',
        '$fpsN/$fpsD',
        '-i',
        rawMon.path,
        '-frames:v',
        '1',
        '-c:v',
        'libx264',
        '-preset',
        'veryfast',
        '-profile:v',
        'main',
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
        '-y',
        reencDefault.path,
      ]);
      expect(enc1.exitCode, 0, reason: '${enc1.stderr}');
      final reencDefDec = await _decodeFrame0(
        path: reencDefault.path,
        w: cw,
        h: ch,
        outPath: '${root.path}/reenc-def0.rgba',
      );
      final monReencDef = _diffBytes(
        a: monitor.rgba,
        b: reencDefDec,
        w: cw,
        h: ch,
        labelA: 'monitor',
        labelB: 'reencS1default',
      );
      _printDiff(
        'monitor_vs_reenc_s1_default_args',
        monReencDef,
        _meanAbs(monitor.rgba, reencDefDec),
      );

      // E) Test-only: high quality CRF 12 (still not changing product settings).
      final reencHq = File('${root.path}/reenc-crf12.mp4');
      final enc2 = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-f',
        'rawvideo',
        '-pix_fmt',
        'rgba',
        '-s',
        '${cw}x$ch',
        '-r',
        '$fpsN/$fpsD',
        '-i',
        rawMon.path,
        '-frames:v',
        '1',
        '-c:v',
        'libx264',
        '-preset',
        'slow',
        '-crf',
        '12',
        '-profile:v',
        'high',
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
        '-y',
        reencHq.path,
      ]);
      expect(enc2.exitCode, 0, reason: '${enc2.stderr}');
      final reencHqDec = await _decodeFrame0(
        path: reencHq.path,
        w: cw,
        h: ch,
        outPath: '${root.path}/reenc-hq0.rgba',
      );
      final monReencHq = _diffBytes(
        a: monitor.rgba,
        b: reencHqDec,
        w: cw,
        h: ch,
        labelA: 'monitor',
        labelB: 'reencCrf12',
      );
      _printDiff(
        'monitor_vs_reenc_crf12_high',
        monReencHq,
        _meanAbs(monitor.rgba, reencHqDec),
      );

      // F) Test-only: lossless (qp 0) — if still large delta, not ordinary loss.
      final reencLossless = File('${root.path}/reenc-qp0.mp4');
      final enc3 = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-f',
        'rawvideo',
        '-pix_fmt',
        'rgba',
        '-s',
        '${cw}x$ch',
        '-r',
        '$fpsN/$fpsD',
        '-i',
        rawMon.path,
        '-frames:v',
        '1',
        '-c:v',
        'libx264',
        '-preset',
        'ultrafast',
        '-qp',
        '0',
        '-pix_fmt',
        'yuv444p',
        '-y',
        reencLossless.path,
      ]);
      expect(enc3.exitCode, 0, reason: '${enc3.stderr}');
      final reencLosslessDec = await _decodeFrame0(
        path: reencLossless.path,
        w: cw,
        h: ch,
        outPath: '${root.path}/reenc-lossless0.rgba',
      );
      final monLossless = _diffBytes(
        a: monitor.rgba,
        b: reencLosslessDec,
        w: cw,
        h: ch,
        labelA: 'monitor',
        labelB: 'reencQp0yuv444',
      );
      _printDiff(
        'monitor_vs_reenc_qp0_yuv444',
        monLossless,
        _meanAbs(monitor.rgba, reencLosslessDec),
      );

      // Summary conclusion flags (data only — not a pass gate).
      // ignore: avoid_print
      print(
        'DIAG_SUMMARY '
        'mon==src=${monSrc.identical} '
        'mon==preEncoder=${monPre.identical} '
        'ev==pq=${evPq.identical} '
        'monEv.max=${monEv.maxChannelDelta}/diff=${monEv.differingPixelCount} '
        'monPq.max=${monPq.maxChannelDelta}/diff=${monPq.differingPixelCount} '
        'reencS1.max=${monReencDef.maxChannelDelta}/diff=${monReencDef.differingPixelCount} '
        'reencHq.max=${monReencHq.maxChannelDelta}/diff=${monReencHq.differingPixelCount} '
        'reencLossless.max=${monLossless.maxChannelDelta}/diff=${monLossless.differingPixelCount}',
      );

      // Structural expectations that isolate the cause without inventing tolerance:
      // 1) pre-encode must match monitor (same compositor).
      // 2) exportVideo decode and product-queue decode should match each other
      //    if both use encodeS1 (same encoder path).
      expect(evPq.identical || evPq.maxChannelDelta <= monPq.maxChannelDelta,
          isTrue,
          reason:
              'If product queue uniquely diverges from exportVideo, that is a '
              'product-path bug. Got exportVideo_vs_productQueue '
              'max=${evPq.maxChannelDelta} diff=${evPq.differingPixelCount}');
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );
}
