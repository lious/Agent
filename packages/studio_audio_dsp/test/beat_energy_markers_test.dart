import 'dart:convert';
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

/// Synthesize an 80 Hz decaying-sine kick train (Phase 16.01 fixture).
List<double> kickTrain({
  required int sampleRateHz,
  required double durationSec,
  required double bpm,
  int beatsPerBar = 4,
  double startSec = 0.0,
  double pulseSec = 0.045,
  double downbeatAmp = 0.95,
  double otherAmp = 0.65,
  double freqHz = 80,
  int channels = 1,
  bool accentDownbeats = true,
}) {
  final frames = (sampleRateHz * durationSec).round();
  final mono = List<double>.filled(frames, 0.0);
  final interval = 60.0 / bpm;
  var beat = 0;
  var t = startSec;
  while (t + 0.001 < durationSec) {
    final isDownbeat = accentDownbeats && beat % beatsPerBar == 0;
    final amp = isDownbeat ? downbeatAmp : otherAmp;
    final start = (t * sampleRateHz).round();
    final n = (pulseSec * sampleRateHz).round();
    for (var i = 0; i < n && start + i < frames; i++) {
      final localT = i / sampleRateHz;
      final env = math.exp(-localT / 0.010);
      mono[start + i] = amp * env * math.sin(2 * math.pi * freqHz * localT);
    }
    beat++;
    t += interval;
  }
  if (channels == 1) return mono;
  final interleaved = List<double>.filled(frames * channels, 0.0);
  for (var i = 0; i < frames; i++) {
    for (var c = 0; c < channels; c++) {
      interleaved[i * channels + c] = mono[i];
    }
  }
  return interleaved;
}

List<double> expectedBeatTimesMs({
  required double bpm,
  required double durationSec,
  double startSec = 0.0,
}) {
  final intervalMs = 60000.0 / bpm;
  final durationMs = durationSec * 1000.0;
  final times = <double>[];
  var t = startSec * 1000.0;
  while (t + 1.0 < durationMs) {
    times.add(t);
    t += intervalMs;
  }
  return times;
}

void expectBeatsMatch(
  BeatMarkerTrack track,
  List<double> expectedMs, {
  double tolMs = 25.0,
  double minBpm = 118.0,
  double maxBpm = 122.0,
  bool checkCount = true,
}) {
  if (checkCount) {
    expect(
      track.markers.length,
      expectedMs.length,
      reason:
          'expected ${expectedMs.length} beats, got ${track.markers.length} '
          'at ${[for (final m in track.markers) m.timeMs.toStringAsFixed(2)]}',
    );
  }
  expect(track.estimatedBpm, inInclusiveRange(minBpm, maxBpm));
  expect(track.estimatedBpm.isFinite, isTrue);
  expect(track.estimatedBpm, isNot(isNaN));
  var maxErr = 0.0;
  for (final expected in expectedMs) {
    final hit = track.markers.where(
      (marker) => (marker.timeMs - expected).abs() <= tolMs,
    );
    expect(hit, isNotEmpty, reason: 'no marker within $tolMs ms of $expected');
    final err = hit
        .map((marker) => (marker.timeMs - expected).abs())
        .reduce(math.min);
    if (err > maxErr) maxErr = err;
  }
  expect(maxErr, lessThanOrEqualTo(tolMs));
  for (final marker in track.markers) {
    expect(marker.energy, inInclusiveRange(0.0, 1.0));
    expect(marker.confidence, inInclusiveRange(0.0, 1.0));
    expect(marker.timeMs, greaterThanOrEqualTo(0.0));
    expect(marker.timeMs.isFinite, isTrue);
    expect(marker.energy.isNaN, isFalse);
    expect(marker.confidence.isNaN, isFalse);
  }
}

void main() {
  group('AudioBeatEnergyConfig', () {
    test('defaults sit in the documented ranges', () {
      final config = AudioBeatEnergyConfig();
      expect(config.windowSize, 1024);
      expect(config.hopSize, 256);
      expect(config.sensitivity, 0.5);
      expect(config.minBeatIntervalMs, 200.0);
      expect(config.timeSignature, BeatTimeSignature.fourFour);
      expect(config.minBpm, 60.0);
      expect(config.maxBpm, 200.0);
    });

    test('rejects illegal window, hop, sensitivity and BPM bounds', () {
      expect(() => AudioBeatEnergyConfig(windowSize: 0), throwsArgumentError);
      expect(() => AudioBeatEnergyConfig(windowSize: 15), throwsArgumentError);
      expect(
        () => AudioBeatEnergyConfig(windowSize: 20000),
        throwsArgumentError,
      );
      expect(
        () => AudioBeatEnergyConfig(windowSize: 1024, hopSize: 0),
        throwsArgumentError,
      );
      expect(
        () => AudioBeatEnergyConfig(windowSize: 512, hopSize: 1024),
        throwsArgumentError,
      );
      expect(
        () => AudioBeatEnergyConfig(sensitivity: -0.01),
        throwsArgumentError,
      );
      expect(
        () => AudioBeatEnergyConfig(sensitivity: 1.01),
        throwsArgumentError,
      );
      expect(
        () => AudioBeatEnergyConfig(minBeatIntervalMs: 0),
        throwsArgumentError,
      );
      expect(
        () => AudioBeatEnergyConfig(minBpm: 80, maxBpm: 70),
        throwsArgumentError,
      );
      expect(() => AudioBeatEnergyConfig(minBpm: 10), throwsArgumentError);
      expect(
        () => AudioBeatEnergyConfig(sensitivity: double.nan),
        throwsArgumentError,
      );
    });

    test('canonical JSON round-trips with a fixed key order', () {
      final config = AudioBeatEnergyConfig(
        windowSize: 2048,
        hopSize: 512,
        sensitivity: 0.75,
        minBeatIntervalMs: 180,
        timeSignature: BeatTimeSignature.threeFour,
        minBpm: 70,
        maxBpm: 180,
      );
      expectCanonicalRoundTrip(
        config.toCanonicalJsonString(),
        AudioBeatEnergyConfig.jsonKeys,
        (json) => AudioBeatEnergyConfig.fromJson(json).toCanonicalJsonString(),
      );
      expect(
        AudioBeatEnergyConfig.fromCanonicalJsonString(
          config.toCanonicalJsonString(),
        ),
        config,
      );
    });
  });

  group('BeatTimeSignature', () {
    test('catalogues 4/4 and 3/4 with stable wire ids', () {
      expect(BeatTimeSignature.catalog, hasLength(2));
      expect(BeatTimeSignature.fourFour.id, '4/4');
      expect(BeatTimeSignature.fourFour.beatsPerBar, 4);
      expect(BeatTimeSignature.threeFour.id, '3/4');
      expect(BeatTimeSignature.threeFour.beatsPerBar, 3);
      expect(BeatTimeSignature.fromId('4/4'), BeatTimeSignature.fourFour);
      expect(BeatTimeSignature.fromId('3/4'), BeatTimeSignature.threeFour);
      expect(() => BeatTimeSignature.fromId('5/4'), throwsArgumentError);
    });
  });

  group('BeatMarkerItem and BeatMarkerTrack', () {
    test('item rejects non-finite, negative or out-of-range fields', () {
      expect(
        () => BeatMarkerItem(
          timeMs: -1,
          energy: 0.5,
          confidence: 0.5,
          isDownbeat: false,
        ),
        throwsArgumentError,
      );
      expect(
        () => BeatMarkerItem(
          timeMs: double.nan,
          energy: 0.5,
          confidence: 0.5,
          isDownbeat: false,
        ),
        throwsArgumentError,
      );
      expect(
        () => BeatMarkerItem(
          timeMs: 0,
          energy: 1.1,
          confidence: 0.5,
          isDownbeat: false,
        ),
        throwsArgumentError,
      );
      expect(
        () => BeatMarkerItem(
          timeMs: 0,
          energy: 0.5,
          confidence: -0.01,
          isDownbeat: true,
        ),
        throwsArgumentError,
      );
    });

    test('track rejects unsorted markers, negative duration or bad rate', () {
      final a = BeatMarkerItem(
        timeMs: 100,
        energy: 0.8,
        confidence: 0.9,
        isDownbeat: true,
      );
      final b = BeatMarkerItem(
        timeMs: 200,
        energy: 0.4,
        confidence: 0.5,
        isDownbeat: false,
      );
      expect(
        () => BeatMarkerTrack(
          markers: [b, a],
          durationMs: 1000,
          estimatedBpm: 120,
          timeSignature: BeatTimeSignature.fourFour,
          sampleRateHz: 48000,
        ),
        throwsArgumentError,
      );
      expect(
        () => BeatMarkerTrack(
          markers: [a, a],
          durationMs: 1000,
          estimatedBpm: 120,
          timeSignature: BeatTimeSignature.fourFour,
          sampleRateHz: 48000,
        ),
        throwsArgumentError,
      );
      expect(
        () => BeatMarkerTrack(
          markers: [a],
          durationMs: -1,
          estimatedBpm: 120,
          timeSignature: BeatTimeSignature.fourFour,
          sampleRateHz: 48000,
        ),
        throwsArgumentError,
      );
      expect(
        () => BeatMarkerTrack(
          markers: [a],
          durationMs: 50,
          estimatedBpm: 120,
          timeSignature: BeatTimeSignature.fourFour,
          sampleRateHz: 48000,
        ),
        throwsArgumentError,
      );
      expect(
        () => BeatMarkerTrack(
          markers: const [],
          durationMs: 1000,
          estimatedBpm: -1,
          timeSignature: BeatTimeSignature.fourFour,
          sampleRateHz: 48000,
        ),
        throwsArgumentError,
      );
      expect(
        () => BeatMarkerTrack(
          markers: const [],
          durationMs: 1000,
          estimatedBpm: 120,
          timeSignature: BeatTimeSignature.fourFour,
          sampleRateHz: 0,
        ),
        throwsArgumentError,
      );
    });

    test('item and track canonical JSON round-trips are byte-identical', () {
      final item = BeatMarkerItem(
        timeMs: 1500.25,
        energy: 0.8,
        confidence: 1.0,
        isDownbeat: true,
        beatIndex: 0,
        barIndex: 1,
      );
      expectCanonicalRoundTrip(
        item.toCanonicalJsonString(),
        BeatMarkerItem.jsonKeys,
        (json) => BeatMarkerItem.fromJson(json).toCanonicalJsonString(),
      );
      final track = BeatMarkerTrack(
        markers: [
          item,
          BeatMarkerItem(
            timeMs: 2000,
            energy: 0.5,
            confidence: 0.6,
            isDownbeat: false,
            beatIndex: 1,
            barIndex: 1,
          ),
        ],
        durationMs: 4000,
        estimatedBpm: 120,
        timeSignature: BeatTimeSignature.fourFour,
        sampleRateHz: 48000,
      );
      expectCanonicalRoundTrip(
        track.toCanonicalJsonString(),
        BeatMarkerTrack.jsonKeys,
        (json) => BeatMarkerTrack.fromJson(json).toCanonicalJsonString(),
      );
      expect(
        BeatMarkerTrack.fromCanonicalJsonString(track.toCanonicalJsonString()),
        track,
      );
      final empty = BeatMarkerTrack(
        markers: const [],
        durationMs: 6000,
        estimatedBpm: 0,
        timeSignature: BeatTimeSignature.threeFour,
        sampleRateHz: 44100,
      );
      expectCanonicalRoundTrip(
        empty.toCanonicalJsonString(),
        BeatMarkerTrack.jsonKeys,
        (json) => BeatMarkerTrack.fromJson(json).toCanonicalJsonString(),
      );
    });

    test('snapToNearestBeat hits inside the window and misses outside', () {
      final one = BeatMarkerItem(
        timeMs: 1000,
        energy: 1,
        confidence: 1,
        isDownbeat: true,
        beatIndex: 0,
        barIndex: 0,
      );
      final two = BeatMarkerItem(
        timeMs: 1500,
        energy: 0.5,
        confidence: 0.7,
        isDownbeat: false,
        beatIndex: 1,
        barIndex: 0,
      );
      final track = BeatMarkerTrack(
        markers: [one, two],
        durationMs: 3000,
        estimatedBpm: 120,
        timeSignature: BeatTimeSignature.fourFour,
        sampleRateHz: 48000,
      );
      expect(track.snapToNearestBeat(1010, 25), same(one));
      expect(track.snapTimeToNearestBeatMs(1488, 20), 1500);
      expect(track.snapToNearestBeat(1300, 100), isNull);
      expect(track.snapTimeToNearestBeatMs(1300, 100), isNull);
      expect(track.snapToNearestBeat(1250, 250), same(one));
      expect(
        () => track.snapToNearestBeat(0, -1),
        throwsArgumentError,
      );
      expect(
        () => track.snapToNearestBeat(double.nan, 10),
        throwsArgumentError,
      );
      final vacant = BeatMarkerTrack(
        markers: const [],
        durationMs: 1000,
        estimatedBpm: 0,
        timeSignature: BeatTimeSignature.fourFour,
        sampleRateHz: 48000,
      );
      expect(vacant.snapToNearestBeat(100, 500), isNull);
    });

    test('selectCutPoints filters by energy, confidence, spacing and meter', () {
      BeatMarkerItem item(
        double time,
        double energy,
        double confidence, {
        bool downbeat = false,
      }) {
        return BeatMarkerItem(
          timeMs: time,
          energy: energy,
          confidence: confidence,
          isDownbeat: downbeat,
        );
      }

      final track = BeatMarkerTrack(
        markers: [
          item(0, 1.0, 1.0, downbeat: true),
          item(200, 0.2, 0.9),
          item(500, 0.8, 0.2),
          item(1000, 0.9, 0.9, downbeat: true),
          item(1500, 0.7, 0.8),
        ],
        durationMs: 2000,
        estimatedBpm: 120,
        timeSignature: BeatTimeSignature.fourFour,
        sampleRateHz: 48000,
      );
      expect(track.selectCutPoints(downbeatsOnly: true).map((m) => m.timeMs), [
        0,
        1000,
      ]);
      expect(
        track.selectCutPoints(minEnergy: 0.75).map((m) => m.timeMs),
        [0, 500, 1000],
      );
      expect(
        track.selectCutPoints(minConfidence: 0.85).map((m) => m.timeMs),
        [0, 200, 1000],
      );
      expect(
        track
            .selectCutPoints(minEnergy: 0.5, minSpacingMs: 600)
            .map((m) => m.timeMs),
        [0, 1000],
      );
    });
  });

  group('AudioBeatEnergyDetector', () {
    test('120 BPM kick train at 48 kHz is detected with tight alignment', () {
      const sr = 48000;
      const bpm = 120.0;
      const seconds = 6.0;
      final samples = kickTrain(
        sampleRateHz: sr,
        durationSec: seconds,
        bpm: bpm,
      );
      final expected = expectedBeatTimesMs(bpm: bpm, durationSec: seconds);
      expect(expected, hasLength(12));
      final track = AudioBeatEnergyDetector().detect(
        samples: samples,
        sampleRateHz: sr,
      );
      expectBeatsMatch(track, expected);
      expect(track.timeSignature, BeatTimeSignature.fourFour);
      expect(track.sampleRateHz, sr);
      expect(track.durationMs, closeTo(6000, 0.001));
    });

    test('4/4 downbeats land on the strongest phase (beats 1/5/9)', () {
      const sr = 48000;
      final samples = kickTrain(
        sampleRateHz: sr,
        durationSec: 6.0,
        bpm: 120,
      );
      final track = AudioBeatEnergyDetector().detect(
        samples: samples,
        sampleRateHz: sr,
      );
      final downbeats = [
        for (final marker in track.markers)
          if (marker.isDownbeat) marker.timeMs,
      ];
      expect(downbeats, hasLength(3));
      for (final expected in [0.0, 2000.0, 4000.0]) {
        expect(
          downbeats.any((time) => (time - expected).abs() <= 25),
          isTrue,
          reason: 'missing downbeat near $expected, got $downbeats',
        );
      }
      for (final marker in track.markers) {
        expect(marker.beatIndex, isNotNull);
        expect(marker.barIndex, isNotNull);
        if (marker.isDownbeat) {
          expect(marker.beatIndex, 0);
        } else {
          expect(marker.beatIndex, inInclusiveRange(1, 3));
        }
      }
    });

    test('3/4 downbeats are marked every three beats', () {
      const sr = 48000;
      final samples = kickTrain(
        sampleRateHz: sr,
        durationSec: 6.0,
        bpm: 120,
        beatsPerBar: 3,
      );
      final track = AudioBeatEnergyDetector(
        config: AudioBeatEnergyConfig(
          timeSignature: BeatTimeSignature.threeFour,
        ),
      ).detect(samples: samples, sampleRateHz: sr);
      expect(track.timeSignature, BeatTimeSignature.threeFour);
      expectBeatsMatch(
        track,
        expectedBeatTimesMs(bpm: 120, durationSec: 6.0),
      );
      final downbeats = [
        for (final marker in track.markers)
          if (marker.isDownbeat) marker.timeMs,
      ];
      expect(downbeats, hasLength(4));
      for (final expected in [0.0, 1500.0, 3000.0, 4500.0]) {
        expect(
          downbeats.any((time) => (time - expected).abs() <= 25),
          isTrue,
          reason: 'missing 3/4 downbeat near $expected, got $downbeats',
        );
      }
    });

    test('silence, DC and short buffers yield no markers and BPM 0', () {
      final detector = AudioBeatEnergyDetector();
      void expectEmpty(BeatMarkerTrack track) {
        expect(track.markers, isEmpty);
        expect(track.estimatedBpm, 0);
        expect(track.estimatedBpm.isFinite, isTrue);
        expect(track.estimatedBpm.isNaN, isFalse);
      }

      expectEmpty(
        detector.detect(
          samples: List<double>.filled(48000, 0),
          sampleRateHz: 48000,
        ),
      );
      expectEmpty(
        detector.detect(
          samples: List<double>.filled(48000, 0.4),
          sampleRateHz: 48000,
        ),
      );
      expectEmpty(
        detector.detect(
          samples: List<double>.filled(512, 0.1),
          sampleRateHz: 48000,
        ),
      );
      expectEmpty(
        detector.detect(samples: const <double>[], sampleRateHz: 48000),
      );
    });

    test('stereo interleaved material is downmixed and still detected', () {
      const sr = 48000;
      final samples = kickTrain(
        sampleRateHz: sr,
        durationSec: 6.0,
        bpm: 120,
        channels: 2,
      );
      final track = AudioBeatEnergyDetector().detect(
        samples: samples,
        sampleRateHz: sr,
        channels: 2,
      );
      expectBeatsMatch(
        track,
        expectedBeatTimesMs(bpm: 120, durationSec: 6.0),
      );
    });

    test('identical PCM yields a deterministic, value-identical track', () {
      const sr = 48000;
      final samples = kickTrain(
        sampleRateHz: sr,
        durationSec: 6.0,
        bpm: 120,
      );
      final detector = AudioBeatEnergyDetector();
      final first = detector.detect(samples: samples, sampleRateHz: sr);
      final second = detector.detect(samples: samples, sampleRateHz: sr);
      expect(second, first);
      expect(first.toCanonicalJsonString(), second.toCanonicalJsonString());
    });

    test('detected track JSON round-trips without falling off the grid', () {
      final track = AudioBeatEnergyDetector().detect(
        samples: kickTrain(sampleRateHz: 48000, durationSec: 6.0, bpm: 120),
        sampleRateHz: 48000,
      );
      expectCanonicalRoundTrip(
        track.toCanonicalJsonString(),
        BeatMarkerTrack.jsonKeys,
        (json) => BeatMarkerTrack.fromJson(json).toCanonicalJsonString(),
      );
    });

    test('custom window and hop sizes still lock onto 120 BPM', () {
      final track = AudioBeatEnergyDetector(
        config: AudioBeatEnergyConfig(windowSize: 2048, hopSize: 512),
      ).detect(
        samples: kickTrain(sampleRateHz: 48000, durationSec: 6.0, bpm: 120),
        sampleRateHz: 48000,
      );
      expectBeatsMatch(
        track,
        expectedBeatTimesMs(bpm: 120, durationSec: 6.0),
      );
    });

    test('90 BPM at 44.1 kHz is estimated inside a 4 BPM window', () {
      const sr = 44100;
      const bpm = 90.0;
      const seconds = 6.0;
      final track = AudioBeatEnergyDetector(
        config: AudioBeatEnergyConfig(minBeatIntervalMs: 250),
      ).detect(
        samples: kickTrain(
          sampleRateHz: sr,
          durationSec: seconds,
          bpm: bpm,
          pulseSec: 0.05,
        ),
        sampleRateHz: sr,
      );
      expectBeatsMatch(
        track,
        expectedBeatTimesMs(bpm: bpm, durationSec: seconds),
        minBpm: 88,
        maxBpm: 92,
        tolMs: 30,
      );
    });

    test('octave IOIs fold into the configured 60..200 BPM range', () {
      // 240 BPM pulses (250 ms) would sit above maxBpm; the estimator
      // must octave-fold the tempo back into range (120 BPM).
      const sr = 48000;
      final samples = kickTrain(
        sampleRateHz: sr,
        durationSec: 4.0,
        bpm: 240,
        beatsPerBar: 2,
        pulseSec: 0.03,
        accentDownbeats: false,
      );
      final track = AudioBeatEnergyDetector(
        config: AudioBeatEnergyConfig(
          minBeatIntervalMs: 180,
          minBpm: 60,
          maxBpm: 200,
        ),
      ).detect(samples: samples, sampleRateHz: sr);
      expect(track.estimatedBpm, inInclusiveRange(60, 200));
      expect(track.estimatedBpm, inInclusiveRange(118, 122));
      expect(track.markers, isNotEmpty);
    });

    test('illegal sample rate, channel layout or non-finite PCM is rejected', () {
      final detector = AudioBeatEnergyDetector();
      expect(
        () => detector.detect(samples: const [0, 0, 0, 0], sampleRateHz: 0),
        throwsArgumentError,
      );
      expect(
        () => detector.detect(
          samples: const [0, 0, 0],
          sampleRateHz: 48000,
          channels: 2,
        ),
        throwsArgumentError,
      );
      expect(
        () => detector.detect(
          samples: const [0, 0],
          sampleRateHz: 48000,
          channels: 0,
        ),
        throwsArgumentError,
      );
      expect(
        () => detector.detect(
          samples: [0, double.nan, 0],
          sampleRateHz: 48000,
        ),
        throwsArgumentError,
      );
    });

    test('snap helpers on a detected 120 BPM track hit and miss as documented', () {
      final track = AudioBeatEnergyDetector().detect(
        samples: kickTrain(sampleRateHz: 48000, durationSec: 6.0, bpm: 120),
        sampleRateHz: 48000,
      );
      final snapped = track.snapToNearestBeat(12, 25);
      expect(snapped, isNotNull);
      expect(snapped!.timeMs, closeTo(0, 25));
      expect(track.snapTimeToNearestBeatMs(2010, 25), closeTo(2000, 25));
      expect(track.snapToNearestBeat(250, 20), isNull);
    });

    test('selectCutPoints on detected downbeats returns one cut per bar', () {
      final track = AudioBeatEnergyDetector().detect(
        samples: kickTrain(sampleRateHz: 48000, durationSec: 6.0, bpm: 120),
        sampleRateHz: 48000,
      );
      final cuts = track.selectCutPoints(downbeatsOnly: true);
      expect(cuts, hasLength(3));
      expect(cuts.every((marker) => marker.isDownbeat), isTrue);
    });

    test('sensitivity extremes stay finite and do not invent NaNs', () {
      final samples = kickTrain(
        sampleRateHz: 48000,
        durationSec: 6.0,
        bpm: 120,
      );
      for (final sensitivity in [0.0, 1.0]) {
        final track = AudioBeatEnergyDetector(
          config: AudioBeatEnergyConfig(sensitivity: sensitivity),
        ).detect(samples: samples, sampleRateHz: 48000);
        expect(track.estimatedBpm.isFinite, isTrue);
        expect(track.estimatedBpm, greaterThanOrEqualTo(0));
        for (final marker in track.markers) {
          expect(marker.energy.isFinite, isTrue);
          expect(marker.confidence.isFinite, isTrue);
        }
      }
    });
  });
}
