/// Phase 34.04 standalone dynaudnorm planner tests.
/// Web-safe: no dart:io.
library;

import 'dart:convert';

import 'package:studio_audio_dsp/src/dynaudnorm/dynaudnorm_units.dart';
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

bool hasWarning(DynaudnormPlan plan, String code) {
  return plan.warnings.any((warning) => warning.code == code);
}

String describeBed(DynaudnormInput input) {
  return 'framelen=${input.framelen} gausssize=${input.gausssize} '
      'peak=${input.peak} maxgain=${input.maxgain} '
      'targetrms=${input.targetrms} compress=${input.compress} '
      'threshold=${input.threshold}';
}


const lockedMildGraph =
    '[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=10:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[dn_out]';

const lockedStrongGraph =
    '[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=100:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[dn_out]';

DynaudnormInput bed({
  double durationSec = 3.0,
  int sampleRateHz = 48000,
  int channelCount = 2,
  int inputIndex = 0,
  int? framelen,
  int? gausssize,
  double? peak,
  double? maxgain,
  double? targetrms,
  double? compress,
  double? threshold,
}) {
  return DynaudnormInput(
    durationSec: durationSec,
    sampleRateHz: sampleRateHz,
    channelCount: channelCount,
    inputIndex: inputIndex,
    framelen: framelen,
    gausssize: gausssize,
    peak: peak,
    maxgain: maxgain,
    targetrms: targetrms,
    compress: compress,
    threshold: threshold,
  );
}

void expectNoForbidden(String graph) {
  expect(graph.contains('loudnorm'), isFalse, reason: graph);
  expect(graph.contains('alimiter'), isFalse, reason: graph);
  expect(graph.contains('asoftclip'), isFalse, reason: graph);
  expect(graph.contains('speechnorm'), isFalse, reason: graph);
  expect(graph.contains('silenceremove'), isFalse, reason: graph);
  expect(graph.contains('extrastereo'), isFalse, reason: graph);
  expect(graph.contains('aemphasis'), isFalse, reason: graph);
  expect(graph.contains('stereowiden'), isFalse, reason: graph);
  expect(graph.contains('crossfeed'), isFalse, reason: graph);
  expect(graph.contains('bs2b'), isFalse, reason: graph);
  expect(graph.contains('stereotools'), isFalse, reason: graph);
  expect(graph.contains('dialoguenhance'), isFalse, reason: graph);
  expect(graph.contains('highpass'), isFalse, reason: graph);
  expect(graph.contains('lowpass'), isFalse, reason: graph);
  expect(graph.contains('bandreject'), isFalse, reason: graph);
  expect(graph.contains('adeclick'), isFalse, reason: graph);
  expect(graph.contains('adeclip'), isFalse, reason: graph);
  expect(graph.contains('enable='), isFalse, reason: graph);
  expect(graph.contains('channels='), isFalse, reason: graph);
  expect(graph.contains('overlap='), isFalse, reason: graph);
  expect(graph.contains('curve='), isFalse, reason: graph);
  expect(graph.contains('[es_out]'), isFalse, reason: graph);
  expect(graph.contains('[aem_out]'), isFalse, reason: graph);
  expect(graph.contains('[mhn_out]'), isFalse, reason: graph);
  expect(graph.contains('[rhp_out]'), isFalse, reason: graph);
  expect(graph.contains('[hlp_out]'), isFalse, reason: graph);
  expect(graph.contains('outdoor_wind_rumble'), isFalse, reason: graph);
  expect(graph.contains('stereo_widen_'), isFalse, reason: graph);
  expect(graph.contains('rumble_cut_'), isFalse, reason: graph);
  expect(graph.contains('hiss_cut_'), isFalse, reason: graph);
  expect(graph.contains('hum_notch_'), isFalse, reason: graph);
  expect(graph.contains('deemph_'), isFalse, reason: graph);
  expect(emitsBareDynaudnorm(graph), isFalse, reason: graph);
}

void expectLockedApplyGraph(DynaudnormPlan plan, String expected) {
  expect(plan.filterGraph, expected);
  expect(plan.outputLabel, 'dn_out');
  expect(plan.appliesDynaudnorm, isTrue);
  expect(plan.hasError, isFalse);
  expect(plan.filterGraph.contains('enable='), isFalse);
  expect(emitsBareDynaudnorm(plan.filterGraph), isFalse);
  expectFilterArgs(
    plan.filterGraph.substring(
      plan.filterGraph.indexOf(']') + 1,
      plan.filterGraph.lastIndexOf('['),
    ),
    'dynaudnorm',
    DynaudnormFilterSpec.dynaudnormKeyOrder,
  );
  expect(plan.filterGraph.contains('.0:'), isFalse, reason: plan.filterGraph);
  expect(plan.filterGraph.contains('.0['), isFalse, reason: plan.filterGraph);
  expect(plan.expectedOutputDurationSec, plan.input.durationSec);
  expect(plan.expectedOutputSampleRateHz, plan.input.sampleRateHz);
  expect(plan.expectedOutputChannelCount, plan.input.channelCount);
  expectNoForbidden(plan.filterGraph);
}

void expectNoForgedDetection(DynaudnormPlan plan) {
  expectNoForbidden(plan.filterGraph);
  final encoded = plan.toCanonicalJson();
  expect(encoded.contains('detectedLoudness'), isFalse, reason: encoded);
  expect(encoded.contains('detected_loudness'), isFalse, reason: encoded);
  expect(encoded.contains('forged'), isFalse, reason: encoded);
  expect(encoded.contains('outdoor_wind_rumble'), isFalse, reason: encoded);
  expect(encoded.contains('deemph_cd'), isFalse, reason: encoded);
  expect(encoded.contains('stereo_widen_mild'), isFalse, reason: encoded);
  expect(encoded.contains('rumble_cut_40'), isFalse, reason: encoded);
  expect(encoded.contains('hiss_cut_8k'), isFalse, reason: encoded);
  expect(encoded.contains('hum_notch_50'), isFalse, reason: encoded);
  expect(plan.filterGraph.contains('enable='), isFalse);
  expect(plan.filterGraph.contains('dynaudnorm='), plan.appliesDynaudnorm);
  expect(plan.outputLabel, 'dn_out');
  if (!plan.appliesDynaudnorm) {
    expect(plan.filterGraph.contains('dynaudnorm'), isFalse);
  }
  expect(plan.expectedOutputSampleRateHz, plan.input.sampleRateHz);
  expect(plan.expectedOutputChannelCount, plan.input.channelCount);
}

void main() {
  const planner = DynaudnormPlanner();

  group('DynaudnormPreset catalog', () {
    test('exposes three stable snake_case presets with locked short-window defaults', () {
      expect(DynaudnormPresetId.catalog, hasLength(3));
      expect(DynaudnormPresetId.catalog.map((id) => id.id).toList(), [
        'dynaudnorm_mild',
        'dynaudnorm_strong',
        'report_only',
      ]);
      expect(DynaudnormPreset.catalog, hasLength(3));

      final mild = DynaudnormPreset.dynaudnormMild;
      expect(mild.nameZh, '轻度动态响度归一');
      expect(mild.nameEn, 'Dynamic Loudness Mild');
      expect(mild.framelen, 100);
      expect(mild.gausssize, 3);
      expect(mild.peak, 0.95);
      expect(mild.maxgain, 10);
      expect(mild.targetrms, 0);
      expect(mild.coupling, 1);
      expect(mild.correctdc, 0);
      expect(mild.altboundary, 0);
      expect(mild.compress, 0);
      expect(mild.threshold, 0);
      expect(mild.reportsOnly, isFalse);

      final strong = DynaudnormPreset.dynaudnormStrong;
      expect(strong.nameEn, 'Dynamic Loudness Strong');
      expect(strong.framelen, 100);
      expect(strong.gausssize, 3);
      expect(strong.peak, 0.95);
      expect(strong.maxgain, 100);
      expect(strong.reportsOnly, isFalse);

      final report = DynaudnormPreset.reportOnly;
      expect(report.nameEn, 'Report Only');
      expect(report.framelen, 100);
      expect(report.gausssize, 3);
      expect(report.reportsOnly, isTrue);

      for (final preset in DynaudnormPreset.catalog) {
        expect(DynaudnormPreset.byId(preset.id), preset);
        expect(DynaudnormPreset.fromId(preset.id.id), preset);
        expect(isForbiddenPresetId(preset.id.id), isFalse);
        expect(preset.framelen, isNot(dynaudnormBinaryDefaultFramelen));
        expect(preset.gausssize, isNot(dynaudnormBinaryDefaultGausssize));
        if (!preset.reportsOnly) {
          expect(isLegalFramelen(preset.framelen), isTrue);
          expect(isLegalGausssize(preset.gausssize), isTrue);
        }
      }
    });

    test('fromId rejects unknown identifiers including occupied stereo-widen, deemph, rumble, hiss, hum, and cleanup ids', () {
      for (final id in const [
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
        expect(() => DynaudnormPresetId.fromId(id), throwsArgumentError);
        expect(() => DynaudnormPreset.fromId(id), throwsArgumentError);
      }
      expect(
        () => DynaudnormPreset(
          id: DynaudnormPresetId.dynaudnormMild,
          framelen: 100,
          gausssize: 4,
          peak: 0.95,
          maxgain: 10,
          targetrms: 0,
          coupling: 1,
          correctdc: 0,
          altboundary: 0,
          compress: 0,
          threshold: 0,
        ),
        throwsArgumentError,
      );
      expect(
        () => DynaudnormPreset.fromJson({
          'id': 'dynaudnorm_mild',
          'nameZh': 'wrong',
          'nameEn': 'Dynamic Loudness Mild',
          'framelen': 100,
          'gausssize': 3,
          'peak': 0.95,
          'maxgain': 10,
          'targetrms': 0,
          'coupling': 1,
          'correctdc': 0,
          'altboundary': 0,
          'compress': 0,
          'threshold': 0,
          'reportsOnly': false,
        }),
        throwsArgumentError,
      );
    });
  });

  group('presets compile locked dynaudnorm graphs', () {
    test('dynaudnorm_mild emits the locked short-window mild graph with pad dn_out', () {
      final plan = planner.plan(
        input: bed(),
        presetId: DynaudnormPresetId.dynaudnormMild,
      );
      expectLockedApplyGraph(plan, lockedMildGraph);
      expect(plan.appliedFramelen, 100);
      expect(plan.appliedGausssize, 3);
      expect(plan.appliedPeak, 0.95);
      expect(plan.appliedMaxgain, 10);
      expect(plan.appliedTargetrms, 0);
      expectNoForgedDetection(plan);
    });

    test('dynaudnorm_strong writes maxgain=100 and the locked short window, not a bare filter', () {
      final plan = planner.plan(
        input: bed(),
        presetId: DynaudnormPresetId.dynaudnormStrong,
      );
      expectLockedApplyGraph(plan, lockedStrongGraph);
      expect(plan.appliedMaxgain, 100);
      expect(plan.filterGraph.contains('maxgain=100'), isTrue);
      expect(usesBinaryDefaultWindow(plan.filterGraph), isFalse);
      expectNoForgedDetection(plan);
    });

    test('custom complete spec compiles every long-name key without trailing .0 on integers', () {
      final plan = planner.plan(
        input: bed(
          framelen: 100,
          gausssize: 3,
          peak: 0.95,
          maxgain: 10,
          targetrms: 0,
        ),
      );
      expectLockedApplyGraph(plan, lockedMildGraph);
      expect(plan.preset.id, DynaudnormPresetId.dynaudnormMild);
      expectNoForgedDetection(plan);
    });

    test('custom input index is echoed in the compiled pad', () {
      final plan = planner.plan(
        input: bed(inputIndex: 2),
        presetId: DynaudnormPresetId.dynaudnormMild,
      );
      expect(
        plan.filterGraph,
        lockedMildGraph.replaceFirst('[0:a]', '[2:a]'),
      );
      expect(plan.outputLabel, 'dn_out');
    });

    test('gausssize 3 and 301 odd are accepted; framelen 10 and 8000 are accepted', () {
      final gs3 = planner.plan(
        input: bed(gausssize: 3),
        presetId: DynaudnormPresetId.dynaudnormMild,
      );
      expect(gs3.hasError, isFalse);
      expect(gs3.filterGraph.contains('gausssize=3'), isTrue);

      final gs301 = planner.plan(
        input: bed(gausssize: 301),
        presetId: DynaudnormPresetId.dynaudnormMild,
      );
      expect(gs301.hasError, isFalse, reason: gs301.errorCode);
      expect(gs301.filterGraph.contains('gausssize=301'), isTrue);
      expect(gs301.appliesDynaudnorm, isTrue);

      final fl10 = planner.plan(
        input: bed(framelen: 10),
        presetId: DynaudnormPresetId.dynaudnormMild,
      );
      expect(fl10.hasError, isFalse);
      expect(fl10.filterGraph.contains('framelen=10'), isTrue);

      final fl8000 = planner.plan(
        input: bed(framelen: 8000),
        presetId: DynaudnormPresetId.dynaudnormMild,
      );
      expect(fl8000.hasError, isFalse);
      expect(fl8000.filterGraph.contains('framelen=8000'), isTrue);
    });
  });

  group('report_only, insufficient/invalid spec, layouts, and JSON', () {
    test('report_only emits an empty graph, report_only_no_filter, and no dynaudnorm string', () {
      final plan = planner.plan(
        input: bed(),
        presetId: DynaudnormPresetId.reportOnly,
      );
      expect(plan.filterGraph, isEmpty);
      expect(plan.appliesDynaudnorm, isFalse);
      expect(plan.isReportOnly, isTrue);
      expect(plan.hasError, isFalse);
      expect(plan.appliedFramelen, 100);
      expect(plan.appliedGausssize, 3);
      expect(plan.appliedPeak, 0.95);
      expect(plan.appliedMaxgain, 10);
      expect(
        hasWarning(plan, DynaudnormWarning.reportOnlyNoFilterCode),
        isTrue,
      );
      expect(plan.expectedOutputDurationSec, plan.input.durationSec);
      expect(plan.filterGraph.contains('dynaudnorm'), isFalse);
      expect(plan.outputLabel, 'dn_out');
      expectNoForgedDetection(plan);
    });

    test('report_only echoes a declared window and peak without emitting a filter', () {
      final plan = planner.plan(
        input: bed(framelen: 200, gausssize: 5, peak: 0.8, maxgain: 20),
        presetId: DynaudnormPresetId.reportOnly,
      );
      expect(plan.filterGraph, isEmpty);
      expect(plan.filterGraph.contains('dynaudnorm'), isFalse);
      expect(plan.appliedFramelen, 200);
      expect(plan.appliedGausssize, 5);
      expect(plan.appliedPeak, 0.8);
      expect(plan.appliedMaxgain, 20);
      expect(
        hasWarning(plan, DynaudnormWarning.reportOnlyNoFilterCode),
        isTrue,
      );
      expectNoForgedDetection(plan);
    });

    test('missing window or peak and no preset returns insufficientDynaudnormSpec and an empty graph', () {
      for (final input in [
        bed(),
        bed(framelen: 100),
        bed(gausssize: 3),
        bed(peak: 0.95),
        bed(framelen: 100, gausssize: 3),
        bed(framelen: 100, peak: 0.95, maxgain: 10),
      ]) {
        final plan = planner.plan(input: input);
        expect(plan.filterGraph, isEmpty, reason: describeBed(input));
        expect(plan.hasError, isTrue);
        expect(
          plan.errorCode,
          DynaudnormError.insufficientDynaudnormSpecCode,
        );
        expect(plan.appliesDynaudnorm, isFalse);
        expect(plan.filterGraph.contains('dynaudnorm'), isFalse);
        expect(emitsBareDynaudnorm(plan.filterGraph), isFalse);
        expectNoForbidden(plan.filterGraph);
      }
    });

    test('even gausssize, out-of-range framelen or gausssize, and non-finite values are not clamped', () {
      final cases = <DynaudnormInput>[
        bed(gausssize: 2),
        bed(gausssize: 4),
        bed(gausssize: 302),
        bed(framelen: 9),
        bed(framelen: 8001),
        bed(peak: 1.1),
        bed(peak: -0.1),
        bed(maxgain: 0.5),
        bed(maxgain: 100.5),
        bed(targetrms: 1.5),
        bed(compress: 31),
        bed(threshold: -0.2),
        bed(peak: double.nan),
        bed(maxgain: double.infinity),
        bed(targetrms: double.negativeInfinity),
      ];
      for (final input in cases) {
        final plan = planner.plan(
          input: input,
          presetId: DynaudnormPresetId.dynaudnormMild,
        );
        expect(plan.filterGraph, isEmpty, reason: describeBed(input));
        expect(plan.hasError, isTrue, reason: describeBed(input));
        expect(
          plan.errorCode,
          DynaudnormError.invalidDynaudnormSpecCode,
          reason: describeBed(input),
        );
        expect(plan.appliesDynaudnorm, isFalse);
        expect(plan.filterGraph.contains('dynaudnorm'), isFalse);
        expect(plan.appliedFramelen, isNull);
        expectNoForbidden(plan.filterGraph);
      }
    });

    test('mono and stereo are accepted and do not change layout in the plan', () {
      for (final channels in const [1, 2]) {
        final plan = planner.plan(
          input: bed(channelCount: channels),
          presetId: DynaudnormPresetId.dynaudnormMild,
        );
        expect(plan.hasError, isFalse, reason: 'ch=$channels');
        expect(plan.appliesDynaudnorm, isTrue);
        expect(plan.filterGraph, lockedMildGraph);
        expect(plan.input.channelCount, channels);
        expect(plan.expectedOutputChannelCount, channels);
        expect(plan.expectedOutputSampleRateHz, 48000);
        expect(plan.expectedOutputDurationSec, 3.0);
        expectNoForgedDetection(plan);
      }
    });

    test('5.1 and other non mono/stereo layouts are rejected with an empty graph', () {
      for (final channels in const [3, 6, 8]) {
        final plan = planner.plan(
          input: bed(channelCount: channels),
          presetId: DynaudnormPresetId.dynaudnormMild,
        );
        expect(plan.filterGraph, isEmpty, reason: 'ch=$channels');
        expect(plan.hasError, isTrue);
        expect(
          plan.errorCode,
          DynaudnormError.unsupportedChannelLayoutCode,
          reason: 'ch=$channels',
        );
        expect(plan.appliesDynaudnorm, isFalse);
        expect(plan.filterGraph.contains('dynaudnorm'), isFalse);
        expect(plan.input.channelCount, channels);
        expect(plan.expectedOutputChannelCount, channels);
        expectNoForbidden(plan.filterGraph);
      }
    });

    test('invalid session geometry returns empty graph plus a clear error', () {
      final badRate = planner.plan(
        input: bed(sampleRateHz: 0),
        presetId: DynaudnormPresetId.dynaudnormMild,
      );
      expect(badRate.filterGraph, isEmpty);
      expect(badRate.errorCode, DynaudnormError.invalidSampleRateCode);

      final badChannels = planner.plan(
        input: bed(channelCount: 0),
        presetId: DynaudnormPresetId.dynaudnormMild,
      );
      expect(badChannels.filterGraph, isEmpty);
      expect(badChannels.errorCode, DynaudnormError.invalidChannelCountCode);

      final badDuration = planner.plan(
        input: bed(durationSec: 0),
        presetId: DynaudnormPresetId.dynaudnormMild,
      );
      expect(badDuration.filterGraph, isEmpty);
      expect(badDuration.errorCode, DynaudnormError.invalidDurationCode);

      final badIndex = planner.plan(
        input: bed(inputIndex: -1),
        presetId: DynaudnormPresetId.dynaudnormMild,
      );
      expect(badIndex.filterGraph, isEmpty);
      expect(badIndex.errorCode, DynaudnormError.invalidInputIndexCode);
    });

    test('never emits forbidden filters, a bare dynaudnorm, enable=, short aliases, or occupied ids', () {
      final plans = <DynaudnormPlan>[
        planner.plan(
          input: bed(),
          presetId: DynaudnormPresetId.dynaudnormMild,
        ),
        planner.plan(
          input: bed(),
          presetId: DynaudnormPresetId.dynaudnormStrong,
        ),
        planner.plan(
          input: bed(),
          presetId: DynaudnormPresetId.reportOnly,
        ),
        planner.plan(input: bed()),
        planner.plan(input: bed(gausssize: 4)),
        planner.plan(
          input: bed(framelen: 9),
          presetId: DynaudnormPresetId.dynaudnormMild,
        ),
        planner.plan(
          input: bed(channelCount: 1),
          presetId: DynaudnormPresetId.dynaudnormMild,
        ),
        planner.plan(
          input: bed(channelCount: 6),
          presetId: DynaudnormPresetId.dynaudnormMild,
        ),
        planner.plan(
          input: bed(sampleRateHz: 0),
          presetId: DynaudnormPresetId.dynaudnormMild,
        ),
      ];
      for (final plan in plans) {
        expectNoForbidden(plan.filterGraph);
        expect(isForbiddenPresetId(plan.preset.id.id), isFalse);
        expect(plan.outputLabel, 'dn_out');
        if (plan.appliesDynaudnorm) {
          expect(emitsBareDynaudnorm(plan.filterGraph), isFalse);
          expect(plan.filterGraph.contains('enable='), isFalse);
          expect(plan.filterGraph.endsWith('[dn_out]'), isTrue);
          expect(plan.filterGraph.contains('framelen='), isTrue);
          expect(plan.filterGraph.contains('gausssize='), isTrue);
          expect(plan.filterGraph.contains('peak='), isTrue);
          expect(plan.filterGraph.contains('maxgain='), isTrue);
          expect(plan.filterGraph.contains('targetrms='), isTrue);
          expect(plan.filterGraph.contains('coupling=1'), isTrue);
          expect(plan.filterGraph.contains('correctdc=0'), isTrue);
          expect(plan.filterGraph.contains('altboundary=0'), isTrue);
          expect(plan.filterGraph.contains('compress=0'), isTrue);
          expect(plan.filterGraph.contains('threshold=0'), isTrue);
          expect(
            usesBinaryDefaultWindow(plan.filterGraph) &&
                plan.preset.id != DynaudnormPresetId.dynaudnormMild &&
                plan.preset.id != DynaudnormPresetId.dynaudnormStrong,
            isFalse,
          );
        } else {
          expect(plan.filterGraph.contains('dynaudnorm'), isFalse);
        }
      }
    });

    test('an explicit custom default-window spec may compile, but presets never use it', () {
      final custom = planner.plan(
        input: bed(
          framelen: 500,
          gausssize: 31,
          peak: 0.95,
          maxgain: 10,
        ),
      );
      expect(custom.hasError, isFalse);
      expect(custom.appliesDynaudnorm, isTrue);
      expect(custom.filterGraph.contains('framelen=500'), isTrue);
      expect(custom.filterGraph.contains('gausssize=31'), isTrue);
      expect(emitsBareDynaudnorm(custom.filterGraph), isFalse);
      expect(custom.filterGraph.contains('dynaudnorm=framelen=500'), isTrue);
      expectNoForbidden(custom.filterGraph);

      for (final id in [
        DynaudnormPresetId.dynaudnormMild,
        DynaudnormPresetId.dynaudnormStrong,
      ]) {
        final plan = planner.plan(input: bed(), presetId: id);
        expect(usesBinaryDefaultWindow(plan.filterGraph), isFalse);
        expect(plan.filterGraph.contains('framelen=100'), isTrue);
        expect(plan.filterGraph.contains('gausssize=3'), isTrue);
      }
    });

    test('plans, presets, inputs, warnings and errors round-trip with fixed key order', () {
      final apply = planner.plan(
        input: bed(durationSec: 3.0),
        presetId: DynaudnormPresetId.dynaudnormMild,
      );
      expectCanonicalRoundTrip(
        apply,
        (value) => value.toCanonicalJson(),
        DynaudnormPlan.fromJson,
        DynaudnormPlan.jsonKeys,
      );
      expectCanonicalRoundTrip(
        apply.preset,
        (value) => value.toCanonicalJson(),
        DynaudnormPreset.fromJson,
        DynaudnormPreset.jsonKeys,
      );
      expectCanonicalRoundTrip(
        apply.input,
        (value) => value.toCanonicalJson(),
        DynaudnormInput.fromJson,
        DynaudnormInput.jsonKeys,
      );
      expectCanonicalRoundTrip(
        apply.filter,
        (value) => value.toCanonicalJson(),
        DynaudnormFilterSpec.fromJson,
        DynaudnormFilterSpec.jsonKeys,
      );

      final report = planner.plan(
        input: bed(),
        presetId: DynaudnormPresetId.reportOnly,
      );
      expectCanonicalRoundTrip(
        report,
        (value) => value.toCanonicalJson(),
        DynaudnormPlan.fromJson,
        DynaudnormPlan.jsonKeys,
      );
      expectCanonicalRoundTrip(
        report.warnings.first,
        (value) => value.toCanonicalJson(),
        DynaudnormWarning.fromJson,
        DynaudnormWarning.jsonKeys,
      );

      final invalid = planner.plan(
        input: bed(gausssize: 4),
        presetId: DynaudnormPresetId.dynaudnormMild,
      );
      expectCanonicalRoundTrip(
        invalid,
        (value) => value.toCanonicalJson(),
        DynaudnormPlan.fromJson,
        DynaudnormPlan.jsonKeys,
      );
      expectCanonicalRoundTrip(
        invalid.error!,
        (value) => value.toCanonicalJson(),
        DynaudnormError.fromJson,
        DynaudnormError.jsonKeys,
      );

      final missing = planner.plan(input: bed());
      expectCanonicalRoundTrip(
        missing,
        (value) => value.toCanonicalJson(),
        DynaudnormPlan.fromJson,
        DynaudnormPlan.jsonKeys,
      );
      expect(missing.errorCode, DynaudnormError.insufficientDynaudnormSpecCode);

      final mono = planner.plan(
        input: bed(channelCount: 1),
        presetId: DynaudnormPresetId.dynaudnormMild,
      );
      expectCanonicalRoundTrip(
        mono,
        (value) => value.toCanonicalJson(),
        DynaudnormPlan.fromJson,
        DynaudnormPlan.jsonKeys,
      );
      expect(mono.hasError, isFalse);
      expect(mono.expectedOutputChannelCount, 1);
    });

    test('sample-count cap is JavaScript-safe', () {
      expect(dynaudnormSampleCountMax, (1 << 53) - 1);
    });
  });
}
