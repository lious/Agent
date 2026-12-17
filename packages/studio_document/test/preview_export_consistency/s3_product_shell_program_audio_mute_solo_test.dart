import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// Row 244: session clip mute + track solo must filter program-audio
/// contributions without clearing picture `enabled`.
void main() {
  Map<String, dynamic> clip(String id, {bool muted = false, bool enabled = true}) =>
      {
        'id': id,
        'enabled': enabled,
        if (muted) 'muted': true,
        'source': {'id': 'asset-$id', 'streamId': 'asset-$id:0'},
      };

  Map<String, dynamic> sequence({
    required List<Map<String, dynamic>> tracks,
  }) =>
      {
        'id': 'seq',
        'masterBusId': 'bus-master',
        'tracks': tracks,
      };

  Map<String, dynamic> audioTrack(
    String id, {
    bool muted = false,
    bool solo = false,
    required List<Map<String, dynamic>> items,
  }) =>
      {
        'id': id,
        'kind': 'audio',
        'muted': muted,
        'solo': solo,
        'busId': 'voice',
        'items': items,
      };

  Map<String, dynamic> videoTrack(
    String id, {
    bool muted = false,
    bool solo = false,
    required List<Map<String, dynamic>> items,
  }) =>
      {
        'id': id,
        'kind': 'video',
        'muted': muted,
        'solo': solo,
        'busId': null,
        'items': items,
      };

  Map<String, dynamic> projectWithClips(List<String> clipIds) => {
        'effects': <dynamic>[],
        'sequences': [
          {
            'id': 'seq',
            'masterBusId': 'bus-master',
            'tracks': [
              {
                'id': 'tr-a',
                'kind': 'audio',
                'muted': false,
                'solo': false,
                'busId': 'voice',
                'items': [
                  for (final id in clipIds)
                    {
                      'id': id,
                      'enabled': true,
                      'effectIds': <String>[],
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

  test('collect skips prepare-copy clip muted without requiring enabled false',
      () {
    final seq = sequence(
      tracks: [
        audioTrack(
          'A1',
          items: [clip('a1', muted: true), clip('a2')],
        ),
      ],
    );
    final got = collectProgramAudioContributions(
      sequence: seq,
      includeEmbeddedAudioInProgramAudio: false,
    );
    expect(got.map((c) => c.clipId).toList(), ['a2']);
    final mutedItem = ((seq['tracks'] as List).first as Map)['items'] as List;
    expect((mutedItem.first as Map)['enabled'], isTrue);
    expect((mutedItem.first as Map)['muted'], isTrue);
  });

  test('collect skips non-solo tracks when any track is solo', () {
    final seq = sequence(
      tracks: [
        audioTrack('A1', items: [clip('a1')]),
        audioTrack('A2', solo: true, items: [clip('a2')]),
      ],
    );
    final got = collectProgramAudioContributions(
      sequence: seq,
      includeEmbeddedAudioInProgramAudio: false,
    );
    expect(got.map((c) => c.clipId).toList(), ['a2']);
  });

  test('collect mute still wins over solo on the same track', () {
    final seq = sequence(
      tracks: [
        audioTrack('A1', muted: true, solo: true, items: [clip('a1')]),
        audioTrack('A2', items: [clip('a2')]),
      ],
    );
    final got = collectProgramAudioContributions(
      sequence: seq,
      includeEmbeddedAudioInProgramAudio: false,
    );
    // Same as session trackAudible: muted solo track is not audible, but its
    // solo flag still makes non-solo tracks inaudible → no contributions.
    expect(got, isEmpty);
  });

  test('collect solo filters embedded video contributions', () {
    final seq = sequence(
      tracks: [
        videoTrack('V1', items: [clip('v1')]),
        videoTrack('V2', solo: true, items: [clip('v2')]),
      ],
    );
    final got = collectProgramAudioContributions(
      sequence: seq,
      includeEmbeddedAudioInProgramAudio: true,
    );
    expect(got.map((c) => c.clipId).toList(), ['v2']);
    expect(got.single.embeddedFromVideo, isTrue);
  });

  test('patchProductShellClipProgramAudioMutes marks muted, leaves enabled', () {
    final project = projectWithClips(['c1', 'c2']);
    patchProductShellClipProgramAudioMutes(
      project,
      mutedClipIds: const {'c1'},
    );
    final seq = (project['sequences'] as List).first as Map;
    final track = (seq['tracks'] as List).first as Map;
    final items = track['items'] as List;
    final c1 = items.firstWhere((i) => (i as Map)['id'] == 'c1') as Map;
    final c2 = items.firstWhere((i) => (i as Map)['id'] == 'c2') as Map;
    expect(c1['muted'], isTrue);
    expect(c1['enabled'], isTrue);
    expect(c2['muted'], isNot(true));
    expect(c2['enabled'], isTrue);

    final got = collectProgramAudioContributions(
      sequence: Map<String, dynamic>.from(seq),
      includeEmbeddedAudioInProgramAudio: false,
    );
    expect(got.map((c) => c.clipId).toList(), ['c2']);
  });

  test('mutedClipIdsFromExportCloneTimeline reads pinned clips[].muted', () {
    final ids = mutedClipIdsFromExportCloneTimeline({
      'clips': [
        {'id': 'a', 'muted': true},
        {'id': 'b', 'muted': false},
        {'id': 'c'},
        {'id': 'd', 'muted': true},
      ],
    });
    expect(ids, {'a', 'd'});
  });

  Map<String, dynamic> captionTrack(
    String id, {
    bool muted = false,
    bool solo = false,
  }) =>
      {
        'id': id,
        'kind': 'caption',
        'muted': muted,
        'solo': solo,
        'busId': null,
        'items': <Map<String, dynamic>>[],
      };

  test('design 3.11#7 caption track solo silences non-solo audio tracks', () {
    // Caption tracks contribute no audio clips, but solo still counts as
    // "any solo" so non-solo audio tracks are excluded (same as video solo).
    final seq = sequence(
      tracks: [
        audioTrack('A1', items: [clip('a1')]),
        captionTrack('C1', solo: true),
      ],
    );
    final got = collectProgramAudioContributions(
      sequence: seq,
      includeEmbeddedAudioInProgramAudio: false,
    );
    expect(got, isEmpty);
  });

  test('design 3.11#7 caption track mute alone does not silence audio tracks', () {
    final seq = sequence(
      tracks: [
        audioTrack('A1', items: [clip('a1')]),
        captionTrack('C1', muted: true),
      ],
    );
    final got = collectProgramAudioContributions(
      sequence: seq,
      includeEmbeddedAudioInProgramAudio: false,
    );
    expect(got.map((c) => c.clipId).toList(), ['a1']);
  });

  test('design 3.11#7 caption muted+solo still blocks non-solo audio', () {
    // Muted solo caption contributes nothing, but its solo flag still makes
    // non-solo audio inaudible (same mute-wins-over-solo shape as audio).
    final seq = sequence(
      tracks: [
        audioTrack('A1', items: [clip('a1')]),
        captionTrack('C1', muted: true, solo: true),
      ],
    );
    final got = collectProgramAudioContributions(
      sequence: seq,
      includeEmbeddedAudioInProgramAudio: false,
    );
    expect(got, isEmpty);
  });
}
