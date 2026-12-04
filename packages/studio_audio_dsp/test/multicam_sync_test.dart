import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:test/test.dart';

void expectKeyOrder(String encoded, List<String> keys) {
  var previous = -1;
  for (final key in keys) {
    final token = '"$key"';
    final index = encoded.indexOf(token);
    expect(index, greaterThan(-1), reason: 'missing key $key in $encoded');
    expect(index, greaterThan(previous), reason: 'key order broke at $key');
    previous = index;
  }
}

Map<String, Object?> decodeMap(String encoded) {
  return jsonDecode(encoded) as Map<String, Object?>;
}

void expectCanonicalRoundTrip(
  String encoded,
  List<String> keys,
  String Function(Map<String, Object?> json) restore,
) {
  expectKeyOrder(encoded, keys);
  expect(restore(decodeMap(encoded)), encoded);
  expect(restore(decodeMap(restore(decodeMap(encoded)))), encoded);
}

const sampleRate = 48000;

List<double> clapSamples({
  required double durationSec,
  required List<double> clapTimesSec,
  double amplitude = 0.30,
  double clapDurationSec = 0.040,
  double noiseAmp = 0.0,
  int seed = 1,
  int rate = sampleRate,
}) {
  final count = (durationSec * rate).round();
  final samples = List<double>.filled(count, 0.0);
  for (final startSec in clapTimesSec) {
    final start = (startSec * rate).round();
    final end = math.min(count, start + (clapDurationSec * rate).round());
    for (var i = math.max(0, start); i < end; i++) {
      final t = (i - start) / rate;
      samples[i] +=
          amplitude * math.exp(-t / 0.008) * math.sin(2 * math.pi * 2000 * t);
    }
  }
  if (noiseAmp > 0) {
    final rng = math.Random(seed);
    for (var i = 0; i < count; i++) {
      samples[i] += (rng.nextDouble() * 2 - 1) * noiseAmp;
    }
  }
  return samples;
}

/// Shift media so that a camera which *started later* by [delayMs]
/// (positive) has events appear earlier on its own timeline.
List<double> shiftForRelativeOffset(List<double> reference, double delayMs) {
  final shift = (delayMs / 1000.0 * sampleRate).round();
  final out = List<double>.filled(reference.length, 0.0);
  if (shift >= 0) {
    // Drop the first [shift] samples; pad the end.
    final keep = reference.length - shift;
    if (keep > 0) {
      out.setRange(0, keep, reference, shift);
    }
  } else {
    // Prepend -[shift] samples of silence; drop the tail.
    final offset = -shift;
    final keep = reference.length - offset;
    if (keep > 0) {
      out.setRange(offset, offset + keep, reference, 0);
    }
  }
  return out;
}

MulticamCameraTrack pcmTrack({
  required String id,
  required List<double> samples,
  SmpteTimecode? startTimecode,
  int rate = sampleRate,
  int channels = 1,
}) {
  return MulticamCameraTrack(
    cameraId: id,
    durationMs: samples.length / channels * 1000.0 / rate,
    sampleRateHz: rate,
    channelCount: channels,
    samples: samples,
    startTimecode: startTimecode,
  );
}

MulticamSyncConfig testConfig({
  MulticamSyncStrategy strategy = MulticamSyncStrategy.audioWaveformXcorr,
  String? referenceCameraId = 'cam_a',
  double frameRate = 30.0,
  double maxSearchOffsetMs = 2000.0,
  double minConfidence = 0.55,
  double envelopeHopMs = 5.0,
  double driftWarningThresholdMs = 40.0,
}) {
  return MulticamSyncConfig(
    strategy: strategy,
    maxSearchOffsetMs: maxSearchOffsetMs,
    minConfidence: minConfidence,
    frameRate: frameRate,
    referenceCameraId: referenceCameraId,
    envelopeHopMs: envelopeHopMs,
    driftWarningThresholdMs: driftWarningThresholdMs,
  );
}

void main() {
  const engine = MulticamSyncEngine();
  const claps = [1.200, 2.750, 4.100];
  const durationSec = 6.0;

  group('MulticamSyncStrategy', () {
    test('wire identifiers are stable', () {
      expect(MulticamSyncStrategy.catalog.map((s) => s.id).toList(), [
        'timecode_first',
        'audio_waveform_xcorr',
        'hybrid_verify',
      ]);
      expect(
        MulticamSyncStrategy.fromId('hybrid_verify'),
        MulticamSyncStrategy.hybridVerify,
      );
      expect(
        () => MulticamSyncStrategy.fromId('unknown'),
        throwsArgumentError,
      );
    });
  });

  group('MulticamSyncConfig', () {
    test('defaults and guards reject NaN / Infinity / out-of-range', () {
      final config = testConfig();
      expect(config.maxSearchOffsetMs, 2000.0);
      expect(config.minConfidence, 0.55);
      expect(config.envelopeHopMs, 5.0);
      expect(config.driftWarningThresholdMs, 40.0);
      expect(config.nominalFrameRate, 30);

      expect(
        () => MulticamSyncConfig(frameRate: double.nan),
        throwsArgumentError,
      );
      expect(
        () => MulticamSyncConfig(frameRate: double.infinity),
        throwsArgumentError,
      );
      expect(
        () => MulticamSyncConfig(frameRate: 30, maxSearchOffsetMs: 0),
        throwsArgumentError,
      );
      expect(
        () => MulticamSyncConfig(frameRate: 30, minConfidence: 1.2),
        throwsArgumentError,
      );
      expect(
        () => MulticamSyncConfig(frameRate: 0),
        throwsArgumentError,
      );
      expect(
        () => MulticamSyncConfig(frameRate: 30, envelopeHopMs: 0),
        throwsArgumentError,
      );
      expect(
        () => MulticamSyncConfig(frameRate: 30, referenceCameraId: ''),
        throwsArgumentError,
      );
      expect(
        () => MulticamSyncConfig(
          frameRate: 30,
          driftWarningThresholdMs: 0,
        ),
        throwsArgumentError,
      );
    });

    test('NTSC family frame rates map to nominal 24 / 30 / 60', () {
      expect(testConfig(frameRate: 23.976).nominalFrameRate, 24);
      expect(testConfig(frameRate: 29.97).nominalFrameRate, 30);
      expect(testConfig(frameRate: 59.94).nominalFrameRate, 60);
      expect(testConfig(frameRate: 25).nominalFrameRate, 25);
    });

    test('toJson / fromJson / toCanonicalJson are deterministic', () {
      final config = testConfig(strategy: MulticamSyncStrategy.hybridVerify);
      final encoded = config.toCanonicalJson();
      expectCanonicalRoundTrip(
        encoded,
        MulticamSyncConfig.jsonKeys,
        (json) => MulticamSyncConfig.fromJson(json).toCanonicalJson(),
      );
      expect(MulticamSyncConfig.fromCanonicalJson(encoded), config);
      expect(encoded.contains('"referenceCameraId":"cam_a"'), isTrue);
    });

    test('null referenceCameraId is preserved in canonical JSON', () {
      final config = testConfig(referenceCameraId: null);
      final encoded = config.toCanonicalJson();
      expect(encoded.contains('"referenceCameraId":null'), isTrue);
      expectCanonicalRoundTrip(
        encoded,
        MulticamSyncConfig.jsonKeys,
        (json) => MulticamSyncConfig.fromJson(json).toCanonicalJson(),
      );
    });
  });

  group('SmpteTimecode', () {
    test('parses NDF and DF text and rejects illegal values', () {
      final ndf = SmpteTimecode.parse('01:02:03:04', frameRate: 30);
      expect(ndf.hours, 1);
      expect(ndf.minutes, 2);
      expect(ndf.seconds, 3);
      expect(ndf.frames, 4);
      expect(ndf.dropFrame, isFalse);
      expect(ndf.text, '01:02:03:04');

      final df = SmpteTimecode.parse('01:02:03;04', frameRate: 29.97);
      expect(df.dropFrame, isTrue);
      expect(df.text, '01:02:03;04');

      expect(
        () => SmpteTimecode.parse('99:00:00:00', frameRate: 30),
        throwsArgumentError,
      );
      expect(
        () => SmpteTimecode.parse('00:00:00:30', frameRate: 30),
        throwsArgumentError,
      );
      expect(
        () => SmpteTimecode.parse('00:01:00;00', frameRate: 29.97),
        throwsArgumentError,
      );
      expect(
        () => SmpteTimecode.parse('00:00:00;00', frameRate: 24),
        throwsArgumentError,
      );
      expect(
        () => SmpteTimecode.parse('not-a-tc', frameRate: 30),
        throwsArgumentError,
      );
    });

    test('NDF frame / millisecond conversion and signed offset', () {
      final origin = SmpteTimecode.parse('00:00:00:00', frameRate: 30);
      final oneSecond = SmpteTimecode.parse('00:00:01:00', frameRate: 30);
      expect(origin.toFrameNumber(30), 0);
      expect(oneSecond.toFrameNumber(30), 30);
      expect(oneSecond.toMilliseconds(30), 1000.0);
      // Later start timecode => positive relative offset (started later).
      expect(oneSecond.offsetMsFrom(origin, 30), 1000.0);
      expect(origin.offsetMsFrom(oneSecond, 30), -1000.0);

      final plus20 = SmpteTimecode.parse('00:00:00:20', frameRate: 25);
      expect(plus20.toMilliseconds(25), closeTo(800.0, 1e-6));
    });

    test('29.97 drop-frame skips numbers and survives a frame round-trip', () {
      const rate = 29.97;
      final firstDroppedMinute = SmpteTimecode.parse(
        '00:01:00;02',
        frameRate: rate,
      );
      expect(firstDroppedMinute.toFrameNumber(rate), 1800);
      final tenMinutes = SmpteTimecode.parse('00:10:00;00', frameRate: rate);
      expect(tenMinutes.toFrameNumber(rate), 17982);

      for (final text in [
        '00:00:00;00',
        '00:00:59;29',
        '00:01:00;02',
        '00:09:59;29',
        '00:10:00;00',
        '01:02:03;04',
      ]) {
        final tc = SmpteTimecode.parse(text, frameRate: rate);
        final back = SmpteTimecode.fromFrameNumber(
          frameNumber: tc.toFrameNumber(rate),
          frameRate: rate,
          dropFrame: true,
        );
        expect(back, tc, reason: text);
      }
    });

    test('toJson / fromJson / toCanonicalJson are deterministic', () {
      final tc = SmpteTimecode.parse('10:11:12;13', frameRate: 29.97);
      final encoded = tc.toCanonicalJson();
      expectCanonicalRoundTrip(
        encoded,
        SmpteTimecode.jsonKeys,
        (json) => SmpteTimecode.fromJson(json).toCanonicalJson(),
      );
      expect(SmpteTimecode.fromCanonicalJson(encoded), tc);
    });
  });

  group('NormalizedCrossCorrelation', () {
    const xcorr = NormalizedCrossCorrelation();

    test('recovers +650 ms and -350 ms delays within 5 ms at high confidence', () {
      final reference = clapSamples(durationSec: durationSec, clapTimesSec: claps);
      final late = shiftForRelativeOffset(reference, 650);
      final early = shiftForRelativeOffset(reference, -350);
      final hop = 5.0;
      final refEnv = xcorr.extractRmsEnvelope(
        samples: reference,
        sampleRateHz: sampleRate,
        channelCount: 1,
        hopMs: hop,
      );
      final lateEnv = xcorr.extractRmsEnvelope(
        samples: late,
        sampleRateHz: sampleRate,
        channelCount: 1,
        hopMs: hop,
      );
      final earlyEnv = xcorr.extractRmsEnvelope(
        samples: early,
        sampleRateHz: sampleRate,
        channelCount: 1,
        hopMs: hop,
      );
      final lateEst = xcorr.estimateDelay(
        referenceEnvelope: refEnv,
        otherEnvelope: lateEnv,
        hopMs: hop,
        maxSearchOffsetMs: 2000,
      );
      final earlyEst = xcorr.estimateDelay(
        referenceEnvelope: refEnv,
        otherEnvelope: earlyEnv,
        hopMs: hop,
        maxSearchOffsetMs: 2000,
      );
      expect(lateEst.hasSufficientEnergy, isTrue);
      expect(earlyEst.hasSufficientEnergy, isTrue);
      expect(lateEst.offsetMs, closeTo(650, 5));
      expect(earlyEst.offsetMs, closeTo(-350, 5));
      expect(lateEst.confidence, greaterThanOrEqualTo(0.75));
      expect(earlyEst.confidence, greaterThanOrEqualTo(0.75));
    });

    test('parabolic interpolation refines a fractional hop delay', () {
      final reference = clapSamples(durationSec: durationSec, clapTimesSec: claps);
      // 652.4 ms is 0.48 hops past 650 ms at a 5 ms hop.
      final late = shiftForRelativeOffset(reference, 652.4);
      final hop = 5.0;
      final estimate = xcorr.estimateDelay(
        referenceEnvelope: xcorr.extractRmsEnvelope(
          samples: reference,
          sampleRateHz: sampleRate,
          channelCount: 1,
          hopMs: hop,
        ),
        otherEnvelope: xcorr.extractRmsEnvelope(
          samples: late,
          sampleRateHz: sampleRate,
          channelCount: 1,
          hopMs: hop,
        ),
        hopMs: hop,
        maxSearchOffsetMs: 2000,
      );
      expect(estimate.offsetMs, closeTo(652.4, 3));
      // Must be closer than a whole hop to prove sub-sample interpolation.
      expect((estimate.offsetMs - 652.4).abs(), lessThan(hop * 0.5));
    });

    test('silent envelopes yield zero confidence and no NaN', () {
      final zeros = List<double>.filled(200, 0.0);
      final estimate = xcorr.estimateDelay(
        referenceEnvelope: zeros,
        otherEnvelope: zeros,
        hopMs: 5,
        maxSearchOffsetMs: 200,
      );
      expect(estimate.hasSufficientEnergy, isFalse);
      expect(estimate.offsetMs, 0);
      expect(estimate.confidence, 0);
      expect(estimate.peakCoefficient, 0);
      expect(estimate.confidence.isFinite, isTrue);
    });

    test('mixes stereo PCM down to a mono RMS envelope', () {
      final left = clapSamples(durationSec: 1, clapTimesSec: const [0.2]);
      final stereo = <double>[];
      for (var i = 0; i < left.length; i++) {
        stereo
          ..add(left[i])
          ..add(left[i] * 0.5);
      }
      final envelope = xcorr.extractRmsEnvelope(
        samples: stereo,
        sampleRateHz: sampleRate,
        channelCount: 2,
        hopMs: 5,
      );
      expect(envelope, isNotEmpty);
      expect(envelope.every((s) => s.isFinite), isTrue);
      expect(envelope.any((s) => s > 0), isTrue);
    });
  });

  group('MulticamSyncEngine', () {
    late List<double> referencePcm;
    late List<double> camBPcm;
    late List<double> camCPcm;

    setUp(() {
      referencePcm = clapSamples(durationSec: durationSec, clapTimesSec: claps);
      camBPcm = shiftForRelativeOffset(
        clapSamples(
          durationSec: durationSec,
          clapTimesSec: claps,
          noiseAmp: 0.015849, // -36 dBFS
          seed: 11,
        ),
        650,
      );
      camCPcm = shiftForRelativeOffset(
        clapSamples(
          durationSec: durationSec,
          clapTimesSec: claps,
          noiseAmp: 0.015849,
          seed: 23,
        ),
        -350,
      );
    });

    test('rejects fewer than 2, more than 8, duplicates, and a missing reference', () {
      final a = pcmTrack(id: 'cam_a', samples: referencePcm);
      final b = pcmTrack(id: 'cam_b', samples: camBPcm);
      expect(
        () => engine.sync(config: testConfig(), cameras: [a]),
        throwsArgumentError,
      );
      expect(
        () => engine.sync(
          config: testConfig(),
          cameras: [a, a],
        ),
        throwsArgumentError,
      );
      expect(
        () => engine.sync(
          config: testConfig(referenceCameraId: 'cam_z'),
          cameras: [a, b],
        ),
        throwsArgumentError,
      );
      final many = [
        a,
        b,
        for (var i = 0; i < 7; i++)
          pcmTrack(
            id: 'cam_x$i',
            samples: referencePcm,
          ),
      ];
      expect(many, hasLength(9));
      expect(
        () => engine.sync(config: testConfig(), cameras: many),
        throwsArgumentError,
      );
    });

    test('audio NCC signs, timeline origin, frames, and overlap are consistent', () {
      final plan = engine.sync(
        config: testConfig(),
        cameras: [
          pcmTrack(id: 'cam_a', samples: referencePcm),
          pcmTrack(id: 'cam_b', samples: camBPcm),
          pcmTrack(id: 'cam_c', samples: camCPcm),
        ],
      );
      expect(plan.referenceCameraId, 'cam_a');
      expect(plan.alignments, hasLength(3));

      final a = plan.alignmentFor('cam_a');
      final b = plan.alignmentFor('cam_b');
      final c = plan.alignmentFor('cam_c');
      expect(a.isReference, isTrue);
      expect(a.relativeOffsetMs, 0);
      expect(a.methodUsed, MulticamSyncMethod.reference);
      expect(a.confidence, 1);
      expect(a.meetsConfidenceThreshold, isTrue);

      expect(b.relativeOffsetMs, closeTo(650, 15));
      expect(c.relativeOffsetMs, closeTo(-350, 15));
      expect(b.confidence, greaterThanOrEqualTo(0.75));
      expect(c.confidence, greaterThanOrEqualTo(0.75));
      expect(b.meetsConfidenceThreshold, isTrue);
      expect(c.meetsConfidenceThreshold, isTrue);
      expect(b.methodUsed, MulticamSyncMethod.audioWaveformXcorr);
      expect(c.methodUsed, MulticamSyncMethod.audioWaveformXcorr);

      // Earliest camera is cam_c at -350 ms; unified origin is that start.
      expect(c.timelineStartMs, closeTo(0, 15));
      expect(a.timelineStartMs, closeTo(350, 15));
      expect(b.timelineStartMs, closeTo(1000, 15));
      expect(a.timelineStartMs, greaterThanOrEqualTo(0));
      expect(b.timelineStartMs, greaterThanOrEqualTo(0));
      expect(c.timelineStartMs, greaterThanOrEqualTo(0));

      expect(b.offsetFrames, closeTo(b.relativeOffsetMs * 30 / 1000, 1e-6));
      expect(c.offsetFrames, closeTo(c.relativeOffsetMs * 30 / 1000, 1e-6));

      expect(plan.hasCommonOverlap, isTrue);
      // Overlap is [max(starts), min(ends)] = [~1000, ~6000] ≈ 5.0 s.
      expect(plan.commonOverlapStartMs, closeTo(b.timelineStartMs, 1e-6));
      expect(
        plan.commonOverlapEndMs,
        closeTo(
          math.min(
            a.timelineEndMs,
            math.min(b.timelineEndMs, c.timelineEndMs),
          ),
          1e-6,
        ),
      );
      expect(plan.commonOverlapDurationMs, greaterThan(4000));

      expect(plan.alignFilterFor('cam_c').audioFilter, 'anull');
      expect(plan.alignFilterFor('cam_a').audioFilter, contains('adelay='));
      expect(plan.alignFilterFor('cam_a').delayMs, a.timelineStartMs);
      expect(plan.compiledAmixFilterGraph(), contains('amix=inputs=3'));
      expect(plan.compiledAmixFilterGraph(), contains('normalize=0'));
    });

    test('defaults to the first camera when no reference id is set', () {
      final plan = engine.sync(
        config: testConfig(referenceCameraId: null),
        cameras: [
          pcmTrack(id: 'lead', samples: referencePcm),
          pcmTrack(id: 'follow', samples: camBPcm),
        ],
      );
      expect(plan.referenceCameraId, 'lead');
      expect(plan.alignmentFor('lead').isReference, isTrue);
    });

    test('timecode_first uses SMPTE offsets and falls back to audio', () {
      final refTc = SmpteTimecode.parse('01:00:00:00', frameRate: 30);
      // 650 ms at 30 fps = 19.5 frames; use 20 frames = 666.6... wait
      // Use exact frame counts: 650 ms is not an integer frame at 30 fps
      // (19.5). Pick 00:00:00:00 and a TC 15 frames later at 25 fps = 600 ms
      // plus an audio-only third camera.
      final lateTc = SmpteTimecode.parse('01:00:00:15', frameRate: 25);
      expect(lateTc.offsetMsFrom(refTc, 25), 600.0);

      final plan = engine.sync(
        config: testConfig(
          strategy: MulticamSyncStrategy.timecodeFirst,
          frameRate: 25,
        ),
        cameras: [
          pcmTrack(
            id: 'cam_a',
            samples: referencePcm,
            startTimecode: refTc,
          ),
          // cam_b has timecode (preferred) whose 600 ms offset disagrees
          // with the +650 ms audio; timecode_first must ignore audio.
          pcmTrack(
            id: 'cam_b',
            samples: camBPcm,
            startTimecode: lateTc,
          ),
          // cam_c has audio only, so the strategy falls back to NCC.
          pcmTrack(id: 'cam_c', samples: camCPcm),
        ],
      );
      expect(plan.alignmentFor('cam_b').methodUsed, MulticamSyncMethod.timecode);
      expect(plan.alignmentFor('cam_b').relativeOffsetMs, 600.0);
      expect(plan.alignmentFor('cam_b').confidence, 1.0);
      expect(
        plan.alignmentFor('cam_c').methodUsed,
        MulticamSyncMethod.audioWaveformXcorr,
      );
      expect(plan.alignmentFor('cam_c').relativeOffsetMs, closeTo(-350, 15));
    });

    test('hybrid_verify reports a timecode / audio mismatch warning', () {
      final refTc = SmpteTimecode.parse('00:00:00:00', frameRate: 30);
      // 20 frames at 30 fps = 666.6... ms, more than 40 ms from 650? 
      // 666.666 - 650 = 16.6 < 40. Use 00:00:01:00 = 1000 ms vs 650 (delta 350).
      final wrongTc = SmpteTimecode.parse('00:00:01:00', frameRate: 30);
      final plan = engine.sync(
        config: testConfig(
          strategy: MulticamSyncStrategy.hybridVerify,
          frameRate: 30,
        ),
        cameras: [
          pcmTrack(
            id: 'cam_a',
            samples: referencePcm,
            startTimecode: refTc,
          ),
          pcmTrack(
            id: 'cam_b',
            samples: camBPcm,
            startTimecode: wrongTc,
          ),
        ],
      );
      final alignment = plan.alignmentFor('cam_b');
      expect(alignment.methodUsed, MulticamSyncMethod.hybridVerify);
      expect(alignment.relativeOffsetMs, closeTo(650, 15));
      expect(
        alignment.warnings.any(
          (w) => w.kind == MulticamSyncDriftKind.timecodeAudioMismatch,
        ),
        isTrue,
      );
      expect(
        plan.driftWarnings.any(
          (w) => w.kind == MulticamSyncDriftKind.timecodeAudioMismatch,
        ),
        isTrue,
      );
      final warning = alignment.warnings.firstWhere(
        (w) => w.kind == MulticamSyncDriftKind.timecodeAudioMismatch,
      );
      expect(warning.primaryValueMs, 1000.0);
      expect(warning.measuredDeltaMs, closeTo(1000 - 650, 15));
    });

    test('hybrid_verify flags first/second-half clock drift', () {
      // Two clap clusters; the secondary track uses +200 ms on the
      // first cluster and +280 ms on the second (80 ms of drift).
      final ref = clapSamples(
        durationSec: 6,
        clapTimesSec: const [0.50, 1.00, 1.50, 3.50, 4.00, 4.50],
      );
      final first = shiftForRelativeOffset(
        clapSamples(
          durationSec: 6,
          clapTimesSec: const [0.50, 1.00, 1.50],
        ),
        200,
      );
      final second = shiftForRelativeOffset(
        clapSamples(
          durationSec: 6,
          clapTimesSec: const [3.50, 4.00, 4.50],
        ),
        280,
      );
      final drifted = List<double>.generate(
        ref.length,
        (i) => first[i] + second[i],
      );
      final plan = engine.sync(
        config: testConfig(
          strategy: MulticamSyncStrategy.hybridVerify,
          driftWarningThresholdMs: 40,
        ),
        cameras: [
          pcmTrack(id: 'cam_a', samples: ref),
          pcmTrack(id: 'cam_b', samples: drifted),
        ],
      );
      expect(
        plan.alignmentFor('cam_b').warnings.any(
          (w) => w.kind == MulticamSyncDriftKind.clockDrift,
        ),
        isTrue,
      );
      final warning = plan.alignmentFor('cam_b').warnings.firstWhere(
        (w) => w.kind == MulticamSyncDriftKind.clockDrift,
      );
      expect(warning.measuredDeltaMs, greaterThan(40));
    });

    test('marks hasCommonOverlap false when ranges do not intersect', () {
      final origin = SmpteTimecode.parse('00:00:00:00', frameRate: 25);
      final twoSeconds = SmpteTimecode.parse('00:00:02:00', frameRate: 25);
      final shortA = clapSamples(durationSec: 1.0, clapTimesSec: const [0.2]);
      final shortB = clapSamples(durationSec: 1.0, clapTimesSec: const [0.2]);
      final plan = engine.sync(
        config: testConfig(
          strategy: MulticamSyncStrategy.timecodeFirst,
          frameRate: 25,
          maxSearchOffsetMs: 5000,
        ),
        cameras: [
          pcmTrack(id: 'cam_a', samples: shortA, startTimecode: origin),
          pcmTrack(id: 'cam_b', samples: shortB, startTimecode: twoSeconds),
        ],
      );
      expect(plan.hasCommonOverlap, isFalse);
      expect(plan.commonOverlapDurationMs, 0);
      expect(plan.alignmentFor('cam_b').relativeOffsetMs, 2000.0);
      expect(plan.alignmentFor('cam_a').timelineStartMs, 0);
      expect(plan.alignmentFor('cam_b').timelineStartMs, 2000.0);
    });

    test('accepts a precomputed envelope whose hop matches the config', () {
      const xcorr = NormalizedCrossCorrelation();
      const hop = 5.0;
      final refEnv = xcorr.extractRmsEnvelope(
        samples: referencePcm,
        sampleRateHz: sampleRate,
        channelCount: 1,
        hopMs: hop,
      );
      final lateEnv = xcorr.extractRmsEnvelope(
        samples: camBPcm,
        sampleRateHz: sampleRate,
        channelCount: 1,
        hopMs: hop,
      );
      final plan = engine.sync(
        config: testConfig(),
        cameras: [
          MulticamCameraTrack(
            cameraId: 'cam_a',
            durationMs: 6000,
            rmsEnvelope: refEnv,
            envelopeHopMs: hop,
          ),
          MulticamCameraTrack(
            cameraId: 'cam_b',
            durationMs: 6000,
            rmsEnvelope: lateEnv,
            envelopeHopMs: hop,
          ),
        ],
      );
      expect(plan.alignmentFor('cam_b').relativeOffsetMs, closeTo(650, 15));
      expect(
        () => engine.sync(
          config: testConfig(),
          cameras: [
            MulticamCameraTrack(
              cameraId: 'cam_a',
              durationMs: 6000,
              rmsEnvelope: refEnv,
              envelopeHopMs: hop,
            ),
            MulticamCameraTrack(
              cameraId: 'cam_b',
              durationMs: 6000,
              rmsEnvelope: lateEnv,
              envelopeHopMs: 10,
            ),
          ],
        ),
        throwsArgumentError,
      );
    });

    test('silent audio on audio_waveform_xcorr still produces a plan', () {
      final silence = List<double>.filled(sampleRate * 2, 0.0);
      final plan = engine.sync(
        config: testConfig(),
        cameras: [
          pcmTrack(id: 'cam_a', samples: silence),
          pcmTrack(id: 'cam_b', samples: silence),
        ],
      );
      final b = plan.alignmentFor('cam_b');
      expect(b.relativeOffsetMs, 0);
      expect(b.confidence, 0);
      expect(b.meetsConfidenceThreshold, isFalse);
      expect(
        b.warnings.any(
          (w) => w.kind == MulticamSyncDriftKind.insufficientAudioEnergy,
        ),
        isTrue,
      );
    });

    test('plan and nested models have deterministic canonical JSON', () {
      final plan = engine.sync(
        config: testConfig(strategy: MulticamSyncStrategy.hybridVerify),
        cameras: [
          pcmTrack(
            id: 'cam_a',
            samples: referencePcm,
            startTimecode: SmpteTimecode.parse('00:00:00:00', frameRate: 30),
          ),
          pcmTrack(
            id: 'cam_b',
            samples: camBPcm,
            startTimecode: SmpteTimecode.parse('00:00:00:20', frameRate: 30),
          ),
          pcmTrack(id: 'cam_c', samples: camCPcm),
        ],
      );
      final encoded = plan.toCanonicalJson();
      expectCanonicalRoundTrip(
        encoded,
        MulticamSyncPlan.jsonKeys,
        (json) => MulticamSyncPlan.fromJson(json).toCanonicalJson(),
      );
      expect(MulticamSyncPlan.fromCanonicalJson(encoded), plan);

      expectCanonicalRoundTrip(
        plan.alignmentFor('cam_b').toCanonicalJson(),
        CameraSyncAlignment.jsonKeys,
        (json) => CameraSyncAlignment.fromJson(json).toCanonicalJson(),
      );
      expectCanonicalRoundTrip(
        plan.commonOverlap.toCanonicalJson(),
        CommonOverlapWindow.jsonKeys,
        (json) => CommonOverlapWindow.fromJson(json).toCanonicalJson(),
      );
      expectCanonicalRoundTrip(
        plan.alignFilterFor('cam_a').toCanonicalJson(),
        CameraAlignFilter.jsonKeys,
        (json) => CameraAlignFilter.fromJson(json).toCanonicalJson(),
      );
      if (plan.driftWarnings.isNotEmpty) {
        expectCanonicalRoundTrip(
          plan.driftWarnings.first.toCanonicalJson(),
          MulticamSyncDriftWarning.jsonKeys,
          (json) =>
              MulticamSyncDriftWarning.fromJson(json).toCanonicalJson(),
        );
      }

      final again = jsonDecode(plan.toCanonicalJson());
      expect(
        MulticamSyncPlan.fromJson(
          again as Map<String, Object?>,
        ).toCanonicalJson(),
        encoded,
      );
    });
  });

  group('library web-safety', () {
    test('lib sources do not import dart:io or use 64-bit integer literals', () {
      final root = Directory('lib').existsSync()
          ? Directory('lib')
          : Directory('packages/studio_audio_dsp/lib');
      expect(root.existsSync(), isTrue);
      final forbidden = <String>[];
      for (final entity in root.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final text = entity.readAsFileSync();
        if (RegExp(r"^import\s+'dart:io'", multiLine: true).hasMatch(text)) {
          forbidden.add('${entity.path} imports dart:io');
        }
        if (text.contains('0x7fffffffffffffff') ||
            text.contains('0x7FFFFFFFFFFFFFFF') ||
            RegExp(r'1\s*<<\s*63').hasMatch(text)) {
          forbidden.add('${entity.path} uses a 64-bit integer literal');
        }
      }
      expect(forbidden, isEmpty, reason: forbidden.join('\n'));
    });
  });
}

extension on File {
  String readAsFileSync() => readAsStringSync();
}
