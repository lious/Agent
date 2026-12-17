import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// Design §4.2: waveform mapping must match video
/// `sourceTime = timelineOffset * rate` (linear kind only).
/// Segment JSON `rate` today only drives gain automation — not this remap.
void main() {
  test('rate=2 maps dest sample i from source sample 2i (stereo frames)', () {
    // Source: 8 stereo frames with distinct left values 0..7
    final src = Float32List(8 * 2);
    for (var i = 0; i < 8; i++) {
      src[i * 2] = i.toDouble();
      src[i * 2 + 1] = i.toDouble() + 0.5;
    }
    final dest = mapConstantRateStereoPcm(
      source: src,
      destFrames: 4,
      rate: Q.of(2),
    );
    expect(dest.length, 8);
    for (var i = 0; i < 4; i++) {
      expect(dest[i * 2], i * 2.0, reason: 'L dest[$i] from src[${i * 2}]');
      expect(dest[i * 2 + 1], i * 2.0 + 0.5, reason: 'R dest[$i]');
    }
  });

  test('rate=1 is identity copy of destFrames', () {
    final src = Float32List.fromList([1, 2, 3, 4, 5, 6]);
    final dest = mapConstantRateStereoPcm(
      source: src,
      destFrames: 3,
      rate: Q.of(1),
    );
    expect(dest, src);
  });

  test('rate=1/2 slows via sampleIndex(rate * i/48000, 48000, tiesToEven)', () {
    final src = Float32List(4 * 2);
    for (var i = 0; i < 4; i++) {
      src[i * 2] = 10.0 + i;
      src[i * 2 + 1] = 20.0 + i;
    }
    final dest = mapConstantRateStereoPcm(
      source: src,
      destFrames: 4,
      rate: Q.of(1, 2),
    );
    // i=0 → 0; i=1 → 0.5 ties-to-even → 0; i=2 → 1; i=3 → 1.5 ties-up (odd) → 2
    expect(dest[0], 10.0);
    expect(dest[1], 20.0);
    expect(dest[2], 10.0);
    expect(dest[3], 20.0);
    expect(dest[4], 11.0);
    expect(dest[5], 21.0);
    expect(dest[6], 12.0);
    expect(dest[7], 22.0);
  });

  test('refuses non-positive rate and short source', () {
    final src = Float32List(4);
    expect(
      () => mapConstantRateStereoPcm(
        source: src,
        destFrames: 2,
        rate: Q.of(0),
      ),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', 'TIME_MAP_MISMATCH'),
      ),
    );
    expect(
      () => mapConstantRateStereoPcm(
        source: Float32List(2),
        destFrames: 4,
        rate: Q.of(2),
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'AUDIO_PCM_INVALID',
        ),
      ),
    );
  });

  test('half-open end: rate=1/2 with exact sourceDuration frames clamps last index', () {
    final src = Float32List(2 * 2);
    src[0] = 10; src[1] = 20; src[2] = 11; src[3] = 21;
    final dest = mapConstantRateStereoPcm(
      source: src,
      destFrames: 4,
      rate: Q.of(1, 2),
    );
    // i=3 would ties-round to index 2; clamp to last source frame 1
    expect(dest[6], 11.0);
    expect(dest[7], 21.0);
  });
}
