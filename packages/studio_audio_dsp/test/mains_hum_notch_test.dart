/// Phase 31.04 standalone mains-hum notch planner tests.
/// Web-safe: no dart:io.
library;

import 'dart:convert';

import 'package:studio_audio_dsp/src/mains_hum_notch/mains_hum_notch_units.dart';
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

bool hasWarning(MainsHumNotchPlan plan, String code) {
  return plan.warnings.any((warning) => warning.code == code);
}

MainsHumNotchInput bed({
  double durationSec = 3.0,
  int sampleRateHz = 48000,
  int channelCount = 2,
  int inputIndex = 0,
  double? fundamentalHz,
  bool? includeOddHarmonics,
}) {
  return MainsHumNotchInput(
    durationSec: durationSec,
    sampleRateHz: sampleRateHz,
    channelCount: channelCount,
    inputIndex: inputIndex,
    fundamentalHz: fundamentalHz,
    includeOddHarmonics: includeOddHarmonics,
  );
}

List<String> bandrejectStages(MainsHumNotchPlan plan) {
  final graph = plan.filterGraph;
  expect(graph, isNotEmpty);
  expect(graph.startsWith('[${plan.input.inputIndex}:a]'), isTrue);
  expect(graph.endsWith('[${plan.outputLabel}]'), isTrue);
  final inner = graph.substring(graph.indexOf(']') + 1, graph.lastIndexOf('['));
  return inner.split(',');
}

void expectNoForbidden(String graph) {
  expect(graph.contains('highpass'), isFalse, reason: graph);
  expect(graph.contains('lowpass'), isFalse, reason: graph);
  expect(graph.contains('afftdn'), isFalse, reason: graph);
  expect(graph.contains('deesser'), isFalse, reason: graph);
  expect(graph.contains('equalizer'), isFalse, reason: graph);
  expect(graph.contains('adeclick'), isFalse, reason: graph);
  expect(graph.contains('adeclip'), isFalse, reason: graph);
  expect(graph.contains('acrossfade'), isFalse, reason: graph);
  expect(graph.contains('afade'), isFalse, reason: graph);
  expect(graph.contains('loudnorm'), isFalse, reason: graph);
  expect(graph.contains('adelay'), isFalse, reason: graph);
  expect(graph.contains('aloop'), isFalse, reason: graph);
  expect(graph.contains('anoisesrc'), isFalse, reason: graph);
  expect(graph.contains('enable='), isFalse, reason: graph);
  expect(graph.contains('[rhp_out]'), isFalse, reason: graph);
  expect(graph.contains('[hlp_out]'), isFalse, reason: graph);
  expect(graph.contains('outdoor_wind_rumble'), isFalse, reason: graph);
  expect(graph.contains('rumble_cut_40'), isFalse, reason: graph);
  expect(graph.contains('rumble_cut_80'), isFalse, reason: graph);
  expect(graph.contains('rumble_cut_120'), isFalse, reason: graph);
  expect(graph.contains('hiss_cut_8k'), isFalse, reason: graph);
  expect(graph.contains('hiss_cut_10k'), isFalse, reason: graph);
  expect(graph.contains('hiss_cut_12k'), isFalse, reason: graph);
  expect(emitsFfmpegDefaultFrequency(graph), isFalse, reason: graph);
  expect(emitsBareDefaultBandreject(graph), isFalse, reason: graph);
  expect(graph.contains('DialogueCleanup'), isFalse, reason: graph);
  expect(graph.contains('RumbleHighpass'), isFalse, reason: graph);
  expect(graph.contains('HissLowpass'), isFalse, reason: graph);
}

void expectNoForgedDetection(MainsHumNotchPlan plan) {
  expectNoForbidden(plan.filterGraph);
  final encoded = plan.hasError && !plan.requestedFundamentalHz.isFinite
      ? ''
      : plan.toCanonicalJson();
  if (encoded.isNotEmpty) {
    expect(encoded.contains('detectedHum'), isFalse, reason: encoded);
    expect(encoded.contains('detected_hum'), isFalse, reason: encoded);
    expect(encoded.contains('forged'), isFalse, reason: encoded);
    expect(encoded.contains('outdoor_wind_rumble'), isFalse, reason: encoded);
    expect(encoded.contains('rumble_cut_40'), isFalse, reason: encoded);
    expect(encoded.contains('hiss_cut_8k'), isFalse, reason: encoded);
  }
  expect(plan.filterGraph.contains('enable='), isFalse);
  expect(plan.filterGraph.contains('bandreject='), plan.appliesBandreject);
  expect(plan.outputLabel, 'mhn_out');
}

void main() {
  const planner = MainsHumNotchPlanner();

  group('MainsHumNotchPreset catalog', () {
    test('exposes five stable snake_case presets with documented defaults', () {
      expect(MainsHumNotchPresetId.catalog, hasLength(5));
      expect(MainsHumNotchPresetId.catalog.map((id) => id.id).toList(), [
        'hum_notch_50',
        'hum_notch_60',
        'hum_notch_50_harmonics',
        'hum_notch_60_harmonics',
        'report_only',
      ]);
      expect(MainsHumNotchPreset.catalog, hasLength(5));

      final notch50 = MainsHumNotchPreset.humNotch50;
      expect(notch50.nameZh, '市电陷波 50 赫兹');
      expect(notch50.nameEn, 'Mains hum notch 50 Hz');
      expect(notch50.fundamentalHz, 50.0);
      expect(notch50.includeOddHarmonics, isFalse);
      expect(notch50.width, 5.0);
      expect(notch50.mix, 1.0);
      expect(notch50.reportsOnly, isFalse);

      final notch60 = MainsHumNotchPreset.humNotch60;
      expect(notch60.nameEn, 'Mains hum notch 60 Hz');
      expect(notch60.fundamentalHz, 60.0);
      expect(notch60.includeOddHarmonics, isFalse);
      expect(notch60.width, 5.0);
      expect(notch60.mix, 1.0);

      final harm50 = MainsHumNotchPreset.humNotch50Harmonics;
      expect(harm50.nameEn, 'Mains hum notch 50 Hz plus odd harmonics');
      expect(harm50.fundamentalHz, 50.0);
      expect(harm50.includeOddHarmonics, isTrue);

      final harm60 = MainsHumNotchPreset.humNotch60Harmonics;
      expect(harm60.nameEn, 'Mains hum notch 60 Hz plus odd harmonics');
      expect(harm60.fundamentalHz, 60.0);
      expect(harm60.includeOddHarmonics, isTrue);

      final report = MainsHumNotchPreset.reportOnly;
      expect(report.nameEn, 'Report Only');
      expect(report.fundamentalHz, 50.0);
      expect(report.includeOddHarmonics, isFalse);
      expect(report.width, 5.0);
      expect(report.mix, 1.0);
      expect(report.reportsOnly, isTrue);

      for (final preset in MainsHumNotchPreset.catalog) {
        expect(MainsHumNotchPreset.byId(preset.id), preset);
        expect(MainsHumNotchPreset.fromId(preset.id.id), preset);
        expect(preset.id.id, isNot('outdoor_wind_rumble'));
        expect(preset.id.id, isNot('rumble_cut_40'));
        expect(preset.id.id, isNot('rumble_cut_80'));
        expect(preset.id.id, isNot('rumble_cut_120'));
        expect(preset.id.id, isNot('hiss_cut_8k'));
        expect(preset.id.id, isNot('hiss_cut_10k'));
        expect(preset.id.id, isNot('hiss_cut_12k'));
        expect(preset.fundamentalHz, isNot(3000.0));
        expect(preset.width, 5.0);
        expect(preset.mix, 1.0);
      }
    });

    test('fromId rejects unknown identifiers including occupied rumble, hiss, and cleanup ids', () {
      expect(
        () => MainsHumNotchPresetId.fromId('outdoor_wind_rumble'),
        throwsArgumentError,
      );
      expect(
        () => MainsHumNotchPreset.fromId('outdoor_wind_rumble'),
        throwsArgumentError,
      );
      for (final id in const [
        'rumble_cut_40',
        'rumble_cut_80',
        'rumble_cut_120',
        'hiss_cut_8k',
        'hiss_cut_10k',
        'hiss_cut_12k',
      ]) {
        expect(() => MainsHumNotchPresetId.fromId(id), throwsArgumentError);
        expect(() => MainsHumNotchPreset.fromId(id), throwsArgumentError);
      }
      expect(
        () => MainsHumNotchPreset.fromId('not-a-preset'),
        throwsArgumentError,
      );
      expect(
        () => MainsHumNotchPreset(
          id: MainsHumNotchPresetId.humNotch50,
          fundamentalHz: 3000,
          includeOddHarmonics: false,
          width: 5.0,
          mix: 1.0,
        ),
        throwsArgumentError,
      );
      expect(
        () => MainsHumNotchPreset.fromJson({
          'id': 'hum_notch_50',
          'nameZh': 'wrong',
          'nameEn': 'Mains hum notch 50 Hz',
          'fundamentalHz': 50.0,
          'includeOddHarmonics': false,
          'width': 5.0,
          'mix': 1.0,
          'reportsOnly': false,
        }),
        throwsArgumentError,
      );
    });
  });

  group('presets compile locked bandreject graphs', () {
    test('hum_notch_50 emits the locked 50 Hz graph with pad mhn_out', () {
      final plan = planner.plan(
        input: bed(),
        presetId: MainsHumNotchPresetId.humNotch50,
      );
      expect(
        plan.filterGraph,
        '[0:a]bandreject=f=50.0:width_type=q:width=5.0:mix=1.0[mhn_out]',
      );
      expect(plan.outputLabel, 'mhn_out');
      expect(plan.appliesBandreject, isTrue);
      expect(plan.appliedFundamentalHz, 50.0);
      expect(plan.requestedFundamentalHz, 50.0);
      expect(plan.appliedIncludeOddHarmonics, isFalse);
      expect(plan.appliedNotchFrequencies, [50.0]);
      expect(plan.appliedWidth, 5.0);
      expect(plan.appliedMix, 1.0);
      expect(plan.expectedOutputDurationSec, 3.0);
      expect(plan.expectedOutputDurationSec, plan.input.durationSec);
      expect(plan.input.sampleRateHz, 48000);
      expect(plan.input.channelCount, 2);
      expect(
        hasWarning(plan, MainsHumNotchWarning.frequencyClampedCode),
        isFalse,
      );
      expectFilterArgs(
        bandrejectStages(plan).single,
        'bandreject',
        MainsHumNotchFilterSpec.bandrejectKeyOrder,
      );
      expectNoForgedDetection(plan);
    });

    test('hum_notch_60 emits the locked 60 Hz graph', () {
      final plan = planner.plan(
        input: bed(),
        presetId: MainsHumNotchPresetId.humNotch60,
      );
      expect(
        plan.filterGraph,
        '[0:a]bandreject=f=60.0:width_type=q:width=5.0:mix=1.0[mhn_out]',
      );
      expect(plan.outputLabel, 'mhn_out');
      expect(plan.appliedFundamentalHz, 60.0);
      expect(plan.appliedNotchFrequencies, [60.0]);
      expect(plan.expectedOutputDurationSec, plan.input.durationSec);
      expectFilterArgs(bandrejectStages(plan).single, 'bandreject', const [
        'f',
        'width_type',
        'width',
        'mix',
      ]);
      expectNoForgedDetection(plan);
    });

    test('hum_notch_50_harmonics emits the locked 50/150/250 chain', () {
      final plan = planner.plan(
        input: bed(),
        presetId: MainsHumNotchPresetId.humNotch50Harmonics,
      );
      expect(
        plan.filterGraph,
        '[0:a]bandreject=f=50.0:width_type=q:width=5.0:mix=1.0,'
        'bandreject=f=150.0:width_type=q:width=5.0:mix=1.0,'
        'bandreject=f=250.0:width_type=q:width=5.0:mix=1.0[mhn_out]',
      );
      expect(plan.outputLabel, 'mhn_out');
      expect(plan.appliedIncludeOddHarmonics, isTrue);
      expect(plan.appliedNotchFrequencies, [50.0, 150.0, 250.0]);
      expect(plan.appliedFundamentalHz, 50.0);
      final stages = bandrejectStages(plan);
      expect(stages, hasLength(3));
      for (final stage in stages) {
        expectFilterArgs(stage, 'bandreject', const [
          'f',
          'width_type',
          'width',
          'mix',
        ]);
      }
      expectNoForgedDetection(plan);
    });

    test('hum_notch_60_harmonics emits the locked 60/180/300 chain', () {
      final plan = planner.plan(
        input: bed(),
        presetId: MainsHumNotchPresetId.humNotch60Harmonics,
      );
      expect(
        plan.filterGraph,
        '[0:a]bandreject=f=60.0:width_type=q:width=5.0:mix=1.0,'
        'bandreject=f=180.0:width_type=q:width=5.0:mix=1.0,'
        'bandreject=f=300.0:width_type=q:width=5.0:mix=1.0[mhn_out]',
      );
      expect(plan.appliedNotchFrequencies, [60.0, 180.0, 300.0]);
      expect(plan.outputLabel, 'mhn_out');
      expectNoForgedDetection(plan);
    });

    test('default plan() without a preset uses hum_notch_50', () {
      final plan = planner.plan(input: bed());
      expect(plan.presetId, MainsHumNotchPresetId.humNotch50);
      expect(
        plan.filterGraph,
        '[0:a]bandreject=f=50.0:width_type=q:width=5.0:mix=1.0[mhn_out]',
      );
    });

    test(
      'input overrides compile a 60 Hz harmonic graph from the 50 preset',
      () {
        final plan = planner.plan(
          input: bed(fundamentalHz: 60, includeOddHarmonics: true),
          presetId: MainsHumNotchPresetId.humNotch50,
        );
        expect(
          plan.filterGraph,
          '[0:a]bandreject=f=60.0:width_type=q:width=5.0:mix=1.0,'
          'bandreject=f=180.0:width_type=q:width=5.0:mix=1.0,'
          'bandreject=f=300.0:width_type=q:width=5.0:mix=1.0[mhn_out]',
        );
        expect(plan.requestedFundamentalHz, 60.0);
        expect(plan.appliedFundamentalHz, 60.0);
        expect(plan.appliedIncludeOddHarmonics, isTrue);
        expectNoForgedDetection(plan);
      },
    );

    test('custom input index is echoed in the compiled pad', () {
      final plan = planner.plan(
        input: bed(inputIndex: 2),
        presetId: MainsHumNotchPresetId.humNotch50,
      );
      expect(
        plan.filterGraph,
        '[2:a]bandreject=f=50.0:width_type=q:width=5.0:mix=1.0[mhn_out]',
      );
      expect(plan.outputLabel, 'mhn_out');
    });
  });

  group('report_only, frequency windows, Nyquist, invalid input, and JSON', () {
    test('report_only emits an empty graph and report_only_no_filter', () {
      final plan = planner.plan(
        input: bed(),
        presetId: MainsHumNotchPresetId.reportOnly,
      );
      expect(plan.filterGraph, isEmpty);
      expect(plan.appliesBandreject, isFalse);
      expect(plan.isReportOnly, isTrue);
      expect(plan.hasError, isFalse);
      expect(plan.appliedFundamentalHz, 0.0);
      expect(plan.requestedFundamentalHz, 50.0);
      expect(plan.preset.fundamentalHz, 50.0);
      expect(plan.preset.includeOddHarmonics, isFalse);
      expect(plan.preset.width, 5.0);
      expect(plan.preset.mix, 1.0);
      expect(plan.appliedWidth, 5.0);
      expect(plan.appliedMix, 1.0);
      expect(plan.appliedNotchFrequencies, isEmpty);
      expect(
        hasWarning(plan, MainsHumNotchWarning.reportOnlyNoFilterCode),
        isTrue,
      );
      expect(plan.expectedOutputDurationSec, plan.input.durationSec);
      expect(plan.filterGraph.contains('bandreject'), isFalse);
      expect(plan.outputLabel, 'mhn_out');
      expectNoForgedDetection(plan);
    });

    test('exact 50.0 and 60.0 do not raise frequency_clamped', () {
      final exact50 = planner.plan(
        input: bed(fundamentalHz: 50.0),
        presetId: MainsHumNotchPresetId.humNotch50,
      );
      expect(exact50.appliedFundamentalHz, 50.0);
      expect(exact50.hasError, isFalse);
      expect(
        hasWarning(exact50, MainsHumNotchWarning.frequencyClampedCode),
        isFalse,
      );

      final exact60 = planner.plan(
        input: bed(fundamentalHz: 60.0),
        presetId: MainsHumNotchPresetId.humNotch60,
      );
      expect(exact60.appliedFundamentalHz, 60.0);
      expect(
        hasWarning(exact60, MainsHumNotchWarning.frequencyClampedCode),
        isFalse,
      );
      expectNoForgedDetection(exact50);
      expectNoForgedDetection(exact60);
    });

    test('in-window but inexact values clamp with frequency_clamped', () {
      for (final requested in <double>[49.0, 49.2, 51.0]) {
        final plan = planner.plan(
          input: bed(fundamentalHz: requested),
          presetId: MainsHumNotchPresetId.humNotch50,
        );
        expect(
          plan.filterGraph,
          '[0:a]bandreject=f=50.0:width_type=q:width=5.0:mix=1.0[mhn_out]',
          reason: 'requested=$requested',
        );
        expect(plan.requestedFundamentalHz, requested);
        expect(plan.appliedFundamentalHz, 50.0);
        expect(plan.hasError, isFalse);
        expect(
          hasWarning(plan, MainsHumNotchWarning.frequencyClampedCode),
          isTrue,
        );
        expectNoForgedDetection(plan);
      }
      for (final requested in <double>[59.0, 60.5, 61.0]) {
        final plan = planner.plan(
          input: bed(fundamentalHz: requested),
          presetId: MainsHumNotchPresetId.humNotch60,
        );
        expect(
          plan.filterGraph,
          '[0:a]bandreject=f=60.0:width_type=q:width=5.0:mix=1.0[mhn_out]',
          reason: 'requested=$requested',
        );
        expect(plan.appliedFundamentalHz, 60.0);
        expect(
          hasWarning(plan, MainsHumNotchWarning.frequencyClampedCode),
          isTrue,
        );
        expectNoForgedDetection(plan);
      }
    });

    test('out-of-window 3000, 55, 0, and non-finite values return invalid_mains_frequency', () {
      for (final requested in <double>[
        0,
        40,
        55,
        80,
        500,
        3000,
        -5,
        double.nan,
        double.infinity,
      ]) {
        final plan = planner.plan(
          input: bed(fundamentalHz: requested),
          presetId: MainsHumNotchPresetId.humNotch50,
        );
        expect(plan.filterGraph, isEmpty, reason: 'requested=$requested');
        expect(plan.hasError, isTrue);
        expect(plan.errorCode, MainsHumNotchError.invalidMainsFrequencyCode);
        expect(plan.appliesBandreject, isFalse);
        expect(plan.appliedFundamentalHz, 0.0);
        expect(plan.appliedNotchFrequencies, isEmpty);
        expect(plan.filterGraph.contains('bandreject'), isFalse);
        expect(emitsFfmpegDefaultFrequency(plan.filterGraph), isFalse);
        expect(emitsBareDefaultBandreject(plan.filterGraph), isFalse);
        expectNoForbidden(plan.filterGraph);
      }
    });

    test('fundamental at or above Nyquist returns frequency_above_nyquist', () {
      final atNyquist = planner.plan(
        input: bed(sampleRateHz: 100, fundamentalHz: 50),
        presetId: MainsHumNotchPresetId.humNotch50,
      );
      expect(atNyquist.filterGraph, isEmpty);
      expect(atNyquist.hasError, isTrue);
      expect(atNyquist.errorCode, MainsHumNotchError.frequencyAboveNyquistCode);
      expect(atNyquist.appliedNotchFrequencies, isEmpty);
      expect(atNyquist.filterGraph.contains('bandreject'), isFalse);

      final below = planner.plan(
        input: bed(sampleRateHz: 80, fundamentalHz: 50),
        presetId: MainsHumNotchPresetId.humNotch50Harmonics,
      );
      expect(below.filterGraph, isEmpty);
      expect(below.errorCode, MainsHumNotchError.frequencyAboveNyquistCode);
      expect(emitsFfmpegDefaultFrequency(below.filterGraph), isFalse);
    });

    test('harmonics at or above Nyquist are omitted with a warning', () {
      final plan50 = planner.plan(
        input: bed(sampleRateHz: 200),
        presetId: MainsHumNotchPresetId.humNotch50Harmonics,
      );
      expect(
        plan50.filterGraph,
        '[0:a]bandreject=f=50.0:width_type=q:width=5.0:mix=1.0[mhn_out]',
      );
      expect(plan50.hasError, isFalse);
      expect(plan50.appliedFundamentalHz, 50.0);
      expect(plan50.appliedNotchFrequencies, [50.0]);
      expect(
        hasWarning(plan50, MainsHumNotchWarning.harmonicAboveNyquistCode),
        isTrue,
      );
      expect(plan50.filterGraph.contains('f=150'), isFalse);
      expect(plan50.filterGraph.contains('f=250'), isFalse);
      expect(emitsFfmpegDefaultFrequency(plan50.filterGraph), isFalse);
      expectNoForgedDetection(plan50);

      final plan60 = planner.plan(
        input: bed(sampleRateHz: 400),
        presetId: MainsHumNotchPresetId.humNotch60Harmonics,
      );
      expect(
        plan60.filterGraph,
        '[0:a]bandreject=f=60.0:width_type=q:width=5.0:mix=1.0,'
        'bandreject=f=180.0:width_type=q:width=5.0:mix=1.0[mhn_out]',
      );
      expect(plan60.appliedNotchFrequencies, [60.0, 180.0]);
      expect(
        hasWarning(plan60, MainsHumNotchWarning.harmonicAboveNyquistCode),
        isTrue,
      );
      expect(plan60.filterGraph.contains('f=300'), isFalse);
      expectNoForgedDetection(plan60);
    });

    test('invalid session geometry returns empty graph plus a clear error', () {
      final badRate = planner.plan(
        input: bed(sampleRateHz: 0),
        presetId: MainsHumNotchPresetId.humNotch50,
      );
      expect(badRate.filterGraph, isEmpty);
      expect(badRate.errorCode, MainsHumNotchError.invalidSampleRateCode);

      final negativeRate = planner.plan(
        input: bed(sampleRateHz: -48),
        presetId: MainsHumNotchPresetId.humNotch50,
      );
      expect(negativeRate.filterGraph, isEmpty);
      expect(negativeRate.errorCode, MainsHumNotchError.invalidSampleRateCode);

      final badChannels = planner.plan(
        input: bed(channelCount: 0),
        presetId: MainsHumNotchPresetId.humNotch50,
      );
      expect(badChannels.filterGraph, isEmpty);
      expect(badChannels.errorCode, MainsHumNotchError.invalidChannelCountCode);

      final badDuration = planner.plan(
        input: bed(durationSec: 0),
        presetId: MainsHumNotchPresetId.humNotch50,
      );
      expect(badDuration.filterGraph, isEmpty);
      expect(badDuration.errorCode, MainsHumNotchError.invalidDurationCode);

      final badIndex = planner.plan(
        input: bed(inputIndex: -1),
        presetId: MainsHumNotchPresetId.humNotch50,
      );
      expect(badIndex.filterGraph, isEmpty);
      expect(badIndex.errorCode, MainsHumNotchError.invalidInputIndexCode);
    });

    test(
      'duration, rate, and channels are echoed on apply and report_only',
      () {
        for (final id in MainsHumNotchPresetId.catalog) {
          final plan = planner.plan(
            input: bed(durationSec: 3.0, sampleRateHz: 48000, channelCount: 2),
            presetId: id,
          );
          expect(plan.expectedOutputDurationSec, 3.0, reason: id.id);
          expect(plan.expectedOutputDurationSec, plan.input.durationSec);
          expect(plan.input.sampleRateHz, 48000);
          expect(plan.input.channelCount, 2);
        }
      },
    );

    test('never emits forbidden filters, 3000 Hz default, or occupied ids', () {
      final plans = <MainsHumNotchPlan>[
        planner.plan(input: bed(), presetId: MainsHumNotchPresetId.humNotch50),
        planner.plan(input: bed(), presetId: MainsHumNotchPresetId.humNotch60),
        planner.plan(
          input: bed(),
          presetId: MainsHumNotchPresetId.humNotch50Harmonics,
        ),
        planner.plan(
          input: bed(),
          presetId: MainsHumNotchPresetId.humNotch60Harmonics,
        ),
        planner.plan(input: bed(), presetId: MainsHumNotchPresetId.reportOnly),
        planner.plan(input: bed(fundamentalHz: 3000)),
        planner.plan(input: bed(fundamentalHz: 55)),
        planner.plan(input: bed(fundamentalHz: 0)),
        planner.plan(input: bed(fundamentalHz: 49.0)),
        planner.plan(
          input: bed(sampleRateHz: 200),
          presetId: MainsHumNotchPresetId.humNotch50Harmonics,
        ),
        planner.plan(input: bed(sampleRateHz: 100)),
      ];
      for (final plan in plans) {
        expectNoForbidden(plan.filterGraph);
        expect(isForbiddenPresetId(plan.preset.id.id), isFalse);
        expect(plan.outputLabel, 'mhn_out');
        if (plan.appliesBandreject) {
          expect(emitsFfmpegDefaultFrequency(plan.filterGraph), isFalse);
          expect(emitsBareDefaultBandreject(plan.filterGraph), isFalse);
          expect(plan.appliedFundamentalHz, isNot(3000.0));
          expect(
            plan.appliedFundamentalHz == 50.0 ||
                plan.appliedFundamentalHz == 60.0,
            isTrue,
          );
          expect(plan.filterGraph.contains('width_type=q'), isTrue);
          expect(plan.filterGraph.contains('width=5.0'), isTrue);
          expect(plan.filterGraph.contains('mix=1.0'), isTrue);
        }
      }
    });

    test('plans, presets, inputs, warnings and errors round-trip', () {
      final apply = planner.plan(
        input: bed(durationSec: 3.0, fundamentalHz: 49.2),
        presetId: MainsHumNotchPresetId.humNotch50,
      );
      expectCanonicalRoundTrip(
        apply,
        (value) => value.toCanonicalJson(),
        MainsHumNotchPlan.fromJson,
        MainsHumNotchPlan.jsonKeys,
      );
      expectCanonicalRoundTrip(
        apply.preset,
        (value) => value.toCanonicalJson(),
        MainsHumNotchPreset.fromJson,
        MainsHumNotchPreset.jsonKeys,
      );
      expectCanonicalRoundTrip(
        apply.input,
        (value) => value.toCanonicalJson(),
        MainsHumNotchInput.fromJson,
        MainsHumNotchInput.jsonKeys,
      );
      expectCanonicalRoundTrip(
        apply.warnings.first,
        (value) => value.toCanonicalJson(),
        MainsHumNotchWarning.fromJson,
        MainsHumNotchWarning.jsonKeys,
      );

      final report = planner.plan(
        input: bed(),
        presetId: MainsHumNotchPresetId.reportOnly,
      );
      expectCanonicalRoundTrip(
        report,
        (value) => value.toCanonicalJson(),
        MainsHumNotchPlan.fromJson,
        MainsHumNotchPlan.jsonKeys,
      );

      final invalid = planner.plan(
        input: bed(fundamentalHz: 3000),
        presetId: MainsHumNotchPresetId.humNotch50,
      );
      expectCanonicalRoundTrip(
        invalid,
        (value) => value.toCanonicalJson(),
        MainsHumNotchPlan.fromJson,
        MainsHumNotchPlan.jsonKeys,
      );
      expectCanonicalRoundTrip(
        invalid.error!,
        (value) => value.toCanonicalJson(),
        MainsHumNotchError.fromJson,
        MainsHumNotchError.jsonKeys,
      );

      final harmonics = planner.plan(
        input: bed(sampleRateHz: 200),
        presetId: MainsHumNotchPresetId.humNotch50Harmonics,
      );
      expectCanonicalRoundTrip(
        harmonics,
        (value) => value.toCanonicalJson(),
        MainsHumNotchPlan.fromJson,
        MainsHumNotchPlan.jsonKeys,
      );
      expect(
        harmonics.warnings.first.code,
        MainsHumNotchWarning.harmonicAboveNyquistCode,
      );

      final nyquist = planner.plan(
        input: bed(sampleRateHz: 100),
        presetId: MainsHumNotchPresetId.humNotch50,
      );
      expectCanonicalRoundTrip(
        nyquist,
        (value) => value.toCanonicalJson(),
        MainsHumNotchPlan.fromJson,
        MainsHumNotchPlan.jsonKeys,
      );
      expect(nyquist.errorCode, MainsHumNotchError.frequencyAboveNyquistCode);
    });
  });
}
