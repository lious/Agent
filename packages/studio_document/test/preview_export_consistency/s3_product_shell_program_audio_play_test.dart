import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// Product monitor must play prepareAudio/mix48k; S1 muxes that same PCM only
/// when previewCanPlayProgramAudio is true.
void main() {
  test(
    'plan allows export mux only after previewCanPlayProgramAudio is true',
    () {
      final before = planProductShellProgramAudio(
        includeEmbeddedAudioInProgramAudio: false,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
        previewCanPlayProgramAudio: false,
      );
      expect(before.exportMayIncludeProgramAudio, isFalse);

      final after = planProductShellProgramAudio(
        includeEmbeddedAudioInProgramAudio: false,
        limiterChoice: const ProgramLimiterChoice(enabled: true),
        previewCanPlayProgramAudio: true,
      );
      expect(after.exportMayIncludeProgramAudio, isTrue);
      expect(after.limiterChoice.enabled, isTrue);
      expect(
        () => admitProductShellProgramAudioMux(
          plan: after,
          exportIncludesProgramAudio: true,
        ),
        returnsNormally,
      );
    },
  );

  test(
    'ProductShellProgramAudioEvaluation carries prepareAudio mix path fields',
    () {
      const evaluation = ProductShellProgramAudioEvaluation(
        path: '/tmp/mix.f32',
        sampleCount: 48000,
        appliedLimiter: false,
        peak: 0.5,
      );
      expect(evaluation.path, '/tmp/mix.f32');
      expect(evaluation.sampleCount, 48000);
      expect(evaluation.appliedLimiter, isFalse);
    },
  );

  test(
    'previewCanPlayProgramAudioFromEvaluator is true only with pulse-capable evaluator',
    () {
      expect(
        previewCanPlayProgramAudioFromEvaluator(null),
        isFalse,
      );
      expect(
        previewCanPlayProgramAudioFromEvaluator(
          _FakeEvaluator(pulsePlaybackAvailable: false),
        ),
        isFalse,
      );
      expect(
        previewCanPlayProgramAudioFromEvaluator(
          _FakeEvaluator(pulsePlaybackAvailable: true),
        ),
        isTrue,
      );
    },
  );
}

final class _FakeEvaluator implements ProductShellProgramAudioEvaluator {
  _FakeEvaluator({required this.pulsePlaybackAvailable});

  @override
  final bool pulsePlaybackAvailable;

  @override
  Future<ProductShellProgramAudioEvaluation> prepareProgramAudio({
    required Map<String, dynamic> projectDocument,
    required bool includeEmbeddedAudioInProgramAudio,
    required ProgramLimiterChoice limiterChoice,
    required String directory,
  }) async {
    return const ProductShellProgramAudioEvaluation(
      path: '/tmp/fake.f32',
      sampleCount: 1,
      appliedLimiter: false,
      peak: 0,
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
