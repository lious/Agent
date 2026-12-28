import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_media/studio_media.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

Float32List _constStereo(int frames, double v) {
  final out = Float32List(frames * 2);
  for (var i = 0; i < out.length; i++) {
    out[i] = v;
  }
  return out;
}

Float32List _sineStereo(int frames, double amp, {double freqHz = 440.0}) {
  final out = Float32List(frames * 2);
  for (var i = 0; i < frames; i++) {
    final s = amp * math.sin(2 * math.pi * freqHz * i / 48000.0);
    out[i * 2] = s;
    out[i * 2 + 1] = s;
  }
  return out;
}

AudioBusGraph _masterOnlyGraph() => AudioBusGraph(
      [AudioBus(id: 'bus-master', inputs: const [])],
      'bus-master',
    );

Float32List _collectMix({
  required AudioBusGraph graph,
  required List<Map<String, dynamic>> segments,
  required List<Float32List?> pcmByIndex,
  required int sampleCount,
  ProgramAudioMixerSpec? mixerSpec,
  List<String>? trackOrder,
}) {
  final out = Float32List(sampleCount * 2);
  var offset = 0;
  mixProgramAudioSegmentsWithMixerToSink(
    graph: graph,
    segments: segments,
    pcmByIndex: pcmByIndex,
    sampleCount: sampleCount,
    mixerSpec: mixerSpec,
    trackOrder: trackOrder,
    onBlock: (block) {
      out.setRange(offset, offset + block.length, block);
      offset += block.length;
    },
  );
  return out;
}

void main() {
  group('T1: Fast path backward compatibility', () {
    test('identity mixer & no audio.gainDb curve matches mixOverlappingAudioSegments sample-for-sample', () {
      final graph = AudioBusGraph([
        AudioBus(id: 'bus-sub', inputs: const [], output: 'bus-master', gainDb: -6.0, pan: 0.5),
        AudioBus(id: 'bus-master', inputs: ['bus-sub']),
      ], 'bus-master');
      const frames = 2048;
      final pcm = _sineStereo(frames, 0.5);
      final segments = [
        {
          'destStart': 0,
          'sampleCount': frames,
          'busId': 'bus-sub',
          'trackId': 'A1',
          'gainDb': -3.0,
        },
      ];
      final baseline = mixOverlappingAudioSegments(
        graph: graph,
        segments: segments,
        pcmByIndex: [pcm],
        sampleCount: frames,
      ).interleavedStereo;

      final viaMixer = _collectMix(
        graph: graph,
        segments: segments,
        pcmByIndex: [pcm],
        sampleCount: frames,
        mixerSpec: ProgramAudioMixerSpec(
          tracksById: {'A1': ProgramAudioTrackStripSpec()},
        ),
        trackOrder: const ['A1'],
      );
      expect(viaMixer.length, baseline.length);
      for (var i = 0; i < baseline.length; i++) {
        expect(viaMixer[i], baseline[i], reason: 'sample $i');
      }
    });
  });

  group('T2: Track fader, cosine pan, clip gain rules', () {
    test('pan=0.5 applies cosine law (left ~0.707, right=1.0) and fader applies once', () {
      const frames = 1024;
      final pcm = _constStereo(frames, 0.5);
      final segments = [
        {
          'destStart': 0,
          'sampleCount': frames,
          'busId': 'bus-master',
          'trackId': 'A1',
          'gainDb': -6.0,
        },
      ];
      final out = _collectMix(
        graph: _masterOnlyGraph(),
        segments: segments,
        pcmByIndex: [pcm],
        sampleCount: frames,
        mixerSpec: ProgramAudioMixerSpec(
          tracksById: {
            'A1': ProgramAudioTrackStripSpec(faderDb: -6.0, pan: 0.5),
          },
        ),
        trackOrder: const ['A1'],
      );
      final expectedRight = 0.5 * math.pow(10.0, -12.0 / 20.0);
      final expectedLeft = expectedRight * math.cos(0.5 * math.pi / 2);
      expect(out[0], closeTo(expectedLeft, 1e-5));
      expect(out[1], closeTo(expectedRight, 1e-5));
    });
  });

  group('T4: Dual-track ducking & empty track exclusion', () {
    test('skips empty audible tracks before active tracks and ducks bed by voice', () {
      const frames = 4096;
      final bed = _constStereo(frames, 0.4);
      final voice = _sineStereo(frames, 0.8);
      final segments = [
        {
          'destStart': 0,
          'sampleCount': frames,
          'busId': 'bus-master',
          'trackId': 'A2',
          'gainDb': 0.0,
        },
        {
          'destStart': 0,
          'sampleCount': frames,
          'busId': 'bus-master',
          'trackId': 'A3',
          'gainDb': 0.0,
        },
      ];
      final withDuck = _collectMix(
        graph: _masterOnlyGraph(),
        segments: segments,
        pcmByIndex: [bed, voice],
        sampleCount: frames,
        mixerSpec: ProgramAudioMixerSpec(duckingEnabled: true),
        // A1 is an empty audible track ahead of A2 (bed) and A3 (voice)
        trackOrder: const ['A1', 'A2', 'A3'],
      );
      final withoutDuck = _collectMix(
        graph: _masterOnlyGraph(),
        segments: segments,
        pcmByIndex: [bed, voice],
        sampleCount: frames,
        mixerSpec: ProgramAudioMixerSpec(duckingEnabled: false),
        trackOrder: const ['A1', 'A2', 'A3'],
      );
      // After attack, ducked mix should have lower energy than unducked mix
      var sumDuck = 0.0;
      var sumNoDuck = 0.0;
      for (var i = 2000 * 2; i < frames * 2; i++) {
        sumDuck += withDuck[i] * withDuck[i];
        sumNoDuck += withoutDuck[i] * withoutDuck[i];
      }
      expect(sumDuck, lessThan(sumNoDuck));

      // Single active track with ducking enabled does not crash
      final single = _collectMix(
        graph: _masterOnlyGraph(),
        segments: [segments.first],
        pcmByIndex: [bed],
        sampleCount: frames,
        mixerSpec: ProgramAudioMixerSpec(duckingEnabled: true),
        trackOrder: const ['A1', 'A2'],
      );
      expect(single[0], closeTo(0.4, 1e-5));
    });
  });

  group('T7: audio.gainDb Bezier curve, legacy schema repair, and error mapping', () {
    test('evaluates non-identity curve, repairs legacy opacity schema in memory, and maps invalid curve to StudioException', () {
      const frames = 2048;
      final pcm = _constStereo(frames, 0.5);
      // Legacy saved bucket with schema.id == 'opacity' for property 'audio.gainDb'
      final legacyBucket = Map<String, dynamic>.from(
        KeyframeTrack(
          property: 'audio.gainDb',
          schema: AnimatedPropertySchema.registered('audio.gainDb'),
          keys: [
            BezierKeyframe(time: 0.0, value: -6.0, interpolation: KeyframeInterpolation.linear),
            BezierKeyframe(time: 1.0, value: -6.0, interpolation: KeyframeInterpolation.linear),
          ],
        ).toJson(),
      )..['schema'] = AnimatedPropertySchema.registered('opacity').toJson();
      final out = _collectMix(
        graph: _masterOnlyGraph(),
        segments: [
          {
            'destStart': 0,
            'sampleCount': frames,
            'busId': 'bus-master',
            'trackId': 'A1',
            'gainDb': 0.0,
            'audioGainCurve': legacyBucket,
          },
        ],
        pcmByIndex: [pcm],
        sampleCount: frames,
        trackOrder: const ['A1'],
      );
      expect(out[0], closeTo(0.5 * math.pow(10.0, -6.0 / 20.0), 1e-5));
      // Persisted map was NOT mutated
      expect((legacyBucket['schema'] as Map)['id'], 'opacity');

      // All-0-dB curve is treated as identity (null)
      final zeroCurve = {
        'curve': {
          'audio.gainDb': KeyframeTrack(
            property: 'audio.gainDb',
            schema: AnimatedPropertySchema.registered('audio.gainDb'),
            keys: [
              BezierKeyframe(time: 0.0, value: 0.0, interpolation: KeyframeInterpolation.linear),
              BezierKeyframe(time: 1.0, value: 0.0, interpolation: KeyframeInterpolation.linear),
            ],
          ).toJson(),
        },
      };
      expect(parseClipAudioGainCurve(zeroCurve), isNull);

      // Damaged curve throws StudioException('CLIP_MOTION_CURVE_INVALID')
      expect(
        () => _collectMix(
          graph: _masterOnlyGraph(),
          segments: [
            {
              'destStart': 0,
              'sampleCount': frames,
              'busId': 'bus-master',
              'trackId': 'A1',
              'gainDb': 0.0,
              'audioGainCurve': {
                'property': 'audio.gainDb',
                'schema': AnimatedPropertySchema.registered('audio.gainDb').toJson(),
                'keys': <Map<String, dynamic>>[],
              },
            },
          ],
          pcmByIndex: [pcm],
          sampleCount: frames,
          trackOrder: const ['A1'],
        ),
        throwsA(
          isA<StudioException>().having((e) => e.code, 'code', 'CLIP_MOTION_CURVE_INVALID'),
        ),
      );
    });
  });
}
