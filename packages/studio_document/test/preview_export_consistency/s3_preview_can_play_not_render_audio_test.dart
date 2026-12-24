import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// Task 9 S3: previewCanPlayProgramAudio is monitor playability — not
/// "export has program-audio contributions" (renderAudio).
void main() {
  test(
    'having program-audio contributions does not imply previewCanPlayProgramAudio',
    () {
      // Export may have contributions (renderAudio true) while the product
      // monitor cannot play (no Pulse evaluator). Mux must stay refused.
      final plan = planProductShellProgramAudio(
        includeEmbeddedAudioInProgramAudio: true,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
        previewCanPlayProgramAudio: false,
      );
      expect(plan.exportMayIncludeProgramAudio, isFalse);
      expect(
        () => admitProductShellProgramAudioMux(
          plan: plan,
          exportIncludesProgramAudio: true,
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'PRODUCT_SHELL_PROGRAM_AUDIO_PREVIEW_UNAVAILABLE',
          ),
        ),
      );
    },
  );

  test(
    'previewCanPlayProgramAudioFromEvaluator ignores contribution counts',
    () {
      expect(previewCanPlayProgramAudioFromEvaluator(null), isFalse);
      expect(
        previewCanPlayProgramAudioFromEvaluator(
          _PulseOff(),
        ),
        isFalse,
      );
      expect(
        previewCanPlayProgramAudioFromEvaluator(
          _PulseOn(),
        ),
        isTrue,
      );
    },
  );
}

final class _PulseOff implements ProductShellProgramAudioEvaluator {
  @override
  bool get pulsePlaybackAvailable => false;
  @override
  Future<ProductShellProgramAudioEvaluation> prepareProgramAudio({
    required Map<String, dynamic> projectDocument,
    required bool includeEmbeddedAudioInProgramAudio,
    required ProgramLimiterChoice limiterChoice,
    required String directory,
  }) =>
      throw UnsupportedError('unused');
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

final class _PulseOn implements ProductShellProgramAudioEvaluator {
  @override
  bool get pulsePlaybackAvailable => true;
  @override
  Future<ProductShellProgramAudioEvaluation> prepareProgramAudio({
    required Map<String, dynamic> projectDocument,
    required bool includeEmbeddedAudioInProgramAudio,
    required ProgramLimiterChoice limiterChoice,
    required String directory,
  }) =>
      throw UnsupportedError('unused');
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
