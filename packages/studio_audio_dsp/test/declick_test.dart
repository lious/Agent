import 'dart:convert';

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

bool hasWarning(DeclickPlan plan, String code) {
  return plan.warnings.any((warning) => warning.code == code);
}

DeclickInput bed({
  double durationSec = 1.0,
  int sampleRateHz = 48000,
  int channelCount = 1,
  int inputIndex = 0,
  List<DeclickImpulsePoint>? impulsePoints,
}) {
  return DeclickInput(
    durationSec: durationSec,
    sampleRateHz: sampleRateHz,
    channelCount: channelCount,
    inputIndex: inputIndex,
    impulsePoints: impulsePoints,
  );
}

String adeclickStage(DeclickPlan plan) {
  final graph = plan.filterGraph;
  final start = graph.indexOf('adeclick=');
  expect(start, greaterThan(-1), reason: graph);
  final end = graph.indexOf('[${plan.outputLabel}]');
  expect(end, greaterThan(start), reason: graph);
  return graph.substring(start, end);
}

void main() {
  const planner = DeclickPlanner();

  group('DeclickPreset catalog', () {
    test('exposes four stable snake_case presets with documented defaults', () {
      expect(DeclickPresetId.catalog, hasLength(4));
      expect(DeclickPresetId.catalog.map((id) => id.id).toList(), [
        'dialogue_pops',
        'jump_edit_ticks',
        'vinyl_crackle',
        'report_only',
      ]);
      expect(DeclickPreset.catalog, hasLength(4));

      final dialogue = DeclickPreset.dialoguePops;
      expect(dialogue.nameZh, '对白口声脉冲');
      expect(dialogue.nameEn, 'Dialogue Pops');
      expect(dialogue.windowMs, 40);
      expect(dialogue.overlapPercent, 75);
      expect(dialogue.arOrderPercent, 4);
      expect(dialogue.threshold, 3);
      expect(dialogue.burstPercent, 2);
      expect(dialogue.overlapMethod, DeclickOverlapMethod.add);
      expect(dialogue.overlapMethod.ffmpegName, 'add');
      expect(dialogue.scopeHalfWindowSec, 0.100);
      expect(dialogue.durationToleranceSec, 0.005);
      expect(dialogue.reportsOnly, isFalse);

      final ticks = DeclickPreset.jumpEditTicks;
      expect(ticks.nameEn, 'Jump Edit Ticks');
      expect(ticks.windowMs, 10);
      expect(ticks.overlapPercent, 75);
      expect(ticks.arOrderPercent, 8);
      expect(ticks.threshold, 2);
      expect(ticks.burstPercent, 1);
      expect(ticks.overlapMethod.ffmpegName, 'add');
      expect(ticks.scopeHalfWindowSec, 0.050);
      expect(ticks.reportsOnly, isFalse);

      final vinyl = DeclickPreset.vinylCrackle;
      expect(vinyl.nameEn, 'Vinyl Crackle');
      expect(vinyl.windowMs, 25);
      expect(vinyl.overlapPercent, 85);
      expect(vinyl.arOrderPercent, 10);
      expect(vinyl.threshold, 1);
      expect(vinyl.burstPercent, 6);
      expect(vinyl.scopeHalfWindowSec, 0.080);
      expect(vinyl.reportsOnly, isFalse);

      final report = DeclickPreset.reportOnly;
      expect(report.nameEn, 'Report Only');
      expect(report.windowMs, 55);
      expect(report.overlapPercent, 75);
      expect(report.arOrderPercent, 2);
      expect(report.threshold, 2);
      expect(report.burstPercent, 2);
      expect(report.overlapMethod, DeclickOverlapMethod.add);
      expect(report.durationToleranceSec, 0.005);
      expect(report.reportsOnly, isTrue);

      for (final preset in DeclickPreset.catalog) {
        expect(DeclickPreset.byId(preset.id), preset);
        expect(DeclickPreset.fromId(preset.id.id), preset);
        expect(preset.windowMs, greaterThanOrEqualTo(10));
        expect(preset.windowMs, lessThanOrEqualTo(100));
        expect(preset.overlapPercent, greaterThanOrEqualTo(50));
        expect(preset.overlapPercent, lessThanOrEqualTo(95));
        expect(preset.arOrderPercent, greaterThanOrEqualTo(0));
        expect(preset.arOrderPercent, lessThanOrEqualTo(25));
        expect(preset.threshold, greaterThanOrEqualTo(1));
        expect(preset.threshold, lessThanOrEqualTo(100));
        expect(preset.burstPercent, greaterThanOrEqualTo(0));
        expect(preset.burstPercent, lessThanOrEqualTo(10));
      }
    });

    test('fromId rejects unknown identifiers', () {
      expect(
        () => DeclickPresetId.fromId('dialogue-pops'),
        throwsArgumentError,
      );
      expect(() => DeclickPreset.fromId('not-a-preset'), throwsArgumentError);
      expect(
        () => DeclickOverlapMethod.fromId('overlap-add'),
        throwsArgumentError,
      );
    });

    test('rejects out-of-range and mismatched preset fields', () {
      expect(
        () => DeclickPreset(
          id: DeclickPresetId.dialoguePops,
          windowMs: 9,
          overlapPercent: 75,
          arOrderPercent: 4,
          threshold: 3,
          burstPercent: 2,
          overlapMethod: DeclickOverlapMethod.add,
          scopeHalfWindowSec: 0.100,
          durationToleranceSec: 0.005,
        ),
        throwsArgumentError,
      );
      expect(
        () => DeclickPreset(
          id: DeclickPresetId.dialoguePops,
          windowMs: 40,
          overlapPercent: 75,
          arOrderPercent: 4,
          threshold: 0.5,
          burstPercent: 2,
          overlapMethod: DeclickOverlapMethod.add,
          scopeHalfWindowSec: 0.100,
          durationToleranceSec: 0.005,
        ),
        throwsArgumentError,
      );
      expect(
        () => DeclickPreset.fromJson({
          'id': 'dialogue_pops',
          'nameZh': 'wrong',
          'nameEn': 'Dialogue Pops',
          'windowMs': 40,
          'overlapPercent': 75,
          'arOrderPercent': 4,
          'threshold': 3,
          'burstPercent': 2,
          'overlapMethod': 'add',
          'scopeHalfWindowSec': 0.100,
          'durationToleranceSec': 0.005,
          'reportsOnly': false,
        }),
        throwsArgumentError,
      );
    });
  });

  group('input guardrails', () {
    test('rejects non-finite duration, bad rates, and invalid points', () {
      expect(() => DeclickInput(durationSec: 0), throwsArgumentError);
      expect(() => DeclickInput(durationSec: -1), throwsArgumentError);
      expect(() => DeclickInput(durationSec: double.nan), throwsArgumentError);
      expect(
        () => DeclickInput(durationSec: 1, sampleRateHz: 1000),
        throwsArgumentError,
      );
      expect(
        () => DeclickInput(durationSec: 1, channelCount: 0),
        throwsArgumentError,
      );
      expect(
        () => DeclickInput(durationSec: 1, inputIndex: -1),
        throwsArgumentError,
      );
      expect(
        () => DeclickImpulsePoint(id: '', timeSec: 0.2),
        throwsArgumentError,
      );
      expect(
        () => DeclickImpulsePoint(id: 'p0', timeSec: double.infinity),
        throwsArgumentError,
      );
      expect(
        () => DeclickInput(
          durationSec: 1,
          impulsePoints: [DeclickImpulsePoint(id: 'late', timeSec: 1.5)],
        ),
        throwsArgumentError,
      );
      expect(
        () => DeclickInput(
          durationSec: 1,
          impulsePoints: [
            DeclickImpulsePoint(id: 'a', timeSec: 0.2),
            DeclickImpulsePoint(id: 'a', timeSec: 0.4),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => DeclickInput(
          durationSec: 1,
          impulsePoints: [
            DeclickImpulsePoint(id: 'a', timeSec: 0.2),
            DeclickImpulsePoint(id: 'b', timeSec: 0.2),
          ],
        ),
        throwsArgumentError,
      );
    });
  });

  group('repair presets compile adeclick plans', () {
    test(
      'dialogue_pops emits a full-segment adeclick and forges no timestamps',
      () {
        final plan = planner.plan(
          input: bed(),
          presetId: DeclickPresetId.dialoguePops,
        );
        expect(plan.appliesRepair, isTrue);
        expect(plan.isReportOnly, isFalse);
        expect(plan.isFullSegment, isTrue);
        expect(plan.reportedImpulses, isEmpty);
        expect(plan.scopeWindows, isEmpty);
        expect(plan.expectedOutputDurationSec, 1.0);
        expect(plan.usesFilterComplex, isTrue);
        expect(plan.usesAdeclick, isTrue);
        expect(plan.outputLabel, 'dc_out');
        expect(
          plan.filterGraph,
          '[0:a]adeclick=window=40.0:overlap=75.0:arorder=4.0:threshold=3.0:burst=2.0:method=add[dc_out]',
        );
        expectFilterArgs(
          adeclickStage(plan),
          'adeclick',
          DeclickFilterSpec.adeclickKeyOrder,
        );
        expect(plan.filterGraph.contains('enable='), isFalse);
        expect(plan.filterGraph.contains('acrossfade'), isFalse);
        expect(plan.filterGraph.contains('adeclip'), isFalse);
        expect(plan.filterGraph.contains('afade'), isFalse);
        expect(
          hasWarning(plan, DeclickWarning.impulsePointsUnspecifiedCode),
          isTrue,
        );
        expect(
          hasWarning(plan, DeclickWarning.reportOnlyNoRepairCode),
          isFalse,
        );
        expect(plan.warnings, hasLength(1));
      },
    );

    test('jump_edit_ticks and vinyl_crackle use their documented windows', () {
      final ticks = planner.plan(
        input: bed(),
        presetId: DeclickPresetId.jumpEditTicks,
      );
      expect(ticks.preset.windowMs, 10);
      expect(
        ticks.filterGraph,
        '[0:a]adeclick=window=10.0:overlap=75.0:arorder=8.0:threshold=2.0:burst=1.0:method=add[dc_out]',
      );
      expect(ticks.isFullSegment, isTrue);
      expect(
        hasWarning(ticks, DeclickWarning.impulsePointsUnspecifiedCode),
        isTrue,
      );

      final vinyl = planner.plan(
        input: bed(),
        presetId: DeclickPresetId.vinylCrackle,
      );
      expect(vinyl.preset.windowMs, 25);
      expect(
        vinyl.filterGraph,
        '[0:a]adeclick=window=25.0:overlap=85.0:arorder=10.0:threshold=1.0:burst=6.0:method=add[dc_out]',
      );
      expect(vinyl.filterGraph.contains('acrossfade'), isFalse);
    });

    test(
      'provided impulse points are reported and scope enable, never forged',
      () {
        final plan = planner.plan(
          input: bed(
            impulsePoints: [
              DeclickImpulsePoint(
                id: 'pop0',
                timeSec: 0.25,
                measuredPeak: 0.95,
              ),
              DeclickImpulsePoint(
                id: 'pop1',
                timeSec: 0.75,
                measuredPeak: 0.90,
              ),
            ],
          ),
          presetId: DeclickPresetId.dialoguePops,
        );
        expect(plan.isFullSegment, isFalse);
        expect(plan.appliesRepair, isTrue);
        expect(plan.reportedImpulses, hasLength(2));
        expect(plan.reportedImpulses[0].id, 'pop0');
        expect(plan.reportedImpulses[0].timeSec, 0.25);
        expect(plan.reportedImpulses[0].measuredPeak, 0.95);
        expect(plan.reportedImpulses[0].scopeStartSec, 0.15);
        expect(plan.reportedImpulses[0].scopeEndSec, 0.35);
        expect(plan.reportedImpulses[0].clamped, isFalse);
        expect(plan.reportedImpulses[1].timeSec, 0.75);
        expect(plan.reportedImpulses[1].scopeStartSec, 0.65);
        expect(plan.reportedImpulses[1].scopeEndSec, 0.85);
        expect(plan.scopeWindows, hasLength(2));
        expect(
          plan.filterGraph,
          "[0:a]adeclick=window=40.0:overlap=75.0:arorder=4.0:threshold=3.0:burst=2.0:method=add:enable='between(t,0.15,0.35)+between(t,0.65,0.85)'[dc_out]",
        );
        expectFilterArgs(
          adeclickStage(plan),
          'adeclick',
          DeclickFilterSpec.adeclickScopedKeyOrder,
        );
        expect(
          hasWarning(plan, DeclickWarning.impulsePointsUnspecifiedCode),
          isFalse,
        );
        expect(plan.warnings, isEmpty);
      },
    );

    test(
      'scope windows clamp at media edges and overlapping windows merge',
      () {
        final clamped = planner.plan(
          input: bed(
            durationSec: 1.0,
            impulsePoints: [DeclickImpulsePoint(id: 'edge', timeSec: 0.02)],
          ),
          presetId: DeclickPresetId.dialoguePops,
        );
        expect(clamped.reportedImpulses, hasLength(1));
        expect(clamped.reportedImpulses.first.timeSec, 0.02);
        expect(clamped.reportedImpulses.first.scopeStartSec, 0.0);
        expect(clamped.reportedImpulses.first.scopeEndSec, 0.12);
        expect(clamped.reportedImpulses.first.clamped, isTrue);
        expect(
          hasWarning(
            clamped,
            DeclickWarning.impulseScopeClampedToMediaEdgeCode,
          ),
          isTrue,
        );
        expect(
          clamped.filterGraph.contains("enable='between(t,0.0,0.12)'"),
          isTrue,
        );

        final merged = planner.plan(
          input: bed(
            impulsePoints: [
              DeclickImpulsePoint(id: 'a', timeSec: 0.40),
              DeclickImpulsePoint(id: 'b', timeSec: 0.50),
              DeclickImpulsePoint(id: 'c', timeSec: 0.95),
            ],
          ),
          presetId: DeclickPresetId.dialoguePops,
        );
        expect(merged.reportedImpulses.map((item) => item.timeSec).toList(), [
          0.40,
          0.50,
          0.95,
        ]);
        expect(merged.scopeWindows, hasLength(2));
        expect(merged.scopeWindows[0].startSec, 0.30);
        expect(merged.scopeWindows[0].endSec, 0.60);
        expect(merged.scopeWindows[0].sourceIds, ['a', 'b']);
        expect(merged.scopeWindows[1].startSec, 0.85);
        expect(merged.scopeWindows[1].endSec, 1.0);
        expect(merged.scopeWindows[1].sourceIds, ['c']);
        expect(merged.scopeWindows[1].clamped, isTrue);
        expect(
          merged.filterGraph,
          "[0:a]adeclick=window=40.0:overlap=75.0:arorder=4.0:threshold=3.0:burst=2.0:method=add:enable='between(t,0.3,0.6)+between(t,0.85,1.0)'[dc_out]",
        );
      },
    );
  });

  group('report_only and JSON round-trips', () {
    test('report_only emits no repair filter and does not change PCM', () {
      final plan = planner.plan(
        input: bed(),
        presetId: DeclickPresetId.reportOnly,
      );
      expect(plan.appliesRepair, isFalse);
      expect(plan.isReportOnly, isTrue);
      expect(plan.isFullSegment, isTrue);
      expect(plan.reportedImpulses, isEmpty);
      expect(plan.scopeWindows, isEmpty);
      expect(plan.filterGraph, isEmpty);
      expect(plan.usesFilterComplex, isFalse);
      expect(plan.usesAdeclick, isFalse);
      expect(plan.filterGraph.contains('adeclick'), isFalse);
      expect(plan.filterGraph.contains('adeclip'), isFalse);
      expect(plan.filterGraph.contains('acrossfade'), isFalse);
      expect(hasWarning(plan, DeclickWarning.reportOnlyNoRepairCode), isTrue);
      expect(
        hasWarning(plan, DeclickWarning.impulsePointsUnspecifiedCode),
        isTrue,
      );
      expect(
        hasWarning(plan, DeclickWarning.impulsePeakUnmeasuredCode),
        isTrue,
      );
      expect(plan.expectedOutputDurationSec, 1.0);
    });

    test('report_only reports supplied peaks and still emits no adeclick', () {
      final withPeaks = planner.plan(
        input: bed(
          impulsePoints: [
            DeclickImpulsePoint(id: 'p0', timeSec: 0.25, measuredPeak: 0.95),
          ],
        ),
        presetId: DeclickPresetId.reportOnly,
      );
      expect(withPeaks.appliesRepair, isFalse);
      expect(withPeaks.isFullSegment, isFalse);
      expect(withPeaks.filterGraph, isEmpty);
      expect(withPeaks.usesAdeclick, isFalse);
      expect(withPeaks.reportedImpulses, hasLength(1));
      expect(withPeaks.reportedImpulses.first.timeSec, 0.25);
      expect(withPeaks.reportedImpulses.first.measuredPeak, 0.95);
      expect(withPeaks.scopeWindows, isEmpty);
      expect(
        hasWarning(withPeaks, DeclickWarning.reportOnlyNoRepairCode),
        isTrue,
      );
      expect(
        hasWarning(withPeaks, DeclickWarning.impulsePeakUnmeasuredCode),
        isFalse,
      );
      expect(
        hasWarning(withPeaks, DeclickWarning.impulsePointsUnspecifiedCode),
        isFalse,
      );

      final missingPeak = planner.plan(
        input: bed(
          impulsePoints: [DeclickImpulsePoint(id: 'p0', timeSec: 0.25)],
        ),
        presetId: DeclickPresetId.reportOnly,
      );
      expect(missingPeak.filterGraph, isEmpty);
      expect(missingPeak.reportedImpulses.first.measuredPeak, isNull);
      expect(
        hasWarning(missingPeak, DeclickWarning.impulsePeakUnmeasuredCode),
        isTrue,
      );
    });

    test('plans, presets, inputs and warnings round-trip canonically', () {
      expectCanonicalRoundTrip(
        DeclickPreset.dialoguePops,
        (value) => value.toCanonicalJson(),
        DeclickPreset.fromJson,
        DeclickPreset.jsonKeys,
      );
      expectCanonicalRoundTrip(
        DeclickPreset.reportOnly,
        (value) => value.toCanonicalJson(),
        DeclickPreset.fromJson,
        DeclickPreset.jsonKeys,
      );
      expectCanonicalRoundTrip(
        DeclickWarning.impulsePointsUnspecified(),
        (value) => value.toCanonicalJson(),
        DeclickWarning.fromJson,
        DeclickWarning.jsonKeys,
      );
      final input = bed(
        impulsePoints: [
          DeclickImpulsePoint(id: 'p0', timeSec: 0.25, measuredPeak: 0.95),
          DeclickImpulsePoint(id: 'p1', timeSec: 0.80),
        ],
      );
      expectCanonicalRoundTrip(
        input,
        (value) => value.toCanonicalJson(),
        DeclickInput.fromJson,
        DeclickInput.jsonKeys,
      );
      final plan = planner.plan(
        input: input,
        presetId: DeclickPresetId.dialoguePops,
      );
      expectCanonicalRoundTrip(
        plan,
        (value) => value.toCanonicalJson(),
        DeclickPlan.fromJson,
        DeclickPlan.jsonKeys,
      );
      final report = planner.plan(
        input: bed(),
        presetId: DeclickPresetId.reportOnly,
      );
      expectCanonicalRoundTrip(
        report,
        (value) => value.toCanonicalJson(),
        DeclickPlan.fromJson,
        DeclickPlan.jsonKeys,
      );
    });
  });
}
