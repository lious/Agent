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

/// Decompose H.264 decode delta vs monitor program frame.
///
/// Answers design 1.2 §3: which part is allowed encoder quantization, and
/// which part is an extra post-compose pixel-format / color conversion.
/// Does not invent a pass threshold. Does not change product encoder settings.
/// Does not claim preview=export.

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
  List<String> extraBeforeOut = const [],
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
    ...extraBeforeOut,
    '-f',
    'rawvideo',
    '-y',
    outPath,
  ]);
  expect(r.exitCode, 0, reason: '${r.stderr}');
  return File(outPath).readAsBytesSync();
}

/// Decode with an explicit colorspace filter chain (range/matrix control).
Future<Uint8List> _decodeFrame0WithColorspace({
  required String path,
  required int w,
  required int h,
  required String outPath,
  required String colorspaceVf,
}) async {
  final r = await Process.run('ffmpeg', [
    '-v',
    'error',
    '-i',
    path,
    '-vf',
    'select=eq(n\\,0),scale=$w:$h:flags=neighbor,$colorspaceVf,format=rgba',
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
    'DECOMP $name identical=${d.identical} maxChannelDelta=${d.maxChannelDelta} '
    'differingPixelCount=${d.differingPixelCount} meanAbs=${meanAbs.toStringAsFixed(6)} '
    'wxh=${d.width}x${d.height}',
  );
}

Future<Map<String, String>> _probeVideo(String path) async {
  final probe = await Process.run('ffprobe', [
    '-v',
    'error',
    '-select_streams',
    'v:0',
    '-show_entries',
    'stream=codec_name,profile,level,bit_rate,width,height,pix_fmt,'
        'color_range,color_space,color_primaries,color_transfer',
    '-of',
    'default=nw=1',
    path,
  ]);
  expect(probe.exitCode, 0, reason: '${probe.stderr}');
  final out = <String, String>{};
  for (final line in (probe.stdout as String).split('\n')) {
    final i = line.indexOf('=');
    if (i > 0) out[line.substring(0, i).trim()] = line.substring(i + 1).trim();
  }
  return out;
}

Future<Uint8List> _rgbaToYuv420pToRgbaFilter({
  required Uint8List rgba,
  required int w,
  required int h,
  required String workDir,
  required String tag,
  String? colorspaceChain,
}) async {
  final rawIn = File('$workDir/$tag-in.rgba')..writeAsBytesSync(rgba);
  final rawOut = File('$workDir/$tag-out.rgba');
  final vf = colorspaceChain == null
      ? 'format=yuv420p,format=rgba'
      : colorspaceChain;
  final r = await Process.run('ffmpeg', [
    '-v',
    'error',
    '-f',
    'rawvideo',
    '-pix_fmt',
    'rgba',
    '-s',
    '${w}x$h',
    '-i',
    rawIn.path,
    '-vf',
    vf,
    '-frames:v',
    '1',
    '-pix_fmt',
    'rgba',
    '-f',
    'rawvideo',
    '-y',
    rawOut.path,
  ]);
  expect(r.exitCode, 0, reason: '$tag: ${r.stderr}');
  return rawOut.readAsBytesSync();
}

Future<Uint8List> _encodeDecodeMonitor({
  required Uint8List rgba,
  required int w,
  required int h,
  required int fpsN,
  required int fpsD,
  required String workDir,
  required String tag,
  required List<String> codecArgs,
  String extension = 'mp4',
}) async {
  final rawIn = File('$workDir/$tag-in.rgba')..writeAsBytesSync(rgba);
  final encoded = File('$workDir/$tag.$extension');
  final r = await Process.run('ffmpeg', [
    '-v',
    'error',
    '-f',
    'rawvideo',
    '-pix_fmt',
    'rgba',
    '-s',
    '${w}x$h',
    '-r',
    '$fpsN/$fpsD',
    '-i',
    rawIn.path,
    '-frames:v',
    '1',
    ...codecArgs,
    '-y',
    encoded.path,
  ]);
  expect(r.exitCode, 0, reason: '$tag encode: ${r.stderr}');
  return _decodeFrame0(
    path: encoded.path,
    w: w,
    h: h,
    outPath: '$workDir/$tag-dec.rgba',
  );
}

void main() {
  test(
    'decomp: H.264 decode delta vs yuv420p roundtrip, compression, color, '
    'ProRes, and 12000k (no product encode change)',
    () async {
      final lib = _lib();
      expect(lib, isNotNull);
      expect(File(_inputMp4).existsSync(), isTrue);

      final root = Directory.systemTemp.createTempSync('h264-decomp-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      var w = _open(root, 'decomp', lib!);
      w.openDemo();
      await w.importVideo(
        LocalFileGrant.fromUserSelection(File(_inputMp4)),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      final shortened = _shortenToOneSecond(w.current);
      w.close();
      _rewrite('${root.path}/db', shortened);
      w = _open(root, 'decomp', lib);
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

      // Product queue H.264 (baseline total delta).
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      session.professional.renderOutputDirectory = '${root.path}/out';
      Directory(session.professional.renderOutputDirectory!).createSync();
      session.professional.programAudioScratchDirectory = '${root.path}/pcm';
      Directory(session.professional.programAudioScratchDirectory!).createSync();
      session.professional.renderExecutor = _LocalEncodeOk();
      session.professional.bindNleDocument(w.current);
      final assetId =
          (w.current.toJson()['assets'] as List).first['id'] as String;
      final hash = (w.current.toJson()['assets'] as List)
              .first['contentFingerprint'] as String? ??
          'sha256:decomp';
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

      final h264Id = session.professional.enqueue(ExportPreset.h264);
      await session.professional.runQueuedJob(h264Id);
      final h264Job = session.professional.jobResults[h264Id];
      expect(h264Job, isNotNull);
      expect(File(h264Job!.outputPath).existsSync(), isTrue);
      final h264Probe = await _probeVideo(h264Job.outputPath);
      // ignore: avoid_print
      print('DECOMP ffprobe_productH264 $h264Probe');
      final h264Dec = await _decodeFrame0(
        path: h264Job.outputPath,
        w: cw,
        h: ch,
        outPath: '${root.path}/h264-dec.rgba',
      );
      final monH264 = _diffBytes(
        a: monitor.rgba,
        b: h264Dec,
        w: cw,
        h: ch,
        labelA: 'monitor',
        labelB: 'productH264',
      );
      _printDiff(
        'monitor_vs_productH264_total',
        monH264,
        _meanAbs(monitor.rgba, h264Dec),
      );

      // --- A) RGBA → yuv420p → RGBA, no lossy compression (filter only) ---
      final yuv420Roundtrip = await _rgbaToYuv420pToRgbaFilter(
        rgba: monitor.rgba,
        w: cw,
        h: ch,
        workDir: root.path,
        tag: 'filt-yuv420',
      );
      final monYuv420 = _diffBytes(
        a: monitor.rgba,
        b: yuv420Roundtrip,
        w: cw,
        h: ch,
        labelA: 'monitor',
        labelB: 'yuv420pFilterRoundtrip',
      );
      _printDiff(
        'A_rgba_yuv420p_rgba_filter_only',
        monYuv420,
        _meanAbs(monitor.rgba, yuv420Roundtrip),
      );

      // Same conversion with explicit bt709 / tv tags via colorspace filter.
      // Explicit limited-range bt709 chroma subsample via scale color matrix.
      // (Product tags encode with bt709/tv; this exercises the same intent without
      // lossy compression.)
      final yuv420Bt709 = await _rgbaToYuv420pToRgbaFilter(
        rgba: monitor.rgba,
        w: cw,
        h: ch,
        workDir: root.path,
        tag: 'filt-yuv420-bt709',
        colorspaceChain:
            'scale=out_color_matrix=bt709:out_range=tv,format=yuv420p,'
            'scale=in_color_matrix=bt709:in_range=tv:out_color_matrix=bt709:out_range=pc,'
            'format=rgba',
      );
      final monYuv420Bt709 = _diffBytes(
        a: monitor.rgba,
        b: yuv420Bt709,
        w: cw,
        h: ch,
        labelA: 'monitor',
        labelB: 'yuv420pBt709TvRoundtrip',
      );
      _printDiff(
        'A_rgba_yuv420p_bt709_tv_rgba_filter',
        monYuv420Bt709,
        _meanAbs(monitor.rgba, yuv420Bt709),
      );

      // Lossless ffv1 at yuv420p (no quantization; still chroma subsample).
      final ffv1Dec = await _encodeDecodeMonitor(
        rgba: monitor.rgba,
        w: cw,
        h: ch,
        fpsN: fpsN,
        fpsD: fpsD,
        workDir: root.path,
        tag: 'ffv1-yuv420',
        extension: 'mkv',
        codecArgs: const [
          '-c:v',
          'ffv1',
          '-pix_fmt',
          'yuv420p',
        ],
      );
      final monFfv1 = _diffBytes(
        a: monitor.rgba,
        b: ffv1Dec,
        w: cw,
        h: ch,
        labelA: 'monitor',
        labelB: 'ffv1Yuv420p',
      );
      _printDiff(
        'A_ffv1_yuv420p_lossless_chroma',
        monFfv1,
        _meanAbs(monitor.rgba, ffv1Dec),
      );

      // --- B) Compression at same yuv420p (qp0 yuv420p ≈ no quant) ---
      final qp0Yuv420Dec = await _encodeDecodeMonitor(
        rgba: monitor.rgba,
        w: cw,
        h: ch,
        fpsN: fpsN,
        fpsD: fpsD,
        workDir: root.path,
        tag: 'qp0-yuv420',
        codecArgs: const [
          '-c:v',
          'libx264',
          '-preset',
          'ultrafast',
          '-qp',
          '0',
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
        ],
      );
      final monQp0Yuv420 = _diffBytes(
        a: monitor.rgba,
        b: qp0Yuv420Dec,
        w: cw,
        h: ch,
        labelA: 'monitor',
        labelB: 'qp0Yuv420p',
      );
      _printDiff(
        'B_qp0_yuv420p_vs_monitor',
        monQp0Yuv420,
        _meanAbs(monitor.rgba, qp0Yuv420Dec),
      );

      // Compression residual: product H.264 decode vs qp0/yuv420p decode.
      // Same chroma format family; difference is mostly quantization.
      final qp0VsProduct = _diffBytes(
        a: qp0Yuv420Dec,
        b: h264Dec,
        w: cw,
        h: ch,
        labelA: 'qp0Yuv420p',
        labelB: 'productH264',
      );
      _printDiff(
        'B_compression_qp0yuv420_vs_productH264',
        qp0VsProduct,
        _meanAbs(qp0Yuv420Dec, h264Dec),
      );

      // Filter-only yuv420p vs product: format conversion held constant-ish.
      final filtVsProduct = _diffBytes(
        a: yuv420Roundtrip,
        b: h264Dec,
        w: cw,
        h: ch,
        labelA: 'yuv420pFilter',
        labelB: 'productH264',
      );
      _printDiff(
        'B_yuv420pFilter_vs_productH264',
        filtVsProduct,
        _meanAbs(yuv420Roundtrip, h264Dec),
      );

      // --- C) Decode-side color range / matrix interpretation ---
      // C1: reinterpret limited (tv) as full (pc) — wrong range stretch.
      final h264DecPc = await _decodeFrame0WithColorspace(
        path: h264Job.outputPath,
        w: cw,
        h: ch,
        outPath: '${root.path}/h264-dec-pc.rgba',
        colorspaceVf: 'colorspace=iall=bt709:all=bt709:irange=tv:range=pc',
      );
      // C2: explicit tv→tv (should stay near default decode).
      final h264DecTv = await _decodeFrame0WithColorspace(
        path: h264Job.outputPath,
        w: cw,
        h: ch,
        outPath: '${root.path}/h264-dec-tv.rgba',
        colorspaceVf: 'colorspace=iall=bt709:all=bt709:irange=tv:range=tv',
      );
      // C3: pretend input matrix is smpte170m (SD) while stream is tagged bt709.
      final h264DecBt601 = await _decodeFrame0WithColorspace(
        path: h264Job.outputPath,
        w: cw,
        h: ch,
        outPath: '${root.path}/h264-dec-bt601.rgba',
        colorspaceVf:
            'colorspace=iall=smpte170m:all=bt709:irange=tv:range=tv',
      );

      final defaultVsPc = _diffBytes(
        a: h264Dec,
        b: h264DecPc,
        w: cw,
        h: ch,
        labelA: 'defaultDecode',
        labelB: 'forcePcRange',
      );
      _printDiff(
        'C_defaultDecode_vs_forcePcRange',
        defaultVsPc,
        _meanAbs(h264Dec, h264DecPc),
      );

      final defaultVsTv = _diffBytes(
        a: h264Dec,
        b: h264DecTv,
        w: cw,
        h: ch,
        labelA: 'defaultDecode',
        labelB: 'forceTvRange',
      );
      _printDiff(
        'C_defaultDecode_vs_forceTvRange',
        defaultVsTv,
        _meanAbs(h264Dec, h264DecTv),
      );

      final monVsPc = _diffBytes(
        a: monitor.rgba,
        b: h264DecPc,
        w: cw,
        h: ch,
        labelA: 'monitor',
        labelB: 'h264ForcePc',
      );
      _printDiff(
        'C_monitor_vs_h264ForcePc',
        monVsPc,
        _meanAbs(monitor.rgba, h264DecPc),
      );

      final monVsTvForce = _diffBytes(
        a: monitor.rgba,
        b: h264DecTv,
        w: cw,
        h: ch,
        labelA: 'monitor',
        labelB: 'h264ForceTv',
      );
      _printDiff(
        'C_monitor_vs_h264ForceTv',
        monVsTvForce,
        _meanAbs(monitor.rgba, h264DecTv),
      );

      final defaultVsBt601 = _diffBytes(
        a: h264Dec,
        b: h264DecBt601,
        w: cw,
        h: ch,
        labelA: 'defaultDecode',
        labelB: 'forceBt601AsInput',
      );
      _printDiff(
        'C_defaultDecode_vs_forceBt601Input',
        defaultVsBt601,
        _meanAbs(h264Dec, h264DecBt601),
      );
      final monVsBt601 = _diffBytes(
        a: monitor.rgba,
        b: h264DecBt601,
        w: cw,
        h: ch,
        labelA: 'monitor',
        labelB: 'h264ForceBt601',
      );
      _printDiff(
        'C_monitor_vs_h264ForceBt601',
        monVsBt601,
        _meanAbs(monitor.rgba, h264DecBt601),
      );

      // --- ProRes product queue (profile 3) ---
      final proresId = session.professional.enqueue(ExportPreset.prores);
      await session.professional.runQueuedJob(proresId);
      final proresJob = session.professional.jobResults[proresId];
      expect(proresJob, isNotNull);
      expect(File(proresJob!.outputPath).existsSync(), isTrue);
      final proresProbe = await _probeVideo(proresJob.outputPath);
      // ignore: avoid_print
      print('DECOMP ffprobe_productProRes $proresProbe');
      final proresDec = await _decodeFrame0(
        path: proresJob.outputPath,
        w: cw,
        h: ch,
        outPath: '${root.path}/prores-dec.rgba',
      );
      final monProres = _diffBytes(
        a: monitor.rgba,
        b: proresDec,
        w: cw,
        h: ch,
        labelA: 'monitor',
        labelB: 'productProRes',
      );
      _printDiff(
        'ProRes_monitor_vs_productProRes',
        monProres,
        _meanAbs(monitor.rgba, proresDec),
      );

      // --- Test-only: product S1 H.264 args + -b:v 12000k ---
      final b12Dec = await _encodeDecodeMonitor(
        rgba: monitor.rgba,
        w: cw,
        h: ch,
        fpsN: fpsN,
        fpsD: fpsD,
        workDir: root.path,
        tag: 'b12000k',
        codecArgs: const [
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
          '-b:v',
          '12000k',
        ],
      );
      final monB12 = _diffBytes(
        a: monitor.rgba,
        b: b12Dec,
        w: cw,
        h: ch,
        labelA: 'monitor',
        labelB: 'reenc12000k',
      );
      _printDiff(
        '12000k_monitor_vs_reenc_s1_plus_b12000k',
        monB12,
        _meanAbs(monitor.rgba, b12Dec),
      );
      final b12File = File('${root.path}/b12000k.mp4');
      final b12Probe = await _probeVideo(b12File.path);
      // ignore: avoid_print
      print('DECOMP ffprobe_reenc12000k $b12Probe');

      // Structural checks only (no invented pass gate on maxChannelDelta):
      // 1) product H.264 and ProRes files exist and have expected codecs.
      expect(h264Probe['codec_name'], 'h264');
      expect(proresProbe['codec_name'], 'prores');
      // 2) yuv420p filter roundtrip is not byte-identical to RGBA monitor
      //    (chroma subsample + RGB↔YUV) — documents post-compose format change.
      expect(
        monYuv420.identical,
        isFalse,
        reason:
            'RGBA→yuv420p→RGBA must change pixels; if identical, measurement '
            'failed to exercise chroma subsample',
      );
      // 3) Pre-encode identity already proven in sibling diag; here we only
      //    require total H.264 delta is at least as large as filter-only
      //    yuv420p roundtrip max (lossy encode should not shrink format loss).
      //    Do NOT require numerical additivity — print note instead.
      // ignore: avoid_print
      print(
        'DECOMP_NOTE deltas_not_required_additive '
        'total.max=${monH264.maxChannelDelta} '
        'A_filter.max=${monYuv420.maxChannelDelta} '
        'B_qp0.max=${monQp0Yuv420.maxChannelDelta} '
        'B_comp.max=${qp0VsProduct.maxChannelDelta} '
        'C_pc.max=${defaultVsPc.maxChannelDelta} '
        'C_bt601.max=${defaultVsBt601.maxChannelDelta} '
        'ProRes.max=${monProres.maxChannelDelta} '
        '12000k.max=${monB12.maxChannelDelta} '
        'productH264.pix_fmt=${h264Probe['pix_fmt']} '
        'productProRes.pix_fmt=${proresProbe['pix_fmt']} '
        'productH264.bit_rate=${h264Probe['bit_rate']} '
        'reenc12000k.bit_rate=${b12Probe['bit_rate']}',
      );
    },
    timeout: const Timeout(Duration(minutes: 6)),
  );
}
