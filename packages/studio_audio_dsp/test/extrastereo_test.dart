/// Phase 33.04 standalone stereo-widen planner tests.
/// Web-safe: no dart:io.
library;

import 'dart:convert';

import 'package:studio_audio_dsp/src/extrastereo/extrastereo_units.dart';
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

bool hasWarning(ExtrastereoPlan plan, String code) {
  return plan.warnings.any((warning) => warning.code == code);
}

ExtrastereoInput bed({
  double durationSec = 3.0,
  int sampleRateHz = 48000,
  int channelCount = 2,
  int inputIndex = 0,
  double? m,
}) {
  return ExtrastereoInput(
    durationSec: durationSec,
    sampleRateHz: sampleRateHz,
    channelCount: channelCount,
    inputIndex: inputIndex,
    m: m,
  );
}

void expectNoForbidden(String graph) {
  expect(graph.contains('stereowiden'), isFalse, reason: graph);
  expect(graph.contains('crossfeed'), isFalse, reason: graph);
  expect(graph.contains('bs2b'), isFalse, reason: graph);
  expect(graph.contains('stereotools'), isFalse, reason: graph);
  expect(graph.contains('dialoguenhance'), isFalse, reason: graph);
  expect(graph.contains('aemphasis'), isFalse, reason: graph);
  expect(graph.contains('highpass'), isFalse, reason: graph);
  expect(graph.contains('lowpass'), isFalse, reason: graph);
  expect(graph.contains('bandreject'), isFalse, reason: graph);
  expect(graph.contains('treble'), isFalse, reason: graph);
  expect(graph.contains('bass'), isFalse, reason: graph);
  expect(graph.contains('equalizer'), isFalse, reason: graph);
  expect(graph.contains('firequalizer'), isFalse, reason: graph);
  expect(graph.contains('asubcut'), isFalse, reason: graph);
  expect(graph.contains('loudnorm'), isFalse, reason: graph);
  expect(graph.contains('adeclick'), isFalse, reason: graph);
  expect(graph.contains('adeclip'), isFalse, reason: graph);
  expect(graph.contains('acrossfade'), isFalse, reason: graph);
  expect(graph.contains('afade'), isFalse, reason: graph);
  expect(graph.contains('adelay'), isFalse, reason: graph);
  expect(graph.contains('aloop'), isFalse, reason: graph);
  expect(graph.contains('anoisesrc'), isFalse, reason: graph);
  expect(graph.contains('enable='), isFalse, reason: graph);
  expect(graph.contains('c=true'), isFalse, reason: graph);
  expect(graph.contains('[aem_out]'), isFalse, reason: graph);
  expect(graph.contains('[rhp_out]'), isFalse, reason: graph);
  expect(graph.contains('[hlp_out]'), isFalse, reason: graph);
  expect(graph.contains('[mhn_out]'), isFalse, reason: graph);
  expect(graph.contains('outdoor_wind_rumble'), isFalse, reason: graph);
  expect(graph.contains('rumble_cut_'), isFalse, reason: graph);
  expect(graph.contains('hiss_cut_'), isFalse, reason: graph);
  expect(graph.contains('hum_notch_'), isFalse, reason: graph);
  expect(graph.contains('deemph_'), isFalse, reason: graph);
  expect(emitsBareExtrastereo(graph), isFalse, reason: graph);
  expect(graph.contains('DialogueCleanup'), isFalse, reason: graph);
  expect(graph.contains('AemphasisPlanner'), isFalse, reason: graph);
  expect(graph.contains('RumbleHighpass'), isFalse, reason: graph);
  expect(graph.contains('HissLowpass'), isFalse, reason: graph);
  expect(graph.contains('MainsHumNotch'), isFalse, reason: graph);
}

void expectNoForgedDetection(ExtrastereoPlan plan) {
  expectNoForbidden(plan.filterGraph);
  final encoded = plan.toCanonicalJson();
  expect(encoded.contains('detectedWiden'), isFalse, reason: encoded);
  expect(encoded.contains('detected_widen'), isFalse, reason: encoded);
  expect(encoded.contains('forged'), isFalse, reason: encoded);
  expect(encoded.contains('outdoor_wind_rumble'), isFalse, reason: encoded);
  expect(encoded.contains('deemph_cd'), isFalse, reason: encoded);
  expect(encoded.contains('rumble_cut_40'), isFalse, reason: encoded);
  expect(encoded.contains('hiss_cut_8k'), isFalse, reason: encoded);
  expect(encoded.contains('hum_notch_50'), isFalse, reason: encoded);
  expect(plan.filterGraph.contains('enable='), isFalse);
  expect(plan.filterGraph.contains('extrastereo='), plan.appliesExtrastereo);
  expect(plan.outputLabel, 'es_out');
  if (!plan.appliesExtrastereo) {
    expect(plan.filterGraph.contains('extrastereo'), isFalse);
  }
}

void main() {
  const planner = ExtrastereoPlanner();

  group('ExtrastereoPreset catalog', () {
    test('exposes three stable snake_case presets with documented defaults', () {
      expect(ExtrastereoPresetId.catalog, hasLength(3));
      expect(ExtrastereoPresetId.catalog.map((id) => id.id).toList(), [
        'stereo_widen_mild',
        'stereo_widen_strong',
        'report_only',
      ]);
      expect(ExtrastereoPreset.catalog, hasLength(3));

      final mild = ExtrastereoPreset.stereoWidenMild;
      expect(mild.nameZh, '轻度立体声加宽');
      expect(mild.nameEn, 'Stereo Widen Mild');
      expect(mild.m, 1.5);
      expect(mild.c, 1);
      expect(mild.reportsOnly, isFalse);

      final strong = ExtrastereoPreset.stereoWidenStrong;
      expect(strong.nameEn, 'Stereo Widen Strong');
      expect(strong.m, 2.5);
      expect(strong.c, 1);
      expect(strong.reportsOnly, isFalse);

      final report = ExtrastereoPreset.reportOnly;
      expect(report.nameEn, 'Report Only');
      expect(report.m, 2.5);
      expect(report.c, 1);
      expect(report.reportsOnly, isTrue);

      for (final preset in ExtrastereoPreset.catalog) {
        expect(ExtrastereoPreset.byId(preset.id), preset);
        expect(ExtrastereoPreset.fromId(preset.id.id), preset);
        expect(isForbiddenPresetId(preset.id.id), isFalse);
        expect(preset.c, 1);
        if (!preset.reportsOnly) {
          expect(isLegalApplyM(preset.m), isTrue);
        }
      }
    });

    test('fromId rejects unknown identifiers including occupied deemph, rumble, hiss, hum, and cleanup ids', () {
      for (final id in const [
        'deemph_cd',
        'deemph_riaa',
        'deemph_75fm',
        'deemph_50fm',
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
        expect(() => ExtrastereoPresetId.fromId(id), throwsArgumentError);
        expect(() => ExtrastereoPreset.fromId(id), throwsArgumentError);
      }
      expect(
        () => ExtrastereoPreset(
          id: ExtrastereoPresetId.stereoWidenMild,
          m: 1.0,
          c: 1,
        ),
        throwsArgumentError,
      );
      expect(
        () => ExtrastereoPreset(
          id: ExtrastereoPresetId.stereoWidenMild,
          m: -1.5,
          c: 1,
        ),
        throwsArgumentError,
      );
      expect(
        () => ExtrastereoPreset(
          id: ExtrastereoPresetId.stereoWidenMild,
          m: 1.5,
          c: 0,
        ),
        throwsArgumentError,
      );
      expect(
        () => ExtrastereoPreset.fromJson({
          'id': 'stereo_widen_mild',
          'nameZh': 'wrong',
          'nameEn': 'Stereo Widen Mild',
          'm': 1.5,
          'c': 1,
          'reportsOnly': false,
        }),
        throwsArgumentError,
      );
    });
  });

  group('presets compile locked extrastereo graphs', () {
    test('stereo_widen_mild emits the locked mild graph with pad es_out', () {
      final plan = planner.plan(
        input: bed(),
        presetId: ExtrastereoPresetId.stereoWidenMild,
      );
      expect(
        plan.filterGraph,
        '[0:a]extrastereo=m=1.5:c=1[es_out]',
      );
      expect(plan.outputLabel, 'es_out');
      expect(plan.appliesExtrastereo, isTrue);
      expect(plan.hasError, isFalse);
      expect(plan.appliedM, 1.5);
      expect(plan.appliedC, 1);
      expect(plan.requestedM, 1.5);
      expect(plan.requestedC, 1);
      expect(plan.filterGraph.contains('c=1'), isTrue);
      expect(plan.filterGraph.contains('c=true'), isFalse);
      expectFilterArgs(
        plan.filterGraph.substring(
          plan.filterGraph.indexOf(']') + 1,
          plan.filterGraph.lastIndexOf('['),
        ),
        'extrastereo',
        ExtrastereoFilterSpec.extrastereoKeyOrder,
      );
      expectNoForgedDetection(plan);
    });

    test('stereo_widen_strong writes m=2.5:c=1 explicitly, not a bare filter', () {
      final plan = planner.plan(
        input: bed(),
        presetId: ExtrastereoPresetId.stereoWidenStrong,
      );
      expect(
        plan.filterGraph,
        '[0:a]extrastereo=m=2.5:c=1[es_out]',
      );
      expect(plan.appliedM, 2.5);
      expect(plan.appliedC, 1);
      expect(emitsBareExtrastereo(plan.filterGraph), isFalse);
      expect(plan.filterGraph.contains('extrastereo=m=2.5:c=1'), isTrue);
      expectNoForgedDetection(plan);
    });

    test('custom m in the apply window compiles a canonical graph with c=1', () {
      final plan = planner.plan(input: bed(m: 3.0));
      expect(
        plan.filterGraph,
        '[0:a]extrastereo=m=3.0:c=1[es_out]',
      );
      expect(plan.appliedM, 3.0);
      expect(plan.appliedC, 1);
      expect(plan.hasError, isFalse);
      expectNoForgedDetection(plan);
    });

    test('m=10 is a legal apply and is not clamped or rejected', () {
      final plan = planner.plan(
        input: bed(m: 10),
        presetId: ExtrastereoPresetId.stereoWidenMild,
      );
      expect(
        plan.filterGraph,
        '[0:a]extrastereo=m=10.0:c=1[es_out]',
      );
      expect(plan.appliedM, 10.0);
      expect(plan.hasError, isFalse);
      expect(plan.appliesExtrastereo, isTrue);
      expectNoForgedDetection(plan);
    });

    test('custom input index is echoed in the compiled pad', () {
      final plan = planner.plan(
        input: bed(inputIndex: 2),
        presetId: ExtrastereoPresetId.stereoWidenMild,
      );
      expect(
        plan.filterGraph,
        '[2:a]extrastereo=m=1.5:c=1[es_out]',
      );
      expect(plan.outputLabel, 'es_out');
    });
  });

  group('report_only, m policy, layouts, invalid input, and JSON', () {
    test('report_only emits an empty graph, report_only_no_filter, and no extrastereo string', () {
      final plan = planner.plan(
        input: bed(),
        presetId: ExtrastereoPresetId.reportOnly,
      );
      expect(plan.filterGraph, isEmpty);
      expect(plan.appliesExtrastereo, isFalse);
      expect(plan.isReportOnly, isTrue);
      expect(plan.hasError, isFalse);
      expect(plan.appliedM, 2.5);
      expect(plan.appliedC, 1);
      expect(plan.requestedM, 2.5);
      expect(plan.requestedC, 1);
      expect(plan.preset.m, 2.5);
      expect(plan.preset.c, 1);
      expect(
        hasWarning(plan, ExtrastereoWarning.reportOnlyNoFilterCode),
        isTrue,
      );
      expect(plan.expectedOutputDurationSec, plan.input.durationSec);
      expect(plan.filterGraph.contains('extrastereo'), isFalse);
      expect(plan.outputLabel, 'es_out');
      expectNoForgedDetection(plan);
    });

    test('report_only echoes a declared m without emitting a filter', () {
      final plan = planner.plan(
        input: bed(m: 1.5),
        presetId: ExtrastereoPresetId.reportOnly,
      );
      expect(plan.filterGraph, isEmpty);
      expect(plan.filterGraph.contains('extrastereo'), isFalse);
      expect(plan.appliedM, 1.5);
      expect(plan.appliedC, 1);
      expect(
        hasWarning(plan, ExtrastereoWarning.reportOnlyNoFilterCode),
        isTrue,
      );
      expectNoForgedDetection(plan);
    });

    test('missing m and no preset returns insufficientExtrastereoSpec and an empty graph', () {
      final plan = planner.plan(input: bed());
      expect(plan.filterGraph, isEmpty);
      expect(plan.hasError, isTrue);
      expect(plan.errorCode, ExtrastereoError.insufficientExtrastereoSpecCode);
      expect(plan.appliesExtrastereo, isFalse);
      expect(plan.appliedM, isNull);
      expect(plan.filterGraph.contains('extrastereo'), isFalse);
      expect(emitsBareExtrastereo(plan.filterGraph), isFalse);
      expectNoForbidden(plan.filterGraph);
    });

    test('m=1 is identity and returns insufficientExtrastereoSpec, not an apply graph', () {
      for (final plan in [
        planner.plan(input: bed(m: 1)),
        planner.plan(
          input: bed(m: 1.0),
          presetId: ExtrastereoPresetId.stereoWidenMild,
        ),
        planner.plan(
          input: bed(m: 1),
          presetId: ExtrastereoPresetId.stereoWidenStrong,
        ),
      ]) {
        expect(plan.filterGraph, isEmpty);
        expect(plan.hasError, isTrue);
        expect(plan.errorCode, ExtrastereoError.insufficientExtrastereoSpecCode);
        expect(plan.appliesExtrastereo, isFalse);
        expect(plan.filterGraph.contains('extrastereo'), isFalse);
        expectNoForbidden(plan.filterGraph);
      }
    });

    test('negative, 0, non-finite, and out-of-window m are not clamped and emit no graph', () {
      for (final requested in <double>[
        -1.5,
        -10,
        0,
        0.5,
        11,
        10.5,
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        final plan = planner.plan(
          input: bed(m: requested),
          presetId: ExtrastereoPresetId.stereoWidenMild,
        );
        expect(plan.filterGraph, isEmpty, reason: 'm=$requested');
        expect(plan.hasError, isTrue, reason: 'm=$requested');
        expect(
          plan.errorCode,
          ExtrastereoError.invalidExtrastereoSpecCode,
          reason: 'm=$requested',
        );
        expect(plan.appliesExtrastereo, isFalse);
        expect(plan.filterGraph.contains('extrastereo'), isFalse);
        expect(plan.appliedM, isNull);
        if (requested.isFinite) {
          expect(plan.requestedM, isNot(inInclusiveRange(1.0000001, 10)));
        }
        expectNoForbidden(plan.filterGraph);
      }
    });

    test('mono, 2.1, and 5.1 layouts are rejected with an empty graph', () {
      for (final channels in const [1, 3, 6]) {
        final plan = planner.plan(
          input: bed(channelCount: channels),
          presetId: ExtrastereoPresetId.stereoWidenMild,
        );
        expect(plan.filterGraph, isEmpty, reason: 'ch=$channels');
        expect(plan.hasError, isTrue);
        expect(
          plan.errorCode,
          ExtrastereoError.unsupportedChannelLayoutCode,
          reason: 'ch=$channels',
        );
        expect(plan.appliesExtrastereo, isFalse);
        expect(plan.filterGraph.contains('extrastereo'), isFalse);
        expect(plan.input.channelCount, channels);
        expectNoForbidden(plan.filterGraph);
      }
    });

    test('invalid session geometry returns empty graph plus a clear error', () {
      final badRate = planner.plan(
        input: bed(sampleRateHz: 0),
        presetId: ExtrastereoPresetId.stereoWidenMild,
      );
      expect(badRate.filterGraph, isEmpty);
      expect(badRate.errorCode, ExtrastereoError.invalidSampleRateCode);

      final negativeRate = planner.plan(
        input: bed(sampleRateHz: -48),
        presetId: ExtrastereoPresetId.stereoWidenMild,
      );
      expect(negativeRate.filterGraph, isEmpty);
      expect(negativeRate.errorCode, ExtrastereoError.invalidSampleRateCode);

      final badChannels = planner.plan(
        input: bed(channelCount: 0),
        presetId: ExtrastereoPresetId.stereoWidenMild,
      );
      expect(badChannels.filterGraph, isEmpty);
      expect(badChannels.errorCode, ExtrastereoError.invalidChannelCountCode);

      final badDuration = planner.plan(
        input: bed(durationSec: 0),
        presetId: ExtrastereoPresetId.stereoWidenMild,
      );
      expect(badDuration.filterGraph, isEmpty);
      expect(badDuration.errorCode, ExtrastereoError.invalidDurationCode);

      final badIndex = planner.plan(
        input: bed(inputIndex: -1),
        presetId: ExtrastereoPresetId.stereoWidenMild,
      );
      expect(badIndex.filterGraph, isEmpty);
      expect(badIndex.errorCode, ExtrastereoError.invalidInputIndexCode);
    });

    test('duration, rate, and channels are echoed on apply and report_only', () {
      for (final id in ExtrastereoPresetId.catalog) {
        final plan = planner.plan(
          input: bed(durationSec: 3.0, sampleRateHz: 48000, channelCount: 2),
          presetId: id,
        );
        expect(plan.expectedOutputDurationSec, 3.0, reason: id.id);
        expect(plan.expectedOutputDurationSec, plan.input.durationSec);
        expect(plan.input.sampleRateHz, 48000);
        expect(plan.input.channelCount, 2);
      }
    });

    test('never emits forbidden filters, a bare extrastereo, enable=, or occupied ids', () {
      final plans = <ExtrastereoPlan>[
        planner.plan(
          input: bed(),
          presetId: ExtrastereoPresetId.stereoWidenMild,
        ),
        planner.plan(
          input: bed(),
          presetId: ExtrastereoPresetId.stereoWidenStrong,
        ),
        planner.plan(
          input: bed(),
          presetId: ExtrastereoPresetId.reportOnly,
        ),
        planner.plan(input: bed()),
        planner.plan(input: bed(m: 1)),
        planner.plan(input: bed(m: -2)),
        planner.plan(input: bed(m: 0)),
        planner.plan(input: bed(m: 11)),
        planner.plan(input: bed(channelCount: 1)),
        planner.plan(input: bed(channelCount: 3)),
        planner.plan(input: bed(channelCount: 6)),
        planner.plan(input: bed(sampleRateHz: 0)),
      ];
      for (final plan in plans) {
        expectNoForbidden(plan.filterGraph);
        expect(isForbiddenPresetId(plan.preset.id.id), isFalse);
        expect(plan.outputLabel, 'es_out');
        if (plan.appliesExtrastereo) {
          expect(emitsBareExtrastereo(plan.filterGraph), isFalse);
          expect(plan.appliedC, 1);
          expect(plan.filterGraph.contains('c=1'), isTrue);
          expect(plan.filterGraph.contains('enable='), isFalse);
          expect(plan.filterGraph.endsWith('[es_out]'), isTrue);
        } else {
          expect(plan.filterGraph.contains('extrastereo'), isFalse);
        }
      }
    });

    test('plans, presets, inputs, warnings and errors round-trip with fixed key order', () {
      final apply = planner.plan(
        input: bed(durationSec: 3.0),
        presetId: ExtrastereoPresetId.stereoWidenMild,
      );
      expectCanonicalRoundTrip(
        apply,
        (value) => value.toCanonicalJson(),
        ExtrastereoPlan.fromJson,
        ExtrastereoPlan.jsonKeys,
      );
      expectCanonicalRoundTrip(
        apply.preset,
        (value) => value.toCanonicalJson(),
        ExtrastereoPreset.fromJson,
        ExtrastereoPreset.jsonKeys,
      );
      expectCanonicalRoundTrip(
        apply.input,
        (value) => value.toCanonicalJson(),
        ExtrastereoInput.fromJson,
        ExtrastereoInput.jsonKeys,
      );
      expectCanonicalRoundTrip(
        apply.filter,
        (value) => value.toCanonicalJson(),
        ExtrastereoFilterSpec.fromJson,
        ExtrastereoFilterSpec.jsonKeys,
      );

      final report = planner.plan(
        input: bed(),
        presetId: ExtrastereoPresetId.reportOnly,
      );
      expectCanonicalRoundTrip(
        report,
        (value) => value.toCanonicalJson(),
        ExtrastereoPlan.fromJson,
        ExtrastereoPlan.jsonKeys,
      );
      expectCanonicalRoundTrip(
        report.warnings.first,
        (value) => value.toCanonicalJson(),
        ExtrastereoWarning.fromJson,
        ExtrastereoWarning.jsonKeys,
      );

      final invalid = planner.plan(
        input: bed(m: -1.5),
        presetId: ExtrastereoPresetId.stereoWidenMild,
      );
      expectCanonicalRoundTrip(
        invalid,
        (value) => value.toCanonicalJson(),
        ExtrastereoPlan.fromJson,
        ExtrastereoPlan.jsonKeys,
      );
      expectCanonicalRoundTrip(
        invalid.error!,
        (value) => value.toCanonicalJson(),
        ExtrastereoError.fromJson,
        ExtrastereoError.jsonKeys,
      );

      final missing = planner.plan(input: bed());
      expectCanonicalRoundTrip(
        missing,
        (value) => value.toCanonicalJson(),
        ExtrastereoPlan.fromJson,
        ExtrastereoPlan.jsonKeys,
      );
      expect(missing.errorCode, ExtrastereoError.insufficientExtrastereoSpecCode);

      final identity = planner.plan(input: bed(m: 1));
      expectCanonicalRoundTrip(
        identity,
        (value) => value.toCanonicalJson(),
        ExtrastereoPlan.fromJson,
        ExtrastereoPlan.jsonKeys,
      );
      expect(
        identity.errorCode,
        ExtrastereoError.insufficientExtrastereoSpecCode,
      );

      final mono = planner.plan(
        input: bed(channelCount: 1),
        presetId: ExtrastereoPresetId.stereoWidenMild,
      );
      expectCanonicalRoundTrip(
        mono,
        (value) => value.toCanonicalJson(),
        ExtrastereoPlan.fromJson,
        ExtrastereoPlan.jsonKeys,
      );
      expect(mono.errorCode, ExtrastereoError.unsupportedChannelLayoutCode);
    });

    test('sample-count cap is JavaScript-safe', () {
      expect(extrastereoSampleCountMax, (1 << 53) - 1);
    });
  });
}
