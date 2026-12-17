import 'package:studio_document/product_shell_program_audio.dart';
import 'package:test/test.dart';

Map<String, dynamic> _projectWithAudioClip({
  required String trackId,
  required String clipId,
}) {
  return {
    'sequences': [
      {
        'id': 'seq',
        'tracks': [
          {
            'id': trackId,
            'kind': 'audio',
            'muted': false,
            'solo': false,
            'items': [
              {
                'id': clipId,
                'source': {'id': 'a1'},
                'effectIds': <dynamic>[],
                'enabled': true,
              },
            ],
          },
        ],
      },
    ],
    'effects': <dynamic>[],
  };
}

void main() {
  test(
    'combinedClipAndTrackStaticDb adds session track gainDb onto clip staticDb',
    () {
      final combined = combinedClipAndTrackStaticDbByClipId(
        projectDocument: _projectWithAudioClip(trackId: 'A1', clipId: 'c1'),
        staticDbByClipId: {'c1': -6},
        gainDbByTrackId: {'A1': -3},
      );
      expect(combined['c1'], -9);
    },
  );

  test(
    'patchProductShellTrackGains applies track gain via combined clip gains',
    () {
      final project = _projectWithAudioClip(trackId: 'A1', clipId: 'c1');
      patchProductShellClipStaticGains(
        project,
        staticDbByClipId: combinedClipAndTrackStaticDbByClipId(
          projectDocument: project,
          staticDbByClipId: {'c1': -6},
          gainDbByTrackId: {'A1': -3},
        ),
      );
      final effects = project['effects'] as List;
      expect(effects, isNotEmpty);
      final gain = effects.cast<Map>().firstWhere((e) => e['type'] == 'gain');
      expect(gain['parameters']['gainDb'], -9);
    },
  );

  test(
    'gainDbByTrackIdFromExportCloneTimeline reads pinned track gains',
    () {
      final map = gainDbByTrackIdFromExportCloneTimeline({
        'trackGainsByTrackId': {
          'A1': {'staticDb': -4.5},
          'V1': {'staticDb': 0},
        },
      });
      expect(map['A1'], -4.5);
      expect(map['V1'], 0);
    },
  );
}
