import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_media/studio_media.dart';
import 'package:test/test.dart';

Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

Float32List stereo(int frames, double l, double r) {
  final out = Float32List(frames * 2);
  for (var i = 0; i < frames; i++) {
    out[i * 2] = l;
    out[i * 2 + 1] = r;
  }
  return out;
}

Map<String, dynamic> plan(
  List<(int, int, String)> windows, {
  int origin = 0,
  int end = 0,
}) => {
  'windows': [
    for (final (s, e, role) in windows)
      {'startSample': s, 'endSample': e, 'role': role},
  ],
  'curveOriginSample': origin,
  'curveEndSample': end,
};

void main() {
  const destStart = 1000;
  const frames = 4800; // 0.1 s
  const ws = 1000 + 1200, we = 1000 + 3600;

  test(
    'T4 left/right legs follow cos/sin, power sums to 1, outside window gain 1',
    () {
      final leftIn = stereo(frames, 0.5, -0.25);
      final rightIn = stereo(frames, 0.8, 0.3);
      final left = applyAudioEqualPowerCrossfadeStereoPcm(
        leftIn,
        destStart: destStart,
        destFrames: frames,
        plan: plan([(ws, we, 'left')]),
      );
      final right = applyAudioEqualPowerCrossfadeStereoPcm(
        rightIn,
        destStart: destStart,
        destFrames: frames,
        plan: plan([(ws, we, 'right')]),
      );
      for (var s = destStart; s < destStart + frames; s++) {
        final i = (s - destStart) * 2;
        double gl = 1, gr = 1;
        if (s >= ws && s < we) {
          final p = (s - ws) / (we - ws);
          gl = math.cos(math.pi / 2 * p);
          gr = math.sin(math.pi / 2 * p);
          expect(gl * gl + gr * gr, closeTo(1, 1e-6));
        }
        expect(left[i], closeTo(0.5 * gl, 1e-6));
        expect(left[i + 1], closeTo(-0.25 * gl, 1e-6));
        expect(right[i], closeTo(0.8 * gr, 1e-6));
        expect(right[i + 1], closeTo(0.3 * gr, 1e-6));
      }
      // Midpoint: both legs at -3.0103 dB.
      final mid = (ws + we) ~/ 2;
      final p = (mid - ws) / (we - ws);
      expect(p, closeTo(0.5, 1e-9));
      expect(
        20 * math.log(math.cos(math.pi / 4)) / math.ln10,
        closeTo(-3.0103, 1e-4),
      );
    },
  );

  test('T4 input buffer is not modified in place; null plan returns input', () {
    final input = stereo(frames, 0.5, -0.25);
    final copy = Float32List.fromList(input);
    final out = applyAudioEqualPowerCrossfadeStereoPcm(
      input,
      destStart: destStart,
      destFrames: frames,
      plan: plan([(ws, we, 'left')]),
    );
    expect(input, orderedEquals(copy));
    expect(identical(out, input), isFalse);
    expect(
      identical(
        applyAudioEqualPowerCrossfadeStereoPcm(
          input,
          destStart: destStart,
          destFrames: frames,
          plan: null,
        ),
        input,
      ),
      isTrue,
    );
  });

  test('T4 window outside the segment, empty window and malformed plan fail closed', () {
    final input = stereo(frames, 0.5, 0.5);
    Float32List run(Object? p, {Float32List? pcm, int destFrames = frames}) =>
        applyAudioEqualPowerCrossfadeStereoPcm(
          pcm ?? input,
          destStart: destStart,
          destFrames: destFrames,
          plan: p,
        );
    expect(
      () => run(plan([(destStart - 1, we, 'left')])),
      code('TRANSITION_RANGE'),
    );
    expect(
      () => run(plan([(ws, destStart + frames + 1, 'right')])),
      code('TRANSITION_RANGE'),
    );
    expect(() => run(plan([(ws, ws, 'left')])), code('TRANSITION_RANGE'));
    expect(() => run('bad'), code('TRANSITION_PROFILE_UNSUPPORTED'));
    expect(() => run({'windows': 'x'}), code('TRANSITION_PROFILE_UNSUPPORTED'));
    expect(
      () => run({
        'windows': [
          {'startSample': ws, 'endSample': we, 'role': 'middle'},
        ],
      }),
      code('TRANSITION_PROFILE_UNSUPPORTED'),
    );
    expect(
      () => run(plan([(ws, we, 'left')]), pcm: Float32List(frames * 2 - 1)),
      code('AUDIO_PCM_INVALID'),
    );
  });

  test('T5 reverse order: window applies in timeline order after reversal; freeze silence stays zero', () {
    final src = Float32List(frames * 2);
    for (var i = 0; i < frames; i++) {
      src[i * 2] = i / frames;
      src[i * 2 + 1] = -i / frames;
    }
    final reversed = applyPecAudioRetimeStereoPcm(
      src,
      destFrames: frames,
      mode: 'reverse',
    );
    final out = applyAudioEqualPowerCrossfadeStereoPcm(
      reversed,
      destStart: destStart,
      destFrames: frames,
      plan: plan([(ws, we, 'right')]),
    );
    for (var s = ws; s < we; s += 97) {
      final i = (s - destStart) * 2;
      final g = math.sin(math.pi / 2 * (s - ws) / (we - ws));
      expect(out[i], closeTo(reversed[i] * g, 1e-6));
      expect(out[i + 1], closeTo(reversed[i + 1] * g, 1e-6));
    }
    final silent = applyPecAudioRetimeStereoPcm(
      src,
      destFrames: frames,
      mode: 'silence',
    );
    final frozen = applyAudioEqualPowerCrossfadeStereoPcm(
      silent,
      destStart: destStart,
      destFrames: frames,
      plan: plan([(ws, we, 'left')]),
    );
    expect(frozen.every((v) => v == 0), isTrue);
  });

  test('T5 gain curve time is anchored at the original clip and clamped in handles', () {
    final segment = {
      'destStart': 800,
      'pecAudioEqualPower': plan([], origin: 1000, end: 5800),
    };
    expect(audioEqualPowerCurveTimeSeconds(segment, 800), 0.0);
    expect(audioEqualPowerCurveTimeSeconds(segment, 1000), 0.0);
    expect(
      audioEqualPowerCurveTimeSeconds(segment, 3400),
      closeTo(0.05, 1e-12),
    );
    expect(audioEqualPowerCurveTimeSeconds(segment, 5800), closeTo(0.1, 1e-12));
    expect(audioEqualPowerCurveTimeSeconds(segment, 6000), closeTo(0.1, 1e-12));
    expect(audioEqualPowerCurveTimeSeconds({'destStart': 800}, 900), isNull);
  });
}
