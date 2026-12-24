import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/product_shell_program_audio.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';

final class _ThrowingTrimConcatExecutor implements RenderJobExecutor {
  int executeCount = 0;

  @override
  String get capabilityNote => 'test local encode ok';

  @override
  bool get supportsLocalEncode => true;

  @override
  Future<RenderExecutionResult> execute(RenderExecutionRequest request) async {
    executeCount++;
    throw StateError(
      'audio-only must not fall through to trim/concat executor',
    );
  }

  @override
  Future<void> cancel(String jobId) async {}
}

final class _ProgramPcmEvaluator implements ProductShellProgramAudioEvaluator {
  _ProgramPcmEvaluator(this.pcmPath, this.sampleCount);

  final String pcmPath;
  final int sampleCount;
  int prepareCount = 0;
  Map<String, dynamic>? lastProjectDocument;
  bool? lastIncludeEmbedded;
  ProgramLimiterChoice? lastLimiter;

  @override
  bool get pulsePlaybackAvailable => true;

  @override
  Future<ProductShellProgramAudioEvaluation> prepareProgramAudio({
    required Map<String, dynamic> projectDocument,
    required bool includeEmbeddedAudioInProgramAudio,
    required ProgramLimiterChoice limiterChoice,
    required String directory,
  }) async {
    prepareCount++;
    lastProjectDocument = projectDocument;
    lastIncludeEmbedded = includeEmbeddedAudioInProgramAudio;
    lastLimiter = limiterChoice;
    return ProductShellProgramAudioEvaluation(
      path: pcmPath,
      sampleCount: sampleCount,
      appliedLimiter: limiterChoice.enabled,
      peak: 0.5,
    );
  }

  @override
  void playProgramAudio({
    required ProductShellProgramAudioEvaluation evaluation,
    String? sink,
    int startSample = 0,
  }) {}

  @override
  void seekProgramAudio({required int sample}) {}

  @override
  void pauseProgramAudio() {}

  @override
  void stopProgramAudio() {}

  @override
  PlaybackAudioStatus readStatus() => PlaybackAudioStatus.unavailable;
}

Uint8List _writeTonePcm({
  required String path,
  required int sampleCount,
  required double frequencyHz,
}) {
  final pcm = Float32List(sampleCount * 2);
  for (var i = 0; i < sampleCount; i++) {
    final t = i / 48000.0;
    final s = 0.5 * math.sin(2 * math.pi * frequencyHz * t);
    pcm[i * 2] = s;
    pcm[i * 2 + 1] = s;
  }
  final bytes = pcm.buffer.asUint8List(pcm.offsetInBytes, pcm.lengthInBytes);
  File(path).writeAsBytesSync(bytes);
  return bytes;
}

Future<Float32List> _decodeExportToF32(String path, int expectedSamples) async {
  final out = File('$path.decoded.f32');
  final decoded = await Process.run('ffmpeg', [
    '-v',
    'error',
    '-i',
    path,
    '-f',
    'f32le',
    '-ac',
    '2',
    '-ar',
    '48000',
    '-y',
    out.path,
  ]);
  expect(decoded.exitCode, 0, reason: '${decoded.stderr}');
  final bytes = out.readAsBytesSync();
  final floats = Float32List.view(
    bytes.buffer,
    bytes.offsetInBytes,
    bytes.lengthInBytes ~/ 4,
  );
  // AAC framing can pad a few samples; compare overlapping prefix.
  expect(floats.length, greaterThanOrEqualTo(expectedSamples * 2 ~/ 2));
  return floats;
}

double _leftChannelCorrelation(Float32List a, Float32List b, int samples) {
  var sumA = 0.0, sumB = 0.0, sumAB = 0.0, sumA2 = 0.0, sumB2 = 0.0;
  final n = samples;
  for (var i = 0; i < n; i++) {
    final x = a[i * 2];
    final y = b[i * 2];
    sumA += x;
    sumB += y;
    sumAB += x * y;
    sumA2 += x * x;
    sumB2 += y * y;
  }
  final meanA = sumA / n;
  final meanB = sumB / n;
  final cov = sumAB / n - meanA * meanB;
  final varA = sumA2 / n - meanA * meanA;
  final varB = sumB2 / n - meanB * meanB;
  if (varA <= 0 || varB <= 0) return 0;
  return cov / math.sqrt(varA * varB);
}

void main() {
  test('product audio-only queued export encodes prepared program PCM '
      '(not trim/concat; cache hit ignored)', () async {
    final root = Directory.systemTemp.createTempSync('audio-only-program-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });

    // ~0.25s of 440 Hz stereo program PCM at 48 kHz.
    final sampleCount = 48000 ~/ 4;
    final pcmPath = '${root.path}/mix.f32';
    final pcmBytes = _writeTonePcm(
      path: pcmPath,
      sampleCount: sampleCount,
      frequencyHz: 440,
    );
    final programPcm = Float32List.view(
      pcmBytes.buffer,
      pcmBytes.offsetInBytes,
      pcmBytes.lengthInBytes ~/ 4,
    );

    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final executor = _ThrowingTrimConcatExecutor();
    session.professional.renderOutputDirectory = root.path;
    session.professional.renderExecutor = executor;
    session.professional.programAudioScratchDirectory = root.path;
    session.professional.includeEmbeddedAudioInProgramAudio = false;
    session.professional.limiterChoice = const ProgramLimiterChoice(
      enabled: false,
    );

    final evaluator = _ProgramPcmEvaluator(pcmPath, sampleCount);
    session.professional.programAudioEvaluator = evaluator;
    session.professional.workbenchProgramDocument = () => ProjectDocument.empty(
      namespace: Namespace('studio', 'local', 'test'),
      projectId: 'audio-only-test',
      title: 't',
    );

    // Bind a media source so the old trim/concat fallback would have input.
    session.selectAll();
    session.deleteSelected();
    session.insertClip(
      label: 'not-program-audio',
      assetId: 'asset-1',
      trackId: 'V1',
      durationUs: 250000,
    );
    // Fake bound media that must NOT become the export payload.
    final decoy = File('${root.path}/decoy.wav');
    decoy.writeAsBytesSync([1, 2, 3, 4]);

    session.professional.renderPayloadExists = (path) async {
      final file = File(path);
      return await file.exists() && await file.length() > 0;
    };

    final id = session.professional.enqueue(ExportPreset.audioOnly);
    final started = session.professional.queue.job(id)!;
    expect(started.outputName, endsWith('.m4a'));
    expect(started.preset.isAudioOnly, isTrue);

    // Stale smart-cache hit filled by ffmpeg fallback — must be ignored.
    final stale = File('${root.path}/stale-fallback.m4a');
    stale.writeAsBytesSync([9, 9, 9, 9]);
    final fingerprint =
        started.pinnedParameters['fingerprint'] ??
        session.professional.fingerprintFor(started.preset);
    session.professional.cache.put(
      fingerprint: fingerprint,
      range: session.professional.renderRange,
      payloadRef: stale.path,
    );

    await session.professional.runQueuedJob(id);

    expect(executor.executeCount, 0, reason: 'must not call trim/concat');
    expect(evaluator.prepareCount, greaterThan(0));
    expect(evaluator.lastIncludeEmbedded, isFalse);
    expect(evaluator.lastLimiter?.enabled, isFalse);

    final result = session.professional.jobResults[id];
    expect(
      result,
      isNotNull,
      reason:
          'audio-only program encode must succeed. '
          'msg=${session.editMessage} '
          'err=${session.professional.queue.job(id)?.errorMessage}',
    );
    expect(result!.cacheHit, isFalse);
    expect(result.outputPath, isNot(stale.path));
    expect(result.encoderNote, isNot(contains('SmartRenderCache hit')));
    expect(result.outputPath, endsWith('.m4a'));
    expect(File(result.outputPath).existsSync(), isTrue);

    final probe = await Process.run('ffprobe', [
      '-v',
      'error',
      '-select_streams',
      'a:0',
      '-show_entries',
      'stream=codec_name,sample_rate:format=format_name',
      '-of',
      'default=nw=1',
      result.outputPath,
    ]);
    expect(probe.exitCode, 0, reason: '${probe.stderr}');
    final text = probe.stdout as String;
    expect(text, contains('codec_name=aac'));
    expect(text, contains('sample_rate=48000'));
    expect(text, contains('format_name='));
    expect(
      text.contains('ipod') ||
          text.contains('mp4') ||
          text.contains('mov') ||
          text.contains('m4a'),
      isTrue,
      reason: 'container probe was $text',
    );

    final decoded = await _decodeExportToF32(result.outputPath, sampleCount);
    final compareSamples = math.min(sampleCount, decoded.length ~/ 2) - 64;
    expect(compareSamples, greaterThan(1000));
    final corr = _leftChannelCorrelation(programPcm, decoded, compareSamples);
    expect(
      corr,
      greaterThan(0.85),
      reason: 'decoded export must track prepared program PCM (corr=$corr)',
    );
  });

  test(
    'product audio-only fails honestly when monitor cannot play program audio',
    () async {
      final root = Directory.systemTemp.createTempSync('audio-only-noplay-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final executor = _ThrowingTrimConcatExecutor();
      session.professional.renderOutputDirectory = root.path;
      session.professional.renderExecutor = executor;
      session.professional.programAudioScratchDirectory = root.path;
      // No evaluator => previewCanPlayProgramAudioFromEvaluator is false.
      session.professional.programAudioEvaluator = null;
      session.professional.workbenchProgramDocument = () =>
          ProjectDocument.empty(
            namespace: Namespace('studio', 'local', 'test'),
            projectId: 'audio-only-noplay',
            title: 't',
          );

      session.selectAll();
      session.deleteSelected();
      session.insertClip(
        label: 'clip',
        assetId: 'asset-1',
        trackId: 'V1',
        durationUs: 100000,
      );

      final id = session.professional.enqueue(ExportPreset.audioOnly);
      await session.professional.runQueuedJob(id);

      expect(executor.executeCount, 0);
      expect(session.professional.jobResults[id], isNull);
      final job = session.professional.queue.job(id);
      expect(job?.status, RenderJobStatus.failed);
      expect(
        job?.errorMessage,
        anyOf(
          contains('节目声音'),
          contains('PROGRAM_AUDIO'),
          contains('preview'),
          contains('监视器'),
          contains('不可播'),
          contains('PRODUCT_SHELL_PROGRAM_AUDIO'),
        ),
      );
    },
  );

  test('product audio-only applies encodeS1-style aresample when selection is 44100', () async {
    final root = Directory.systemTemp.createTempSync('audio-only-44100-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });

    final sampleCount = 48000 ~/ 4;
    final pcmPath = '${root.path}/mix.f32';
    _writeTonePcm(path: pcmPath, sampleCount: sampleCount, frequencyHz: 440);

    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final executor = _ThrowingTrimConcatExecutor();
    session.professional.renderOutputDirectory = root.path;
    session.professional.renderExecutor = executor;
    session.professional.programAudioScratchDirectory = root.path;
    session.professional.programAudioEvaluator = _ProgramPcmEvaluator(
      pcmPath,
      sampleCount,
    );
    session.professional.workbenchProgramDocument = () => ProjectDocument.empty(
      namespace: Namespace('studio', 'local', 'test'),
      projectId: 'audio-only-44100',
      title: 't',
    );

    final id = session.professional.enqueue(
      ExportPreset.audioOnly,
      outputSelection: const ExportOutputSelection.raw(
        audioSampleRate: ExportAudioSampleRate.hz44100,
      ),
    );
    await session.professional.runQueuedJob(id);
    expect(executor.executeCount, 0);
    final result = session.professional.jobResults[id];
    expect(result, isNotNull, reason: session.editMessage);
    final probe = await Process.run('ffprobe', [
      '-v',
      'error',
      '-select_streams',
      'a:0',
      '-show_entries',
      'stream=sample_rate,codec_name',
      '-of',
      'default=nw=1',
      result!.outputPath,
    ]);
    expect(probe.exitCode, 0, reason: '${probe.stderr}');
    final text = probe.stdout as String;
    expect(text, contains('codec_name=aac'));
    expect(text, contains('sample_rate=44100'));
  });
}
