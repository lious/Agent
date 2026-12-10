import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_media_cache/studio_media_cache_io.dart';
import 'package:test/test.dart';

String _hash(String seed) {
  final bytes = utf8.encode(seed.padRight(32, '0'));
  final digest = List.generate(32, (i) => bytes[i % bytes.length]);
  return digest.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}

Future<void> _makeSource(String path, int w, int h) async {
  // ffv1 in matroska keeps odd source sizes (e.g. 1281x721) lossless.
  final r = await Process.run('ffmpeg', [
    '-v', 'error', '-y',
    '-f', 'lavfi', '-i', 'color=white:s=${w}x$h:d=0.4:r=5',
    '-c:v', 'ffv1',
    path,
  ]);
  expect(r.exitCode, 0, reason: r.stderr.toString());
}

Future<Map<String, dynamic>> _probe(String path) async {
  final r = await Process.run('ffprobe', [
    '-v', 'error',
    '-select_streams', 'v:0',
    '-show_entries', 'stream=width,height,sample_aspect_ratio',
    '-of', 'json',
    path,
  ]);
  expect(r.exitCode, 0, reason: r.stderr.toString());
  final info = jsonDecode(r.stdout as String) as Map<String, dynamic>;
  return (info['streams'] as List).first as Map<String, dynamic>;
}

Future<Uint8List> _frameRgb(String path, int w, int h) async {
  final r = await Process.run(
    'ffmpeg',
    [
      '-v', 'error', '-i', path,
      '-frames:v', '1',
      '-pix_fmt', 'rgb24', '-f', 'rawvideo', '-',
    ],
    stdoutEncoding: null,
  );
  expect(r.exitCode, 0);
  final bytes = r.stdout as List<int>;
  expect(bytes.length, w * h * 3);
  return Uint8List.fromList(bytes);
}

(int, int, int) _px(Uint8List d, int w, int x, int y) {
  final i = (y * w + x) * 3;
  return (d[i], d[i + 1], d[i + 2]);
}

bool _isBlack((int, int, int) p) => p.$1 < 24 && p.$2 < 24 && p.$3 < 24;
bool _isWhite((int, int, int) p) => p.$1 > 200 && p.$2 > 200 && p.$3 > 200;

void main() {
  const policy = HighResProxyPolicy();
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('studio_proxy720_file_');
  });
  tearDown(() async {
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  group('proxy720p filter', () {
    test('proxy720p uses proportional scale plus opaque-black pad, not stretch', () {
      final plan = policy.plan(
        sourceHash: _hash('land'),
        width: 1281,
        height: 721,
        preferredTier: HighResProxyTier.proxy720p,
      );
      expect(plan, isNotNull);
      final filter = proxyVideoFilter(plan!);
      expect(
        filter,
        contains('scale=1280:720:force_original_aspect_ratio=decrease'),
      );
      expect(filter, contains('pad=1280:720:'));
      expect(filter, contains('black'));
      expect(filter, contains('setsar=1'));
    });

    test('half, quarter, lightweight540p keep the existing scale filter', () {
      for (final tier in [
        HighResProxyTier.half,
        HighResProxyTier.quarter,
        HighResProxyTier.lightweight540p,
      ]) {
        final plan = policy.plan(
          sourceHash: _hash('other'),
          width: 3840,
          height: 2160,
          preferredTier: tier,
        );
        expect(
          proxyVideoFilter(plan!),
          'scale=${plan.outputWidth}:${plan.outputHeight}:flags=fast_bilinear',
        );
      }
    });
  });

  group('proxy720p skip when source short side <= 720', () {
    test('plan returns null (explicit skip) instead of throwing', () {
      expect(
        policy.plan(
          sourceHash: _hash('lt'),
          width: 1280,
          height: 719,
          preferredTier: HighResProxyTier.proxy720p,
        ),
        isNull,
      );
      expect(
        policy.plan(
          sourceHash: _hash('eq'),
          width: 1280,
          height: 720,
          preferredTier: HighResProxyTier.proxy720p,
        ),
        isNull,
      );
      expect(
        policy.plan(
          sourceHash: _hash('eq-portrait'),
          width: 720,
          height: 1280,
          preferredTier: HighResProxyTier.proxy720p,
        ),
        isNull,
      );
    });
  });

  test('transcoder refuses a hand-built proxy720p plan when short side <= 720', () async {
    final src = '${tmp.path}/hand.mkv';
    await _makeSource(src, 1280, 720);
    final plan = HighResProxyPlan(
      tier: HighResProxyTier.proxy720p,
      mediaClass: HighResMediaClass.sdOrHd,
      sourceWidth: 1280,
      sourceHeight: 720,
      outputWidth: 1280,
      outputHeight: 720,
      targetBitrateKbps: 5000,
      cacheKey: _hash('hand'),
      reasonZh: '手写',
      reasonEn: 'hand-built',
    );
    final out = '${tmp.path}/hand_out.mp4';
    await expectLater(
      FfmpegProxyTranscoder().transcode(
        sourcePath: src,
        outputPath: out,
        plan: plan,
      ),
      throwsA(isA<StateError>()),
    );
    expect(File(out).existsSync(), isFalse);
  });

  group('real proxy720p file generation', () {
    test('landscape 1281x721 -> 1280x720 with 1px black pad, content not stretched', () async {
      final src = '${tmp.path}/land.mkv';
      await _makeSource(src, 1281, 721);
      final plan = policy.plan(
        sourceHash: _hash('land-real'),
        width: 1281,
        height: 721,
        preferredTier: HighResProxyTier.proxy720p,
      )!;
      expect([plan.outputWidth, plan.outputHeight], [1280, 720]);
      final out = '${tmp.path}/proxy_${plan.cacheKey}.mp4';
      final result = await FfmpegProxyTranscoder().transcode(
        sourcePath: src,
        outputPath: out,
        plan: plan,
      );
      expect(result.cancelled, isFalse);
      final s = await _probe(out);
      expect(s['width'], 1280);
      expect(s['height'], 720);
      expect(s['sample_aspect_ratio'], '1:1');

      final frame = await _frameRgb(out, 1280, 720);
      // Content scaled by short side 720: 1281*720/721 = 1279.19 -> 1279 px wide.
      // Output long edge 1280, so column 1279 is opaque-black pad.
      for (final y in [0, 360, 719]) {
        expect(_isWhite(_px(frame, 1280, 0, y)), isTrue, reason: 'left x=0 y=$y');
        expect(_isWhite(_px(frame, 1280, 1278, y)), isTrue, reason: 'x=1278 y=$y');
        expect(_isBlack(_px(frame, 1280, 1279, y)), isTrue, reason: 'pad x=1279 y=$y');
      }
    });

    test('portrait 1080x1920 -> 720x1280, full content, no pad', () async {
      final src = '${tmp.path}/port.mkv';
      await _makeSource(src, 1080, 1920);
      final plan = policy.plan(
        sourceHash: _hash('port-real'),
        width: 1080,
        height: 1920,
        preferredTier: HighResProxyTier.proxy720p,
      )!;
      expect([plan.outputWidth, plan.outputHeight], [720, 1280]);
      final out = '${tmp.path}/proxy_port.mp4';
      await FfmpegProxyTranscoder().transcode(
        sourcePath: src,
        outputPath: out,
        plan: plan,
      );
      final s = await _probe(out);
      expect(s['width'], 720);
      expect(s['height'], 1280);
      final frame = await _frameRgb(out, 720, 1280);
      expect(_isWhite(_px(frame, 720, 360, 0)), isTrue);
      expect(_isWhite(_px(frame, 720, 360, 1279)), isTrue);
    });

    test('short side <= 720 produces no proxy file', () async {
      for (final (w, h) in [(1280, 720), (1280, 719), (640, 1136)]) {
        final src = '${tmp.path}/small_${w}x$h.mkv';
        await _makeSource(src, w, h);
        final plan = policy.plan(
          sourceHash: _hash('small'),
          width: w,
          height: h,
          preferredTier: HighResProxyTier.proxy720p,
        );
        if (plan == null) continue; // caller skips explicitly
        final out = '${tmp.path}/should_not_exist_${w}x$h.mp4';
        await FfmpegProxyTranscoder().transcode(
          sourcePath: src,
          outputPath: out,
          plan: plan,
        );
        fail('proxy720p plan must be null for ${w}x$h');
      }
      final leftovers = tmp
          .listSync()
          .where((e) => e.path.endsWith('.mp4'))
          .toList();
      expect(leftovers, isEmpty);
    });

    test('lightweight540p real proxy unchanged: 3840x2160 -> 960x540', () async {
      final src = '${tmp.path}/fourk.mkv';
      await _makeSource(src, 3840, 2160);
      final plan = policy.plan(
        sourceHash: _hash('540'),
        width: 3840,
        height: 2160,
        preferredTier: HighResProxyTier.lightweight540p,
      )!;
      expect([plan.outputWidth, plan.outputHeight], [960, 540]);
      final out = '${tmp.path}/proxy_540.mp4';
      await FfmpegProxyTranscoder().transcode(
        sourcePath: src,
        outputPath: out,
        plan: plan,
      );
      final s = await _probe(out);
      expect(s['width'], 960);
      expect(s['height'], 540);
    });
  });
}
