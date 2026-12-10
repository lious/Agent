import 'dart:typed_data';

import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// Task 9 / S3 Step 1 TDD: shared prepareAudio path must carry
/// [officialClipGain] staticDb and hold/linear envelopes into mix48k.
void main() {
  Map<String, dynamic> projectWithAudioClip({
    double? staticDb,
    List<Map<String, dynamic>>? keyframes,
  }) {
    final clip = {
      'id': 'c-audio',
      'enabled': true,
      'effectIds': <String>[
        if (staticDb != null || keyframes != null) 'fx-gain',
      ],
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
        'start': {'n': '1', 'd': 2}, // 0.5s
        'duration': {'n': '1', 'd': 1},
      },
      'timeMap': {
        'kind': 'linear',
        'rate': {'n': '1', 'd': 1},
      },
      'lockedFields': <String>[],
    };
    return {
      'effects': [
        if (staticDb != null || keyframes != null)
          {
            'id': 'fx-gain',
            'type': 'gain',
            'enabled': true,
            'pluginVersion': '1.0.0',
            'owner': {'kind': 'clip', 'id': 'c-audio'},
            'extensions': <String, dynamic>{},
            'parameters': {'gainDb': staticDb ?? 0},
            'keyframes': keyframes ?? <Map<String, dynamic>>[],
          },
      ],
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
              'items': [clip],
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

  test(
    'officialClipGainForAudioSegment carries staticDb for prepareAudio recipe',
    () {
      final project = projectWithAudioClip(staticDb: -6);
      final seq = (project['sequences'] as List).first as Map;
      final track = (seq['tracks'] as List).first as Map;
      final clip = (track['items'] as List).first as Map;
      final fields = officialClipGainForAudioSegment(project, clip);
      expect(fields['gainDb'], -6);
      expect(fields['automation'], isNull);
      expect(fields['clipStart'], {'n': '1', 'd': 2});
      expect(fields['sourceAnchored'], isFalse);
    },
  );

  test(
    'officialClipGainForAudioSegment carries hold/linear automation envelope',
    () {
      final project = projectWithAudioClip(
        keyframes: [
          {
            'param': 'gainDb',
            'localTime': {'n': '0', 'd': 1},
            'value': -12,
            'interpolation': 'hold',
          },
          {
            'param': 'gainDb',
            'localTime': Q.of(1024, 48000).toJson(),
            'value': -6,
            'interpolation': 'linear',
          },
        ],
      );
      final seq = (project['sequences'] as List).first as Map;
      final track = (seq['tracks'] as List).first as Map;
      final clip = (track['items'] as List).first as Map;
      final fields = officialClipGainForAudioSegment(project, clip);
      expect(fields['gainDb'], 0);
      expect(fields['automation'], isA<Map>());
      final points = (fields['automation'] as Map)['points'] as List;
      expect(points.length, 2);
      expect(points.first['interpolation'], 'hold');
      expect(points.last['interpolation'], 'linear');
      expect((points.first['db'] as num).toDouble(), -12);
      expect((points.last['db'] as num).toDouble(), -6);
    },
  );

  test(
    'pcmInputFromAudioSegment + block timelineStart apply static gain like prepareAudio blocks',
    () {
      final segment = <String, dynamic>{
        'busId': 'voice',
        'destStart': 24000, // 0.5s
        'gainDb': -6,
        'clipStart': {'n': '1', 'd': 2},
        'sourceStart': {'n': '0', 'd': 1},
        'rate': {'n': '1', 'd': 1},
        'sourceAnchored': false,
      };
      final samples = Float32List(8)..fillRange(0, 8, 1);
      final input = pcmInputFromAudioSegment(
        segment: segment,
        samples: samples,
        defaultBusId: 'bus-master',
      );
      expect(input.gainDb, -6);
      expect(input.automation, isNull);

      final graph = AudioBusGraph([
        AudioBus(id: 'bus-master', inputs: ['voice']),
        AudioBus(id: 'voice', inputs: const [], output: 'bus-master'),
      ], 'bus-master');
      final mixed = mix48k(
        graph,
        [input],
        timelineStart: timelineStartForAudioBlock(segment, 0),
      );
      expect(mixed.interleavedStereo[0], closeTo(gainAmplitude(-6), 1e-6));
    },
  );

  test(
    'pcmInputFromAudioSegment applies hold then linear across prepareAudio-style blocks',
    () {
      final segment = <String, dynamic>{
        'busId': 'voice',
        'destStart': 24000,
        'gainDb': 0,
        'automation': {
          'points': [
            {
              'time': {'n': '0', 'd': 1},
              'db': -12.0,
              'interpolation': 'hold',
            },
            {
              'time': Q.of(1024, 48000).toJson(),
              'db': -6.0,
              'interpolation': 'linear',
            },
          ],
        },
        'clipStart': {'n': '1', 'd': 2},
        'sourceStart': {'n': '0', 'd': 1},
        'rate': {'n': '1', 'd': 1},
        'sourceAnchored': false,
      };
      final graph = AudioBusGraph([
        AudioBus(id: 'bus-master', inputs: ['voice']),
        AudioBus(id: 'voice', inputs: const [], output: 'bus-master'),
      ], 'bus-master');

      final block0 = Float32List(4)..fillRange(0, 4, 1);
      final mixed0 = mix48k(
        graph,
        [
          pcmInputFromAudioSegment(
            segment: segment,
            samples: block0,
            defaultBusId: 'bus-master',
          ),
        ],
        timelineStart: timelineStartForAudioBlock(segment, 0),
      );
      expect(mixed0.interleavedStereo[0], closeTo(gainAmplitude(-12), 1e-6));

      final block1 = Float32List(4)..fillRange(0, 4, 1);
      final mixed1 = mix48k(
        graph,
        [
          pcmInputFromAudioSegment(
            segment: segment,
            samples: block1,
            defaultBusId: 'bus-master',
          ),
        ],
        timelineStart: timelineStartForAudioBlock(segment, 1024),
      );
      expect(mixed1.interleavedStereo[0], closeTo(gainAmplitude(-6), 1e-6));
    },
  );

  test(
    'pcmInputFromAudioSegment defaults missing gain fields to unity (0 dB)',
    () {
      final input = pcmInputFromAudioSegment(
        segment: {'busId': 'voice', 'destStart': 0},
        samples: Float32List.fromList([1, 1]),
        defaultBusId: 'bus-master',
      );
      expect(input.gainDb, 0);
      expect(input.automation, isNull);
    },
  );
}
