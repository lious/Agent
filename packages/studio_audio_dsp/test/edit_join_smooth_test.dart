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

void expectCanonicalRoundTrip<T>(
  T value,
  String Function(T value) encode,
  T Function(Map<String, Object?> json) decode,
  List<String> keys,
) {
  final first = encode(value);
  expectKeyOrder(first, keys);
  final restored = decode(decodeMap(first));
  expect(restored, value);
  expect(encode(restored), first);
}

void expectFilterArgs(String stage, String name, List<String> keys) {
  expect(stage.startsWith('$name='), isTrue, reason: stage);
  final args = stage.substring('$name='.length).split(':');
  expect(args, hasLength(keys.length), reason: stage);
  for (var i = 0; i < keys.length; i++) {
    expect(
      args[i].startsWith('${keys[i]}='),
      isTrue,
      reason: 'expected key ${keys[i]} at position $i in $stage',
    );
  }
}

bool hasWarning(EditJoinSmoothPlan plan, String code) {
  return plan.warnings.any((warning) => warning.code == code);
}

EditJoinSmoothInput twoWindows({
  double incoming = 1.0,
  double outgoing = 1.0,
  double? requestedCrossfadeSec,
  EditJoinSmoothFadeCurve? fadeCurve,
  List<double?>? measuredSeamPeaks,
  List<double?>? measuredSeamClicks,
  int sampleRateHz = 48000,
}) {
  return EditJoinSmoothInput.twoWindows(
    incomingDurationSec: incoming,
    outgoingDurationSec: outgoing,
    requestedCrossfadeSec: requestedCrossfadeSec,
    fadeCurve: fadeCurve,
    measuredSeamPeaks: measuredSeamPeaks,
    measuredSeamClicks: measuredSeamClicks,
    sampleRateHz: sampleRateHz,
  );
}

void main() {
  const planner = EditJoinSmoothPlanner();

  group('EditJoinSmoothPreset catalog', () {
    test('exposes four stable snake_case presets with documented defaults', () {
      expect(EditJoinSmoothPresetId.catalog, hasLength(4));
      expect(EditJoinSmoothPresetId.catalog.map((id) => id.id).toList(), [
        'jump_cut_soft',
        'interview_gap',
        'music_edit',
        'hard_cut_report',
      ]);
      expect(EditJoinSmoothPreset.catalog, hasLength(4));

      final jump = EditJoinSmoothPreset.jumpCutSoft;
      expect(jump.nameZh, '软跳切');
      expect(jump.nameEn, 'Jump Cut Soft');
      expect(jump.defaultCrossfadeSec, 0.010);
      expect(jump.fadeCurve, EditJoinSmoothFadeCurve.equalPower);
      expect(jump.fadeCurve.ffmpegName, 'hsin');
      expect(jump.durationToleranceSec, 0.005);
      expect(jump.reportsHardCutOnly, isFalse);

      final interview = EditJoinSmoothPreset.interviewGap;
      expect(interview.nameEn, 'Interview Gap');
      expect(interview.defaultCrossfadeSec, 0.030);
      expect(interview.fadeCurve, EditJoinSmoothFadeCurve.equalPower);
      expect(interview.durationToleranceSec, 0.008);

      final music = EditJoinSmoothPreset.musicEdit;
      expect(music.nameEn, 'Music Edit');
      expect(music.defaultCrossfadeSec, 0.060);
      expect(music.fadeCurve, EditJoinSmoothFadeCurve.equalPower);
      expect(music.durationToleranceSec, 0.010);

      final hard = EditJoinSmoothPreset.hardCutReport;
      expect(hard.nameEn, 'Hard Cut Report');
      expect(hard.defaultCrossfadeSec, 0.0);
      expect(hard.fadeCurve, EditJoinSmoothFadeCurve.linear);
      expect(hard.fadeCurve.ffmpegName, 'tri');
      expect(hard.durationToleranceSec, 0.005);
      expect(hard.reportsHardCutOnly, isTrue);

      for (final preset in EditJoinSmoothPreset.catalog) {
        expect(EditJoinSmoothPreset.byId(preset.id), preset);
        expect(EditJoinSmoothPreset.fromId(preset.id.id), preset);
        expect(preset.defaultCrossfadeSec, greaterThanOrEqualTo(0));
        expect(preset.defaultCrossfadeSec, lessThanOrEqualTo(1.0));
      }
    });

    test('fromId rejects unknown identifiers', () {
      expect(
        () => EditJoinSmoothPresetId.fromId('jump-cut-soft'),
        throwsArgumentError,
      );
      expect(
        () => EditJoinSmoothPreset.fromId('not-a-preset'),
        throwsArgumentError,
      );
      expect(
        () => EditJoinSmoothFadeCurve.fromId('cosine'),
        throwsArgumentError,
      );
    });

    test('rejects out-of-range and mismatched preset fields', () {
      expect(
        () => EditJoinSmoothPreset(
          id: EditJoinSmoothPresetId.jumpCutSoft,
          fadeCurve: EditJoinSmoothFadeCurve.equalPower,
          defaultCrossfadeSec: -0.001,
          durationToleranceSec: 0.005,
          seamWindowSec: 0.010,
        ),
        throwsArgumentError,
      );
      expect(
        () => EditJoinSmoothPreset(
          id: EditJoinSmoothPresetId.hardCutReport,
          fadeCurve: EditJoinSmoothFadeCurve.linear,
          defaultCrossfadeSec: 0.010,
          durationToleranceSec: 0.005,
          seamWindowSec: 0.010,
        ),
        throwsArgumentError,
      );
      expect(
        () => EditJoinSmoothPreset.fromJson({
          'id': 'jump_cut_soft',
          'nameZh': 'wrong',
          'nameEn': 'Jump Cut Soft',
          'defaultCrossfadeSec': 0.010,
          'fadeCurve': 'equal_power',
          'durationToleranceSec': 0.005,
          'seamWindowSec': 0.010,
        }),
        throwsArgumentError,
      );
    });
  });

  group('input guardrails', () {
    test('rejects a single segment, non-finite durations, and bad cuts', () {
      expect(
        () => EditJoinSmoothInput(
          segments: [EditJoinSmoothSegment(id: 'only', durationSec: 1.0)],
        ),
        throwsArgumentError,
      );
      expect(
        () => EditJoinSmoothSegment(id: 'bad', durationSec: -1),
        throwsArgumentError,
      );
      expect(
        () => EditJoinSmoothSegment(id: 'bad', durationSec: double.nan),
        throwsArgumentError,
      );
      expect(
        () => EditJoinSmoothInput.twoWindows(
          incomingDurationSec: 1,
          outgoingDurationSec: 1,
          requestedCrossfadeSec: -0.1,
        ),
        throwsArgumentError,
      );
      expect(
        () => EditJoinSmoothInput(
          segments: [
            EditJoinSmoothSegment(id: 'a', durationSec: 1),
            EditJoinSmoothSegment(id: 'a', durationSec: 1, inputIndex: 1),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => EditJoinSmoothInput.fromCutPoints(
          bedDurationSec: 2,
          cutPointsSec: [0],
        ),
        throwsArgumentError,
      );
      expect(
        () => EditJoinSmoothInput.fromCutPoints(
          bedDurationSec: 2,
          cutPointsSec: [1.5, 1.0],
        ),
        throwsArgumentError,
      );
      expect(
        () => EditJoinSmoothSegment(
          id: 'win',
          durationSec: 1,
          sourceStartSec: 2,
          sourceEndSec: 1,
        ),
        throwsArgumentError,
      );
    });
  });

  group('fade presets compile acrossfade plans', () {
    test('jump_cut_soft emits a 10 ms equal-power acrossfade', () {
      final plan = planner.plan(
        input: twoWindows(),
        presetId: EditJoinSmoothPresetId.jumpCutSoft,
      );
      expect(plan.canSmooth, isTrue);
      expect(plan.isHardCutReport, isFalse);
      expect(plan.joins, hasLength(1));
      expect(plan.joins.first.appliedCrossfadeSec, 0.010);
      expect(plan.joins.first.shortened, isFalse);
      expect(plan.joins.first.fadeApplied, isTrue);
      expect(plan.joins.first.ffmpegCurve, 'hsin');
      expect(plan.joins.first.seamTimeSec, 0.990);
      expect(plan.expectedOutputDurationSec, 1.990);
      expect(
        plan.filterGraph,
        '[0:a][1:a]acrossfade=d=0.01:o=1:c1=hsin:c2=hsin[ejs_out]',
      );
      expect(plan.filterGraph, isNot(contains('afade=')));
      expect(plan.filterGraph, isNot(contains('aloop')));
      expect(plan.filterGraph, isNot(contains('amix')));
      expect(plan.usesFilterComplex, isTrue);
      expect(plan.outputLabel, 'ejs_out');
      final stage = plan.filterGraph
          .split(';')
          .last
          .replaceAll(RegExp(r'^\[[^\]]+\]\[[^\]]+\]'), '')
          .replaceAll(RegExp(r'\[[^\]]+\]$'), '');
      expectFilterArgs(
        stage,
        'acrossfade',
        EditJoinSmoothFilterSpec.acrossfadeKeyOrder,
      );
    });

    test('interview_gap and music_edit use their documented durations', () {
      final interview = planner.plan(
        input: twoWindows(),
        presetId: EditJoinSmoothPresetId.interviewGap,
      );
      expect(interview.joins.first.appliedCrossfadeSec, 0.030);
      expect(interview.expectedOutputDurationSec, 1.970);
      expect(
        interview.filterGraph,
        contains('acrossfade=d=0.03:o=1:c1=hsin:c2=hsin'),
      );

      final music = planner.plan(
        input: twoWindows(),
        presetId: EditJoinSmoothPresetId.musicEdit,
      );
      expect(music.joins.first.appliedCrossfadeSec, 0.060);
      expect(music.expectedOutputDurationSec, 1.940);
      expect(
        music.filterGraph,
        contains('acrossfade=d=0.06:o=1:c1=hsin:c2=hsin'),
      );
    });

    test('a linear curve override compiles to tri, not hsin', () {
      final plan = planner.plan(
        input: twoWindows(fadeCurve: EditJoinSmoothFadeCurve.linear),
        presetId: EditJoinSmoothPresetId.jumpCutSoft,
      );
      expect(plan.joins.first.fadeCurve, EditJoinSmoothFadeCurve.linear);
      expect(plan.joins.first.ffmpegCurve, 'tri');
      expect(plan.filterGraph, contains('acrossfade=d=0.01:o=1:c1=tri:c2=tri'));
    });

    test('three segments chain two-input acrossfade stages', () {
      final plan = planner.plan(
        input: EditJoinSmoothInput(
          segments: [
            EditJoinSmoothSegment(id: 'a', durationSec: 1, inputIndex: 0),
            EditJoinSmoothSegment(id: 'b', durationSec: 1, inputIndex: 1),
            EditJoinSmoothSegment(id: 'c', durationSec: 1, inputIndex: 2),
          ],
        ),
        presetId: EditJoinSmoothPresetId.jumpCutSoft,
      );
      expect(plan.joins, hasLength(2));
      expect(plan.joins[0].seamTimeSec, 0.990);
      expect(plan.joins[1].seamTimeSec, 1.980);
      expect(plan.expectedOutputDurationSec, 2.980);
      expect(
        plan.filterGraph,
        '[0:a][1:a]acrossfade=d=0.01:o=1:c1=hsin:c2=hsin[ejs_x0];'
        '[ejs_x0][2:a]acrossfade=d=0.01:o=1:c1=hsin:c2=hsin[ejs_out]',
      );
    });

    test('cut-point factory trims one bed with asplit and atrim', () {
      final plan = planner.plan(
        input: EditJoinSmoothInput.fromCutPoints(
          bedDurationSec: 2.0,
          cutPointsSec: [1.0],
        ),
        presetId: EditJoinSmoothPresetId.jumpCutSoft,
      );
      expect(plan.input.segments, hasLength(2));
      expect(plan.input.segments[0].sourceStartSec, 0.0);
      expect(plan.input.segments[0].sourceEndSec, 1.0);
      expect(plan.input.segments[1].sourceStartSec, 1.0);
      expect(plan.input.segments[1].sourceEndSec, 2.0);
      expect(plan.filterGraph, contains('asplit=outputs=2'));
      expect(plan.filterGraph, contains('atrim=start=0.0:end=1.0'));
      expect(plan.filterGraph, contains('atrim=start=1.0:end=2.0'));
      expect(plan.filterGraph, contains('asetpts=PTS-STARTPTS'));
      expect(
        plan.filterGraph,
        contains('acrossfade=d=0.01:o=1:c1=hsin:c2=hsin'),
      );
      expect(plan.filterGraph, isNot(contains('afade=')));
      final atrim = plan.filterGraph
          .split(';')
          .firstWhere((stage) => stage.contains('atrim='));
      final atrimStage = RegExp(r'atrim=[^,\[]+').firstMatch(atrim)!.group(0)!;
      expectFilterArgs(
        atrimStage,
        'atrim',
        EditJoinSmoothFilterSpec.atrimKeyOrder,
      );
    });
  });

  group('hard_cut_report and shortening', () {
    test(
      'hard_cut_report uses concat, applies no fade, and reports a peak',
      () {
        final plan = planner.plan(
          input: twoWindows(
            measuredSeamPeaks: [1.0],
            measuredSeamClicks: [2.0],
          ),
          presetId: EditJoinSmoothPresetId.hardCutReport,
        );
        expect(plan.canSmooth, isFalse);
        expect(plan.isHardCutReport, isTrue);
        expect(plan.joins.first.appliedCrossfadeSec, 0.0);
        expect(plan.joins.first.fadeApplied, isFalse);
        expect(plan.joins.first.ffmpegCurve, isEmpty);
        expect(plan.joins.first.reportedSeamPeak, 1.0);
        expect(plan.joins.first.reportedSeamClick, 2.0);
        expect(plan.expectedOutputDurationSec, 2.0);
        expect(plan.filterGraph, '[0:a][1:a]concat=n=2:v=0:a=1[ejs_out]');
        expect(plan.filterGraph, isNot(contains('acrossfade')));
        expect(plan.filterGraph, isNot(contains('afade')));
        expect(
          hasWarning(plan, EditJoinSmoothWarning.hardCutNoFadeCode),
          isTrue,
        );
        expect(
          hasWarning(plan, EditJoinSmoothWarning.seamPeakUnmeasuredCode),
          isFalse,
        );
        final stage = plan.filterGraph
            .replaceAll(RegExp(r'^\[[^\]]+\]\[[^\]]+\]'), '')
            .replaceAll(RegExp(r'\[[^\]]+\]$'), '');
        expectFilterArgs(
          stage,
          'concat',
          EditJoinSmoothFilterSpec.concatKeyOrder,
        );
      },
    );

    test('hard_cut_report warns when the seam peak was not measured', () {
      final plan = planner.plan(
        input: twoWindows(),
        presetId: EditJoinSmoothPresetId.hardCutReport,
      );
      expect(plan.joins.first.reportedSeamPeak, isNull);
      expect(
        hasWarning(plan, EditJoinSmoothWarning.seamPeakUnmeasuredCode),
        isTrue,
      );
      expect(plan.filterGraph, isNot(contains('acrossfade')));
      expect(plan.filterGraph, isNot(contains('afade')));
    });

    test('hard_cut_report ignores a caller-supplied non-zero fade', () {
      final plan = planner.plan(
        input: twoWindows(
          requestedCrossfadeSec: 0.050,
          measuredSeamPeaks: [0.8],
        ),
        presetId: EditJoinSmoothPresetId.hardCutReport,
      );
      expect(plan.joins.first.requestedCrossfadeSec, 0.0);
      expect(plan.joins.first.appliedCrossfadeSec, 0.0);
      expect(plan.filterGraph, isNot(contains('acrossfade')));
      expect(
        hasWarning(plan, EditJoinSmoothWarning.requestedCrossfadeIgnoredCode),
        isTrue,
      );
      expect(hasWarning(plan, EditJoinSmoothWarning.hardCutNoFadeCode), isTrue);
    });

    test(
      'shortens a fade that overruns a media edge and never goes negative',
      () {
        final shortened = planner.plan(
          input: twoWindows(incoming: 0.006, outgoing: 1.0),
          presetId: EditJoinSmoothPresetId.jumpCutSoft,
        );
        expect(shortened.joins.first.requestedCrossfadeSec, 0.010);
        expect(shortened.joins.first.appliedCrossfadeSec, 0.006);
        expect(shortened.joins.first.shortened, isTrue);
        expect(
          shortened.joins.first.appliedCrossfadeSec,
          greaterThanOrEqualTo(0),
        );
        expect(shortened.expectedOutputDurationSec, 1.000);
        expect(
          hasWarning(
            shortened,
            EditJoinSmoothWarning.crossfadeShortenedForMediaEdgeCode,
          ),
          isTrue,
        );
        expect(shortened.filterGraph, contains('acrossfade=d=0.006:o=1'));
        expect(shortened.filterGraph, isNot(contains('aloop')));

        final collapsed = planner.plan(
          input: twoWindows(
            incoming: 1.0,
            outgoing: 0.00001,
            requestedCrossfadeSec: 0.010,
          ),
          presetId: EditJoinSmoothPresetId.interviewGap,
        );
        expect(collapsed.joins.first.appliedCrossfadeSec, 0.0);
        expect(collapsed.joins.first.shortened, isTrue);
        expect(collapsed.canSmooth, isFalse);
        expect(collapsed.filterGraph, contains('concat=n=2:v=0:a=1'));
        expect(collapsed.filterGraph, isNot(contains('acrossfade')));
        expect(
          hasWarning(
            collapsed,
            EditJoinSmoothWarning.crossfadeShortenedForMediaEdgeCode,
          ),
          isTrue,
        );
      },
    );
  });

  group('seam inspector and JSON round-trips', () {
    test('inspectEditJoinSmoothSeam measures a polarity-flip click of 2.0', () {
      const sr = 48000;
      final incoming = List<double>.filled(sr, 1.0);
      final outgoing = List<double>.filled(sr, -1.0);
      final report = inspectEditJoinSmoothSeam(
        incomingSamples: incoming,
        outgoingSamples: outgoing,
        sampleRateHz: sr,
      );
      expect(report.peak, 1.0);
      expect(report.click, 2.0);
      expect(report.windowSamples, 480);
      expectCanonicalRoundTrip(
        report,
        (value) => value.toCanonicalJson(),
        EditJoinSmoothSeamReport.fromJson,
        EditJoinSmoothSeamReport.jsonKeys,
      );
    });

    test(
      'a continuous sine has a much smaller unsmoothed click than a flip',
      () {
        const sr = 48000;
        final sine = [
          for (var i = 0; i < sr; i++) math.sin(2 * math.pi * 1000 * i / sr),
        ];
        final mid = sine.length ~/ 2;
        final continuous = inspectEditJoinSmoothSeam(
          incomingSamples: sine.sublist(0, mid),
          outgoingSamples: sine.sublist(mid),
          sampleRateHz: sr,
        );
        expect(continuous.click, lessThan(0.2));
        expect(continuous.click, greaterThan(0));
      },
    );

    test('plans, presets, inputs and warnings round-trip canonically', () {
      final plan = planner.plan(
        input: twoWindows(measuredSeamPeaks: [1.0], measuredSeamClicks: [2.0]),
        presetId: EditJoinSmoothPresetId.jumpCutSoft,
      );
      expectCanonicalRoundTrip(
        plan.preset,
        (value) => value.toCanonicalJson(),
        EditJoinSmoothPreset.fromJson,
        EditJoinSmoothPreset.jsonKeys,
      );
      expectCanonicalRoundTrip(
        plan.input,
        (value) => value.toCanonicalJson(),
        EditJoinSmoothInput.fromJson,
        EditJoinSmoothInput.jsonKeys,
      );
      expectCanonicalRoundTrip(
        plan.joins.first,
        (value) => value.toCanonicalJson(),
        EditJoinSmoothJoinPlan.fromJson,
        EditJoinSmoothJoinPlan.jsonKeys,
      );
      expectCanonicalRoundTrip(
        plan.filter,
        (value) => value.toCanonicalJson(),
        EditJoinSmoothFilterSpec.fromJson,
        EditJoinSmoothFilterSpec.jsonKeys,
      );
      expectCanonicalRoundTrip(
        plan,
        (value) => value.toCanonicalJson(),
        EditJoinSmoothPlan.fromJson,
        EditJoinSmoothPlan.jsonKeys,
      );
      expectCanonicalRoundTrip(
        EditJoinSmoothWarning.crossfadeShortenedForMediaEdge(),
        (value) => value.toCanonicalJson(),
        EditJoinSmoothWarning.fromJson,
        EditJoinSmoothWarning.jsonKeys,
      );
    });
  });
}
