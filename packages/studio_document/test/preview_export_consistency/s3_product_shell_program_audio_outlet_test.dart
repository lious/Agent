import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// Product-shell monitor + S1 export must share one program-audio plan.
/// Export must not mux program audio the monitor cannot play.
void main() {
  test(
    'planProductShellProgramAudio shares embedded and limiterChoice; export mux follows preview playability',
    () {
      final closed = planProductShellProgramAudio(
        includeEmbeddedAudioInProgramAudio: true,
        limiterChoice: const ProgramLimiterChoice(enabled: true),
        previewCanPlayProgramAudio: false,
      );
      expect(closed.includeEmbeddedAudioInProgramAudio, isTrue);
      expect(closed.limiterChoice.enabled, isTrue);
      expect(closed.previewCanPlayProgramAudio, isFalse);
      expect(closed.exportMayIncludeProgramAudio, isFalse);

      final open = planProductShellProgramAudio(
        includeEmbeddedAudioInProgramAudio: false,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
        previewCanPlayProgramAudio: true,
      );
      expect(open.exportMayIncludeProgramAudio, isTrue);
    },
  );

  test(
    'admitProductShellProgramAudioMux refuses export-only program audio when preview cannot play',
    () {
      final plan = planProductShellProgramAudio(
        includeEmbeddedAudioInProgramAudio: false,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
        previewCanPlayProgramAudio: false,
      );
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
      expect(
        () => admitProductShellProgramAudioMux(
          plan: plan,
          exportIncludesProgramAudio: false,
        ),
        returnsNormally,
      );
    },
  );

  test(
    'productShellProgramAudioContributions uses collectProgramAudioContributions on fixedProjectJson',
    () {
      final snapshot = NormalizedTimelineSnapshot(
        mediaVersionsByClipId: const {},
        captionEntries: const [],
        captionFonts: const [],
        clipGainsByClipId: const {},
        includeEmbeddedAudioInProgramAudio: false,
        fixedProjectJson: {
          'sequences': [
            {
              'id': 'seq',
              'masterBusId': 'bus-master',
              'tracks': [
                {
                  'id': 'tr-a',
                  'kind': 'audio',
                  'muted': false,
                  'busId': 'voice',
                  'items': [
                    {
                      'id': 'a1',
                      'enabled': true,
                      'source': {'id': 'asset-a', 'streamId': 'asset-a:0'},
                    },
                  ],
                },
              ],
            },
          ],
        },
      );
      final got = productShellProgramAudioContributions(snapshot: snapshot);
      expect(got.length, 1);
      expect(got.single.clipId, 'a1');
      expect(got.single.embeddedFromVideo, isFalse);
    },
  );

  test(
    'encodeS1ProgramFrameSequence stays silent when preview cannot play program audio',
    () async {
      // Wired in IO test file separately when ffmpeg available; here admit-only.
      final plan = planProductShellProgramAudio(
        includeEmbeddedAudioInProgramAudio: false,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
        previewCanPlayProgramAudio: false,
      );
      expect(plan.exportMayIncludeProgramAudio, isFalse);
      expect(
        productShellPrepareAudioLimiterChoice(plan.limiterChoice),
        {'enabled': false},
      );
    },
  );
}
