import 'dart:convert';

import 'package:studio_nle_ops/studio_nle_ops.dart';
import 'package:test/test.dart';

void expectKeyOrder(String encoded, List<String> keys) {
  final map = jsonDecode(encoded) as Map;
  expect(map.keys.toList(), keys, reason: 'top-level key order of $encoded');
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

List<EnergyEnvelopeSample> steps(List<(int, double)> points) {
  return [
    for (final point in points)
      EnergyEnvelopeSample(timestampMs: point.$1, energy: point.$2),
  ];
}

SpeakerEnergyAngleInput angle(
  String id,
  List<(int, double)> points, {
  bool isMaster = false,
  int syncOffsetMs = 0,
  String? mediaRef,
}) {
  return SpeakerEnergyAngleInput(
    angleId: id,
    energySamples: steps(points),
    isMaster: isMaster,
    syncOffsetMs: syncOffsetMs,
    mediaRef: mediaRef,
  );
}

SpeakerEnergyAutoSwitchOutcome planOf(
  List<SpeakerEnergyAngleInput> angles, {
  SpeakerEnergyAutoSwitchConfig? config,
  int sourceDurationMs = 8000,
}) {
  const planner = SpeakerEnergyAutoSwitchPlanner();
  return planner.plan(
    config: config ?? SpeakerEnergyAutoSwitchConfig.talkShow(),
    sourceDurationMs: sourceDurationMs,
    angles: angles,
  );
}

SpeakerEnergyAutoSwitchPlan mustPlan(
  List<SpeakerEnergyAngleInput> angles, {
  SpeakerEnergyAutoSwitchConfig? config,
  int sourceDurationMs = 8000,
}) {
  final outcome = planOf(
    angles,
    config: config,
    sourceDurationMs: sourceDurationMs,
  );
  expect(outcome.isOk, isTrue, reason: '${outcome.errorCode}: ${outcome.errorMessage}');
  return outcome.plan!;
}

/// Three-angle talk-show rotation: A 0–3s, B 3–6s, C 6–8s.
List<SpeakerEnergyAngleInput> rotatingTrio({int bOffsetMs = 0}) {
  return [
    angle('cam_a', [(0, 0.85), (3000, 0.08)], isMaster: true),
    angle(
      'cam_b',
      [(0, 0.08), (3000 - bOffsetMs, 0.90), (6000 - bOffsetMs, 0.08)],
      syncOffsetMs: bOffsetMs,
    ),
    angle('cam_c', [(0, 0.08), (6000, 0.88)]),
  ];
}

void expectContiguousCoverage(
  List<AutoSwitchShotSegment> shots,
  int sourceDurationMs,
) {
  expect(shots, isNotEmpty);
  expect(shots.first.startMs, 0);
  expect(shots.last.endMs, sourceDurationMs);
  for (var i = 1; i < shots.length; i++) {
    expect(shots[i].startMs, shots[i - 1].endMs);
    expect(shots[i].durationMs, greaterThan(0));
  }
}

void main() {
  group('SpeakerEnergyAutoSwitchConfig presets', () {
    test('four grades differ, name both languages, and lock flags', () {
      final talk = SpeakerEnergyAutoSwitchConfig.talkShow();
      final podcast = SpeakerEnergyAutoSwitchConfig.podcastTwoShot();
      final panel = SpeakerEnergyAutoSwitchConfig.panelFast();
      final interview = SpeakerEnergyAutoSwitchConfig.interviewLockedMaster();

      expect(SpeakerEnergyAutoSwitchConfig.builtInPresets, [talk, podcast, panel, interview]);

      expect(talk.id, 'talk_show');
      expect(talk.nameEn, 'Talk Show');
      expect(talk.nameZh, '脱口秀切换');
      expect(talk.lockMasterAudio, isFalse);
      expect(talk.minShotDurationMs, 1500);

      expect(podcast.id, 'podcast_two_shot');
      expect(podcast.nameEn, 'Podcast Two-Shot');
      expect(podcast.nameZh, '播客双机');
      expect(podcast.hysteresisRatio, greaterThan(talk.hysteresisRatio));
      expect(podcast.minShotDurationMs, greaterThan(talk.minShotDurationMs));
      expect(podcast.lockMasterAudio, isFalse);

      expect(panel.id, 'panel_fast');
      expect(panel.nameEn, 'Panel Fast');
      expect(panel.nameZh, '快速圆桌');
      expect(panel.minShotDurationMs, lessThan(talk.minShotDurationMs));
      expect(panel.minShotDurationMs, lessThan(podcast.minShotDurationMs));
      expect(panel.minShotDurationMs, lessThan(interview.minShotDurationMs));
      expect(panel.hysteresisRatio, lessThan(talk.hysteresisRatio));
      expect(panel.lockMasterAudio, isFalse);

      expect(interview.id, 'interview_locked_master');
      expect(interview.nameEn, 'Interview Locked Master');
      expect(interview.nameZh, '访谈锁定主机音频');
      expect(interview.lockMasterAudio, isTrue);
      expect(interview.minShotDurationMs, greaterThan(panel.minShotDurationMs));

      expect(
        SpeakerEnergyAutoSwitchConfig.byId('panel_fast'),
        panel,
      );
      expect(
        SpeakerEnergyAutoSwitchConfig.forPreset(
          SpeakerEnergyAutoSwitchPreset.talkShow,
        ),
        talk,
      );
    });

    test('rejects illegal parameters and unknown ids', () {
      expect(
        () => SpeakerEnergyAutoSwitchConfig.talkShow().copyWith(minShotDurationMs: 0),
        throwsArgumentError,
      );
      expect(
        () => SpeakerEnergyAutoSwitchConfig.talkShow().copyWith(hysteresisRatio: 1.5),
        throwsArgumentError,
      );
      expect(
        () => SpeakerEnergyAutoSwitchConfig.talkShow().copyWith(holdEnergyFloor: -0.1),
        throwsArgumentError,
      );
      expect(
        () => SpeakerEnergyAutoSwitchConfig.talkShow().copyWith(fps: 12),
        throwsArgumentError,
      );
      expect(
        () => SpeakerEnergyAutoSwitchConfig.talkShow().copyWith(
          hysteresisRatio: double.nan,
        ),
        throwsArgumentError,
      );
      expect(
        () => SpeakerEnergyAutoSwitchConfig.byId('not_a_preset'),
        throwsArgumentError,
      );
      expect(
        () => EnergyEnvelopeSample(timestampMs: 0, energy: double.infinity),
        throwsArgumentError,
      );
      expect(
        () => EnergyEnvelopeSample(timestampMs: 0, energy: double.nan),
        throwsArgumentError,
      );
      expect(EnergyEnvelopeSample(timestampMs: 0, energy: -0.0).energy, 0.0);
    });

    test('config JSON round-trips with lexicographic keys', () {
      for (final config in SpeakerEnergyAutoSwitchConfig.builtInPresets) {
        expectCanonicalRoundTrip(
          config,
          config.toCanonicalJson(),
          SpeakerEnergyAutoSwitchConfig.jsonKeys,
          SpeakerEnergyAutoSwitchConfig.fromJson,
          (value) => value.toCanonicalJson(),
        );
      }
      final custom = SpeakerEnergyAutoSwitchConfig.talkShow().copyWith(
        openingAngleId: 'cam_b',
        fps: 29.97,
        clearPreset: true,
      );
      expect(custom.preset, isNull);
      expect(custom.fps, 29.97);
      expectCanonicalRoundTrip(
        custom,
        custom.toCanonicalJson(),
        SpeakerEnergyAutoSwitchConfig.jsonKeys,
        SpeakerEnergyAutoSwitchConfig.fromJson,
        (value) => value.toCanonicalJson(),
      );
      // 30000/1001 is accepted as 29.97.
      expect(
        SpeakerEnergyAutoSwitchConfig.talkShow()
            .copyWith(fps: 30000 / 1001)
            .fps,
        29.97,
      );
    });
  });

  group('SpeakerEnergyAutoSwitchPlanner rotation', () {
    test('two- and three-angle energy rotations flatten a contiguous plan', () {
      final two = mustPlan(
        [
          angle('cam_a', [(0, 0.85), (4000, 0.08)], isMaster: true),
          angle('cam_b', [(0, 0.08), (4000, 0.90)]),
        ],
        sourceDurationMs: 8000,
      );
      expect(two.cuts.map((c) => c.atMs).toList(), [4000]);
      expect(two.cuts.single.fromAngleId, 'cam_a');
      expect(two.cuts.single.toAngleId, 'cam_b');
      expect(two.cuts.single.reason, MulticamAutoSwitchReasons.energyLead);
      expect(two.shots.map((s) => s.angleId).toList(), ['cam_a', 'cam_b']);
      expect(two.shots.map((s) => (s.startMs, s.endMs)).toList(), [
        (0, 4000),
        (4000, 8000),
      ]);
      expectContiguousCoverage(two.shots, 8000);
      expect(two.audioTrack.lockedMaster, isFalse);
      expect(two.audioTrack.segments.map((s) => s.angleId).toList(), [
        'cam_a',
        'cam_b',
      ]);

      final three = mustPlan(rotatingTrio(), sourceDurationMs: 8000);
      expect(three.cuts.map((c) => (c.atMs, c.toAngleId)).toList(), [
        (3000, 'cam_b'),
        (6000, 'cam_c'),
      ]);
      expect(three.shots.map((s) => (s.startMs, s.endMs, s.angleId)).toList(), [
        (0, 3000, 'cam_a'),
        (3000, 6000, 'cam_b'),
        (6000, 8000, 'cam_c'),
      ]);
      expectContiguousCoverage(three.shots, 8000);
      expect(three.shots.every((s) => s.durationMs >= 1500), isTrue);
    });

    test('holds the current angle when energy is close or below the floor', () {
      final close = mustPlan(
        [
          angle('cam_a', [(0, 0.50), (3000, 0.50)], isMaster: true),
          angle('cam_b', [(0, 0.20), (3000, 0.58)]),
        ],
        config: SpeakerEnergyAutoSwitchConfig.talkShow(),
      );
      expect(close.cuts, isEmpty);
      expect(close.shots.single.angleId, 'cam_a');
      expect(
        close.suppressedCandidates.map((s) => s.reason).toSet(),
        contains(MulticamAutoSwitchReasons.energyTooClose),
      );
      expect(
        close.suppressedCandidates.first.candidateAngleId,
        'cam_b',
      );

      final quiet = mustPlan(
        [
          angle('cam_a', [(0, 0.10)], isMaster: true),
          angle('cam_b', [(0, 0.05), (2000, 0.12)]),
        ],
      );
      expect(quiet.cuts, isEmpty);
      expect(quiet.shots.single.angleId, 'cam_a');
      expect(
        quiet.suppressedCandidates.map((s) => s.reason).toSet(),
        contains(MulticamAutoSwitchReasons.lowConfidence),
      );
    });

    test('minimum shot hold swallows a short competing spike', () {
      final plan = mustPlan(
        [
          angle('cam_a', [(0, 0.80)], isMaster: true),
          angle('cam_b', [
            (0, 0.08),
            (400, 0.95),
            (700, 0.08),
          ]),
        ],
        config: SpeakerEnergyAutoSwitchConfig.talkShow(),
        sourceDurationMs: 8000,
      );
      expect(plan.cuts, isEmpty);
      expect(plan.shots, hasLength(1));
      expect(plan.shots.single.angleId, 'cam_a');
      expect(plan.shots.single.durationMs, 8000);
      expect(
        plan.suppressedCandidates.map((s) => s.reason).toSet(),
        contains(MulticamAutoSwitchReasons.minShotHold),
      );
      expect(
        plan.shots.every(
          (s) => s.durationMs >=
              SpeakerEnergyAutoSwitchConfig.talkShow().minShotDurationMs,
        ),
        isTrue,
      );
    });

    test('sync offsets are applied to the public timeline', () {
      // cam_b's envelope is in source time; a +500 ms offset must move
      // the public cut from 3000 to 3500.
      final shifted = mustPlan(
        [
          angle('cam_a', [(0, 0.85), (3500, 0.08)], isMaster: true),
          angle(
            'cam_b',
            [(0, 0.08), (3000, 0.90)],
            syncOffsetMs: 500,
          ),
        ],
        sourceDurationMs: 8000,
      );
      expect(shifted.cuts, hasLength(1));
      expect(shifted.cuts.single.atMs, 3500);
      expect(shifted.cuts.single.toAngleId, 'cam_b');
      expect(shifted.shots.last.sourceInMs, 3000);
      expect(shifted.shots.last.sourceOutMs, 7500);
      expect(shifted.shots.last.startMs, 3500);
      expect(shifted.shots.last.endMs, 8000);

      final unshifted = mustPlan(
        [
          angle('cam_a', [(0, 0.85), (3000, 0.08)], isMaster: true),
          angle('cam_b', [(0, 0.08), (3000, 0.90)]),
        ],
        sourceDurationMs: 8000,
      );
      expect(unshifted.cuts.single.atMs, 3000);
    });

    test('interview_locked_master cuts picture but locks audio to master', () {
      final plan = mustPlan(
        rotatingTrio(),
        config: SpeakerEnergyAutoSwitchConfig.interviewLockedMaster(),
        sourceDurationMs: 8000,
      );
      expect(plan.config.lockMasterAudio, isTrue);
      expect(plan.cuts.map((c) => c.toAngleId).toList(), ['cam_b', 'cam_c']);
      expect(plan.shots.map((s) => s.angleId).toList(), [
        'cam_a',
        'cam_b',
        'cam_c',
      ]);
      expect(plan.audioTrack.lockedMaster, isTrue);
      expect(plan.audioTrack.masterAngleId, 'cam_a');
      expect(plan.audioTrack.segments, hasLength(1));
      expect(plan.audioTrack.segments.single.angleId, 'cam_a');
      expect(plan.audioTrack.segments.single.startMs, 0);
      expect(plan.audioTrack.segments.single.endMs, 8000);
      expect(plan.audioTrack.segments.single.sourceInMs, 0);
      expect(plan.audioTrack.segments.single.sourceOutMs, 8000);
      expect(plan.ffmpegCompose.filterComplex, contains('atrim='));
      expect(
        plan.ffmpegCompose.filterComplex.contains('concat=n=3:v=0:a=1'),
        isFalse,
      );
    });
  });

  group('illegal input and FFmpeg / JSON plans', () {
    test('illegal inputs return stable error codes', () {
      expect(
        planOf(const [], sourceDurationMs: 8000).errorCode,
        MulticamAutoSwitchCodes.invalidAngles,
      );
      expect(
        planOf(
          [
            angle('cam_a', [(0, 0.5)]),
            angle('cam_a', [(0, 0.4)]),
          ],
        ).errorCode,
        MulticamAutoSwitchCodes.invalidAngles,
      );
      expect(
        planOf(
          [
            angle('cam_a', [(0, 0.5)], isMaster: true),
            angle('cam_b', [(0, 0.4)], isMaster: true),
          ],
        ).errorCode,
        MulticamAutoSwitchCodes.invalidAngles,
      );
      expect(
        planOf(
          [angle('cam_a', const [])],
        ).errorCode,
        MulticamAutoSwitchCodes.invalidEnvelope,
      );
      expect(
        planOf(
          [
            angle('cam_a', [(0, 0.5), (1000, 0.4), (1000, 0.7)]),
          ],
        ).errorCode,
        MulticamAutoSwitchCodes.invalidEnvelope,
      );
      expect(
        planOf(
          rotatingTrio(),
          sourceDurationMs: 0,
        ).errorCode,
        MulticamAutoSwitchCodes.invalidDuration,
      );
      expect(
        planOf(
          rotatingTrio(),
          sourceDurationMs: -8,
        ).errorCode,
        MulticamAutoSwitchCodes.invalidDuration,
      );
      expect(
        planOf(
          rotatingTrio(),
          config: SpeakerEnergyAutoSwitchConfig.talkShow().copyWith(
            openingAngleId: 'missing',
          ),
        ).errorCode,
        MulticamAutoSwitchCodes.invalidAngles,
      );
      expect(
        planOf(
          [
            angle('cam_a', [(0, 0.8)]),
            angle('cam_b', [(0, 0.1), (3000, 0.9)]),
          ],
          config: SpeakerEnergyAutoSwitchConfig.interviewLockedMaster(),
        ).errorCode,
        MulticamAutoSwitchCodes.invalidAngles,
      );
    });

    test('FFmpeg compose uses trim/concat and placeholders', () {
      final plan = mustPlan(rotatingTrio(), sourceDurationMs: 8000);
      final graph = plan.ffmpegCompose.filterComplex;
      expect(graph, contains('trim=start='));
      expect(graph, contains('atrim=start='));
      expect(graph, contains('concat=n=3:v=1:a=0[vout]'));
      expect(graph, contains('concat=n=3:v=0:a=1[aout]'));
      expect(graph, contains('[0:v]trim=start=0.000:end=3.000'));
      expect(graph, contains('[1:v]trim=start=3.000:end=6.000'));
      expect(graph, contains('[2:v]trim=start=6.000:end=8.000'));

      final args = plan.ffmpegCompose.args;
      expect(args, contains('-filter_complex'));
      expect(args, contains('-i'));
      expect(args, contains('ANGLE_cam_a'));
      expect(args, contains('ANGLE_cam_b'));
      expect(args, contains('ANGLE_cam_c'));
      expect(args.last, AutoSwitchFfmpegCompose.outputPlaceholder);
      // Input order is lexicographic cam_a, cam_b, cam_c.
      final iFlags = [
        for (var i = 0; i < args.length - 1; i++)
          if (args[i] == '-i') args[i + 1],
      ];
      expect(iFlags, ['ANGLE_cam_a', 'ANGLE_cam_b', 'ANGLE_cam_c']);
    });

    test('every model canonical JSON round-trips byte-for-byte', () {
      final plan = mustPlan(
        rotatingTrio(),
        config: SpeakerEnergyAutoSwitchConfig.interviewLockedMaster(),
        sourceDurationMs: 8000,
      );
      final sample = plan.shots; // touch
      expect(sample, isNotEmpty);

      final envelope = EnergyEnvelopeSample(timestampMs: 1500, energy: 0.25);
      expectCanonicalRoundTrip(
        envelope,
        envelope.toCanonicalJson(),
        EnergyEnvelopeSample.jsonKeys,
        EnergyEnvelopeSample.fromJson,
        (value) => value.toCanonicalJson(),
      );
      // `rms` is accepted as an alias for `energy`.
      final fromRms = EnergyEnvelopeSample.fromJson({
        'timestampMs': 40,
        'rms': 0.5,
      });
      expect(fromRms.energy, 0.5);
      expect(fromRms.toJson().containsKey('energy'), isTrue);

      expectCanonicalRoundTrip(
        rotatingTrio().first,
        rotatingTrio().first.toCanonicalJson(),
        SpeakerEnergyAngleInput.jsonKeys,
        SpeakerEnergyAngleInput.fromJson,
        (value) => value.toCanonicalJson(),
      );
      expectCanonicalRoundTrip(
        plan.cuts.first,
        plan.cuts.first.toCanonicalJson(),
        EnergyDrivenCutPoint.jsonKeys,
        EnergyDrivenCutPoint.fromJson,
        (value) => value.toCanonicalJson(),
      );
      expectCanonicalRoundTrip(
        plan.shots.first,
        plan.shots.first.toCanonicalJson(),
        AutoSwitchShotSegment.jsonKeys,
        AutoSwitchShotSegment.fromJson,
        (value) => value.toCanonicalJson(),
      );
      expectCanonicalRoundTrip(
        plan.audioTrack,
        plan.audioTrack.toCanonicalJson(),
        AutoSwitchAudioTrack.jsonKeys,
        AutoSwitchAudioTrack.fromJson,
        (value) => value.toCanonicalJson(),
      );
      if (plan.suppressedCandidates.isEmpty) {
        // Build a hold so the suppressed-candidate model is also
        // exercised through the same helper.
        final held = mustPlan(
          [
            angle('cam_a', [(0, 0.50)], isMaster: true),
            angle('cam_b', [(0, 0.20), (3000, 0.58)]),
          ],
        );
        expect(held.suppressedCandidates, isNotEmpty);
        expectCanonicalRoundTrip(
          held.suppressedCandidates.first,
          held.suppressedCandidates.first.toCanonicalJson(),
          SuppressedSwitchCandidate.jsonKeys,
          SuppressedSwitchCandidate.fromJson,
          (value) => value.toCanonicalJson(),
        );
      } else {
        expectCanonicalRoundTrip(
          plan.suppressedCandidates.first,
          plan.suppressedCandidates.first.toCanonicalJson(),
          SuppressedSwitchCandidate.jsonKeys,
          SuppressedSwitchCandidate.fromJson,
          (value) => value.toCanonicalJson(),
        );
      }
      expectCanonicalRoundTrip(
        plan.ffmpegCompose,
        plan.ffmpegCompose.toCanonicalJson(),
        AutoSwitchFfmpegCompose.jsonKeys,
        AutoSwitchFfmpegCompose.fromJson,
        (value) => value.toCanonicalJson(),
      );
      expectCanonicalRoundTrip(
        plan,
        plan.toCanonicalJson(),
        SpeakerEnergyAutoSwitchPlan.jsonKeys,
        SpeakerEnergyAutoSwitchPlan.fromJson,
        (value) => value.toCanonicalJson(),
      );
      final outcome = SpeakerEnergyAutoSwitchOutcome.ok(plan);
      expectCanonicalRoundTrip(
        outcome,
        outcome.toCanonicalJson(),
        SpeakerEnergyAutoSwitchOutcome.jsonKeys,
        SpeakerEnergyAutoSwitchOutcome.fromJson,
        (value) => value.toCanonicalJson(),
      );
      final err = SpeakerEnergyAutoSwitchOutcome.error(
        MulticamAutoSwitchCodes.invalidAngles,
        'at least one angle is required',
      );
      expectCanonicalRoundTrip(
        err,
        err.toCanonicalJson(),
        SpeakerEnergyAutoSwitchOutcome.jsonKeys,
        SpeakerEnergyAutoSwitchOutcome.fromJson,
        (value) => value.toCanonicalJson(),
      );
    });

    test('opening angle falls back to master, then lexicographic id', () {
      final masterFirst = mustPlan(
        [
          angle('cam_z', [(0, 0.2), (3000, 0.85)]),
          angle('cam_a', [(0, 0.85), (3000, 0.2)], isMaster: true),
        ],
        sourceDurationMs: 6000,
      );
      expect(masterFirst.shots.first.angleId, 'cam_a');

      final lex = mustPlan(
        [
          angle('cam_z', [(0, 0.85), (3000, 0.2)]),
          angle('cam_m', [(0, 0.2), (3000, 0.85)]),
        ],
        sourceDurationMs: 6000,
      );
      expect(lex.shots.first.angleId, 'cam_m');

      final forced = mustPlan(
        [
          angle('cam_a', [(0, 0.2), (3000, 0.85)], isMaster: true),
          angle('cam_b', [(0, 0.85), (3000, 0.2)]),
        ],
        config: SpeakerEnergyAutoSwitchConfig.talkShow().copyWith(
          openingAngleId: 'cam_b',
        ),
        sourceDurationMs: 6000,
      );
      expect(forced.shots.first.angleId, 'cam_b');
    });
  });
}
