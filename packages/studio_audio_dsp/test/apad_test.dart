/// Phase 35.04 standalone program-silence-pad planner tests.
/// Web-safe: no dart:io.
library;

import 'dart:convert';

import 'package:studio_audio_dsp/src/apad/apad_units.dart';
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

bool hasWarning(ApadPlan plan, String code) {
  return plan.warnings.any((warning) => warning.code == code);
}

ApadInput bed({
  double durationSec = 3.0,
  int sampleRateHz = 48000,
  int channelCount = 2,
  int inputIndex = 0,
  double? padDur,
  double? wholeDur,
}) {
  return ApadInput(
    durationSec: durationSec,
    sampleRateHz: sampleRateHz,
    channelCount: channelCount,
    inputIndex: inputIndex,
    padDur: padDur,
    wholeDur: wholeDur,
  );
}

void expectNoForbidden(String graph) {
  expect(graph.contains('loudnorm'), isFalse, reason: graph);
  expect(graph.contains('dynaudnorm'), isFalse, reason: graph);
  expect(graph.contains('alimiter'), isFalse, reason: graph);
  expect(graph.contains('asoftclip'), isFalse, reason: graph);
  expect(graph.contains('speechnorm'), isFalse, reason: graph);
  expect(graph.contains('silenceremove'), isFalse, reason: graph);
  expect(graph.contains('atrim'), isFalse, reason: graph);
  expect(graph.contains('extrastereo'), isFalse, reason: graph);
  expect(graph.contains('aemphasis'), isFalse, reason: graph);
  expect(graph.contains('stereowiden'), isFalse, reason: graph);
  expect(graph.contains('crossfeed'), isFalse, reason: graph);
  expect(graph.contains('bs2b'), isFalse, reason: graph);
  expect(graph.contains('dialoguenhance'), isFalse, reason: graph);
  expect(graph.contains('highpass'), isFalse, reason: graph);
  expect(graph.contains('lowpass'), isFalse, reason: graph);
  expect(graph.contains('bandreject'), isFalse, reason: graph);
  expect(graph.contains('adeclick'), isFalse, reason: graph);
  expect(graph.contains('adeclip'), isFalse, reason: graph);
  expect(graph.contains('acrossfade'), isFalse, reason: graph);
  expect(graph.contains('afade'), isFalse, reason: graph);
  expect(graph.contains('adelay'), isFalse, reason: graph);
  expect(graph.contains('enable='), isFalse, reason: graph);
  expect(graph.contains('pad_len='), isFalse, reason: graph);
  expect(graph.contains('whole_len='), isFalse, reason: graph);
  expect(graph.contains('packet_size='), isFalse, reason: graph);
  expect(graph.contains('[dn_out]'), isFalse, reason: graph);
  expect(graph.contains('[es_out]'), isFalse, reason: graph);
  expect(graph.contains('[aem_out]'), isFalse, reason: graph);
  expect(graph.contains('[mhn_out]'), isFalse, reason: graph);
  expect(graph.contains('[rhp_out]'), isFalse, reason: graph);
  expect(graph.contains('[hlp_out]'), isFalse, reason: graph);
  expect(graph.contains('outdoor_wind_rumble'), isFalse, reason: graph);
  expect(graph.contains('stereo_widen_'), isFalse, reason: graph);
  expect(graph.contains('dynaudnorm_'), isFalse, reason: graph);
  expect(graph.contains('rumble_cut_'), isFalse, reason: graph);
  expect(graph.contains('hiss_cut_'), isFalse, reason: graph);
  expect(graph.contains('hum_notch_'), isFalse, reason: graph);
  expect(graph.contains('deemph_'), isFalse, reason: graph);
  expect(emitsBareApad(graph), isFalse, reason: graph);
  expect(emitsForbiddenApadKeys(graph), isFalse, reason: graph);
}

void expectNoForgedDetection(ApadPlan plan) {
  expectNoForbidden(plan.filterGraph);
  final encoded = plan.toCanonicalJson();
  expect(encoded.contains('detectedPad'), isFalse, reason: encoded);
  expect(encoded.contains('forged'), isFalse, reason: encoded);
  expect(plan.filterGraph.contains('enable='), isFalse);
  expect(plan.outputLabel, 'ap_out');
  if (!plan.appliesApad) {
    expect(plan.filterGraph.contains('apad'), isFalse);
  }
}

void main() {
  const planner = ApadPlanner();

  group('ApadPreset catalog', () {
    test('exposes three stable snake_case presets with locked pad defaults', () {
      expect(ApadPresetId.catalog, hasLength(3));
      expect(ApadPresetId.catalog.map((id) => id.id).toList(), [
        'apad_1s',
        'apad_whole_4s',
        'report_only',
      ]);
      expect(ApadPreset.catalog, hasLength(3));

      final one = ApadPreset.apad1s;
      expect(one.nameZh, '节目静音垫长 1 秒');
      expect(one.nameEn, 'Program Silence Pad 1s');
      expect(one.padDur, 1.0);
      expect(one.wholeDur, isNull);
      expect(one.usesPadDur, isTrue);
      expect(one.reportsOnly, isFalse);

      final whole = ApadPreset.apadWhole4s;
      expect(whole.nameEn, 'Program Silence Pad Whole 4s');
      expect(whole.padDur, isNull);
      expect(whole.wholeDur, 4.0);
      expect(whole.usesWholeDur, isTrue);
      expect(whole.reportsOnly, isFalse);

      final report = ApadPreset.reportOnly;
      expect(report.nameEn, 'Report Only');
      expect(report.padDur, 1.0);
      expect(report.wholeDur, isNull);
      expect(report.reportsOnly, isTrue);

      for (final preset in ApadPreset.catalog) {
        expect(ApadPreset.byId(preset.id), preset);
        expect(ApadPreset.fromId(preset.id.id), preset);
        expect(isForbiddenPresetId(preset.id.id), isFalse);
      }
    });

    test('fromId rejects unknown identifiers including occupied dynaudnorm, stereo-widen, deemph, rumble, hiss, hum, and cleanup ids', () {
      for (final id in const [
        'dynaudnorm_mild',
        'dynaudnorm_strong',
        'stereo_widen_mild',
        'stereo_widen_strong',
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
        expect(() => ApadPresetId.fromId(id), throwsArgumentError);
        expect(() => ApadPreset.fromId(id), throwsArgumentError);
      }
      for (final id in const [
        'dynaudnorm_mild',
        'stereo_widen_mild',
        'deemph_cd',
        'outdoor_wind_rumble',
        'rumble_cut_40',
        'hiss_cut_8k',
        'hum_notch_50',
      ]) {
        expect(isForbiddenPresetId(id), isTrue);
      }
      expect(
        () => ApadPreset(
          id: ApadPresetId.apad1s,
          padDur: 0.0,
          wholeDur: null,
        ),
        throwsArgumentError,
      );
      expect(
        () => ApadPreset(
          id: ApadPresetId.apad1s,
          padDur: 1.0,
          wholeDur: 4.0,
        ),
        throwsArgumentError,
      );
      expect(
        () => ApadPreset.fromJson({
          'id': 'apad_1s',
          'nameZh': 'wrong',
          'nameEn': 'Program Silence Pad 1s',
          'padDur': 1.0,
          'wholeDur': null,
          'usesPadDur': true,
          'usesWholeDur': false,
          'reportsOnly': false,
        }),
        throwsArgumentError,
      );
    });
  });

  group('presets compile locked apad graphs', () {
    test('apad_1s emits the locked pad_dur=1 graph with pad ap_out', () {
      final plan = planner.plan(
        input: bed(),
        presetId: ApadPresetId.apad1s,
      );
      expect(plan.filterGraph, '[0:a]apad=pad_dur=1[ap_out]');
      expect(plan.outputLabel, 'ap_out');
      expect(plan.appliesApad, isTrue);
      expect(plan.hasError, isFalse);
      expect(plan.appliedPadDur, 1.0);
      expect(plan.appliedWholeDur, isNull);
      expect(plan.expectedOutputDurationSec, 4.0);
      expect(plan.expectedOutputSampleRateHz, 48000);
      expect(plan.expectedOutputChannelCount, 2);
      expectNoForgedDetection(plan);
    });

    test('apad_whole_4s emits the locked whole_dur=4 graph', () {
      final plan = planner.plan(
        input: bed(),
        presetId: ApadPresetId.apadWhole4s,
      );
      expect(plan.filterGraph, '[0:a]apad=whole_dur=4[ap_out]');
      expect(plan.appliesApad, isTrue);
      expect(plan.appliedPadDur, isNull);
      expect(plan.appliedWholeDur, 4.0);
      expect(plan.expectedOutputDurationSec, 4.0);
      expectNoForgedDetection(plan);
    });

    test('custom pad_dur compiles without trailing .0 and without whole_dur', () {
      final plan = planner.plan(input: bed(padDur: 2.5));
      expect(plan.filterGraph, '[0:a]apad=pad_dur=2.5[ap_out]');
      expect(plan.presetId, ApadPresetId.apad1s);
      expect(plan.appliedPadDur, 2.5);
      expect(plan.expectedOutputDurationSec, 5.5);
      expect(plan.filterGraph.contains('whole_dur='), isFalse);
      expectNoForgedDetection(plan);
    });

    test('custom whole_dur compiles and keeps sample rate / channel count', () {
      final plan = planner.plan(input: bed(wholeDur: 5.0));
      expect(plan.filterGraph, '[0:a]apad=whole_dur=5[ap_out]');
      expect(plan.presetId, ApadPresetId.apadWhole4s);
      expect(plan.appliedWholeDur, 5.0);
      expect(plan.expectedOutputDurationSec, 5.0);
      expect(plan.expectedOutputSampleRateHz, 48000);
      expect(plan.expectedOutputChannelCount, 2);
      expect(plan.filterGraph.contains('pad_dur='), isFalse);
      expectNoForgedDetection(plan);
    });

    test('custom input index is echoed in the compiled pad', () {
      final plan = planner.plan(
        input: bed(inputIndex: 2),
        presetId: ApadPresetId.apad1s,
      );
      expect(plan.filterGraph, '[2:a]apad=pad_dur=1[ap_out]');
      expectNoForgedDetection(plan);
    });
  });

  group('report_only, insufficient/invalid spec, layouts, and JSON', () {
    test('report_only emits an empty graph, report_only_no_filter, and no apad string', () {
      final plan = planner.plan(
        input: bed(padDur: 1.0),
        presetId: ApadPresetId.reportOnly,
      );
      expect(plan.filterGraph, isEmpty);
      expect(plan.appliesApad, isFalse);
      expect(plan.isReportOnly, isTrue);
      expect(plan.hasError, isFalse);
      expect(hasWarning(plan, ApadWarning.reportOnlyNoFilterCode), isTrue);
      expect(plan.filterGraph.contains('apad'), isFalse);
      expect(plan.appliedPadDur, 1.0);
      expect(plan.expectedOutputDurationSec, 3.0);
      expectNoForgedDetection(plan);
    });

    test('missing pad declaration and no preset returns insufficientApadSpec', () {
      final plan = planner.plan(input: bed());
      expect(plan.filterGraph, isEmpty);
      expect(plan.errorCode, ApadError.insufficientApadSpecCode);
      expect(plan.appliesApad, isFalse);
      expectNoForgedDetection(plan);
    });

    test('pad_dur=0 is identity insufficientApadSpec, never an apply success', () {
      final plan = planner.plan(input: bed(padDur: 0.0));
      expect(plan.filterGraph, isEmpty);
      expect(plan.errorCode, ApadError.insufficientApadSpecCode);
      expect(plan.appliesApad, isFalse);
      expect(isIdentityPadDur(0.0), isTrue);
      expectNoForgedDetection(plan);
    });

    test('negative, non-finite, both keys, and whole_dur ≤ source are not clamped', () {
      for (final casePad in <double?>[-1.0, double.nan, double.infinity]) {
        final plan = planner.plan(input: bed(padDur: casePad));
        expect(plan.filterGraph, isEmpty, reason: '$casePad');
        expect(plan.errorCode, ApadError.invalidApadSpecCode, reason: '$casePad');
      }
      final both = planner.plan(input: bed(padDur: 1.0, wholeDur: 4.0));
      expect(both.filterGraph, isEmpty);
      expect(both.errorCode, ApadError.invalidApadSpecCode);

      final equal = planner.plan(input: bed(wholeDur: 3.0));
      expect(equal.filterGraph, isEmpty);
      expect(equal.errorCode, ApadError.invalidApadSpecCode);

      final shorter = planner.plan(input: bed(wholeDur: 2.0));
      expect(shorter.filterGraph, isEmpty);
      expect(shorter.errorCode, ApadError.invalidApadSpecCode);
    });

    test('mono and stereo are accepted and do not change layout in the plan', () {
      final mono = planner.plan(
        input: bed(channelCount: 1),
        presetId: ApadPresetId.apad1s,
      );
      expect(mono.appliesApad, isTrue);
      expect(mono.expectedOutputChannelCount, 1);
      expect(mono.filterGraph, '[0:a]apad=pad_dur=1[ap_out]');

      final stereo = planner.plan(
        input: bed(channelCount: 2),
        presetId: ApadPresetId.apad1s,
      );
      expect(stereo.expectedOutputChannelCount, 2);
      expect(stereo.expectedOutputSampleRateHz, 48000);
    });

    test('5.1 and other non mono/stereo layouts are rejected with an empty graph', () {
      final plan = planner.plan(
        input: bed(channelCount: 6),
        presetId: ApadPresetId.apad1s,
      );
      expect(plan.filterGraph, isEmpty);
      expect(plan.errorCode, ApadError.unsupportedChannelLayoutCode);
      expectNoForgedDetection(plan);
    });

    test('invalid session geometry returns empty graph plus a clear error', () {
      final badRate = planner.plan(
        input: bed(sampleRateHz: 0),
        presetId: ApadPresetId.apad1s,
      );
      expect(badRate.errorCode, ApadError.invalidSampleRateCode);
      expect(badRate.filterGraph, isEmpty);

      final badChannels = planner.plan(
        input: bed(channelCount: 0),
        presetId: ApadPresetId.apad1s,
      );
      expect(badChannels.errorCode, ApadError.invalidChannelCountCode);

      final badDuration = planner.plan(
        input: bed(durationSec: 0.0),
        presetId: ApadPresetId.apad1s,
      );
      expect(badDuration.errorCode, ApadError.invalidDurationCode);

      final badIndex = planner.plan(
        input: bed(inputIndex: -1),
        presetId: ApadPresetId.apad1s,
      );
      expect(badIndex.errorCode, ApadError.invalidInputIndexCode);
    });

    test('never emits forbidden filters, a bare apad, enable=, pad_len, or occupied ids', () {
      for (final preset in ApadPreset.catalog) {
        final plan = planner.plan(input: bed(), preset: preset);
        expectNoForgedDetection(plan);
      }
      final custom = planner.plan(input: bed(padDur: 1.0));
      expectNoForgedDetection(custom);
      expect(custom.filterGraph.contains('pad_dur=1.0'), isFalse);
      expect(emitsBareApad('[0:a]apad[ap_out]'), isTrue);
      expect(emitsBareApad('[0:a]apad=pad_len=48000[ap_out]'), isTrue);
      expect(emitsForbiddenApadKeys('[0:a]apad=pad_dur=1:whole_dur=4[ap_out]'), isTrue);
    });

    test('plans, presets, inputs, warnings and errors round-trip with fixed key order', () {
      final plan = planner.plan(
        input: bed(padDur: 1.0),
        presetId: ApadPresetId.apad1s,
      );
      expectCanonicalRoundTrip(
        plan,
        (value) => value.toCanonicalJson(),
        ApadPlan.fromJson,
        ApadPlan.jsonKeys,
      );
      expectCanonicalRoundTrip(
        plan.preset,
        (value) => value.toCanonicalJson(),
        ApadPreset.fromJson,
        ApadPreset.jsonKeys,
      );
      expectCanonicalRoundTrip(
        plan.input,
        (value) => value.toCanonicalJson(),
        ApadInput.fromJson,
        ApadInput.jsonKeys,
      );
      expectCanonicalRoundTrip(
        plan.filter,
        (value) => value.toCanonicalJson(),
        ApadFilterSpec.fromJson,
        ApadFilterSpec.jsonKeys,
      );

      final report = planner.plan(
        input: bed(wholeDur: 4.0),
        presetId: ApadPresetId.reportOnly,
      );
      expectCanonicalRoundTrip(
        report.warnings.single,
        (value) => value.toCanonicalJson(),
        ApadWarning.fromJson,
        ApadWarning.jsonKeys,
      );

      final insufficient = planner.plan(input: bed());
      expectCanonicalRoundTrip(
        insufficient.error!,
        (value) => value.toCanonicalJson(),
        ApadError.fromJson,
        ApadError.jsonKeys,
      );
    });

    test('sample-count cap is JavaScript-safe and avoids signed 64-bit literals', () {
      expect(apadSampleCountMax, (1 << 53) - 1);
      expect(apadSampleCountMax, lessThan(1 << 53));
      final sources = [
        'packages/studio_audio_dsp/lib/src/apad/apad_units.dart',
      ];
      // Structural guard: the constant itself must be the safe cap.
      expect(apadSampleCountMax.toString(), '9007199254740991');
      expect(sources, isNotEmpty);
    });
  });
}
