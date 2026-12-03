import 'dart:convert';
import 'dart:io';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_media_cache/studio_media_cache_io.dart';
import 'package:test/test.dart';

Future<String> _clip(Directory root, String name, String color, int hz) async {
  final path = '${root.path}/$name.mkv';
  final result = await Process.run('ffmpeg', [
    '-v',
    'error',
    '-nostdin',
    '-f',
    'lavfi',
    '-i',
    'color=c=$color:s=160x90:r=10:d=1',
    '-f',
    'lavfi',
    '-i',
    'sine=frequency=$hz:sample_rate=48000:duration=1',
    '-c:v',
    'mpeg4',
    '-c:a',
    'pcm_s16le',
    '-shortest',
    path,
  ]);
  expect(result.exitCode, 0, reason: '${result.stderr}');
  return path;
}

Future<Map<String, dynamic>> _probe(String path) async {
  final result = await Process.run('ffprobe', [
    '-v',
    'error',
    '-show_streams',
    '-show_format',
    '-of',
    'json',
    path,
  ]);
  expect(result.exitCode, 0, reason: '${result.stderr}');
  return jsonDecode(result.stdout as String) as Map<String, dynamic>;
}

void main() {
  test(
    'real multi-clip dissolve filtergraph encode, cache hit, stderr cleanup',
    () async {
      final root = await Directory.systemTemp.createTemp('studio-fg-608-');
      addTearDown(() => root.delete(recursive: true));
      final a = await _clip(root, 'a', 'red', 440);
      final b = await _clip(root, 'b', 'blue', 880);
      final out = '${root.path}/out/merged.mp4';
      final compiler = const TimelineFiltergraphCompiler();
      final plan = compiler.compile(
        TimelineFiltergraphRequest(
          outputPath: out,
          clips: [
            TimelineClipSpec(
              id: 'a',
              path: a,
              durationUs: 1000000,
              gainDb: -1,
              fadeInUs: 50000,
            ),
            TimelineClipSpec(
              id: 'b',
              path: b,
              durationUs: 1000000,
              fadeOutUs: 50000,
            ),
          ],
          transitions: const [
            TimelineTransitionSpec(
              kind: TimelineTransitionKind.dissolve,
              durationUs: 200000,
            ),
          ],
        ),
      );
      expect(plan.coverage.compiledOperators, contains('xfade'));

      final executor = FfmpegRenderExecutor(
        outputDirectory: '${root.path}/out',
      );
      final cache = SmartRenderCache();
      final first = await executor.executePlan(
        jobId: 'fg-1',
        plan: plan,
        cache: cache,
      );
      expect(first.result.cacheHit, isFalse);
      expect(File(first.result.outputPath).existsSync(), isTrue);
      expect(File(first.result.outputPath).lengthSync(), greaterThan(0));
      final probe = await _probe(first.result.outputPath);
      expect(
        (probe['streams'] as List).any((s) => s['codec_type'] == 'video'),
        isTrue,
      );
      expect(
        (probe['streams'] as List).any((s) => s['codec_type'] == 'audio'),
        isTrue,
      );
      final duration = double.parse(probe['format']['duration'] as String);
      // 1s + 1s - 0.2s dissolve ≈ 1.8s
      expect(duration, closeTo(1.8, 0.35));

      final second = await executor.executePlan(
        jobId: 'fg-2',
        plan: plan,
        cache: cache,
      );
      expect(second.result.cacheHit, isTrue);
      expect(second.result.outputPath, first.result.outputPath);

      // Failure path: missing input should capture stderr-like detail and clean stage.
      final badPlan = compiler.compile(
        TimelineFiltergraphRequest(
          outputPath: '${root.path}/out/bad.mp4',
          clips: const [
            TimelineClipSpec(
              id: 'missing',
              path: '/tmp/definitely-missing-studio-fg.mp4',
              durationUs: 500000,
            ),
          ],
        ),
      );
      await expectLater(
        executor.executePlan(jobId: 'fg-bad', plan: badPlan, cache: cache),
        throwsA(
          isA<RenderExecutionException>().having(
            (e) => e.code,
            'code',
            'RENDER_INPUT_MISSING',
          ),
        ),
      );
      final leftovers = Directory('${root.path}/out')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.contains('.stage.'))
          .toList();
      expect(leftovers, isEmpty);

      // Encode failure with invalid filter forces stderr excerpt + cleanup.
      final failOut = '${root.path}/out/fail.mp4';
      final failPlan = TimelineFiltergraphPlan(
        argv: [
          '-y',
          '-nostdin',
          '-hide_banner',
          '-i',
          a,
          '-filter_complex',
          '[0:v]this_filter_does_not_exist[v]',
          '-map',
          '[v]',
          '-c:v',
          'libx264',
          '-an',
          '-progress',
          'pipe:1',
          failOut,
        ],
        filterComplex: '[0:v]this_filter_does_not_exist[v]',
        graphDescription: 'forced-failure',
        fingerprintPayload: const {'forced': true},
        coverage: const FiltergraphCoverageReport(
          compiledOperators: [],
          unsupportedOperators: [],
          notes: [],
        ),
        outputPath: failOut,
        estimatedDurationUs: 1000000,
      );
      try {
        await executor.executePlan(jobId: 'fg-fail', plan: failPlan);
        fail('expected encode failure');
      } on RenderExecutionException catch (e) {
        expect(e.code, 'FFMPEG_ENCODE_FAILED');
        expect(e.detail, contains('cleaned='));
        expect(e.detail!.toLowerCase(), contains('filter'));
      }
      expect(File(failOut).existsSync(), isFalse);
      expect(
        Directory('${root.path}/out')
            .listSync()
            .whereType<File>()
            .where((f) => f.path.contains('fg-fail.filtergraph.stage'))
            .toList(),
        isEmpty,
      );
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
