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

bool hasWarning(AdeclipPlan plan, String code) {
  return plan.warnings.any((warning) => warning.code == code);
}

AdeclipInput bed({
  double durationSec = 1.0,
  int sampleRateHz = 48000,
  int channelCount = 1,
  int inputIndex = 0,
  double? measuredTruePeak,
  bool? clippingDetected,
}) {
  return AdeclipInput(
    durationSec: durationSec,
    sampleRateHz: sampleRateHz,
    channelCount: channelCount,
    inputIndex: inputIndex,
    measuredTruePeak: measuredTruePeak,
    clippingDetected: clippingDetected,
  );
}

String adeclipStage(AdeclipPlan plan) {
  final graph = plan.filterGraph;
  final start = graph.indexOf('adeclip=');
  expect(start, greaterThan(-1), reason: graph);
  final end = graph.indexOf('[${plan.outputLabel}]');
  expect(end, greaterThan(start), reason: graph);
  return graph.substring(start, end);
}

void main() {
  const planner = AdeclipPlanner();

  group('AdeclipPreset catalog', () {
    test('exposes four stable snake_case presets with documented defaults', () {
      expect(AdeclipPresetId.catalog, hasLength(4));
      expect(AdeclipPresetId.catalog.map((id) => id.id).toList(), [
        'dialogue_soft',
        'live_peak',
        'music_transient_safe',
        'report_only',
      ]);
      expect(AdeclipPreset.catalog, hasLength(4));

      final soft = AdeclipPreset.dialogueSoft;
      expect(soft.nameZh, '对白轻修');
      expect(soft.nameEn, 'Dialogue Soft');
      expect(soft.windowMs, 55);
      expect(soft.overlapPercent, 75);
      expect(soft.arOrderPercent, 8);
      expect(soft.threshold, 8);
      expect(soft.hsize, 1000);
      expect(soft.overlapMethod, AdeclipOverlapMethod.add);
      expect(soft.overlapMethod.ffmpegName, 'add');
      expect(soft.durationToleranceSec, 0.005);
      expect(soft.reportsOnly, isFalse);

      final live = AdeclipPreset.livePeak;
      expect(live.nameEn, 'Live Peak');
      expect(live.windowMs, 55);
      expect(live.overlapPercent, 80);
      expect(live.arOrderPercent, 10);
      expect(live.threshold, 25);
      expect(live.hsize, 1000);
      expect(live.overlapMethod.ffmpegName, 'add');
      expect(live.reportsOnly, isFalse);

      final music = AdeclipPreset.musicTransientSafe;
      expect(music.nameEn, 'Music Transient Safe');
      expect(music.windowMs, 55);
      expect(music.overlapPercent, 75);
      expect(music.arOrderPercent, 16);
      expect(music.threshold, 18);
      expect(music.hsize, 1000);
      expect(music.reportsOnly, isFalse);

      final report = AdeclipPreset.reportOnly;
      expect(report.nameEn, 'Report Only');
      expect(report.windowMs, 55);
      expect(report.overlapPercent, 75);
      expect(report.arOrderPercent, 8);
      expect(report.threshold, 10);
      expect(report.hsize, 1000);
      expect(report.overlapMethod, AdeclipOverlapMethod.add);
      expect(report.durationToleranceSec, 0.005);
      expect(report.reportsOnly, isTrue);

      for (final preset in AdeclipPreset.catalog) {
        expect(AdeclipPreset.byId(preset.id), preset);
        expect(AdeclipPreset.fromId(preset.id.id), preset);
        expect(preset.windowMs, greaterThanOrEqualTo(10));
        expect(preset.windowMs, lessThanOrEqualTo(100));
        expect(preset.overlapPercent, greaterThanOrEqualTo(50));
        expect(preset.overlapPercent, lessThanOrEqualTo(95));
        expect(preset.arOrderPercent, greaterThanOrEqualTo(0));
        expect(preset.arOrderPercent, lessThanOrEqualTo(25));
        expect(preset.threshold, greaterThanOrEqualTo(1));
        expect(preset.threshold, lessThanOrEqualTo(100));
        expect(preset.hsize, greaterThanOrEqualTo(100));
        expect(preset.hsize, lessThanOrEqualTo(9999));
      }

      // Soft dialogue uses a lower threshold than the aggressive live peak.
      expect(soft.threshold, lessThan(live.threshold));
      expect(music.arOrderPercent, greaterThan(soft.arOrderPercent));
    });

    test('fromId rejects unknown identifiers', () {
      expect(
        () => AdeclipPresetId.fromId('dialogue-soft'),
        throwsArgumentError,
      );
      expect(() => AdeclipPreset.fromId('not-a-preset'), throwsArgumentError);
      expect(
        () => AdeclipOverlapMethod.fromId('overlap-add'),
        throwsArgumentError,
      );
    });

    test('rejects out-of-range and mismatched preset fields', () {
      expect(
        () => AdeclipPreset(
          id: AdeclipPresetId.dialogueSoft,
          windowMs: 9,
          overlapPercent: 75,
          arOrderPercent: 8,
          threshold: 8,
          hsize: 1000,
          overlapMethod: AdeclipOverlapMethod.add,
          durationToleranceSec: 0.005,
        ),
        throwsArgumentError,
      );
      expect(
        () => AdeclipPreset(
          id: AdeclipPresetId.dialogueSoft,
          windowMs: 55,
          overlapPercent: 75,
          arOrderPercent: 8,
          threshold: 0.5,
          hsize: 1000,
          overlapMethod: AdeclipOverlapMethod.add,
          durationToleranceSec: 0.005,
        ),
        throwsArgumentError,
      );
      expect(
        () => AdeclipPreset(
          id: AdeclipPresetId.dialogueSoft,
          windowMs: 55,
          overlapPercent: 75,
          arOrderPercent: 8,
          threshold: 8,
          hsize: 50,
          overlapMethod: AdeclipOverlapMethod.add,
          durationToleranceSec: 0.005,
        ),
        throwsArgumentError,
      );
      expect(
        () => AdeclipPreset.fromJson({
          'id': 'dialogue_soft',
          'nameZh': 'wrong',
          'nameEn': 'Dialogue Soft',
          'windowMs': 55,
          'overlapPercent': 75,
          'arOrderPercent': 8,
          'threshold': 8,
          'hsize': 1000,
          'overlapMethod': 'add',
          'durationToleranceSec': 0.005,
          'reportsOnly': false,
        }),
        throwsArgumentError,
      );
    });
  });

  group('input guardrails', () {
    test('rejects non-finite duration, bad rates, and invalid peaks', () {
      expect(() => AdeclipInput(durationSec: 0), throwsArgumentError);
      expect(() => AdeclipInput(durationSec: -1), throwsArgumentError);
      expect(() => AdeclipInput(durationSec: double.nan), throwsArgumentError);
      expect(
        () => AdeclipInput(durationSec: 1, sampleRateHz: 1000),
        throwsArgumentError,
      );
      expect(
        () => AdeclipInput(durationSec: 1, channelCount: 0),
        throwsArgumentError,
      );
      expect(
        () => AdeclipInput(durationSec: 1, inputIndex: -1),
        throwsArgumentError,
      );
      expect(
        () => AdeclipInput(durationSec: 1, measuredTruePeak: -0.1),
        throwsArgumentError,
      );
      expect(
        () => AdeclipInput(durationSec: 1, measuredTruePeak: 5.0),
        throwsArgumentError,
      );
    });
  });

  group('repair presets compile adeclip plans', () {
    test(
      'dialogue_soft emits a full-segment adeclip and forges no timestamps',
      () {
        final plan = planner.plan(
          input: bed(),
          presetId: AdeclipPresetId.dialogueSoft,
        );
        expect(plan.appliesRepair, isTrue);
        expect(plan.isReportOnly, isFalse);
        expect(plan.isFullSegment, isTrue);
        expect(plan.expectedOutputDurationSec, 1.0);
        expect(plan.usesFilterComplex, isTrue);
        expect(plan.usesAdeclip, isTrue);
        expect(plan.outputLabel, 'ac_out');
        expect(
          plan.filterGraph,
          '[0:a]adeclip=window=55.0:overlap=75.0:arorder=8.0:threshold=8.0:hsize=1000:method=add[ac_out]',
        );
        expectFilterArgs(
          adeclipStage(plan),
          'adeclip',
          AdeclipFilterSpec.adeclipKeyOrder,
        );
        expect(plan.filterGraph.contains('enable='), isFalse);
        expect(plan.filterGraph.contains('adeclick'), isFalse);
        expect(plan.filterGraph.contains('acrossfade'), isFalse);
        expect(plan.filterGraph.contains('afade'), isFalse);
        expect(plan.filterGraph.contains('loudnorm'), isFalse);
        expect(plan.filterGraph.contains('limiter'), isFalse);
        expect(
          hasWarning(plan, AdeclipWarning.clipPeakUnmeasuredCode),
          isTrue,
        );
        expect(
          hasWarning(plan, AdeclipWarning.reportOnlyNoRepairCode),
          isFalse,
        );
        expect(plan.warnings, hasLength(1));
      },
    );

    test('live_peak and music_transient_safe use their documented params', () {
      final live = planner.plan(
        input: bed(measuredTruePeak: 1.05, clippingDetected: true),
        presetId: AdeclipPresetId.livePeak,
      );
      expect(live.preset.threshold, 25);
      expect(live.preset.overlapPercent, 80);
      expect(live.preset.arOrderPercent, 10);
      expect(
        live.filterGraph,
        '[0:a]adeclip=window=55.0:overlap=80.0:arorder=10.0:threshold=25.0:hsize=1000:method=add[ac_out]',
      );
      expect(live.isFullSegment, isTrue);
      expect(hasWarning(live, AdeclipWarning.clipPeakUnmeasuredCode), isFalse);
      expect(live.input.measuredTruePeak, 1.05);
      expect(live.input.clippingDetected, isTrue);

      final music = planner.plan(
        input: bed(),
        presetId: AdeclipPresetId.musicTransientSafe,
      );
      expect(music.preset.arOrderPercent, 16);
      expect(music.preset.threshold, 18);
      expect(
        music.filterGraph,
        '[0:a]adeclip=window=55.0:overlap=75.0:arorder=16.0:threshold=18.0:hsize=1000:method=add[ac_out]',
      );
      expect(music.filterGraph.contains('adeclick'), isFalse);
      expect(music.filterGraph.contains('acrossfade'), isFalse);
      expect(
        hasWarning(music, AdeclipWarning.clipPeakUnmeasuredCode),
        isTrue,
      );
    });

    test('supplied peak is reported and still never forges timestamps', () {
      final plan = planner.plan(
        input: bed(
          measuredTruePeak: 1.0,
          clippingDetected: true,
          inputIndex: 2,
        ),
        presetId: AdeclipPresetId.dialogueSoft,
      );
      expect(plan.isFullSegment, isTrue);
      expect(plan.appliesRepair, isTrue);
      expect(plan.input.hasMeasuredTruePeak, isTrue);
      expect(plan.input.measuredTruePeak, 1.0);
      expect(plan.input.clippingDetected, isTrue);
      expect(
        plan.filterGraph,
        '[2:a]adeclip=window=55.0:overlap=75.0:arorder=8.0:threshold=8.0:hsize=1000:method=add[ac_out]',
      );
      expect(plan.filterGraph.contains('enable='), isFalse);
      expect(hasWarning(plan, AdeclipWarning.clipPeakUnmeasuredCode), isFalse);
      expect(plan.warnings, isEmpty);
    });
  });

  group('report_only and JSON round-trips', () {
    test('report_only emits no repair filter and does not change PCM', () {
      final plan = planner.plan(
        input: bed(),
        presetId: AdeclipPresetId.reportOnly,
      );
      expect(plan.appliesRepair, isFalse);
      expect(plan.isReportOnly, isTrue);
      expect(plan.isFullSegment, isTrue);
      expect(plan.filterGraph, isEmpty);
      expect(plan.usesFilterComplex, isFalse);
      expect(plan.usesAdeclip, isFalse);
      expect(plan.filterGraph.contains('adeclip'), isFalse);
      expect(plan.filterGraph.contains('adeclick'), isFalse);
      expect(plan.filterGraph.contains('acrossfade'), isFalse);
      expect(hasWarning(plan, AdeclipWarning.reportOnlyNoRepairCode), isTrue);
      expect(hasWarning(plan, AdeclipWarning.clipPeakUnmeasuredCode), isTrue);
      expect(plan.expectedOutputDurationSec, 1.0);
    });

    test('report_only with a measured peak still emits no adeclip', () {
      final withPeak = planner.plan(
        input: bed(measuredTruePeak: 1.0, clippingDetected: true),
        presetId: AdeclipPresetId.reportOnly,
      );
      expect(withPeak.appliesRepair, isFalse);
      expect(withPeak.filterGraph, isEmpty);
      expect(withPeak.usesAdeclip, isFalse);
      expect(withPeak.input.measuredTruePeak, 1.0);
      expect(hasWarning(withPeak, AdeclipWarning.reportOnlyNoRepairCode), isTrue);
      expect(
        hasWarning(withPeak, AdeclipWarning.clipPeakUnmeasuredCode),
        isFalse,
      );
    });

    test('plans, presets, inputs and warnings round-trip canonically', () {
      expectCanonicalRoundTrip(
        AdeclipPreset.dialogueSoft,
        (value) => value.toCanonicalJson(),
        AdeclipPreset.fromJson,
        AdeclipPreset.jsonKeys,
      );
      expectCanonicalRoundTrip(
        AdeclipPreset.livePeak,
        (value) => value.toCanonicalJson(),
        AdeclipPreset.fromJson,
        AdeclipPreset.jsonKeys,
      );
      expectCanonicalRoundTrip(
        AdeclipPreset.reportOnly,
        (value) => value.toCanonicalJson(),
        AdeclipPreset.fromJson,
        AdeclipPreset.jsonKeys,
      );
      expectCanonicalRoundTrip(
        AdeclipWarning.clipPeakUnmeasured(),
        (value) => value.toCanonicalJson(),
        AdeclipWarning.fromJson,
        AdeclipWarning.jsonKeys,
      );
      final input = bed(
        measuredTruePeak: 1.05,
        clippingDetected: true,
      );
      expectCanonicalRoundTrip(
        input,
        (value) => value.toCanonicalJson(),
        AdeclipInput.fromJson,
        AdeclipInput.jsonKeys,
      );
      final plan = planner.plan(
        input: input,
        presetId: AdeclipPresetId.dialogueSoft,
      );
      expectCanonicalRoundTrip(
        plan,
        (value) => value.toCanonicalJson(),
        AdeclipPlan.fromJson,
        AdeclipPlan.jsonKeys,
      );
      final report = planner.plan(
        input: bed(),
        presetId: AdeclipPresetId.reportOnly,
      );
      expectCanonicalRoundTrip(
        report,
        (value) => value.toCanonicalJson(),
        AdeclipPlan.fromJson,
        AdeclipPlan.jsonKeys,
      );
    });
  });
}
