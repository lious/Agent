import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// Task 9 / S3 Step 2 TDD: overlapping prepareAudio segments must sum in the
/// same mix48k path; 120s and 128-segment caps must be removed or relaxed.
void main() {
  AudioBusGraph graph() => AudioBusGraph([
        AudioBus(id: 'bus-master', inputs: ['voice', 'music']),
        AudioBus(id: 'voice', inputs: const [], output: 'bus-master'),
        AudioBus(id: 'music', inputs: const [], output: 'bus-master'),
      ], 'bus-master');

  Map<String, dynamic> segment({
    required int destStart,
    required int sampleCount,
    required String busId,
    double gainDb = 0,
  }) =>
      {
        'destStart': destStart,
        'sampleCount': sampleCount,
        'busId': busId,
        'gainDb': gainDb,
        'clipStart': Q.of(destStart, 48000).toJson(),
        'sourceStart': {'n': '0', 'd': 1},
        'rate': {'n': '1', 'd': 1},
        'sourceAnchored': false,
      };

  Float32List stereo(int frames, double value) {
    final out = Float32List(frames * 2);
    for (var i = 0; i < out.length; i++) {
      out[i] = value;
    }
    return out;
  }

  test('overlapping segments on one bus sum through shared mix48k blocks', () {
    // A: [0, 4), value 0.25; B: [2, 6), value 0.50 → overlap [2,4) = 0.75
    final segments = [
      segment(destStart: 0, sampleCount: 4, busId: 'voice'),
      segment(destStart: 2, sampleCount: 4, busId: 'voice'),
    ];
    final pcm = [
      stereo(4, 0.25),
      stereo(4, 0.50),
    ];
    final mixed = mixOverlappingAudioSegments(
      graph: graph(),
      segments: segments,
      pcmByIndex: pcm,
      sampleCount: 6,
    );
    expect(mixed.interleavedStereo.length, 12);
    expect(mixed.interleavedStereo[0], closeTo(0.25, 1e-6)); // t=0
    expect(mixed.interleavedStereo[4], closeTo(0.75, 1e-6)); // t=2 overlap
    expect(mixed.interleavedStereo[8], closeTo(0.50, 1e-6)); // t=4 only B
  });

  test('overlapping segments on different buses still sum at master', () {
    final segments = [
      segment(destStart: 0, sampleCount: 2, busId: 'voice'),
      segment(destStart: 0, sampleCount: 2, busId: 'music'),
    ];
    final mixed = mixOverlappingAudioSegments(
      graph: graph(),
      segments: segments,
      pcmByIndex: [stereo(2, 0.25), stereo(2, 0.25)],
      sampleCount: 2,
    );
    expect(mixed.interleavedStereo[0], closeTo(0.5, 1e-6));
  });

  test('gap between non-overlapping segments stays silence', () {
    final segments = [
      segment(destStart: 0, sampleCount: 2, busId: 'voice'),
      segment(destStart: 4, sampleCount: 2, busId: 'voice'),
    ];
    final mixed = mixOverlappingAudioSegments(
      graph: graph(),
      segments: segments,
      pcmByIndex: [stereo(2, 1.0), stereo(2, 0.5)],
      sampleCount: 6,
    );
    expect(mixed.interleavedStereo[0], closeTo(1.0, 1e-6));
    expect(mixed.interleavedStereo[4], closeTo(0.0, 1e-6)); // gap
    expect(mixed.interleavedStereo[8], closeTo(0.5, 1e-6));
  });

  test('null pcm index contributes silence and does not wipe overlap', () {
    final segments = [
      segment(destStart: 0, sampleCount: 2, busId: 'voice'),
      segment(destStart: 0, sampleCount: 2, busId: 'music'),
    ];
    final mixed = mixOverlappingAudioSegments(
      graph: graph(),
      segments: segments,
      pcmByIndex: [stereo(2, 0.25), null],
      sampleCount: 2,
    );
    expect(mixed.interleavedStereo[0], closeTo(0.25, 1e-6));
  });

  test('admitPrepareAudioRecipe no longer rejects 121 seconds as product 120s cap',
      () {
    // 121 seconds at 48k — old _prepareAudio threw AUDIO_EXPORT_DURATION_LIMIT.
    expect(
      () => admitPrepareAudioRecipe(
        sampleCount: 121 * 48000,
        segmentCount: 1,
      ),
      returnsNormally,
    );
  });

  test('admitPrepareAudioRecipe no longer rejects 129 segments as product 128 cap',
      () {
    expect(
      () => admitPrepareAudioRecipe(
        sampleCount: 1024,
        segmentCount: 129,
      ),
      returnsNormally,
    );
  });

  test('admitPrepareAudioRecipe still refuses non-positive sampleCount', () {
    expect(
      () => admitPrepareAudioRecipe(sampleCount: 0, segmentCount: 1),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'AUDIO_EXPORT_DURATION_LIMIT',
        ),
      ),
    );
  });

  test('out-of-range segment still refuses with AUDIO_SEGMENT_RANGE', () {
    expect(
      () => mixOverlappingAudioSegments(
        graph: graph(),
        segments: [segment(destStart: 5, sampleCount: 2, busId: 'voice')],
        pcmByIndex: [stereo(2, 1)],
        sampleCount: 6,
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'AUDIO_SEGMENT_RANGE',
        ),
      ),
    );
  });

  test('admitPrepareAudioRecipe refuses beyond streamed 8h resource ceiling', () {
    expect(
      () => admitPrepareAudioRecipe(
        sampleCount: prepareAudioMaxSampleCount + 1,
        segmentCount: 1,
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'AUDIO_EXPORT_DURATION_LIMIT',
        ),
      ),
    );
  });

  test('admitPrepareAudioRecipe refuses beyond relaxed segment-count ceiling', () {
    expect(
      () => admitPrepareAudioRecipe(
        sampleCount: 1024,
        segmentCount: prepareAudioMaxSegmentCount + 1,
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'AUDIO_SEGMENT_LIMIT',
        ),
      ),
    );
  });
}
