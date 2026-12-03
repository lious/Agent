import 'dart:convert';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_nle_ops/studio_nle_ops.dart';
import 'package:test/test.dart';

MulticamAngleSource angle({
  required String id,
  required int durationMs,
  double fps = 30,
  String? label,
  String? mediaRef,
  int? startTimecodeMs,
  String? startTimecode,
  int? audioPeakOffsetMs,
  int? clapMarkerMs,
  double? driftPpm,
  int? measuredDriftMs,
}) => MulticamAngleSource(
  angleId: id,
  label: label ?? id,
  mediaRef: mediaRef ?? 'media-$id',
  durationMs: durationMs,
  fps: fps,
  startTimecodeMs: startTimecodeMs,
  startTimecode: startTimecode,
  audioPeakOffsetMs: audioPeakOffsetMs,
  clapMarkerMs: clapMarkerMs,
  driftPpm: driftPpm,
  measuredDriftMs: measuredDriftMs,
);

MulticamSyncPlan planTimecode() => const MulticamSyncPlanner().plan(
  angles: [
    angle(id: 'A', durationMs: 10000, startTimecodeMs: 3600000),
    angle(id: 'B', durationMs: 9000, startTimecodeMs: 3600500),
    angle(id: 'C', durationMs: 8000, startTimecodeMs: 3599800),
  ],
  config: MulticamSyncConfig(mode: MulticamSyncMode.timecode),
);

Map<String, dynamic> roundTrip(Map<String, dynamic> json) =>
    jsonDecode(jsonEncode(json)) as Map<String, dynamic>;

void expectException(String code, void Function() body, {String? path}) {
  expect(
    body,
    throwsA(
      isA<StudioException>()
          .having((e) => e.code, 'code', code)
          .having((e) => path == null || e.path.contains(path), 'path', isTrue),
    ),
  );
}

void expectContiguous(
  List<MulticamTimelineEditOp> segments, {
  required int startMs,
  required int endMs,
}) {
  expect(segments, isNotEmpty);
  expect(segments.first.timelineStartMs, startMs);
  expect(segments.last.timelineEndMs, endMs);
  for (var i = 0; i < segments.length; i++) {
    final segment = segments[i];
    expect(segment.durationMs, segment.timelineEndMs - segment.timelineStartMs);
    expect(segment.sourceOutMs - segment.sourceInMs, segment.durationMs);
    expect(segment.timelineEndMs, greaterThan(segment.timelineStartMs));
    if (i > 0) {
      expect(segment.timelineStartMs, segments[i - 1].timelineEndMs);
    }
  }
}

void main() {
  group('parseTimecodeToMs', () {
    test('converts SMPTE non-drop frames at 30 fps', () {
      expect(parseTimecodeToMs('01:00:00:00', 30), 3600000);
      expect(parseTimecodeToMs('01:00:00:15', 30), 3600500);
      expect(parseTimecodeToMs('00:00:01:00', 25), 1000);
    });

    test('accepts millisecond and whole-second forms', () {
      expect(parseTimecodeToMs('01:00:00.500', 30), 3600500);
      expect(parseTimecodeToMs('01:00:00,200', 30), 3600200);
      expect(parseTimecodeToMs('01:00:02', 30), 3602000);
    });

    test('rejects empty, invalid, or out-of-range frame numbers', () {
      expectException(multicamSyncInvalid, () => parseTimecodeToMs('', 30));
      expectException(
        multicamSyncInvalid,
        () => parseTimecodeToMs('not-a-timecode', 30),
      );
      expectException(
        multicamSyncInvalid,
        () => parseTimecodeToMs('01:00:00:30', 30),
      );
    });
  });

  group('MulticamAngleSource', () {
    test('accepts legal values and round-trips through JSON', () {
      final startMs = parseTimecodeToMs('01:00:00:00', 29.97);
      final source = angle(
        id: 'cam-1',
        durationMs: 5000,
        fps: 29.97,
        startTimecode: '01:00:00:00',
        startTimecodeMs: startMs,
        audioPeakOffsetMs: -40,
        clapMarkerMs: 120,
        driftPpm: 12.5,
        measuredDriftMs: 3,
      );
      final copy = MulticamAngleSource.fromJson(roundTrip(source.toJson()));
      expect(copy, source);
      expect(copy.toJson(), source.toJson());
    });

    test('accepts snake_case aliases', () {
      final parsed = MulticamAngleSource.fromJson({
        'angle_id': 'x',
        'media_ref': 'tape',
        'duration_ms': 2000,
        'fps': 24,
        'start_timecode_ms': 1000,
        'audio_peak_offset_ms': -15,
        'clap_marker_ms': 80,
        'drift_ppm': 1.0,
        'measured_drift_ms': 2,
      });
      expect(parsed.angleId, 'x');
      expect(parsed.mediaRef, 'tape');
      expect(parsed.audioPeakOffsetMs, -15);
      expect(parsed.measuredDriftMs, 2);
    });

    test(
      'rejects empty ids, non-positive duration/fps, and conflicting TC',
      () {
        expect(
          () => angle(id: '', durationMs: 1000, startTimecodeMs: 0),
          throwsArgumentError,
        );
        expect(
          () => angle(id: 'A', durationMs: 0, startTimecodeMs: 0),
          throwsArgumentError,
        );
        expect(
          () => MulticamAngleSource(
            angleId: 'A',
            mediaRef: 'm',
            durationMs: 1000,
            fps: double.nan,
          ),
          throwsArgumentError,
        );
        expectException(
          multicamSyncInvalid,
          () => angle(
            id: 'A',
            durationMs: 1000,
            startTimecode: '01:00:00:00',
            startTimecodeMs: 0,
          ),
        );
      },
    );
  });

  group('MulticamSyncPlanner', () {
    test('aligns 3 angles by timecode and clamps a negative offset', () {
      final plan = planTimecode();
      expect(plan.mode, MulticamSyncMode.timecode);
      expect(plan.referenceAngleId, 'A');
      expect(plan.negativeOffsetClamped, isTrue);
      expect(plan.clampedOffsetMs, 200);
      expect(plan.timelineStartMs, 0);
      expect(plan.timelineEndMs, 10200);

      final byId = {for (final a in plan.angles) a.angleId: a};
      expect(byId['A']!.rawOffsetMs, 0);
      expect(byId['B']!.rawOffsetMs, 500);
      expect(byId['C']!.rawOffsetMs, -200);
      expect(byId['A']!.timelineOffsetMs, 200);
      expect(byId['B']!.timelineOffsetMs, 700);
      expect(byId['C']!.timelineOffsetMs, 0);
      expect(byId['B']!.timelineOffsetMs - byId['A']!.timelineOffsetMs, 500);
      expect(byId['A']!.timelineOffsetMs - byId['C']!.timelineOffsetMs, 200);
      expect(byId['C']!.negativeOffsetClamped, isTrue);
      expect(byId['C']!.clampedOffsetMs, 200);
      expect(byId['A']!.sourceTrimStartMs, 0);
      expect(byId['A']!.timelineEndMs, 10200);
      expect(byId['B']!.timelineEndMs, 9700);
      expect(byId['C']!.timelineEndMs, 8000);

      expect(plan.quality.commonOverlapStartMs, 700);
      expect(plan.quality.commonOverlapEndMs, 8000);
      expect(plan.quality.commonOverlapDurationMs, 7300);
      expect(plan.quality.driftWithinTolerance, isTrue);
      expect(plan.quality.maxObservedDriftMs, 0);
      expect(plan.quality.grade, MulticamSyncQualityGrade.excellent);
    });

    test('aligns 3 angles by SMPTE timecode strings equivalently', () {
      final plan = const MulticamSyncPlanner().plan(
        angles: [
          angle(id: 'A', durationMs: 10000, startTimecode: '01:00:00:00'),
          angle(id: 'B', durationMs: 9000, startTimecode: '01:00:00:15'),
          angle(id: 'C', durationMs: 8000, startTimecodeMs: 3599800),
        ],
        config: MulticamSyncConfig(mode: MulticamSyncMode.timecode),
      );
      final expected = planTimecode();
      expect(
        [
          for (final a in plan.angles)
            (a.angleId, a.rawOffsetMs, a.timelineOffsetMs, a.timelineEndMs),
        ],
        [
          for (final a in expected.angles)
            (a.angleId, a.rawOffsetMs, a.timelineOffsetMs, a.timelineEndMs),
        ],
      );
      expect(plan.clampedOffsetMs, expected.clampedOffsetMs);
      expect(
        plan.quality.commonOverlapStartMs,
        expected.quality.commonOverlapStartMs,
      );
      expect(
        plan.quality.commonOverlapEndMs,
        expected.quality.commonOverlapEndMs,
      );
      expect(
        plan.quality.commonOverlapDurationMs,
        expected.quality.commonOverlapDurationMs,
      );
    });

    test('aligns 4 angles by signed audio-peak offsets', () {
      final plan = const MulticamSyncPlanner().plan(
        angles: [
          angle(id: 'A', durationMs: 5000, audioPeakOffsetMs: 0),
          angle(id: 'B', durationMs: 5000, audioPeakOffsetMs: 120),
          angle(id: 'C', durationMs: 5000, audioPeakOffsetMs: -80),
          angle(id: 'D', durationMs: 5000, audioPeakOffsetMs: 40),
        ],
        config: MulticamSyncConfig(mode: MulticamSyncMode.audioPeakOffset),
      );
      expect(plan.referenceAngleId, 'A');
      expect(plan.clampedOffsetMs, 80);
      final byId = {for (final a in plan.angles) a.angleId: a};
      expect(byId['A']!.timelineOffsetMs, 80);
      expect(byId['B']!.timelineOffsetMs, 200);
      expect(byId['C']!.timelineOffsetMs, 0);
      expect(byId['D']!.timelineOffsetMs, 120);
      expect(byId['B']!.timelineOffsetMs - byId['C']!.timelineOffsetMs, 200);
      expect(plan.quality.commonOverlapStartMs, 200);
      expect(plan.quality.commonOverlapEndMs, 5000);
      expect(plan.quality.commonOverlapDurationMs, 4800);
      expect(plan.quality.grade, MulticamSyncQualityGrade.excellent);
    });

    test('aligns 3 angles by clap markers and a named reference', () {
      final plan = const MulticamSyncPlanner().plan(
        angles: [
          angle(id: 'A', durationMs: 8000, clapMarkerMs: 1000),
          angle(id: 'B', durationMs: 7000, clapMarkerMs: 400),
          angle(id: 'C', durationMs: 9000, clapMarkerMs: 1500),
        ],
        config: MulticamSyncConfig(
          mode: MulticamSyncMode.clapMarker,
          referenceAngleId: 'A',
        ),
      );
      final byId = {for (final a in plan.angles) a.angleId: a};
      expect(byId['A']!.rawOffsetMs, 0);
      expect(byId['B']!.rawOffsetMs, 600);
      expect(byId['C']!.rawOffsetMs, -500);
      expect(byId['A']!.timelineOffsetMs, 500);
      expect(byId['B']!.timelineOffsetMs, 1100);
      expect(byId['C']!.timelineOffsetMs, 0);
      expect(plan.quality.commonOverlapStartMs, 1100);
      expect(plan.quality.commonOverlapEndMs, 8100);
      expect(plan.quality.commonOverlapDurationMs, 7000);
    });

    test('keeps negative raw offsets when clamping is disabled', () {
      final plan = const MulticamSyncPlanner().plan(
        angles: [
          angle(id: 'A', durationMs: 10000, startTimecodeMs: 3600000),
          angle(id: 'C', durationMs: 8000, startTimecodeMs: 3599800),
        ],
        config: MulticamSyncConfig(
          mode: MulticamSyncMode.timecode,
          clampNegativeOffsets: false,
        ),
      );
      expect(plan.negativeOffsetClamped, isFalse);
      expect(plan.clampedOffsetMs, 0);
      expect(plan.timelineStartMs, -200);
      final byId = {for (final a in plan.angles) a.angleId: a};
      expect(byId['A']!.timelineOffsetMs, 0);
      expect(byId['C']!.timelineOffsetMs, -200);
    });

    test('reports failed quality when measured drift exceeds the budget', () {
      final plan = const MulticamSyncPlanner().plan(
        angles: [
          angle(
            id: 'A',
            durationMs: 10000,
            startTimecodeMs: 0,
            measuredDriftMs: 5,
          ),
          angle(
            id: 'B',
            durationMs: 10000,
            startTimecodeMs: 0,
            measuredDriftMs: 25,
          ),
        ],
        config: MulticamSyncConfig(
          mode: MulticamSyncMode.timecode,
          maxAllowedDriftMs: 20,
        ),
      );
      expect(plan.quality.maxObservedDriftMs, 25);
      expect(plan.quality.driftWithinTolerance, isFalse);
      expect(plan.quality.grade, MulticamSyncQualityGrade.failed);
      expect(plan.quality.warnings, contains('driftExceedsTolerance'));
      expect(plan.alignment('B').status, MulticamAngleSyncStatus.failed);
      expect(plan.alignment('B').warnings, contains('driftExceedsTolerance'));
    });

    test('derives drift from ppm and reports a warning near the budget', () {
      final plan = const MulticamSyncPlanner().plan(
        angles: [
          angle(id: 'A', durationMs: 10000, startTimecodeMs: 0),
          angle(id: 'B', durationMs: 10000, startTimecodeMs: 0, driftPpm: 8000),
        ],
        config: MulticamSyncConfig(
          mode: MulticamSyncMode.timecode,
          maxAllowedDriftMs: 100,
        ),
      );
      expect(plan.alignment('B').observedDriftMs, 80);
      expect(plan.quality.maxObservedDriftMs, 80);
      expect(plan.quality.driftWithinTolerance, isTrue);
      expect(plan.quality.grade, MulticamSyncQualityGrade.warning);
      expect(plan.alignment('B').status, MulticamAngleSyncStatus.warning);
    });

    test('prefers measuredDriftMs over driftPpm', () {
      final plan = const MulticamSyncPlanner().plan(
        angles: [
          angle(id: 'A', durationMs: 10000, startTimecodeMs: 0),
          angle(
            id: 'B',
            durationMs: 10000,
            startTimecodeMs: 0,
            driftPpm: 8000,
            measuredDriftMs: 4,
          ),
        ],
        config: MulticamSyncConfig(mode: MulticamSyncMode.timecode),
      );
      expect(plan.alignment('B').observedDriftMs, 4);
      expect(plan.quality.maxObservedDriftMs, 4);
    });

    test('fails when cameras do not share a common overlap', () {
      final plan = const MulticamSyncPlanner().plan(
        angles: [
          angle(id: 'A', durationMs: 1000, startTimecodeMs: 0),
          angle(id: 'B', durationMs: 1000, startTimecodeMs: 5000),
        ],
        config: MulticamSyncConfig(mode: MulticamSyncMode.timecode),
      );
      expect(plan.quality.commonOverlapDurationMs, 0);
      expect(plan.quality.grade, MulticamSyncQualityGrade.failed);
      expect(plan.quality.warnings, contains('noCommonOverlap'));
    });

    test(
      'throws MULTICAM_SYNC_INVALID for empty, duplicate, or missing data',
      () {
        const planner = MulticamSyncPlanner();
        expectException(
          multicamSyncInvalid,
          () => planner.plan(
            angles: const [],
            config: MulticamSyncConfig(mode: MulticamSyncMode.timecode),
          ),
          path: 'angles',
        );
        expectException(
          multicamSyncInvalid,
          () => planner.plan(
            angles: [
              angle(id: 'A', durationMs: 1000, startTimecodeMs: 0),
              angle(id: 'A', durationMs: 2000, startTimecodeMs: 10),
            ],
            config: MulticamSyncConfig(mode: MulticamSyncMode.timecode),
          ),
          path: 'angles.A',
        );
        expectException(
          multicamSyncInvalid,
          () => planner.plan(
            angles: [angle(id: 'A', durationMs: 1000, clapMarkerMs: 10)],
            config: MulticamSyncConfig(mode: MulticamSyncMode.timecode),
          ),
          path: 'startTimecodeMs',
        );
        expectException(
          multicamSyncInvalid,
          () => planner.plan(
            angles: [angle(id: 'A', durationMs: 1000, startTimecodeMs: 0)],
            config: MulticamSyncConfig(mode: MulticamSyncMode.audioPeakOffset),
          ),
          path: 'audioPeakOffsetMs',
        );
        expectException(
          multicamSyncInvalid,
          () => planner.plan(
            angles: [angle(id: 'A', durationMs: 1000, startTimecodeMs: 0)],
            config: MulticamSyncConfig(mode: MulticamSyncMode.clapMarker),
          ),
          path: 'clapMarkerMs',
        );
        expectException(
          multicamSyncInvalid,
          () => planner.plan(
            angles: [angle(id: 'A', durationMs: 1000, startTimecodeMs: 0)],
            config: MulticamSyncConfig(
              mode: MulticamSyncMode.timecode,
              referenceAngleId: 'missing',
            ),
          ),
          path: 'referenceAngleId',
        );
        expectException(
          multicamSyncInvalid,
          () => planner.plan(
            angles: [angle(id: 'A', durationMs: 1000, clapMarkerMs: 1500)],
            config: MulticamSyncConfig(mode: MulticamSyncMode.clapMarker),
          ),
          path: 'clapMarkerMs',
        );
      },
    );

    test('round-trips a finished plan through normalized JSON', () {
      final plan = planTimecode();
      final copy = MulticamSyncPlan.fromJson(roundTrip(plan.toJson()));
      expect(copy, plan);
      expect(copy.toJson(), plan.toJson());
      expect(copy.quality, plan.quality);
      expect(copy.angles, plan.angles);
    });
  });

  group('MulticamAngleSwitcher', () {
    late MulticamSyncPlan plan;
    late MulticamAngleSwitcher switcher;

    setUp(() {
      plan = planTimecode();
      switcher = const MulticamAngleSwitcher();
    });

    test(
      'follows video with audio and flattens exact source in/out points',
      () {
        final session = switcher.create(
          syncPlan: plan,
          initialAngleId: 'C',
          audioMode: MulticamAudioMode.audioFollowVideo,
          editStartMs: 700,
          editEndMs: 8000,
          switchPoints: [
            MulticamSwitchPoint(atMs: 2000, angleId: 'A'),
            MulticamSwitchPoint(atMs: 4000, angleId: 'B', note: 'wide'),
          ],
        );

        expect(session.switchPoints.map((p) => p.atMs), [700, 2000, 4000]);
        expect(session.switchPoints.map((p) => p.angleId), ['C', 'A', 'B']);

        final flat = session.flattenToTimeline();
        expect(flat.audioMode, MulticamAudioMode.audioFollowVideo);
        expectContiguous(flat.videoSegments, startMs: 700, endMs: 8000);
        expectContiguous(flat.audioSegments, startMs: 700, endMs: 8000);
        expect(flat.audioSegments.length, flat.videoSegments.length);

        // C starts at 0, so timeline 700 maps to source 700.
        expect(flat.videoSegments[0].angleId, 'C');
        expect(flat.videoSegments[0].mediaRef, 'media-C');
        expect(flat.videoSegments[0].timelineStartMs, 700);
        expect(flat.videoSegments[0].timelineEndMs, 2000);
        expect(flat.videoSegments[0].sourceInMs, 700);
        expect(flat.videoSegments[0].sourceOutMs, 2000);

        // A starts at 200, so timeline 2000 maps to source 1800.
        expect(flat.videoSegments[1].angleId, 'A');
        expect(flat.videoSegments[1].timelineStartMs, 2000);
        expect(flat.videoSegments[1].timelineEndMs, 4000);
        expect(flat.videoSegments[1].sourceInMs, 1800);
        expect(flat.videoSegments[1].sourceOutMs, 3800);

        // B starts at 700, so timeline 4000 maps to source 3300, 8000 → 7300.
        expect(flat.videoSegments[2].angleId, 'B');
        expect(flat.videoSegments[2].timelineStartMs, 4000);
        expect(flat.videoSegments[2].timelineEndMs, 8000);
        expect(flat.videoSegments[2].sourceInMs, 3300);
        expect(flat.videoSegments[2].sourceOutMs, 7300);
        expect(flat.videoSegments[2].note, 'wide');

        for (var i = 0; i < flat.videoSegments.length; i++) {
          expect(flat.audioSegments[i].angleId, flat.videoSegments[i].angleId);
          expect(
            flat.audioSegments[i].sourceInMs,
            flat.videoSegments[i].sourceInMs,
          );
          expect(
            flat.audioSegments[i].sourceOutMs,
            flat.videoSegments[i].sourceOutMs,
          );
          expect(
            flat.audioSegments[i].timelineStartMs,
            flat.videoSegments[i].timelineStartMs,
          );
          expect(flat.audioSegments[i].kind, MulticamTimelineEditKind.audio);
        }
      },
    );

    test('locks a master audio angle into one continuous audio segment', () {
      final session = switcher.create(
        syncPlan: plan,
        initialAngleId: 'A',
        audioMode: MulticamAudioMode.lockedMasterAudio,
        masterAudioAngleId: 'C',
        editStartMs: 700,
        editEndMs: 8000,
        switchPoints: [
          MulticamSwitchPoint(atMs: 2000, angleId: 'B'),
          MulticamSwitchPoint(atMs: 5000, angleId: 'A'),
        ],
      );
      final flat = session.flattenToTimeline();
      expect(flat.videoSegments.map((s) => s.angleId), ['A', 'B', 'A']);
      expectContiguous(flat.videoSegments, startMs: 700, endMs: 8000);
      expect(flat.audioSegments, hasLength(1));
      expect(flat.audioSegments.single.angleId, 'C');
      expect(flat.audioSegments.single.timelineStartMs, 700);
      expect(flat.audioSegments.single.timelineEndMs, 8000);
      expect(flat.audioSegments.single.sourceInMs, 700);
      expect(flat.audioSegments.single.sourceOutMs, 8000);
      expect(flat.masterAudioAngleId, 'C');
    });

    test('clips locked master audio to the master angle valid range', () {
      final session = switcher.create(
        syncPlan: plan,
        initialAngleId: 'A',
        audioMode: MulticamAudioMode.lockedMasterAudio,
        masterAudioAngleId: 'C',
        editStartMs: 200,
        editEndMs: 9000,
        switchPoints: [MulticamSwitchPoint(atMs: 4000, angleId: 'B')],
      );
      final flat = session.flattenToTimeline();
      // Video covers the requested range using A then B.
      expectContiguous(flat.videoSegments, startMs: 200, endMs: 9000);
      // C only exists on [0, 8000], so audio is one clipped continuous take.
      expect(flat.audioSegments, hasLength(1));
      expect(flat.audioSegments.single.timelineStartMs, 200);
      expect(flat.audioSegments.single.timelineEndMs, 8000);
      expect(flat.audioSegments.single.sourceInMs, 200);
      expect(flat.audioSegments.single.sourceOutMs, 8000);
    });

    test('drops redundant consecutive switches to the same angle', () {
      final session = switcher.create(
        syncPlan: plan,
        initialAngleId: 'A',
        editStartMs: 700,
        editEndMs: 8000,
        switchPoints: [
          MulticamSwitchPoint(atMs: 700, angleId: 'A'),
          MulticamSwitchPoint(atMs: 2000, angleId: 'A'),
          MulticamSwitchPoint(atMs: 4000, angleId: 'B'),
          MulticamSwitchPoint(atMs: 5000, angleId: 'B', note: 'ignored'),
        ],
      );
      expect(session.switchPoints.map((p) => p.angleId), ['A', 'B']);
      expect(session.switchPoints.map((p) => p.atMs), [700, 4000]);
    });

    test('addSwitch returns a new immutable session', () {
      final original = switcher.create(
        syncPlan: plan,
        initialAngleId: 'A',
        editStartMs: 700,
        editEndMs: 8000,
      );
      final originalPoints = List<MulticamSwitchPoint>.from(
        original.switchPoints,
      );
      final next = original.addSwitch(
        MulticamSwitchPoint(atMs: 3000, angleId: 'B'),
      );
      expect(original.switchPoints, originalPoints);
      expect(identical(original, next), isFalse);
      expect(original.switchPoints.map((p) => p.angleId), ['A']);
      expect(next.switchPoints.map((p) => p.angleId), ['A', 'B']);
      expect(next.switchPoints.last.atMs, 3000);
    });

    test('rejects unknown, out-of-range, and conflicting switch points', () {
      expectException(
        multicamSwitchInvalid,
        () => switcher.create(
          syncPlan: plan,
          initialAngleId: 'Z',
          editStartMs: 700,
          editEndMs: 8000,
        ),
        path: 'initialAngleId',
      );
      expectException(
        multicamSwitchInvalid,
        () => switcher.create(
          syncPlan: plan,
          initialAngleId: 'A',
          editStartMs: 700,
          editEndMs: 8000,
          switchPoints: [MulticamSwitchPoint(atMs: 2000, angleId: 'missing')],
        ),
      );
      expectException(
        multicamSwitchOutOfRange,
        () => switcher.create(
          syncPlan: plan,
          initialAngleId: 'A',
          editStartMs: 700,
          editEndMs: 8000,
          switchPoints: [MulticamSwitchPoint(atMs: 9000, angleId: 'A')],
        ),
      );
      expectException(
        multicamSwitchOutOfRange,
        () => switcher.create(
          syncPlan: plan,
          initialAngleId: 'B',
          editStartMs: 0,
          editEndMs: 8000,
        ),
        path: 'switchPoints',
      );
      expectException(
        multicamSwitchOutOfRange,
        () => switcher.create(
          syncPlan: plan,
          initialAngleId: 'C',
          editStartMs: 700,
          editEndMs: 9000,
        ),
      );
      expectException(
        multicamSwitchConflict,
        () => switcher.create(
          syncPlan: plan,
          initialAngleId: 'A',
          editStartMs: 700,
          editEndMs: 8000,
          switchPoints: [
            MulticamSwitchPoint(atMs: 2000, angleId: 'A'),
            MulticamSwitchPoint(atMs: 2000, angleId: 'B'),
          ],
        ),
      );
      expectException(
        multicamSwitchConflict,
        () => switcher.create(
          syncPlan: plan,
          initialAngleId: 'A',
          editStartMs: 700,
          editEndMs: 8000,
          minSwitchIntervalMs: 500,
          switchPoints: [
            MulticamSwitchPoint(atMs: 2000, angleId: 'B'),
            MulticamSwitchPoint(atMs: 2300, angleId: 'A'),
          ],
        ),
      );
    });

    test('rejects a missing or unknown locked master audio angle', () {
      expectException(
        multicamSwitchInvalid,
        () => switcher.create(
          syncPlan: plan,
          initialAngleId: 'A',
          audioMode: MulticamAudioMode.lockedMasterAudio,
          editStartMs: 700,
          editEndMs: 8000,
        ),
        path: 'masterAudioAngleId',
      );
      expectException(
        multicamSwitchInvalid,
        () => switcher.create(
          syncPlan: plan,
          initialAngleId: 'A',
          audioMode: MulticamAudioMode.lockedMasterAudio,
          masterAudioAngleId: 'missing',
          editStartMs: 700,
          editEndMs: 8000,
        ),
        path: 'masterAudioAngleId',
      );
    });

    test('round-trips session snapshots and flattened plans through JSON', () {
      final session = switcher.create(
        syncPlan: plan,
        initialAngleId: 'C',
        audioMode: MulticamAudioMode.lockedMasterAudio,
        masterAudioAngleId: 'A',
        editStartMs: 700,
        editEndMs: 8000,
        switchPoints: [MulticamSwitchPoint(atMs: 3000, angleId: 'B')],
      );
      final sessionCopy = MulticamSwitchSession.fromJson(
        roundTrip(session.toJson()),
      );
      expect(sessionCopy, session);
      expect(sessionCopy.toJson(), session.toJson());
      expect(sessionCopy.toSnapshot(), session.toSnapshot());
      expect(
        MulticamSwitchSnapshot.fromJson(
          roundTrip(session.toSnapshot().toJson()),
        ),
        session.toSnapshot(),
      );

      final flat = session.flattenToTimeline();
      final flatCopy = MulticamFlattenedEditPlan.fromJson(
        roundTrip(flat.toJson()),
      );
      expect(flatCopy, flat);
      expect(flatCopy.toJson(), flat.toJson());
    });
  });
}
