import 'dart:convert';
import 'dart:io';

import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_media_cache/studio_media_cache_io.dart';
import 'package:test/test.dart';

String _hash(String seed) {
  // Stable 64-hex for tests (not cryptographic need beyond format).
  final bytes = utf8.encode(seed.padRight(32, '0'));
  final digest = List.generate(32, (i) => bytes[i % bytes.length]);
  return digest.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}

void main() {
  group('HighResProxyPolicy', () {
    const policy = HighResProxyPolicy();

    test('grades 4K to quarter 960x540 with even dims and stable cache key', () {
      final sourceHash = _hash('4k-source');
      final plan = policy.plan(
        sourceHash: sourceHash,
        width: 3840,
        height: 2160,
        bitrateBps: 80000000,
        frameRate: 30,
      )!;
      expect(plan.mediaClass, HighResMediaClass.uhd4k);
      expect(plan.tier, HighResProxyTier.quarter);
      expect(plan.outputWidth, 960);
      expect(plan.outputHeight, 540);
      expect(plan.outputWidth.isEven, isTrue);
      expect(plan.outputHeight.isEven, isTrue);
      expect(plan.cacheKey, hasLength(64));
      final again = policy.plan(
        sourceHash: sourceHash,
        width: 3840,
        height: 2160,
        bitrateBps: 80000000,
        frameRate: 30,
      )!;
      expect(again.cacheKey, plan.cacheKey);
    });

    test('grades 8K to lightweight540p', () {
      final plan = policy.plan(
        sourceHash: _hash('8k'),
        width: 7680,
        height: 4320,
      )!;
      expect(plan.mediaClass, HighResMediaClass.uhd8k);
      expect(plan.tier, HighResProxyTier.lightweight540p);
      expect(plan.outputHeight, 540);
      expect(plan.outputWidth.isEven, isTrue);
    });

    test('odd source dims still even-align', () {
      final size = policy.outputSize(
        sourceWidth: 1921,
        sourceHeight: 1081,
        tier: HighResProxyTier.half,
      );
      expect(size.$1.isEven, isTrue);
      expect(size.$2.isEven, isTrue);
    });

    test('proxy720p landscape 1281x721 -> 1280x720 with long edge rounded up', () {
      expect(
        HighResProxyPolicy.shouldGenerateProxy720p(
          sourceWidth: 1281,
          sourceHeight: 721,
        ),
        isTrue,
      );
      final size = policy.outputSize(
        sourceWidth: 1281,
        sourceHeight: 721,
        tier: HighResProxyTier.proxy720p,
      );
      expect(size, (1280, 720));
    });

    test('proxy720p portrait 1080x1920 -> 720x1280', () {
      expect(
        HighResProxyPolicy.shouldGenerateProxy720p(
          sourceWidth: 1080,
          sourceHeight: 1920,
        ),
        isTrue,
      );
      final size = policy.outputSize(
        sourceWidth: 1080,
        sourceHeight: 1920,
        tier: HighResProxyTier.proxy720p,
      );
      expect(size, (720, 1280));
    });

    test('proxy720p does not generate when short side < 720', () {
      expect(
        HighResProxyPolicy.shouldGenerateProxy720p(
          sourceWidth: 1280,
          sourceHeight: 719,
        ),
        isFalse,
      );
      expect(
        () => policy.outputSize(
          sourceWidth: 1280,
          sourceHeight: 719,
          tier: HighResProxyTier.proxy720p,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('proxy720p does not generate when short side == 720', () {
      expect(
        HighResProxyPolicy.shouldGenerateProxy720p(
          sourceWidth: 1280,
          sourceHeight: 720,
        ),
        isFalse,
      );
      expect(
        () => policy.outputSize(
          sourceWidth: 1280,
          sourceHeight: 720,
          tier: HighResProxyTier.proxy720p,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('lightweight540p still even-aligns downward and fixes height 540', () {
      final landscape = policy.outputSize(
        sourceWidth: 1920,
        sourceHeight: 1080,
        tier: HighResProxyTier.lightweight540p,
      );
      expect(landscape.$2, 540);
      expect(landscape.$1, 960);
      // Portrait still uses fixed height 540 (not short-side 540).
      final portrait = policy.outputSize(
        sourceWidth: 1080,
        sourceHeight: 1920,
        tier: HighResProxyTier.lightweight540p,
      );
      expect(portrait.$2, 540);
      expect(portrait.$1, 304); // evenAlign(round(1080*540/1920))=evenAlign(304)
      // Odd computed width still rounds down via evenAlign, not up.
      final odd = policy.outputSize(
        sourceWidth: 1281,
        sourceHeight: 721,
        tier: HighResProxyTier.lightweight540p,
      );
      expect(odd.$2, 540);
      expect(odd.$1.isEven, isTrue);
      expect(odd.$1, lessThanOrEqualTo((1281 * 540 / 721).round()));
    });
  });

  group('ProxyPlaybackSwitchController', () {
    test('edit prefers ready proxy; export always master', () {
      final c = ProxyPlaybackSwitchController(preferProxyForEdit: true);
      final play = c.resolvePathForPlayback(
        masterUri: '/master/4k.mp4',
        proxyUri: '/proxy/quarter.mp4',
        proxyReady: true,
      );
      expect(play.usingProxy, isTrue);
      expect(play.uri, '/proxy/quarter.mp4');
      expect(play.exportAlwaysMaster, isTrue);
      expect(
        c.resolvePathForExport(
          masterUri: '/master/4k.mp4',
          proxyUri: '/proxy/quarter.mp4',
        ),
        '/master/4k.mp4',
      );
    });

    test('honest fallback when proxy not ready', () {
      final c = ProxyPlaybackSwitchController(preferProxyForEdit: true);
      final play = c.resolvePathForPlayback(
        masterUri: '/master/4k.mp4',
        proxyReady: false,
      );
      expect(play.usingProxy, isFalse);
      expect(play.fellBackToMaster, isTrue);
      expect(play.noteZh, contains('诚实回退'));
    });
  });

  group('TimelinePreRenderPlanner', () {
    const planner = TimelinePreRenderPlanner();

    test('fingerprint change dirties only affected segment', () {
      final s1 = planner.buildSegment(
        id: 'seg-1',
        startMs: 0,
        endMs: 1000,
        content: {'clip': 'A', 'filter': 'none'},
      );
      final s2 = planner.buildSegment(
        id: 'seg-2',
        startMs: 1000,
        endMs: 2000,
        content: {'clip': 'B', 'filter': 'none'},
      );
      final cached = [
        s1.copyWith(
          status: TimelinePreRenderStatus.valid,
          cacheUri: 'mem://s1',
          sizeBytes: 100,
          lastRenderedAt: DateTime.utc(2026, 1, 1),
        ),
        s2.copyWith(
          status: TimelinePreRenderStatus.valid,
          cacheUri: 'mem://s2',
          sizeBytes: 100,
          lastRenderedAt: DateTime.utc(2026, 1, 2),
        ),
      ];
      final desired = [
        s1,
        planner.buildSegment(
          id: 'seg-2',
          startMs: 1000,
          endMs: 2000,
          content: {'clip': 'B', 'filter': 'blur'},
        ),
      ];
      final plan = planner.plan(
        desired: desired,
        existing: cached,
        playheadMs: 1500,
      );
      expect(plan.reusableIds, ['seg-1']);
      expect(plan.renderOrderIds, ['seg-2']);
      expect(plan.validCount, 1);
      expect(plan.staleCount, 1);
      // playhead near seg-2 → still only dirty id
      expect(plan.renderOrderIds.first, 'seg-2');
    });

    test('playhead priority sorts dirty segments', () {
      final a = planner.buildSegment(
        id: 'far',
        startMs: 5000,
        endMs: 6000,
        content: {'n': 1},
      );
      final b = planner.buildSegment(
        id: 'near',
        startMs: 100,
        endMs: 200,
        content: {'n': 2},
      );
      final plan = planner.plan(desired: [a, b], playheadMs: 0);
      expect(plan.renderOrderIds, ['near', 'far']);
    });

    test('disk budget evicts oldest valid first', () {
      final older = planner
          .buildSegment(
            id: 'old',
            startMs: 0,
            endMs: 10,
            content: {'k': 'old'},
          )
          .copyWith(
            status: TimelinePreRenderStatus.valid,
            cacheUri: 'mem://old',
            sizeBytes: 80,
            lastRenderedAt: DateTime.utc(2026, 1, 1),
          );
      final newer = planner
          .buildSegment(
            id: 'new',
            startMs: 10,
            endMs: 20,
            content: {'k': 'new'},
          )
          .copyWith(
            status: TimelinePreRenderStatus.valid,
            cacheUri: 'mem://new',
            sizeBytes: 80,
            lastRenderedAt: DateTime.utc(2026, 1, 2),
          );
      final plan = planner.plan(
        desired: [older, newer],
        existing: [older, newer],
        maxBudgetBytes: 100,
      );
      expect(plan.evictIds, contains('old'));
      expect(plan.segments.firstWhere((s) => s.id == 'old').status,
          TimelinePreRenderStatus.stale);
      expect(plan.segments.firstWhere((s) => s.id == 'new').status,
          TimelinePreRenderStatus.valid);
    });
  });

  group('Unavailable stubs', () {
    test('proxy transcoder throws honest unsupported', () async {
      expect(
        () => const UnavailableProxyTranscoder().transcode(
          sourcePath: '/x',
          outputPath: '/y',
          plan: const HighResProxyPolicy().plan(
            sourceHash: _hash('x'),
            width: 3840,
            height: 2160,
          )!,
        ),
        throwsA(isA<UnsupportedError>()),
      );
    });
  });

  group('real FFmpeg 4K proxy + prerender', () {
    late Directory tmp;

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('studio_hr_proxy_test_');
    });

    tearDown(() async {
      if (await tmp.exists()) await tmp.delete(recursive: true);
    });

    test('quarter proxy + dirty-only prerender', () async {
      final ffmpeg = await Process.run('ffmpeg', ['-version']);
      expect(ffmpeg.exitCode, 0, reason: 'ffmpeg must be available');

      final source = File('${tmp.path}/src_4k.mp4');
      final gen = await Process.run('ffmpeg', [
        '-y',
        '-f',
        'lavfi',
        '-i',
        'testsrc=size=3840x2160:rate=24:duration=2',
        '-f',
        'lavfi',
        '-i',
        'sine=frequency=440:duration=2',
        '-c:v',
        'libx264',
        '-b:v',
        '25M',
        '-pix_fmt',
        'yuv420p',
        '-c:a',
        'aac',
        '-shortest',
        source.path,
      ]);
      expect(gen.exitCode, 0, reason: gen.stderr.toString());

      final policy = const HighResProxyPolicy();
      final plan = policy.plan(
        sourceHash: _hash('real-4k'),
        width: 3840,
        height: 2160,
      )!;
      expect(plan.outputWidth, 960);
      expect(plan.outputHeight, 540);

      final proxyOut = '${tmp.path}/proxy_${plan.cacheKey}.mp4';
      final transcoder = FfmpegProxyTranscoder();
      final first = await transcoder.transcode(
        sourcePath: source.path,
        outputPath: proxyOut,
        plan: plan,
      );
      expect(first.cacheHit, isFalse);
      expect(first.cancelled, isFalse);
      expect(first.outputWidth, 960);
      expect(File(proxyOut).existsSync(), isTrue);

      final probe = await Process.run('ffprobe', [
        '-v',
        'error',
        '-select_streams',
        'v:0',
        '-show_entries',
        'stream=width,height,duration',
        '-of',
        'json',
        proxyOut,
      ]);
      expect(probe.exitCode, 0);
      final info = jsonDecode(probe.stdout as String) as Map;
      final stream = (info['streams'] as List).first as Map;
      expect(stream['width'], 960);
      expect(stream['height'], 540);
      final srcLen = await source.length();
      final proxyLen = await File(proxyOut).length();
      expect(proxyLen, lessThan(srcLen));

      final hit = await transcoder.transcode(
        sourcePath: source.path,
        outputPath: proxyOut,
        plan: plan,
      );
      expect(hit.cacheHit, isTrue);

      final planner = const TimelinePreRenderPlanner();
      final seg1 = planner.buildSegment(
        id: 'p1',
        startMs: 0,
        endMs: 800,
        content: {'filter': 'none'},
      );
      final seg2 = planner.buildSegment(
        id: 'p2',
        startMs: 800,
        endMs: 1600,
        content: {'filter': 'none'},
      );
      final executor = FfmpegPreRenderExecutor();
      final out1 = '${tmp.path}/prerender_p1.mp4';
      final out2 = '${tmp.path}/prerender_p2.mp4';
      final r1 = await executor.renderSegment(
        sourcePath: source.path,
        segment: seg1,
        outputPath: out1,
      );
      final r2 = await executor.renderSegment(
        sourcePath: source.path,
        segment: seg2,
        outputPath: out2,
      );
      expect(r1.cacheHit, isFalse);
      expect(r2.cacheHit, isFalse);

      final cached = [
        seg1.copyWith(
          status: TimelinePreRenderStatus.valid,
          cacheUri: out1,
          sizeBytes: r1.sizeBytes,
          lastRenderedAt: DateTime.now().toUtc(),
        ),
        seg2.copyWith(
          status: TimelinePreRenderStatus.valid,
          cacheUri: out2,
          sizeBytes: r2.sizeBytes,
          lastRenderedAt: DateTime.now().toUtc(),
        ),
      ];
      final dirtyDesired = [
        seg1,
        planner.buildSegment(
          id: 'p2',
          startMs: 800,
          endMs: 1600,
          content: {'filter': 'blur'},
        ),
      ];
      final replan = planner.plan(desired: dirtyDesired, existing: cached);
      expect(replan.reusableIds, ['p1']);
      expect(replan.renderOrderIds, ['p2']);

      // Segment 1 cache hit skip
      final skip1 = await executor.renderSegment(
        sourcePath: source.path,
        segment: cached.first,
        outputPath: out1,
      );
      expect(skip1.cacheHit, isTrue);

      // Only re-render segment 2
      final out2b = '${tmp.path}/prerender_p2_dirty.mp4';
      final rerun2 = await executor.renderSegment(
        sourcePath: source.path,
        segment: dirtyDesired[1],
        outputPath: out2b,
      );
      expect(rerun2.cacheHit, isFalse);
      final probe2 = await Process.run('ffprobe', [
        '-v',
        'error',
        '-select_streams',
        'v:0',
        '-show_entries',
        'stream=codec_type',
        '-of',
        'csv=p=0',
        out2b,
      ]);
      expect(probe2.exitCode, 0);
      expect((probe2.stdout as String).trim(), 'video');
    }, timeout: const Timeout(Duration(minutes: 3)));
  });
}
