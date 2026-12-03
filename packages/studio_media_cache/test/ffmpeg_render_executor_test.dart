import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache_io.dart';
import 'package:test/test.dart';

Future<String> _fixture(Directory root) async {
  final path = '${root.path}/source.mkv';
  final generated = await Process.run('ffmpeg', [
    '-v',
    'error',
    '-nostdin',
    '-f',
    'lavfi',
    '-i',
    'testsrc2=size=160x90:rate=10:duration=1',
    '-f',
    'lavfi',
    '-i',
    'sine=frequency=880:sample_rate=48000:duration=1',
    '-c:v',
    'mpeg4',
    '-c:a',
    'pcm_s16le',
    '-shortest',
    path,
  ]);
  expect(generated.exitCode, 0, reason: '${generated.stderr}');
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
  test('UnavailableRenderExecutor never fabricates success', () async {
    const executor = UnavailableRenderExecutor();
    expect(executor.supportsLocalEncode, isFalse);
    expect(
      () => executor.execute(
        RenderExecutionRequest(
          jobId: 'x',
          preset: ExportPreset.h264,
          outputPath: '/tmp/nope.mp4',
          inputs: const [],
          fingerprint: 'f',
          range: InterchangeRange(
            start: InterchangeTime.zero,
            end: InterchangeTime.seconds(1),
          ),
        ),
      ),
      throwsA(isA<RenderExecutionException>()),
    );
  });

  test('real FFmpeg MP4 WebM audio-only encode, cache hit, cancel and retry', () async {
    final root = await Directory.systemTemp.createTemp('studio-render-510-');
    addTearDown(() => root.delete(recursive: true));
    final source = await _fixture(root);
    final hash = sha256.convert(await File(source).readAsBytes()).toString();
    final executor = FfmpegRenderExecutor(outputDirectory: '${root.path}/out');
    final cache = SmartRenderCache();
    final queue = RenderQueueManager();
    final range = InterchangeRange(
      start: InterchangeTime.zero,
      end: InterchangeTime.seconds(1),
    );
    final inputs = [
      RenderInputClip(
        path: source,
        timelineStartUs: 0,
        durationUs: 1000000,
        hasVideo: true,
        hasAudio: true,
      ),
    ];

    Future<RenderExecutionResult> runPreset(ExportPreset preset) async {
      final fingerprint = CacheFingerprint.compute(
        sourceContentHash: hash,
        parameters: {'preset': preset.id.name},
        preset: preset,
      );
      final output = '${root.path}/out/${preset.id.name}.${preset.container}';
      final lookup = cache.query(fingerprint: fingerprint, range: range);
      if (lookup.isFullHit &&
          lookup.hits.isNotEmpty &&
          lookup.hits.first.payloadRef != null &&
          await File(lookup.hits.first.payloadRef!).exists() &&
          await File(lookup.hits.first.payloadRef!).length() > 0) {
        return RenderExecutionResult(
          outputPath: lookup.hits.first.payloadRef!,
          cacheHit: true,
          durationUs: 1000000,
          encoderNote: 'cache',
          bytes: await File(lookup.hits.first.payloadRef!).length(),
        );
      }
      final id = queue.enqueue(
        timelineId: 't',
        outputName: 'export.${preset.container}',
        preset: preset,
      );
      final started = queue.startNext()!;
      expect(started.id, id);
      final progress = <double>[];
      final result = await executor.execute(
        RenderExecutionRequest(
          jobId: id,
          preset: preset,
          outputPath: output,
          inputs: inputs,
          fingerprint: fingerprint,
          range: range,
          onProgress: progress.add,
        ),
      );
      queue.updateProgress(id, 1);
      queue.complete(id);
      cache.put(
        fingerprint: fingerprint,
        range: range,
        payloadRef: result.outputPath,
      );
      expect(progress, isNotEmpty);
      expect(File(result.outputPath).existsSync(), isTrue);
      expect(File(result.outputPath).lengthSync(), greaterThan(0));
      return result;
    }

    final mp4 = await runPreset(ExportPreset.h264);
    final mp4Probe = await _probe(mp4.outputPath);
    expect(
      (mp4Probe['streams'] as List).any((s) => s['codec_name'] == 'h264'),
      isTrue,
    );
    expect(
      (mp4Probe['streams'] as List).any((s) => s['codec_type'] == 'audio'),
      isTrue,
    );
    expect(
      double.parse(mp4Probe['format']['duration'] as String),
      closeTo(1.0, 0.25),
    );

    final webm = await runPreset(ExportPreset.webm);
    final webmProbe = await _probe(webm.outputPath);
    expect(
      (webmProbe['streams'] as List).any(
        (s) => s['codec_name'] == 'vp9' || s['codec_name'] == 'vp8',
      ),
      isTrue,
    );
    expect(webm.encoderNote, contains('webm via'));

    final audio = await runPreset(ExportPreset.audioOnly);
    final audioProbe = await _probe(audio.outputPath);
    expect(
      (audioProbe['streams'] as List).every((s) => s['codec_type'] == 'audio'),
      isTrue,
    );
    expect(
      (audioProbe['streams'] as List).any((s) => s['codec_type'] == 'video'),
      isFalse,
    );

    // Second identical H.264 run must hit SmartRenderCache and skip re-encode.
    final again = await runPreset(ExportPreset.h264);
    expect(again.cacheHit, isTrue);
    expect(again.outputPath, mp4.outputPath);

    // Cancel mid-flight: start a longer encode and kill.
    final longPath = '${root.path}/long.mkv';
    final long = await Process.run('ffmpeg', [
      '-v',
      'error',
      '-nostdin',
      '-f',
      'lavfi',
      '-i',
      'testsrc2=size=160x90:rate=10:duration=4',
      '-f',
      'lavfi',
      '-i',
      'sine=frequency=440:sample_rate=48000:duration=4',
      '-c:v',
      'mpeg4',
      '-c:a',
      'pcm_s16le',
      '-shortest',
      longPath,
    ]);
    expect(long.exitCode, 0);
    final cancelId = 'cancel-job';
    var cancelled = false;
    final cancelFuture = executor.execute(
      RenderExecutionRequest(
        jobId: cancelId,
        preset: ExportPreset.prores,
        outputPath: '${root.path}/out/cancel.mov',
        inputs: [
          RenderInputClip(
            path: longPath,
            timelineStartUs: 0,
            durationUs: 4000000,
          ),
        ],
        fingerprint: 'cancel',
        range: range,
        isCancelled: () => cancelled,
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 80));
    cancelled = true;
    await executor.cancel(cancelId);
    await expectLater(
      cancelFuture,
      throwsA(
        isA<RenderExecutionException>().having(
          (e) => e.code,
          'code',
          anyOf('RENDER_CANCELLED', 'FFMPEG_ENCODE_FAILED'),
        ),
      ),
    );

    // Failed job can retry through queue state machine.
    final failId = queue.enqueue(
      timelineId: 't',
      outputName: 'retry.mp4',
      preset: ExportPreset.h264,
    );
    final failed = queue.startNext()!;
    expect(failed.id, failId);
    queue.fail(failId, 'simulated');
    queue.retry(failId);
    expect(queue.job(failId)!.status, RenderJobStatus.queued);
  }, timeout: const Timeout(Duration(minutes: 3)));
}
