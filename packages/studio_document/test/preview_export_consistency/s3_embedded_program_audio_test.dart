import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// Task 9 / S3 Step 3: embedded video audio enters program audio only through
/// the same contribution set for play and export.
void main() {
  Map<String, dynamic> sequence({
    List<Map<String, dynamic>>? audioClips,
    List<Map<String, dynamic>>? videoClips,
  }) =>
      {
        'id': 'seq',
        'masterBusId': 'bus-master',
        'tracks': [
          {
            'id': 'tr-v',
            'kind': 'video',
            'muted': false,
            'busId': null,
            'items': videoClips ??
                [
                  {
                    'id': 'v1',
                    'enabled': true,
                    'source': {'id': 'asset-v', 'streamId': 'asset-v:0'},
                  },
                ],
          },
          {
            'id': 'tr-a',
            'kind': 'audio',
            'muted': false,
            'busId': 'voice',
            'items': audioClips ?? <Map<String, dynamic>>[],
          },
        ],
      };

  test(
    'collectProgramAudioContributions without flag only lists persistent audio clips',
    () {
      final seq = sequence(
        audioClips: [
          {
            'id': 'a1',
            'enabled': true,
            'source': {'id': 'asset-a', 'streamId': 'asset-a:0'},
          },
        ],
      );
      final got = collectProgramAudioContributions(
        sequence: seq,
        includeEmbeddedAudioInProgramAudio: false,
      );
      expect(got.length, 1);
      expect(got.single.clipId, 'a1');
      expect(got.single.embeddedFromVideo, isFalse);
    },
  );

  test(
    'collectProgramAudioContributions with flag lists video clips as embedded contributions',
    () {
      final got = collectProgramAudioContributions(
        sequence: sequence(),
        includeEmbeddedAudioInProgramAudio: true,
      );
      expect(got.length, 1);
      expect(got.single.clipId, 'v1');
      expect(got.single.embeddedFromVideo, isTrue);
    },
  );

  test(
    'collectProgramAudioContributions refuses persistent audio plus embedded flag',
    () {
      final seq = sequence(
        audioClips: [
          {
            'id': 'a1',
            'enabled': true,
            'source': {'id': 'asset-a', 'streamId': 'asset-a:0'},
          },
        ],
      );
      expect(
        () => collectProgramAudioContributions(
          sequence: seq,
          includeEmbeddedAudioInProgramAudio: true,
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'AUDIO_SOURCE_MODE_AMBIGUOUS',
          ),
        ),
      );
    },
  );

  test(
    'exportEmbeddedAudioMustMatchProgramAudioFlag refuses export-only embedded',
    () {
      // Export asked for embedded audio, but program-audio flag for play is false.
      expect(
        () => admitExportEmbeddedAudioMatchesProgramAudio(
          exportIncludeEmbeddedAudio: true,
          includeEmbeddedAudioInProgramAudio: false,
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'EMBEDDED_AUDIO_EXPORT_PREVIEW_MISMATCH',
          ),
        ),
      );
      expect(
        () => admitExportEmbeddedAudioMatchesProgramAudio(
          exportIncludeEmbeddedAudio: true,
          includeEmbeddedAudioInProgramAudio: true,
        ),
        returnsNormally,
      );
      expect(
        () => admitExportEmbeddedAudioMatchesProgramAudio(
          exportIncludeEmbeddedAudio: false,
          includeEmbeddedAudioInProgramAudio: false,
        ),
        returnsNormally,
      );
    },
  );

  test(
    'omitted program-audio flag is false; export-only embedded is refused',
    () {
      // No backfill from includeEmbeddedAudio onto the program-audio flag.
      expect(
        () => resolveExportProgramEmbeddedAudioFlag(
          exportIncludeEmbeddedAudio: true,
          includeEmbeddedAudioInProgramAudio: null,
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'EMBEDDED_AUDIO_EXPORT_PREVIEW_MISMATCH',
          ),
        ),
      );
      expect(
        resolveExportProgramEmbeddedAudioFlag(
          exportIncludeEmbeddedAudio: false,
          includeEmbeddedAudioInProgramAudio: null,
        ),
        isFalse,
      );
      expect(
        resolveExportProgramEmbeddedAudioFlag(
          exportIncludeEmbeddedAudio: true,
          includeEmbeddedAudioInProgramAudio: true,
        ),
        isTrue,
      );
    },
  );
}
