import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// Product session/pinned static clip gain must reach officialClipGain on the
/// prepareProgramAudio project copy (design 3.9 / shared mix path).
void main() {
  Map<String, dynamic> projectWithClip({
    required String clipId,
    String trackKind = 'audio',
    List<String> effectIds = const [],
    List<Map<String, dynamic>> effects = const [],
  }) {
    return {
      'effects': [for (final e in effects) Map<String, dynamic>.from(e)],
      'sequences': [
        {
          'id': 'seq',
          'masterBusId': 'bus-master',
          'tracks': [
            {
              'id': 'tr-1',
              'kind': trackKind,
              'muted': false,
              'busId': 'voice',
              'items': [
                {
                  'id': clipId,
                  'enabled': true,
                  'effectIds': List<String>.from(effectIds),
                  'source': {
                    'kind': 'asset',
                    'id': 'a1',
                    'streamId': 'a1:stream-0',
                    'version': '1',
                  },
                  'sourceRange': {
                    'start': {'n': '0', 'd': 1},
                    'duration': {'n': '1', 'd': 1},
                  },
                  'timelineRange': {
                    'start': {'n': '0', 'd': 1},
                    'duration': {'n': '1', 'd': 1},
                  },
                  'timeMap': {
                    'kind': 'linear',
                    'rate': {'n': '1', 'd': 1},
                  },
                  'lockedFields': <String>[],
                },
              ],
            },
          ],
        },
      ],
      'audioBuses': [
        {
          'id': 'bus-master',
          'name': 'Master',
          'inputBusIds': ['voice'],
          'outputBusId': null,
          'gainDb': 0,
          'pan': 0,
          'muted': false,
          'solo': false,
          'effectIds': <String>[],
        },
        {
          'id': 'voice',
          'name': 'Voice',
          'inputBusIds': <String>[],
          'outputBusId': 'bus-master',
          'gainDb': 0,
          'pan': 0,
          'muted': false,
          'solo': false,
          'effectIds': <String>[],
        },
      ],
    };
  }

  test('patchProductShellClipStaticGains writes staticDb into officialClipGain',
      () {
    final project = projectWithClip(clipId: 'c1');
    patchProductShellClipStaticGains(
      project,
      staticDbByClipId: const {'c1': -6},
    );
    final seq = (project['sequences'] as List).first as Map;
    final track = (seq['tracks'] as List).first as Map;
    final clip = (track['items'] as List).first as Map;
    final fields = officialClipGainForAudioSegment(project, clip);
    expect(fields['gainDb'], -6);
    expect(fields['automation'], isNull);
  });

  test('patch applies on video clips (embedded program-audio path)', () {
    final project = projectWithClip(clipId: 'v1', trackKind: 'video');
    patchProductShellClipStaticGains(
      project,
      staticDbByClipId: const {'v1': 6},
    );
    final seq = (project['sequences'] as List).first as Map;
    final track = (seq['tracks'] as List).first as Map;
    final clip = (track['items'] as List).first as Map;
    expect(officialClipGain(project, clip).staticDb, 6);
    expect(officialClipGain(project, clip).automation, isNull);
  });

  test('patch leaves volume-keyframe envelope untouched', () {
    final project = projectWithClip(
      clipId: 'c1',
      effectIds: const ['fx-gain'],
      effects: [
        {
          'id': 'fx-gain',
          'type': 'gain',
          'enabled': true,
          'pluginVersion': '1.0.0',
          'owner': {'kind': 'clip', 'id': 'c1'},
          'extensions': <String, dynamic>{},
          'parameters': {'gainDb': 0},
          'keyframes': [
            {
              'param': 'gainDb',
              'localTime': {'n': '0', 'd': 1},
              'value': -12,
              'interpolation': 'hold',
              'easing': null,
              'id': 'k1',
            },
          ],
        },
      ],
    );
    patchProductShellClipStaticGains(
      project,
      staticDbByClipId: const {'c1': -6},
    );
    final seq = (project['sequences'] as List).first as Map;
    final track = (seq['tracks'] as List).first as Map;
    final clip = (track['items'] as List).first as Map;
    final official = officialClipGain(project, clip);
    expect(official.automation, isNotNull);
    expect(official.staticDb, 0);
    final fields = officialClipGainForAudioSegment(project, clip);
    expect(fields['gainDb'], 0);
    expect(fields['automation'], isA<Map>());
  });

  test('staticDbByClipIdFromExportCloneTimeline reads pinned staticDb', () {
    final map = staticDbByClipIdFromExportCloneTimeline({
      'clipGainsByClipId': {
        'a': {'staticDb': -6.0},
        'b': {'staticDb': 3},
      },
    });
    expect(map['a'], -6);
    expect(map['b'], 3);
  });
}
