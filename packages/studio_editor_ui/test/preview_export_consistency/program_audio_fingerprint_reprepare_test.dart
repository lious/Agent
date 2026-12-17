import 'package:studio_editor_ui/program_compositor_monitor.dart';
import 'package:test/test.dart';

void main() {
  test(
    'programAudioPrepareFingerprint changes when clip gain/mute or track mute/solo/gainDb change',
    () {
      final base = programAudioPrepareFingerprint(
        clipGainsByClipId: const {'c1': -6},
        mutedClipIds: const {},
        trackMutedById: const {'A1': false},
        trackSoloById: const {'A1': false},
        trackGainsById: const {'A1': 0},
      );
      expect(
        programAudioPrepareFingerprint(
          clipGainsByClipId: const {'c1': -3},
          mutedClipIds: const {},
          trackMutedById: const {'A1': false},
          trackSoloById: const {'A1': false},
          trackGainsById: const {'A1': 0},
        ),
        isNot(base),
      );
      expect(
        programAudioPrepareFingerprint(
          clipGainsByClipId: const {'c1': -6},
          mutedClipIds: const {'c1'},
          trackMutedById: const {'A1': false},
          trackSoloById: const {'A1': false},
          trackGainsById: const {'A1': 0},
        ),
        isNot(base),
      );
      expect(
        programAudioPrepareFingerprint(
          clipGainsByClipId: const {'c1': -6},
          mutedClipIds: const {},
          trackMutedById: const {'A1': true},
          trackSoloById: const {'A1': false},
          trackGainsById: const {'A1': 0},
        ),
        isNot(base),
      );
      expect(
        programAudioPrepareFingerprint(
          clipGainsByClipId: const {'c1': -6},
          mutedClipIds: const {},
          trackMutedById: const {'A1': false},
          trackSoloById: const {'A1': true},
          trackGainsById: const {'A1': 0},
        ),
        isNot(base),
      );
      expect(
        programAudioPrepareFingerprint(
          clipGainsByClipId: const {'c1': -6},
          mutedClipIds: const {},
          trackMutedById: const {'A1': false},
          trackSoloById: const {'A1': false},
          trackGainsById: const {'A1': -3},
        ),
        isNot(base),
      );
      // visible does not enter program audio (design 3.11 item 7).
      expect(
        programAudioPrepareFingerprint(
          clipGainsByClipId: const {'c1': -6},
          mutedClipIds: const {},
          trackMutedById: const {'A1': false},
          trackSoloById: const {'A1': false},
          trackGainsById: const {'A1': 0},
        ),
        base,
      );
    },
  );
}
