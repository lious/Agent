import 'dart:convert';
import 'dart:io';

import 'package:studio_nle_ops/studio_nle_ops.dart';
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

void expectCanonicalRoundTrip<T>(
  T value,
  String encoded,
  List<String> keys,
  T Function(Map<String, Object?> json) fromJson,
  String Function(T value) toCanonical,
) {
  expectKeyOrder(encoded, keys);
  final restored = fromJson(decodeMap(encoded));
  expect(restored, value);
  expect(toCanonical(restored), encoded);
  expect(toCanonical(value), encoded);
}

/// 8.0 s fixture from Increment 18.01: three speech pulses and four
/// silence gaps (including leading / trailing).
const fixtureDurationMs = 8000.0;

final fixtureSpeech = <TimeRangeMs>[
  TimeRangeMs.seconds(startSec: 0.5, endSec: 2.0),
  TimeRangeMs.seconds(startSec: 4.0, endSec: 5.2),
  TimeRangeMs.seconds(startSec: 6.8, endSec: 7.8),
];

final fixtureSilence = <TimeRangeMs>[
  TimeRangeMs.seconds(startSec: 0.0, endSec: 0.5),
  TimeRangeMs.seconds(startSec: 2.0, endSec: 4.0),
  TimeRangeMs.seconds(startSec: 5.2, endSec: 6.8),
  TimeRangeMs.seconds(startSec: 7.8, endSec: 8.0),
];

List<AudioLevelSample> envelopeFor({
  required double durationMs,
  required List<TimeRangeMs> speech,
  double hopMs = 10,
  double speechRmsDb = -12,
  double speechPeakDb = -6,
  double silenceRmsDb = -80,
  double silencePeakDb = -70,
}) {
  final samples = <AudioLevelSample>[];
  var time = 0.0;
  while (time <= durationMs) {
    final atSpeech = speech.any(
      (range) => range.contains(time) && time < range.endMs,
    );
    // A sample sitting exactly on a speech end is treated as silence
    // so windowing `[speechEnd, next)` does not leak speech into the
    // following gap. `TimeRangeMs.contains` is closed on both edges.
    final closedEnd = speech.any((range) => time == range.endMs);
    final speaking = atSpeech && !closedEnd;
    samples.add(
      AudioLevelSample(
        timeMs: time,
        rmsDb: speaking ? speechRmsDb : silenceRmsDb,
        peakDb: speaking ? speechPeakDb : silencePeakDb,
      ),
    );
    if (time == durationMs) break;
    time = time + hopMs > durationMs ? durationMs : time + hopMs;
  }
  return samples;
}

void main() {
  const planner = SilenceJumpCutPlanner();

  group('SilenceJumpCutPreset', () {
    test('exposes three snake_case catalog entries with bilingual names', () {
      expect(SilenceJumpCutPreset.catalog, hasLength(3));
      expect(SilenceJumpCutPreset.podcastTight.id, 'podcast_tight');
      expect(SilenceJumpCutPreset.podcastTight.nameZh, '播客紧凑');
      expect(SilenceJumpCutPreset.podcastTight.nameEn, 'Podcast Tight');
      expect(
        SilenceJumpCutPreset.youtubeTalkingHead.id,
        'youtube_talking_head',
      );
      expect(SilenceJumpCutPreset.interviewNatural.id, 'interview_natural');
      expect(
        SilenceJumpCutPreset.fromId('youtube_talking_head'),
        SilenceJumpCutPreset.youtubeTalkingHead,
      );
      expect(() => SilenceJumpCutPreset.fromId('loose'), throwsArgumentError);
    });
  });

  group('SilenceJumpCutConfig', () {
    test('defaults sit inside the published guardrails', () {
      final config = SilenceJumpCutConfig();
      expect(config.silenceThresholdDb, -38);
      expect(config.minSilenceDurationMs, 400);
      expect(config.prePadMs, 100);
      expect(config.postPadMs, 120);
      expect(config.audioFadeMs, 20);
      expect(config.minRetainedSegmentMs, 100);
      expect(config.preset, isNull);
    });

    test('three presets apply distinct editorial pacing', () {
      final tight = SilenceJumpCutConfig.preset(
        SilenceJumpCutPreset.podcastTight,
      );
      final youtube = SilenceJumpCutConfig.preset(
        SilenceJumpCutPreset.youtubeTalkingHead,
      );
      final interview = SilenceJumpCutConfig.preset(
        SilenceJumpCutPreset.interviewNatural,
      );
      expect(tight.preset, SilenceJumpCutPreset.podcastTight);
      expect(tight.silenceThresholdDb, -35);
      expect(tight.minSilenceDurationMs, 200);
      expect(tight.prePadMs, 60);
      expect(tight.postPadMs, 80);
      expect(tight.audioFadeMs, 16);
      expect(youtube.prePadMs, 100);
      expect(youtube.postPadMs, 140);
      expect(youtube.minSilenceDurationMs, 400);
      expect(interview.prePadMs, 160);
      expect(interview.postPadMs, 200);
      expect(interview.minSilenceDurationMs, 800);
      expect(interview.silenceThresholdDb, -42);
      expect(
        tight.minSilenceDurationMs,
        lessThan(youtube.minSilenceDurationMs),
      );
      expect(
        youtube.minSilenceDurationMs,
        lessThan(interview.minSilenceDurationMs),
      );
    });

    test('toJson / fromJson / toCanonicalJson are deterministic', () {
      final custom = SilenceJumpCutConfig(
        silenceThresholdDb: -40,
        minSilenceDurationMs: 350,
        prePadMs: 90,
        postPadMs: 110,
        audioFadeMs: 18,
        minRetainedSegmentMs: 120,
      );
      final encoded = custom.toCanonicalJson();
      expectCanonicalRoundTrip(
        custom,
        encoded,
        SilenceJumpCutConfig.jsonKeys,
        SilenceJumpCutConfig.fromJson,
        (value) => value.toCanonicalJson(),
      );
      final preset = SilenceJumpCutConfig.preset(
        SilenceJumpCutPreset.podcastTight,
      );
      final presetEncoded = preset.toCanonicalJson();
      expectCanonicalRoundTrip(
        preset,
        presetEncoded,
        SilenceJumpCutConfig.jsonKeys,
        SilenceJumpCutConfig.fromJson,
        (value) => value.toCanonicalJson(),
      );
      expect(presetEncoded, contains('"preset":"podcast_tight"'));
      expect(encoded, contains('"preset":null'));
    });

    test('rejects NaN, Infinity and out-of-range parameters', () {
      expect(
        () => SilenceJumpCutConfig(silenceThresholdDb: double.nan),
        throwsArgumentError,
      );
      expect(
        () => SilenceJumpCutConfig(silenceThresholdDb: double.infinity),
        throwsArgumentError,
      );
      expect(
        () => SilenceJumpCutConfig(silenceThresholdDb: -9.9),
        throwsArgumentError,
      );
      expect(
        () => SilenceJumpCutConfig(silenceThresholdDb: -60.1),
        throwsArgumentError,
      );
      expect(
        () => SilenceJumpCutConfig(minSilenceDurationMs: 99),
        throwsArgumentError,
      );
      expect(
        () => SilenceJumpCutConfig(minSilenceDurationMs: 10001),
        throwsArgumentError,
      );
      expect(() => SilenceJumpCutConfig(prePadMs: -1), throwsArgumentError);
      expect(() => SilenceJumpCutConfig(postPadMs: 2001), throwsArgumentError);
      expect(() => SilenceJumpCutConfig(audioFadeMs: 201), throwsArgumentError);
      expect(
        () => SilenceJumpCutConfig(minRetainedSegmentMs: 0),
        throwsArgumentError,
      );
      expect(
        () => SilenceJumpCutConfig(audioFadeMs: double.negativeInfinity),
        throwsArgumentError,
      );
    });
  });

  group('envelope models', () {
    test('AudioLevelSample, TimeRangeMs and FillerWordRegion round-trip', () {
      final sample = AudioLevelSample(timeMs: 125, rmsDb: -18.5, peakDb: -9.25);
      expectCanonicalRoundTrip(
        sample,
        sample.toCanonicalJson(),
        AudioLevelSample.jsonKeys,
        AudioLevelSample.fromJson,
        (value) => value.toCanonicalJson(),
      );

      final range = TimeRangeMs(startMs: 500, endMs: 2000);
      expect(range.durationMs, 1500);
      expectCanonicalRoundTrip(
        range,
        range.toCanonicalJson(),
        TimeRangeMs.jsonKeys,
        TimeRangeMs.fromJson,
        (value) => value.toCanonicalJson(),
      );

      final filler = FillerWordRegion(startMs: 900, endMs: 1100, word: '嗯');
      expectCanonicalRoundTrip(
        filler,
        filler.toCanonicalJson(),
        FillerWordRegion.jsonKeys,
        FillerWordRegion.fromJson,
        (value) => value.toCanonicalJson(),
      );
    });

    test('rejects inverted ranges and non-finite envelope samples', () {
      expect(() => TimeRangeMs(startMs: 10, endMs: 10), throwsArgumentError);
      expect(() => TimeRangeMs(startMs: 10, endMs: 9), throwsArgumentError);
      expect(() => TimeRangeMs(startMs: -1, endMs: 10), throwsArgumentError);
      expect(
        () => AudioLevelSample(timeMs: double.nan, rmsDb: -20, peakDb: -10),
        throwsArgumentError,
      );
      expect(
        () => AudioLevelSample(timeMs: 0, rmsDb: double.infinity, peakDb: -10),
        throwsArgumentError,
      );
      expect(
        () => FillerWordRegion(startMs: 0, endMs: 10, word: 'uh\n'),
        throwsArgumentError,
      );
    });
  });

  group('SilenceJumpCutPlanner', () {
    final tight = SilenceJumpCutConfig.preset(
      SilenceJumpCutPreset.podcastTight,
    );

    test('planFromSilenceRanges keeps padded speech on the 8s fixture', () {
      final plan = planner.planFromSilenceRanges(
        sourceDurationMs: fixtureDurationMs,
        silenceRanges: fixtureSilence,
        config: tight,
      );
      expect(plan.retainedSegments, hasLength(3));
      expect(plan.retainedSegments[0].sourceStartMs, 440);
      expect(plan.retainedSegments[0].sourceEndMs, 2080);
      expect(plan.retainedSegments[1].sourceStartMs, 3940);
      expect(plan.retainedSegments[1].sourceEndMs, 5280);
      expect(plan.retainedSegments[2].sourceStartMs, 6740);
      expect(plan.retainedSegments[2].sourceEndMs, 7880);
      expect(plan.outputDurationMs, 4120);
      expect(plan.sourceDurationMs, 8000);
      expect(plan.savedDurationMs, 3880);
      expect(plan.compressionRatio, closeTo(4120 / 8000, 1e-12));
      expect(plan.timeSavedPercent, closeTo(48.5, 1e-12));
      expect(plan.retainedSegments[0].fadeInMs, 16);
      expect(plan.retainedSegments[0].fadeOutMs, 16);
      expect(
        plan.removedRanges.every(
          (range) => range.reason == RemovalReason.silence,
        ),
        isTrue,
      );
    });

    test('planFromLevelEnvelope agrees with planFromSilenceRanges', () {
      final samples = envelopeFor(
        durationMs: fixtureDurationMs,
        speech: fixtureSpeech,
      );
      final fromEnvelope = planner.planFromLevelEnvelope(
        sourceDurationMs: fixtureDurationMs,
        samples: samples,
        config: tight,
      );
      final detected = planner.detectSilenceRanges(
        sourceDurationMs: fixtureDurationMs,
        samples: samples,
        config: tight,
      );
      expect(detected, fixtureSilence);
      final fromRanges = planner.planFromSilenceRanges(
        sourceDurationMs: fixtureDurationMs,
        silenceRanges: detected,
        config: tight,
      );
      expect(fromEnvelope, fromRanges);
      expect(fromEnvelope.toCanonicalJson(), fromRanges.toCanonicalJson());
    });

    test('overlapping or unsorted silence ranges merge before planning', () {
      final plan = planner.planFromSilenceRanges(
        sourceDurationMs: fixtureDurationMs,
        silenceRanges: [
          TimeRangeMs(startMs: 2000, endMs: 3000),
          TimeRangeMs(startMs: 2800, endMs: 4000),
          TimeRangeMs(startMs: 7800, endMs: 8000),
          TimeRangeMs(startMs: 0, endMs: 500),
          TimeRangeMs(startMs: 5200, endMs: 6800),
        ],
        config: tight,
      );
      expect(plan.retainedSegments, hasLength(3));
      expect(plan.outputDurationMs, 4120);
    });

    test('padding merges retained segments that start to overlap', () {
      final config = SilenceJumpCutConfig(
        minSilenceDurationMs: 100,
        prePadMs: 200,
        postPadMs: 200,
        audioFadeMs: 10,
      );
      final plan = planner.planFromSilenceRanges(
        sourceDurationMs: 2000,
        silenceRanges: [TimeRangeMs(startMs: 900, endMs: 1100)],
        config: config,
      );
      expect(plan.retainedSegments, hasLength(1));
      expect(plan.retainedSegments.single.sourceStartMs, 0);
      expect(plan.retainedSegments.single.sourceEndMs, 2000);
      expect(plan.removedRanges, isEmpty);
    });

    test('filler regions are hard-cut and not padded back in', () {
      final plan = planner.planFromSilenceRanges(
        sourceDurationMs: fixtureDurationMs,
        silenceRanges: fixtureSilence,
        config: tight,
        fillerRegions: [
          FillerWordRegion(startMs: 1200, endMs: 1400, word: 'uh'),
        ],
      );
      expect(plan.retainedSegments, hasLength(4));
      expect(plan.retainedSegments[0].sourceStartMs, 440);
      expect(plan.retainedSegments[0].sourceEndMs, 1200);
      expect(plan.retainedSegments[1].sourceStartMs, 1400);
      expect(plan.retainedSegments[1].sourceEndMs, 2080);
      final fillerRemoved = plan.removedRanges.where(
        (range) => range.reason == RemovalReason.filler,
      );
      expect(fillerRemoved, hasLength(1));
      expect(fillerRemoved.single.startMs, 1200);
      expect(fillerRemoved.single.endMs, 1400);
      expect(plan.outputDurationMs, 3920);
    });

    test('audio fades are capped at half the retained duration', () {
      final config = SilenceJumpCutConfig(
        minSilenceDurationMs: 100,
        prePadMs: 0,
        postPadMs: 0,
        audioFadeMs: 200,
        minRetainedSegmentMs: 1,
      );
      final plan = planner.planFromSilenceRanges(
        sourceDurationMs: 1000,
        silenceRanges: [TimeRangeMs(startMs: 0, endMs: 800)],
        config: config,
      );
      final segment = plan.retainedSegments.single;
      expect(segment.durationMs, 200);
      expect(segment.fadeInMs, 100);
      expect(segment.fadeOutMs, 100);
      expect(plan.filterGraph, contains('afade=t=in:st=0:d=0.1'));
      expect(plan.filterGraph, contains('afade=t=out:st=0.1:d=0.1'));
    });

    test('minRetainedSegmentMs drops leftover slivers', () {
      final config = SilenceJumpCutConfig(
        minSilenceDurationMs: 100,
        prePadMs: 0,
        postPadMs: 0,
        audioFadeMs: 0,
        minRetainedSegmentMs: 100,
      );
      final plan = planner.planFromSilenceRanges(
        sourceDurationMs: 1000,
        silenceRanges: [TimeRangeMs(startMs: 80, endMs: 900)],
        config: config,
      );
      expect(plan.retainedSegments, hasLength(1));
      expect(plan.retainedSegments.single.sourceStartMs, 900);
      expect(plan.retainedSegments.single.sourceEndMs, 1000);
    });

    test('all-speech and all-silence envelopes produce extreme plans', () {
      final speech = planner.planFromLevelEnvelope(
        sourceDurationMs: 2000,
        samples: envelopeFor(
          durationMs: 2000,
          speech: [TimeRangeMs(startMs: 0, endMs: 2000)],
        ),
        config: tight,
      );
      expect(speech.retainedSegments, hasLength(1));
      expect(speech.outputDurationMs, 2000);
      expect(speech.savedDurationMs, 0);
      expect(speech.removedRanges, isEmpty);
      expect(speech.compressionRatio, 1);

      final quiet = planner.planFromLevelEnvelope(
        sourceDurationMs: 2000,
        samples: envelopeFor(durationMs: 2000, speech: const []),
        config: tight,
      );
      expect(quiet.retainedSegments, isEmpty);
      expect(quiet.outputDurationMs, 0);
      expect(quiet.savedDurationMs, 2000);
      expect(quiet.timeSavedPercent, 100);
      expect(quiet.filterGraph, isEmpty);
      expect(
        () => quiet.buildFfmpegArgs('in.mp4', 'out.mp4'),
        throwsStateError,
      );
    });

    test('rejects empty or non-increasing envelopes', () {
      expect(
        () => planner.planFromLevelEnvelope(
          sourceDurationMs: 1000,
          samples: const [],
          config: tight,
        ),
        throwsArgumentError,
      );
      expect(
        () => planner.planFromLevelEnvelope(
          sourceDurationMs: 1000,
          samples: [
            AudioLevelSample(timeMs: 10, rmsDb: -80, peakDb: -70),
            AudioLevelSample(timeMs: 10, rmsDb: -80, peakDb: -70),
          ],
          config: tight,
        ),
        throwsArgumentError,
      );
      expect(
        () => planner.planFromLevelEnvelope(
          sourceDurationMs: 0,
          samples: [AudioLevelSample(timeMs: 0, rmsDb: -20, peakDb: -10)],
          config: tight,
        ),
        throwsArgumentError,
      );
    });
  });

  group('JumpCutTimeMapping', () {
    final plan = const SilenceJumpCutPlanner().planFromSilenceRanges(
      sourceDurationMs: fixtureDurationMs,
      silenceRanges: fixtureSilence,
      config: SilenceJumpCutConfig.preset(SilenceJumpCutPreset.podcastTight),
    );

    test('source and output times invert on retained media', () {
      final mapping = plan.mapping;
      // Inverse is unique on the interior of each retained segment and at
      // the first start / last end. Compact-timeline joints are shared by
      // two source edges and map deterministically back to the earlier
      // segment's source end.
      for (final sample in <double>[440, 1000, 1500, 4500, 5000, 7000, 7400]) {
        final mapped = mapping.mapSourceToOutputMs(sample);
        expect(
          mapped.wasRemoved,
          isFalse,
          reason: 'source $sample should be kept',
        );
        expect(
          mapping.mapOutputToSourceMs(mapped.outputTimeMs),
          closeTo(sample, 1e-9),
        );
      }
      expect(mapping.mapOutputToSourceMs(0), 440);
      expect(mapping.mapOutputToSourceMs(plan.outputDurationMs), 7880);
      expect(
        mapping.mapSourceToOutputMs(2080).outputTimeMs,
        plan.retainedSegments[0].outputEndMs,
      );
      expect(
        mapping.mapSourceToOutputMs(3940).outputTimeMs,
        plan.retainedSegments[1].outputStartMs,
      );
      expect(
        mapping.mapOutputToSourceMs(plan.retainedSegments[0].outputEndMs),
        2080,
      );
    });

    test('removed times snap to the neighbouring cut and are flagged', () {
      final leading = plan.mapping.mapSourceToOutputMs(200);
      expect(leading.wasRemoved, isTrue);
      expect(leading.outputTimeMs, 0);

      final mid = plan.mapping.mapSourceToOutputMs(3000);
      expect(mid.wasRemoved, isTrue);
      expect(mid.outputTimeMs, plan.retainedSegments[0].outputEndMs);
      expect(mid.outputTimeMs, plan.retainedSegments[1].outputStartMs);

      final trailing = plan.mapping.mapSourceToOutputMs(7950);
      expect(trailing.wasRemoved, isTrue);
      expect(trailing.outputTimeMs, plan.outputDurationMs);

      expect(() => plan.mapping.mapSourceToOutputMs(-1), throwsArgumentError);
      expect(() => plan.mapping.mapSourceToOutputMs(8001), throwsArgumentError);
      expect(() => plan.mapping.mapOutputToSourceMs(-0.1), throwsArgumentError);
    });

    test('subtitle remapping crops, drops, and collapses across cuts', () {
      final mapping = plan.mapping;
      final kept = mapping.remapSubtitleOrMarkerRange(500, 2000);
      expect(kept, isNotNull);
      expect(kept!.startMs, closeTo(60, 1e-9)); // 500 - 440
      expect(kept.endMs, closeTo(1560, 1e-9)); // 2000 - 440

      final dropped = mapping.remapSubtitleOrMarkerRange(2500, 3500);
      expect(dropped, isNull);

      final cropped = mapping.remapSubtitleOrMarkerRange(1800, 2500);
      expect(cropped, isNotNull);
      expect(cropped!.startMs, closeTo(1360, 1e-9)); // 1800 - 440
      expect(cropped.endMs, closeTo(1640, 1e-9)); // 2080 - 440

      final spanning = mapping.remapSubtitleOrMarkerRange(1800, 4500);
      expect(spanning, isNotNull);
      expect(spanning!.startMs, closeTo(1360, 1e-9));
      // first kept piece ends at output 1640; second starts at 1640 and
      // 4500 maps into segment 1 at 1640 + (4500-3940) = 2200.
      expect(spanning.endMs, closeTo(2200, 1e-9));

      final instantKept = mapping.remapSubtitleOrMarkerRange(1000, 1000);
      expect(instantKept, isNotNull);
      expect(instantKept!.startMs, instantKept.endMs);
      expect(mapping.remapSubtitleOrMarkerRange(3000, 3000), isNull);
    });
  });

  group('FFmpeg graph and JSON plan', () {
    final plan = const SilenceJumpCutPlanner().planFromSilenceRanges(
      sourceDurationMs: fixtureDurationMs,
      silenceRanges: fixtureSilence,
      config: SilenceJumpCutConfig.preset(SilenceJumpCutPreset.podcastTight),
    );

    test('compiles trim/atrim/afade/concat graphs with aligned timebases', () {
      expect(
        plan.filterGraph,
        contains('[0:v]trim=start=0.44:end=2.08,setpts=PTS-STARTPTS[v0]'),
      );
      expect(
        plan.filterGraph,
        contains(
          '[0:a]atrim=start=0.44:end=2.08,asetpts=PTS-STARTPTS,'
          'afade=t=in:st=0:d=0.016,afade=t=out:st=1.624:d=0.016[a0]',
        ),
      );
      expect(
        plan.filterGraph,
        contains('[v0][a0][v1][a1][v2][a2]concat=n=3:v=1:a=1[vout][aout]'),
      );
      expect(plan.audioFilterGraph, contains('concat=n=3:v=0:a=1[aout]'));
      expect(plan.audioFilterGraph, isNot(contains('[0:v]')));
      expect(plan.filterGraph, isNot(contains(' ')));
    });

    test('buildFfmpegArgs emits a deterministic argv list', () {
      final args = plan.buildFfmpegArgs('/tmp/in.mp4', '/tmp/out.mp4');
      expect(args, containsAllInOrder(['-i', '/tmp/in.mp4']));
      expect(args, containsAllInOrder(['-filter_complex', plan.filterGraph]));
      expect(args, containsAllInOrder(['-map', '[vout]', '-map', '[aout]']));
      expect(args.last, '/tmp/out.mp4');
      expect(args, contains('libx264'));
      expect(args, contains('aac'));

      final audioArgs = plan.buildAudioOnlyFfmpegArgs(
        '/tmp/in.mp4',
        '/tmp/out.m4a',
      );
      expect(
        audioArgs,
        containsAllInOrder(['-filter_complex', plan.audioFilterGraph]),
      );
      expect(audioArgs, containsAllInOrder(['-map', '[aout]']));
      expect(audioArgs, isNot(contains('[vout]')));
    });

    test('plan JSON round-trip is byte-stable and key-ordered', () {
      final encoded = plan.toCanonicalJson();
      expectCanonicalRoundTrip(
        plan,
        encoded,
        SilenceJumpCutPlan.jsonKeys,
        SilenceJumpCutPlan.fromJson,
        (value) => value.toCanonicalJson(),
      );
      expectKeyOrder(
        plan.retainedSegments.first.toCanonicalJson(),
        RetainedClipSegment.jsonKeys,
      );
      expectKeyOrder(
        plan.removedRanges.first.toCanonicalJson(),
        RemovedRange.jsonKeys,
      );
      expectKeyOrder(
        plan.mapping.toCanonicalJson(),
        JumpCutTimeMapping.jsonKeys,
      );
    });

    test('zero-fade configs omit afade filters', () {
      final noFade = const SilenceJumpCutPlanner().planFromSilenceRanges(
        sourceDurationMs: 2000,
        silenceRanges: [TimeRangeMs(startMs: 0, endMs: 200)],
        config: SilenceJumpCutConfig(
          minSilenceDurationMs: 100,
          prePadMs: 0,
          postPadMs: 0,
          audioFadeMs: 0,
        ),
      );
      expect(noFade.filterGraph, isNot(contains('afade')));
      expect(noFade.filterGraph, contains('concat=n=1:v=1:a=1[vout][aout]'));
    });
  });

  group('web safety', () {
    test('silence_jump_cut library sources do not import dart:io or use 64-bit literals', () {
      final root = Directory(
        'packages/studio_nle_ops/lib/src/silence_jump_cut',
      );
      final fallback = Directory('lib/src/silence_jump_cut');
      final dir = root.existsSync() ? root : fallback;
      expect(dir.existsSync(), isTrue, reason: 'missing ${dir.path}');
      final dartFiles = dir
          .listSync()
          .whereType<File>()
          .where((file) => file.path.endsWith('.dart'))
          .toList();
      expect(dartFiles, isNotEmpty);
      final forbidden = RegExp(
        r"""import\s+['\"]dart:io['\"]|0x7fffffffffffffff|1\s*<<\s*6[2-9]|922337203685477""",
      );
      for (final file in dartFiles) {
        final source = file.readAsStringSync();
        expect(
          forbidden.hasMatch(source),
          isFalse,
          reason: '${file.path} contains a web-unsafe construct',
        );
      }
    });
  });
}
