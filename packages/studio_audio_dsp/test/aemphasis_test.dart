/// Phase 32.04 standalone de-emphasis planner tests.
/// Web-safe: no dart:io.
library;

import 'dart:convert';

import 'package:studio_audio_dsp/src/aemphasis/aemphasis_units.dart';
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

bool hasWarning(AemphasisPlan plan, String code) {
  return plan.warnings.any((warning) => warning.code == code);
}

AemphasisInput bed({
  double durationSec = 3.0,
  int sampleRateHz = 48000,
  int channelCount = 2,
  int inputIndex = 0,
  String? type,
  String? mode,
}) {
  return AemphasisInput(
    durationSec: durationSec,
    sampleRateHz: sampleRateHz,
    channelCount: channelCount,
    inputIndex: inputIndex,
    type: type,
    mode: mode,
  );
}

void expectNoForbidden(String graph) {
  expect(graph.contains('highpass'), isFalse, reason: graph);
  expect(graph.contains('lowpass'), isFalse, reason: graph);
  expect(graph.contains('treble'), isFalse, reason: graph);
  expect(graph.contains('bass'), isFalse, reason: graph);
  expect(graph.contains('equalizer'), isFalse, reason: graph);
  expect(graph.contains('firequalizer'), isFalse, reason: graph);
  expect(graph.contains('bandreject'), isFalse, reason: graph);
  expect(graph.contains('asubcut'), isFalse, reason: graph);
  expect(graph.contains('loudnorm'), isFalse, reason: graph);
  expect(graph.contains('dialoguenhance'), isFalse, reason: graph);
  expect(graph.contains('adeclick'), isFalse, reason: graph);
  expect(graph.contains('adeclip'), isFalse, reason: graph);
  expect(graph.contains('acrossfade'), isFalse, reason: graph);
  expect(graph.contains('afade'), isFalse, reason: graph);
  expect(graph.contains('adelay'), isFalse, reason: graph);
  expect(graph.contains('aloop'), isFalse, reason: graph);
  expect(graph.contains('anoisesrc'), isFalse, reason: graph);
  expect(graph.contains('enable='), isFalse, reason: graph);
  expect(graph.contains('level_in'), isFalse, reason: graph);
  expect(graph.contains('level_out'), isFalse, reason: graph);
  expect(graph.contains('[rhp_out]'), isFalse, reason: graph);
  expect(graph.contains('[hlp_out]'), isFalse, reason: graph);
  expect(graph.contains('[mhn_out]'), isFalse, reason: graph);
  expect(graph.contains('outdoor_wind_rumble'), isFalse, reason: graph);
  expect(graph.contains('rumble_cut_'), isFalse, reason: graph);
  expect(graph.contains('hiss_cut_'), isFalse, reason: graph);
  expect(graph.contains('hum_notch_'), isFalse, reason: graph);
  expect(emitsBareAemphasis(graph), isFalse, reason: graph);
  expect(graph.contains('DialogueCleanup'), isFalse, reason: graph);
  expect(graph.contains('RumbleHighpass'), isFalse, reason: graph);
  expect(graph.contains('HissLowpass'), isFalse, reason: graph);
  expect(graph.contains('MainsHumNotch'), isFalse, reason: graph);
}

void expectNoForgedDetection(AemphasisPlan plan) {
  expectNoForbidden(plan.filterGraph);
  final encoded = plan.toCanonicalJson();
  expect(encoded.contains('detectedEmphasis'), isFalse, reason: encoded);
  expect(encoded.contains('detected_emphasis'), isFalse, reason: encoded);
  expect(encoded.contains('forged'), isFalse, reason: encoded);
  expect(encoded.contains('outdoor_wind_rumble'), isFalse, reason: encoded);
  expect(encoded.contains('rumble_cut_40'), isFalse, reason: encoded);
  expect(encoded.contains('hiss_cut_8k'), isFalse, reason: encoded);
  expect(encoded.contains('hum_notch_50'), isFalse, reason: encoded);
  expect(plan.filterGraph.contains('enable='), isFalse);
  expect(plan.filterGraph.contains('aemphasis='), plan.appliesAemphasis);
  expect(plan.outputLabel, 'aem_out');
  if (!plan.appliesAemphasis) {
    expect(plan.filterGraph.contains('aemphasis'), isFalse);
  }
}

void main() {
  const planner = AemphasisPlanner();

  group('AemphasisPreset catalog', () {
    test('exposes five stable snake_case presets with documented defaults', () {
      expect(AemphasisPresetId.catalog, hasLength(5));
      expect(AemphasisPresetId.catalog.map((id) => id.id).toList(), [
        'deemph_cd',
        'deemph_riaa',
        'deemph_75fm',
        'deemph_50fm',
        'report_only',
      ]);
      expect(AemphasisPreset.catalog, hasLength(5));

      final cd = AemphasisPreset.deemphCd;
      expect(cd.nameZh, '去加重 CD');
      expect(cd.nameEn, 'De-emphasis CD');
      expect(cd.type, 'cd');
      expect(cd.mode, 'reproduction');
      expect(cd.reportsOnly, isFalse);

      final riaa = AemphasisPreset.deemphRiaa;
      expect(riaa.nameEn, 'De-emphasis RIAA');
      expect(riaa.type, 'riaa');
      expect(riaa.mode, 'reproduction');

      final fm75 = AemphasisPreset.deemph75fm;
      expect(fm75.nameEn, 'De-emphasis 75 µs FM');
      expect(fm75.type, '75fm');
      expect(fm75.mode, 'reproduction');

      final fm50 = AemphasisPreset.deemph50fm;
      expect(fm50.nameEn, 'De-emphasis 50 µs FM');
      expect(fm50.type, '50fm');
      expect(fm50.mode, 'reproduction');

      final report = AemphasisPreset.reportOnly;
      expect(report.nameEn, 'Report Only');
      expect(report.type, 'cd');
      expect(report.mode, 'reproduction');
      expect(report.reportsOnly, isTrue);

      for (final preset in AemphasisPreset.catalog) {
        expect(AemphasisPreset.byId(preset.id), preset);
        expect(AemphasisPreset.fromId(preset.id.id), preset);
        expect(isForbiddenPresetId(preset.id.id), isFalse);
        expect(preset.mode, isNot('production'));
        if (!preset.reportsOnly) {
          expect(preset.mode, 'reproduction');
          expect(isAcceptedApplyType(preset.type), isTrue);
        }
      }
    });

    test('fromId rejects unknown identifiers including occupied rumble, hiss, hum, and cleanup ids', () {
      for (final id in const [
        'outdoor_wind_rumble',
        'rumble_cut_40',
        'rumble_cut_80',
        'rumble_cut_120',
        'hiss_cut_8k',
        'hiss_cut_10k',
        'hiss_cut_12k',
        'hum_notch_50',
        'hum_notch_60',
        'hum_notch_50_harmonics',
        'hum_notch_60_harmonics',
        'not-a-preset',
      ]) {
        expect(() => AemphasisPresetId.fromId(id), throwsArgumentError);
        expect(() => AemphasisPreset.fromId(id), throwsArgumentError);
      }
      expect(
        () => AemphasisPreset(
          id: AemphasisPresetId.deemphCd,
          type: 'col',
          mode: 'reproduction',
        ),
        throwsArgumentError,
      );
      expect(
        () => AemphasisPreset(
          id: AemphasisPresetId.deemphCd,
          type: 'cd',
          mode: 'production',
        ),
        throwsArgumentError,
      );
      expect(
        () => AemphasisPreset.fromJson({
          'id': 'deemph_cd',
          'nameZh': 'wrong',
          'nameEn': 'De-emphasis CD',
          'type': 'cd',
          'mode': 'reproduction',
          'reportsOnly': false,
        }),
        throwsArgumentError,
      );
    });
  });

  group('presets compile locked aemphasis graphs', () {
    test('deemph_cd emits the locked CD graph with pad aem_out', () {
      final plan = planner.plan(
        input: bed(),
        presetId: AemphasisPresetId.deemphCd,
      );
      expect(
        plan.filterGraph,
        '[0:a]aemphasis=mode=reproduction:type=cd[aem_out]',
      );
      expect(plan.outputLabel, 'aem_out');
      expect(plan.appliesAemphasis, isTrue);
      expect(plan.hasError, isFalse);
      expect(plan.appliedType, 'cd');
      expect(plan.appliedMode, 'reproduction');
      expect(plan.requestedType, 'cd');
      expect(plan.requestedMode, 'reproduction');
      expectFilterArgs(
        plan.filterGraph.substring(
          plan.filterGraph.indexOf(']') + 1,
          plan.filterGraph.lastIndexOf('['),
        ),
        'aemphasis',
        AemphasisFilterSpec.aemphasisKeyOrder,
      );
      expectNoForgedDetection(plan);
    });

    test('deemph_riaa emits the locked RIAA graph', () {
      final plan = planner.plan(
        input: bed(),
        presetId: AemphasisPresetId.deemphRiaa,
      );
      expect(
        plan.filterGraph,
        '[0:a]aemphasis=mode=reproduction:type=riaa[aem_out]',
      );
      expect(plan.appliedType, 'riaa');
      expect(plan.appliedMode, 'reproduction');
      expectNoForgedDetection(plan);
    });

    test('deemph_75fm emits the locked 75fm graph', () {
      final plan = planner.plan(
        input: bed(),
        presetId: AemphasisPresetId.deemph75fm,
      );
      expect(
        plan.filterGraph,
        '[0:a]aemphasis=mode=reproduction:type=75fm[aem_out]',
      );
      expect(plan.appliedType, '75fm');
      expectNoForgedDetection(plan);
    });

    test('deemph_50fm emits the locked 50fm graph', () {
      final plan = planner.plan(
        input: bed(),
        presetId: AemphasisPresetId.deemph50fm,
      );
      expect(
        plan.filterGraph,
        '[0:a]aemphasis=mode=reproduction:type=50fm[aem_out]',
      );
      expect(plan.appliedType, '50fm');
      expectNoForgedDetection(plan);
    });

    test('default plan() without a preset uses deemph_cd', () {
      final plan = planner.plan(input: bed());
      expect(plan.presetId, AemphasisPresetId.deemphCd);
      expect(
        plan.filterGraph,
        '[0:a]aemphasis=mode=reproduction:type=cd[aem_out]',
      );
    });

    test('input overrides compile a declared type/mode pair', () {
      final plan = planner.plan(
        input: bed(type: 'riaa', mode: 'reproduction'),
        presetId: AemphasisPresetId.deemphCd,
      );
      expect(
        plan.filterGraph,
        '[0:a]aemphasis=mode=reproduction:type=riaa[aem_out]',
      );
      expect(plan.requestedType, 'riaa');
      expect(plan.appliedType, 'riaa');
      expect(plan.appliedMode, 'reproduction');
      expectNoForgedDetection(plan);
    });

    test('custom input index is echoed in the compiled pad', () {
      final plan = planner.plan(
        input: bed(inputIndex: 2),
        presetId: AemphasisPresetId.deemphCd,
      );
      expect(
        plan.filterGraph,
        '[2:a]aemphasis=mode=reproduction:type=cd[aem_out]',
      );
      expect(plan.outputLabel, 'aem_out');
    });
  });

  group('report_only, type/mode policy, invalid input, and JSON', () {
    test('report_only emits an empty graph, report_only_no_filter, and no aemphasis string', () {
      final plan = planner.plan(
        input: bed(),
        presetId: AemphasisPresetId.reportOnly,
      );
      expect(plan.filterGraph, isEmpty);
      expect(plan.appliesAemphasis, isFalse);
      expect(plan.isReportOnly, isTrue);
      expect(plan.hasError, isFalse);
      expect(plan.appliedType, 'cd');
      expect(plan.appliedMode, 'reproduction');
      expect(plan.requestedType, 'cd');
      expect(plan.requestedMode, 'reproduction');
      expect(plan.preset.type, 'cd');
      expect(plan.preset.mode, 'reproduction');
      expect(hasWarning(plan, AemphasisWarning.reportOnlyNoFilterCode), isTrue);
      expect(plan.expectedOutputDurationSec, plan.input.durationSec);
      expect(plan.filterGraph.contains('aemphasis'), isFalse);
      expect(plan.outputLabel, 'aem_out');
      expectNoForgedDetection(plan);
    });

    test(
      'report_only echoes a declared type/mode without emitting a filter',
      () {
        final plan = planner.plan(
          input: bed(type: '75fm', mode: 'reproduction'),
          presetId: AemphasisPresetId.reportOnly,
        );
        expect(plan.filterGraph, isEmpty);
        expect(plan.filterGraph.contains('aemphasis'), isFalse);
        expect(plan.appliedType, '75fm');
        expect(plan.appliedMode, 'reproduction');
        expect(
          hasWarning(plan, AemphasisWarning.reportOnlyNoFilterCode),
          isTrue,
        );
        expectNoForgedDetection(plan);
      },
    );

    test('unknown types return invalidEmphasisType and an empty graph', () {
      for (final requested in const [
        'col',
        'emi',
        'bsi',
        '50kf',
        '75kf',
        '',
        '  ',
        'cd-typo',
        'CD',
      ]) {
        final plan = planner.plan(
          input: bed(type: requested, mode: 'reproduction'),
          presetId: AemphasisPresetId.deemphCd,
        );
        expect(plan.filterGraph, isEmpty, reason: 'type=$requested');
        expect(plan.hasError, isTrue);
        expect(plan.errorCode, AemphasisError.invalidEmphasisTypeCode);
        expect(plan.appliesAemphasis, isFalse);
        expect(plan.appliedType, isEmpty);
        expect(plan.filterGraph.contains('aemphasis'), isFalse);
        expect(emitsBareAemphasis(plan.filterGraph), isFalse);
        expectNoForbidden(plan.filterGraph);
      }
    });

    test(
      'missing or insufficient type/mode returns insufficientEmphasisSpec',
      () {
        final missingMode = planner.plan(
          input: bed(type: 'cd'),
          presetId: AemphasisPresetId.deemphCd,
        );
        expect(missingMode.filterGraph, isEmpty);
        expect(missingMode.hasError, isTrue);
        expect(
          missingMode.errorCode,
          AemphasisError.insufficientEmphasisSpecCode,
        );
        expect(missingMode.filterGraph.contains('aemphasis'), isFalse);

        final blankMode = planner.plan(
          input: bed(type: 'cd', mode: ''),
          presetId: AemphasisPresetId.deemphRiaa,
        );
        expect(blankMode.filterGraph, isEmpty);
        expect(
          blankMode.errorCode,
          AemphasisError.insufficientEmphasisSpecCode,
        );

        final unknownMode = planner.plan(
          input: bed(type: 'cd', mode: 'preview'),
          presetId: AemphasisPresetId.deemphCd,
        );
        expect(unknownMode.filterGraph, isEmpty);
        expect(
          unknownMode.errorCode,
          AemphasisError.insufficientEmphasisSpecCode,
        );
        expectNoForbidden(missingMode.filterGraph);
        expectNoForbidden(blankMode.filterGraph);
        expectNoForbidden(unknownMode.filterGraph);
      },
    );

    test('explicit production mode returns production_mode_unsupported and an empty graph', () {
      final plan = planner.plan(
        input: bed(type: 'cd', mode: 'production'),
        presetId: AemphasisPresetId.deemphCd,
      );
      expect(plan.filterGraph, isEmpty);
      expect(plan.hasError, isTrue);
      expect(plan.errorCode, AemphasisError.productionModeUnsupportedCode);
      expect(plan.appliesAemphasis, isFalse);
      expect(plan.filterGraph.contains('aemphasis'), isFalse);
      expect(plan.filterGraph.contains('production'), isFalse);
      expect(plan.requestedMode, 'production');
      expect(plan.appliedMode, isEmpty);
      expectNoForgedDetection(plan);
    });

    test('invalid session geometry returns empty graph plus a clear error', () {
      final badRate = planner.plan(
        input: bed(sampleRateHz: 0),
        presetId: AemphasisPresetId.deemphCd,
      );
      expect(badRate.filterGraph, isEmpty);
      expect(badRate.errorCode, AemphasisError.invalidSampleRateCode);

      final negativeRate = planner.plan(
        input: bed(sampleRateHz: -48),
        presetId: AemphasisPresetId.deemphCd,
      );
      expect(negativeRate.filterGraph, isEmpty);
      expect(negativeRate.errorCode, AemphasisError.invalidSampleRateCode);

      final badChannels = planner.plan(
        input: bed(channelCount: 0),
        presetId: AemphasisPresetId.deemphCd,
      );
      expect(badChannels.filterGraph, isEmpty);
      expect(badChannels.errorCode, AemphasisError.invalidChannelCountCode);

      final badDuration = planner.plan(
        input: bed(durationSec: 0),
        presetId: AemphasisPresetId.deemphCd,
      );
      expect(badDuration.filterGraph, isEmpty);
      expect(badDuration.errorCode, AemphasisError.invalidDurationCode);

      final badIndex = planner.plan(
        input: bed(inputIndex: -1),
        presetId: AemphasisPresetId.deemphCd,
      );
      expect(badIndex.filterGraph, isEmpty);
      expect(badIndex.errorCode, AemphasisError.invalidInputIndexCode);
    });

    test(
      'duration, rate, and channels are echoed on apply and report_only',
      () {
        for (final id in AemphasisPresetId.catalog) {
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

    test('never emits forbidden filters, bare aemphasis, or occupied ids', () {
      final plans = <AemphasisPlan>[
        planner.plan(input: bed(), presetId: AemphasisPresetId.deemphCd),
        planner.plan(input: bed(), presetId: AemphasisPresetId.deemphRiaa),
        planner.plan(input: bed(), presetId: AemphasisPresetId.deemph75fm),
        planner.plan(input: bed(), presetId: AemphasisPresetId.deemph50fm),
        planner.plan(input: bed(), presetId: AemphasisPresetId.reportOnly),
        planner.plan(
          input: bed(type: 'col', mode: 'reproduction'),
        ),
        planner.plan(
          input: bed(type: 'cd', mode: 'production'),
        ),
        planner.plan(input: bed(type: 'cd')),
        planner.plan(input: bed(sampleRateHz: 0)),
      ];
      for (final plan in plans) {
        expectNoForbidden(plan.filterGraph);
        expect(isForbiddenPresetId(plan.preset.id.id), isFalse);
        expect(plan.outputLabel, 'aem_out');
        if (plan.appliesAemphasis) {
          expect(emitsBareAemphasis(plan.filterGraph), isFalse);
          expect(plan.appliedMode, 'reproduction');
          expect(isAcceptedApplyType(plan.appliedType), isTrue);
          expect(plan.filterGraph.contains('mode=reproduction'), isTrue);
          expect(plan.filterGraph.contains('type='), isTrue);
          expect(plan.filterGraph.contains('enable='), isFalse);
          expect(plan.filterGraph.endsWith('[aem_out]'), isTrue);
        } else {
          expect(plan.filterGraph.contains('aemphasis'), isFalse);
        }
      }
    });

    test('plans, presets, inputs, warnings and errors round-trip', () {
      final apply = planner.plan(
        input: bed(durationSec: 3.0),
        presetId: AemphasisPresetId.deemphCd,
      );
      expectCanonicalRoundTrip(
        apply,
        (value) => value.toCanonicalJson(),
        AemphasisPlan.fromJson,
        AemphasisPlan.jsonKeys,
      );
      expectCanonicalRoundTrip(
        apply.preset,
        (value) => value.toCanonicalJson(),
        AemphasisPreset.fromJson,
        AemphasisPreset.jsonKeys,
      );
      expectCanonicalRoundTrip(
        apply.input,
        (value) => value.toCanonicalJson(),
        AemphasisInput.fromJson,
        AemphasisInput.jsonKeys,
      );

      final report = planner.plan(
        input: bed(),
        presetId: AemphasisPresetId.reportOnly,
      );
      expectCanonicalRoundTrip(
        report,
        (value) => value.toCanonicalJson(),
        AemphasisPlan.fromJson,
        AemphasisPlan.jsonKeys,
      );
      expectCanonicalRoundTrip(
        report.warnings.first,
        (value) => value.toCanonicalJson(),
        AemphasisWarning.fromJson,
        AemphasisWarning.jsonKeys,
      );

      final invalid = planner.plan(
        input: bed(type: 'col', mode: 'reproduction'),
        presetId: AemphasisPresetId.deemphCd,
      );
      expectCanonicalRoundTrip(
        invalid,
        (value) => value.toCanonicalJson(),
        AemphasisPlan.fromJson,
        AemphasisPlan.jsonKeys,
      );
      expectCanonicalRoundTrip(
        invalid.error!,
        (value) => value.toCanonicalJson(),
        AemphasisError.fromJson,
        AemphasisError.jsonKeys,
      );

      final missing = planner.plan(
        input: bed(type: 'cd'),
        presetId: AemphasisPresetId.deemphCd,
      );
      expectCanonicalRoundTrip(
        missing,
        (value) => value.toCanonicalJson(),
        AemphasisPlan.fromJson,
        AemphasisPlan.jsonKeys,
      );
      expect(missing.errorCode, AemphasisError.insufficientEmphasisSpecCode);

      final production = planner.plan(
        input: bed(type: 'cd', mode: 'production'),
        presetId: AemphasisPresetId.deemphCd,
      );
      expectCanonicalRoundTrip(
        production,
        (value) => value.toCanonicalJson(),
        AemphasisPlan.fromJson,
        AemphasisPlan.jsonKeys,
      );
      expect(
        production.errorCode,
        AemphasisError.productionModeUnsupportedCode,
      );
    });

    test('sample-count cap is JavaScript-safe', () {
      expect(aemphasisSampleCountMax, (1 << 53) - 1);
    });
  });
}
