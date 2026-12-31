import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;

class _Fixture {
  _Fixture(
    this.kind, {
    this.sr = 48000,
    this.offsetUs = 0,
    this.mono = false,
    this.durationUs = 120000,
    this.timelineOffset = false,
  }) {
    addTearDown(session.dispose);
    session.selectClip('clip-a1');
    c.pcmLoader = (_) async => null;
    final average = switch (kind) {
      'ease-in' || 'bullet' => 1.5,
      'pw-fast' => 2.0,
      _ => 1.0,
    };
    if (average != 1.0) session.rateStretchSelected(average);
    if (timelineOffset) {
      session.trimSelected(leftDeltaUs: 10000);
      // Restore the desired source offset independently below.
      final current = clip.sourceInUs;
      if (current != 0) session.slipSelected(sourceDeltaUs: -current);
    }
    session.trimSelected(rightDeltaUs: durationUs - clip.durationUs);
    if (offsetUs != 0) session.slipSelected(sourceDeltaUs: offsetUs);
    expect(clip.durationUs, durationUs);
    expect(clip.sourceInUs, offsetUs);
    expect(clip.rate, closeTo(average, 1e-9));

    final raw =
        jsonDecode(jsonEncode(c.nleDocument.toJson())) as Map<String, dynamic>;
    document = raw;
    duration = doc.Q.of(durationUs, 1000000);
    doc.Q at(int n, int d) => duration * doc.Q.of(n, d);
    doc.SpeedCurvePoint p(int n, int d, int rn, [int rd = 1]) =>
        doc.SpeedCurvePoint(at(n, d), doc.Q.of(rn, rd));
    isCurve = !kind.startsWith('pw-');
    if (isCurve) {
      final points = switch (kind) {
        'ease-in' => [p(0, 1, 1), p(1, 1, 2)],
        'bullet' => [p(0, 1, 2), p(1, 2, 1), p(1, 1, 2)],
        _ => [p(0, 1, 1, 2), p(1, 3, 1, 2), p(1, 1, 2)],
      };
      curve = doc.SpeedCurveMap.fromPoints(points);
      document['effects'] = [
        ...((document['effects'] as List?) ?? const []),
        <String, dynamic>{
          'id': 'fx-speed-curve-1',
          'type': 'studio.fx/speedCurve',
          'version': '1',
          'pluginVersion': '1.0.0',
          'owner': {'kind': 'clip', 'id': 'clip-a1'},
          'enabled': true,
          'parameters': {
            'points': [for (final point in points) point.toJson()],
          },
          'keyframes': <Object?>[],
          'extensions': <String, Object?>{},
        },
      ];
      (target['effectIds'] as List).add('fx-speed-curve-1');
      target['timeMap'] = {
        'kind': 'linear',
        'rate': curve!.averageRate.toJson(),
      };
      sourceDuration = curve!.sourceDuration;
    } else {
      final fast = kind == 'pw-fast';
      sourceDuration = fast ? duration * doc.Q.of(2) : duration;
      target['timeMap'] = <String, dynamic>{
        'kind': 'piecewise',
        'interpolation': 'linear',
        'knots': <Object?>[
          {'u': doc.Q.of(0).toJson(), 'v': doc.Q.of(0).toJson()},
          {
            'u': (fast ? at(1, 2) : at(2, 3)).toJson(),
            'v': (fast ? at(1, 2) : at(1, 3)).toJson(),
          },
          {'u': duration.toJson(), 'v': sourceDuration.toJson()},
        ],
      };
      piecewise = doc.RetimeMap.fromClipTimeMap(target);
    }
    target['sourceRange']['start'] = doc.Q.of(offsetUs, 1000000).toJson();
    target['sourceRange']['duration'] = sourceDuration.toJson();

    c.set('preservePitch', false);
    session.professionalPanelPreview['nleDocument'] = document;

    frames = (clip.durationUs * sr / 1e6).round();
    start = (clip.startUs * sr / 1e6).round();
    sourceStart = (clip.sourceInUs * sr / 1e6).round();
    final window = doc
        .sampleIndex(sourceDuration, sr, doc.Rounding.tiesToEven)
        .toInt();
    final total = sourceStart + window + 200;
    final left = <double>[];
    final right = <double>[];
    final random = math.Random(42);
    for (var i = 0; i < total; i++) {
      if (i < sourceStart) {
        left.add(0.9);
        right.add(0.8);
        continue;
      }
      final local = i - sourceStart;
      final fraction = local / window;
      final envelope = fraction < 0.5 ? 0.35 : 0.12;
      final tone = math.sin(2 * math.pi * 440 * local / sr);
      left.add(envelope * tone + 0.05 * (random.nextDouble() - 0.5));
      right.add(-0.6 * envelope * tone + 0.03 + 0.04 * fraction);
    }
    buffer = mono
        ? audio.AudioBuffer(sampleRate: sr, planes: [left])
        : audio.AudioBuffer.stereo(left, right, sampleRate: sr);
    c.pcm['clip-a1'] = buffer;

    source = Float32List(window * 2);
    for (var i = 0; i < window; i++) {
      source[i * 2] = buffer.planes[0][sourceStart + i];
      source[i * 2 + 1] = buffer.planes[mono ? 0 : 1][sourceStart + i];
    }
  }

  final session = DesktopWorkbenchSession();
  final String kind;
  final int sr;
  final int offsetUs;
  final bool mono;
  final int durationUs;
  final bool timelineOffset;
  late final bool isCurve;
  late final Map<String, dynamic> document;
  late final doc.Q duration;
  late final doc.Q sourceDuration;
  doc.SpeedCurveMap? curve;
  doc.RetimeMap? piecewise;
  late final int frames, start, sourceStart;
  late final audio.AudioBuffer buffer;
  late final Float32List source;

  ProfessionalWorkbenchController get c => session.professional;
  WorkbenchClip get clip =>
      session.clips.firstWhere((cl) => cl.id == 'clip-a1');
  Map<String, dynamic> get target {
    for (final seq in document['sequences'] as List) {
      for (final tr in (seq as Map)['tracks'] as List) {
        for (final cl in (tr as Map)['items'] as List) {
          if ((cl as Map)['id'] == 'clip-a1') {
            return cl as Map<String, dynamic>;
          }
        }
      }
    }
    throw StateError('clip-a1 missing');
  }

  Float32List reference() {
    if (sr == 48000) {
      return isCurve
          ? doc.mapSpeedCurveStereoPcm(
              source: source,
              destFrames: frames,
              map: curve!,
            )
          : doc.mapRetimeStereoPcm(
              source: source,
              destFrames: frames,
              map: piecewise!,
            );
    }
    // 44.1 kHz reference: use the shared document time mapping, including its
    // fixed-point curve quantization, and round for the actual sample rate.
    final srcFrames = source.length ~/ 2;
    final out = Float32List(frames * 2);
    for (var i = 0; i < frames; i++) {
      var local = doc.Q.of(i, sr);
      if (local > duration) local = duration;
      final offset = isCurve
          ? curve!.sourceAt(local)
          : piecewise!.sourceAt(local);
      var index = _nearestEven(offset.n * BigInt.from(sr), offset.d);
      if (index == srcFrames && srcFrames > 0) index--;
      out[i * 2] = source[index * 2];
      out[i * 2 + 1] = source[index * 2 + 1];
    }
    return out;
  }

  Float32List linearReference() {
    final out = Float32List(frames * 2);
    final lp = buffer.planes[0];
    final rp = buffer.planes.length > 1 ? buffer.planes[1] : buffer.planes[0];
    final sourcePosition = clip.sourceInUs * sr / 1e6;
    for (var i = 0; i < frames; i++) {
      final idx = (sourcePosition + i * clip.rate).round();
      if (idx >= 0 && idx < buffer.frames) {
        out[i * 2] = lp[idx];
        out[i * 2 + 1] = rp[idx];
      }
    }
    return out;
  }

  audio.AudioBuffer mix() {
    final result = c.evaluateTimelineMix();
    expect(result, isNotNull, reason: c.timelineMixNote);
    return result!;
  }
}

int _nearestEven(BigInt n, BigInt d) {
  final floor = n ~/ d;
  final twice = (n % d) * BigInt.two;
  if (twice > d || (twice == d && floor.isOdd)) return floor.toInt() + 1;
  return floor.toInt();
}

Float32List _reversed(Float32List input) {
  final n = input.length ~/ 2;
  final out = Float32List(input.length);
  for (var i = 0; i < n; i++) {
    out[2 * i] = input[2 * (n - 1 - i)];
    out[2 * i + 1] = input[2 * (n - 1 - i) + 1];
  }
  return out;
}

void _expectClip(
  _Fixture f,
  audio.AudioBuffer actual,
  Float32List expected, {
  double tolerance = 0,
}) {
  expect(actual.sampleRate, f.sr);
  expect(actual.channels, 2);
  expect(expected.length, f.frames * 2);
  for (var i = 0; i < f.frames; i++) {
    for (var ch = 0; ch < 2; ch++) {
      final a = actual.planes[ch][f.start + i];
      final e = expected[i * 2 + ch];
      if ((a - e).abs() > tolerance) {
        fail('${f.kind} @ ${f.sr} Hz frame $i channel $ch: $a != $e');
      }
    }
  }
}

Float32List _timelineInterleaved(audio.AudioBuffer b) {
  final out = Float32List(b.frames * 2);
  for (var i = 0; i < b.frames; i++) {
    out[2 * i] = b.planes[0][i];
    out[2 * i + 1] = b.planes[1][i];
  }
  return out;
}

void _expectBuffers(audio.AudioBuffer actual, audio.AudioBuffer expected) {
  expect(actual.sampleRate, expected.sampleRate);
  expect(actual.planes.length, expected.planes.length);
  for (var ch = 0; ch < expected.planes.length; ch++) {
    expect(actual.planes[ch].length, expected.planes[ch].length);
    for (var i = 0; i < expected.frames; i++) {
      if ((actual.planes[ch][i] - expected.planes[ch][i]).abs() > 1e-7) {
        fail(
          'channel $ch frame $i: ${actual.planes[ch][i]} != ${expected.planes[ch][i]}',
        );
      }
    }
  }
}

audio.AudioBuffer _referenceTimeline(_Fixture f, Float32List clip) {
  final length = f.start + f.frames;
  final l = List<double>.filled(length, 0);
  final r = List<double>.filled(length, 0);
  for (var i = 0; i < f.frames; i++) {
    l[f.start + i] = clip[2 * i];
    r[f.start + i] = clip[2 * i + 1];
  }
  return audio.AudioBuffer.stereo(l, r, sampleRate: f.sr);
}

void main() {
  for (final sr in [48000, 44100]) {
    for (final kind in ['ease-in', 'bullet', 'hero']) {
      test('T1 speedCurve $kind varispeed matches reference at $sr Hz', () {
        final f = _Fixture(kind, sr: sr);
        expect(f.c.config['preservePitch'], isFalse);
        final expected = f.reference();
        final mix = f.mix();
        _expectClip(f, mix, expected);

        if (kind == 'hero') {
          expect(f.curve!.averageRate, doc.Q.of(1));
          expect(f.curve!.points.first.rate, doc.Q.of(1, 2));
          expect(f.curve!.points.last.rate, doc.Q.of(2));
          expect(f.clip.rate, 1.0);
          final linear = f.linearReference();
          var different = 0;
          for (var i = 0; i < f.frames; i++) {
            if ((mix.planes[0][f.start + i] - linear[2 * i]).abs() > 0.01) {
              different++;
            }
          }
          expect(different, greaterThan(f.frames ~/ 4));
        }
      });
    }

    test('T1 speedCurve non-zero sourceInUs at $sr Hz', () {
      final f = _Fixture('hero', sr: sr, offsetUs: 25000, timelineOffset: true);
      expect(f.clip.sourceInUs, 25000);
      expect(f.sourceStart, greaterThan(0));
      expect(f.start, greaterThan(0));
      final expected = f.reference();
      final mix = f.mix();
      _expectClip(f, mix, expected);
      expect(mix.planes[0][f.start], isNot(closeTo(0.9, 1e-6)));
      expect(mix.planes[0].take(f.start).every((v) => v == 0), isTrue);
    });

    for (final kind in ['pw-hero', 'pw-fast']) {
      test('T2 piecewise $kind varispeed matches reference at $sr Hz', () {
        final f = _Fixture(kind, sr: sr);
        final ratio = f.piecewise!.sourceDuration / f.piecewise!.duration;
        expect(ratio, kind == 'pw-hero' ? doc.Q.of(1) : doc.Q.of(2));
        final expected = f.reference();
        final mix = f.mix();
        _expectClip(f, mix, expected);
        var different = 0;
        final linear = f.linearReference();
        for (var i = 0; i < f.frames; i++) {
          if ((mix.planes[0][f.start + i] - linear[2 * i]).abs() > 0.01) {
            different++;
          }
        }
        expect(different, greaterThan(f.frames ~/ 8));
      });

      test('T2 piecewise $kind non-zero sourceInUs at $sr Hz', () {
        final f = _Fixture(kind, sr: sr, offsetUs: 25000);
        expect(f.clip.sourceInUs, 25000);
        expect(f.sourceStart, greaterThan(0));
        _expectClip(f, f.mix(), f.reference());
      });
    }

    for (final kind in ['hero', 'pw-hero']) {
      for (final mono in [false, true]) {
        test('T3 $kind reverse ${mono ? "mono" : "stereo"} at $sr Hz', () {
          final f = _Fixture(kind, sr: sr, offsetUs: 10000, mono: mono);
          final forwardExpected = f.reference();
          final forward = f.mix();
          _expectClip(f, forward, forwardExpected);
          f.c.set('pecReverse', true);
          final reversed = f.mix();
          _expectClip(f, reversed, _reversed(forwardExpected));
          for (var i = 0; i < f.frames; i++) {
            final mirror = f.start + f.frames - 1 - i;
            expect(reversed.planes[0][f.start + i], forward.planes[0][mirror]);
            expect(reversed.planes[1][f.start + i], forward.planes[1][mirror]);
            if (mono) {
              expect(
                reversed.planes[0][f.start + i],
                reversed.planes[1][f.start + i],
              );
            }
          }
          if (!mono) {
            expect(
              reversed.planes[0][f.start],
              isNot(reversed.planes[1][f.start]),
            );
          }
        });
      }

      for (final reverse in [false, true]) {
        test('T4 $kind freeze reverse=$reverse at $sr Hz is silent', () {
          final f = _Fixture(kind, sr: sr, timelineOffset: true);
          expect(f.mix().planes[0].any((v) => v.abs() > 1e-4), isTrue);
          f.c.set('pecReverse', reverse);
          f.c.set('pecFreeze', true);
          final frozen = f.mix();
          _expectClip(f, frozen, Float32List(f.frames * 2));
          expect(f.c.timelineMixAudibleTracks, isEmpty);
        });
      }

      for (final reverse in [false, true]) {
        test(
          'T5 $kind gain curve, fader and pan reverse=$reverse at $sr Hz',
          () {
            final f = _Fixture(kind, sr: sr, offsetUs: 10000);
            final mapped = f.reference();
            final seconds = f.durationUs / 1e6;
            f.c.selectMotionProperty('audio.gainDb');
            f.c.writeMotionCurve(
              motion.KeyframeTrack(
                property: 'audio.gainDb',
                keys: [
                  motion.BezierKeyframe(time: 0, value: -12),
                  motion.BezierKeyframe(time: seconds, value: -2),
                ],
              ),
            );
            f.c.setMixer('A1', 'gain', -4.0);
            f.c.setMixer('A1', 'pan', 0.5);
            f.c.set('pecReverse', reverse);

            final fader = math.pow(10.0, -4.0 / 20.0).toDouble();
            final pans = [math.cos(0.5 * math.pi / 2), 1.0];
            final expected = Float64List(f.frames * 2);
            final reversedGain = Float64List(f.frames * 2);
            final ordered = reverse ? _reversed(mapped) : mapped;
            for (var i = 0; i < f.frames; i++) {
              final db = -12 + 10 * (i / sr) / seconds;
              final reversedDb = -12 + 10 * ((f.frames - 1 - i) / sr) / seconds;
              final gain = math.pow(10.0, db / 20.0).toDouble();
              final otherGain = math.pow(10.0, reversedDb / 20.0).toDouble();
              for (var ch = 0; ch < 2; ch++) {
                expected[2 * i + ch] =
                    ordered[2 * i + ch] * gain * fader * pans[ch];
                reversedGain[2 * i + ch] =
                    ordered[2 * i + ch] * otherGain * fader * pans[ch];
              }
            }
            final mix = f.mix();
            var differsFromReversedGain = 0;
            for (var i = 0; i < f.frames; i++) {
              for (var ch = 0; ch < 2; ch++) {
                final a = mix.planes[ch][f.start + i];
                if ((a - expected[2 * i + ch]).abs() > 1e-6) {
                  fail('$kind frame $i ch $ch: $a != ${expected[2 * i + ch]}');
                }
              }
              if ((mix.planes[0][f.start + i] - reversedGain[2 * i]).abs() >
                  0.005) {
                differsFromReversedGain++;
              }
            }
            if (reverse) {
              expect(differsFromReversedGain, greaterThan(f.frames ~/ 8));
            }
          },
        );
      }
    }

    for (final kind in ['hero', 'pw-fast']) {
      test(
        'T6 $kind synchronous and scheduled two-pass LUFS at $sr Hz',
        () async {
          final f = _Fixture(kind, sr: sr, offsetUs: 10000, durationUs: 600000);
          final reference = _referenceTimeline(f, f.reference());
          f.c.setMixerTwoPassEnabled(true);
          f.c.setMixerTwoPassTarget(-16.0);
          final spec = f.c.buildProgramAudioMixerSpec().twoPassLufs;

          audio.AudioBuffer normalize(audio.AudioBuffer b) {
            final result = audio.applyProgramTwoPassLufsAfterBusMix(
              interleavedStereo: _timelineInterleaved(b),
              spec: spec,
              sampleRate: sr,
            );
            expect(result.appliedTwoPassLufs, isTrue);
            final l = <double>[];
            final r = <double>[];
            for (var i = 0; i < b.frames; i++) {
              l.add(result.interleavedStereo[2 * i]);
              r.add(result.interleavedStereo[2 * i + 1]);
            }
            return audio.AudioBuffer.stereo(l, r, sampleRate: sr);
          }

          final expected = normalize(reference);
          f.c.runMixerTwoPassLufs();
          expect(
            f.c.mixerTwoPassBuffer,
            isNotNull,
            reason: f.c.mixerTwoPassNote,
          );
          _expectBuffers(f.c.timelineMixBuffer!, reference);
          _expectBuffers(f.c.mixerTwoPassBuffer!, expected);
          final sync = f.c.mixerTwoPassBuffer!.copy();
          final syncNote = f.c.mixerTwoPassNote;
          expect(syncNote, contains('第一遍='));

          f.c.mixerTwoPassBuffer = null;
          await f.c.runMixerTwoPassLufsScheduled();
          expect(f.c.mixerTwoPassScheduledBusy, isFalse);
          expect(
            f.c.mixerTwoPassBuffer,
            isNotNull,
            reason: f.c.mixerTwoPassNote,
          );
          _expectBuffers(f.c.timelineMixBuffer!, reference);
          _expectBuffers(f.c.mixerTwoPassBuffer!, expected);
          _expectBuffers(f.c.mixerTwoPassBuffer!, sync);
          expect(f.c.mixerTwoPassNote, syncNote);

          final old = normalize(_referenceTimeline(f, f.linearReference()));
          var different = 0;
          for (var i = 0; i < expected.frames; i++) {
            if ((old.planes[0][i] - expected.planes[0][i]).abs() > 0.01) {
              different++;
            }
          }
          expect(different, greaterThan(f.frames ~/ 8));
        },
      );
    }
  }

  final failures =
      <
        ({
          String name,
          String kind,
          String code,
          void Function(_Fixture) corrupt,
        })
      >[
        (
          name: 'malformed speedCurve points',
          kind: 'hero',
          code: 'UNSUPPORTED_EDIT_TECHNIQUE',
          corrupt: (f) {
            final e = (f.document['effects'] as List).cast<Map>().firstWhere(
              (e) => e['id'] == 'fx-speed-curve-1',
            );
            e['parameters'] = <String, dynamic>{'points': <Object?>[]};
          },
        ),
        (
          name: 'duplicate speedCurve',
          kind: 'hero',
          code: 'UNSUPPORTED_EDIT_TECHNIQUE',
          corrupt: (f) {
            final effects = f.document['effects'] as List;
            final e = effects.cast<Map>().firstWhere(
              (e) => e['id'] == 'fx-speed-curve-1',
            );
            final duplicate = jsonDecode(jsonEncode(e)) as Map<String, dynamic>;
            duplicate['id'] = 'fx-speed-curve-2';
            effects.add(duplicate);
          },
        ),
        (
          name: 'piecewise with too few knots',
          kind: 'pw-hero',
          code: 'RETIME_RENDER_NOT_IMPLEMENTED',
          corrupt: (f) {
            (f.target['timeMap'] as Map)['knots'] = <Object?>[];
          },
        ),
        (
          name: 'non-monotone piecewise',
          kind: 'pw-hero',
          code: 'RETIME_NON_MONOTONE',
          corrupt: (f) {
            final knots = (f.target['timeMap'] as Map)['knots'] as List;
            (knots[1] as Map)['v'] = doc.Q.of(0).toJson();
          },
        ),
        (
          name: 'piecewise with unsupported interpolation',
          kind: 'pw-hero',
          code: 'RETIME_INTERP_UNSUPPORTED',
          corrupt: (f) {
            (f.target['timeMap'] as Map)['interpolation'] = 'cubic';
          },
        ),
        (
          name: 'unknown non-linear timeMap',
          kind: 'pw-hero',
          code: 'RETIME_RENDER_NOT_IMPLEMENTED',
          corrupt: (f) {
            f.target['timeMap'] = <String, dynamic>{'kind': 'unknown-curve'};
          },
        ),
      ];

  for (final failure in failures) {
    test('T6 fail closed: ${failure.name}', () async {
      final f = _Fixture(failure.kind);
      expect(f.mix(), isNotNull);
      f.c.setMixerTwoPassEnabled(true);
      failure.corrupt(f);
      f.session.professionalPanelPreview['nleDocument'] = f.document;

      expect(f.c.evaluateTimelineMix(), isNull);
      expect(f.c.timelineMixNote, contains(failure.code));
      if (failure.name == 'unknown non-linear timeMap') {
        expect(
          f.c.timelineMixNote,
          '片段 clip-a1 变速不支持非分段线性 timeMap（RETIME_RENDER_NOT_IMPLEMENTED）',
        );
      }

      f.c.runMixerTwoPassLufs();
      expect(f.c.mixerTwoPassBuffer, isNull);
      expect(f.c.mixerTwoPassNote, contains(failure.code));

      await f.c.runMixerTwoPassLufsScheduled();
      expect(f.c.mixerTwoPassBuffer, isNull);
      expect(f.c.mixerTwoPassScheduledBusy, isFalse);
      expect(f.c.timelineMixNote, contains(failure.code));

      if (failure.name == 'unknown non-linear timeMap') {
        f.c.set('preservePitch', true);
        expect(f.c.evaluateTimelineMix(), isNull);
        expect(
          f.c.timelineMixNote,
          '片段 clip-a1 变速保调不支持非分段线性 timeMap（CLIP_PRESERVE_PITCH_SPEED_CURVE_UNSUPPORTED）',
        );
      }
    });
  }

  test('T6 fail closed: empty source window', () {
    final f = _Fixture('pw-hero');
    f.target['timeMap'] = <String, dynamic>{
      'kind': 'piecewise',
      'interpolation': 'linear',
      'knots': <Object?>[
        {'u': doc.Q.of(0).toJson(), 'v': doc.Q.of(0).toJson()},
        {'u': f.duration.toJson(), 'v': doc.Q.of(1, 1000000).toJson()},
      ],
    };
    expect(f.c.evaluateTimelineMix(), isNull);
    expect(f.c.timelineMixNote, contains('AUDIO_PCM_INVALID'));
  });

  test(
    'preservePitch speedCurve and piecewise remain distinct from varispeed',
    () {
      for (final kind in ['hero', 'pw-hero']) {
        final f = _Fixture(kind);
        final varispeed = f.mix().copy();
        f.c.set('preservePitch', true);
        final preserved = f.mix();
        // WSOLA output differs from nearest-neighbour varispeed.
        var different = 0;
        for (var i = 0; i < f.frames; i++) {
          if ((preserved.planes[0][f.start + i] -
                      varispeed.planes[0][f.start + i])
                  .abs() >
              1e-4) {
            different++;
          }
        }
        expect(different, greaterThan(0), reason: kind);
      }
    },
  );

  test('speedCurve takes priority and linear varispeed remains unchanged', () {
    final f = _Fixture('hero');
    f.target['timeMap'] = <String, dynamic>{'kind': 'piecewise', 'knots': []};
    _expectClip(f, f.mix(), f.reference());

    final linear = _Fixture('pw-hero');
    linear.target['timeMap'] = <String, dynamic>{
      'kind': 'linear',
      'rate': doc.Q.of(1).toJson(),
    };
    final mix = linear.mix();
    for (var i = 0; i < linear.frames; i++) {
      expect(mix.planes[0][linear.start + i], linear.buffer.planes[0][i]);
      expect(mix.planes[1][linear.start + i], linear.buffer.planes[1][i]);
    }
  });
}
