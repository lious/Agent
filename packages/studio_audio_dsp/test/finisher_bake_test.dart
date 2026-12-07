import 'dart:convert';

import 'package:studio_audio_dsp/src/finisher_bake/finisher_bake_units.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:test/test.dart';

AudioFinisherBakeInput bakeInput({
  double durationSec = 3,
  int sampleRateHz = 48000,
  int channelCount = 2,
  int inputIndex = 0,
  List<String>? segmentPresetIds,
}) {
  return AudioFinisherBakeInput(
    durationSec: durationSec,
    sampleRateHz: sampleRateHz,
    channelCount: channelCount,
    inputIndex: inputIndex,
    segmentPresetIds: segmentPresetIds,
  );
}

const forbiddenTokens = <String>[
  'loudnorm',
  'enable=',
  'alimiter',
  'atrim',
  '[dn_out]',
  '[ap_out]',
];

void expectNoForbidden(String graph) {
  for (final token in forbiddenTokens) {
    expect(graph.contains(token), isFalse, reason: 'found $token in $graph');
  }
  expect(emitsBareApad(graph), isFalse, reason: 'bare apad in $graph');
}

void main() {
  const planner = AudioFinisherBakePlanner();

  group('AudioFinisherBakePreset catalog', () {
    test('exposes Increment 36.04 bake-chain identifiers', () {
      expect(
        [for (final preset in AudioFinisherBakePreset.catalog) preset.id.id],
        [
          'audio_bake_dynaudnorm_mild_then_apad_1s',
          'report_only',
        ],
      );
      expect(
        audioFinisherBakeDefaultPresetId,
        'audio_bake_dynaudnorm_mild_then_apad_1s',
      );
      expect(
        AudioFinisherBakePreset.workbenchDefault.id.id,
        audioFinisherBakeDefaultPresetId,
      );
      expect(
        AudioFinisherBakePreset
            .audioBakeDynaudnormMildThenApad1s.segmentPresetIds,
        ['dynaudnorm_mild', 'apad_1s'],
      );
      expect(audioFinisherBakeMaxSafeInt, (1 << 53) - 1);
      expect(audioFinisherBakeSampleCountMax, (1 << 53) - 1);
    });

    test('round-trip preserves catalog presets with fixed key order', () {
      for (final preset in AudioFinisherBakePreset.catalog) {
        final encoded = preset.toCanonicalJson();
        final restored = AudioFinisherBakePreset.fromJson(
          jsonDecode(encoded) as Map<String, dynamic>,
        );
        expect(restored, preset);
        expect(encoded.indexOf('"id"'), lessThan(encoded.indexOf('"nameZh"')));
        expect(
          encoded.indexOf('"nameZh"'),
          lessThan(encoded.indexOf('"nameEn"')),
        );
        expect(
          encoded.indexOf('"reportsOnly"'),
          lessThan(encoded.indexOf('"segmentPresetIds"')),
        );
      }
    });
  });

  group('AudioFinisherBakePlanner stitching', () {
    test('locked default chain rewrites pads to a1 then aout', () {
      final plan = planner.plan(
        input: bakeInput(),
        presetId: AudioFinisherBakePresetId.audioBakeDynaudnormMildThenApad1s,
      );
      expect(plan.ok, isTrue);
      expect(plan.appliesBake, isTrue);
      expect(plan.filterGraph, audioBakeDynaudnormMildThenApad1sGraph);
      expect(plan.outputLabel, 'aout');
      expect(plan.filterGraph.contains('[dn_out]'), isFalse);
      expect(plan.filterGraph.contains('[ap_out]'), isFalse);
      expect(plan.filterGraph.contains('[a1]'), isTrue);
      expect(plan.filterGraph.endsWith('[aout]'), isTrue);
      expect(plan.appliedSegmentPresetIds, ['dynaudnorm_mild', 'apad_1s']);
      expect(plan.expectedOutputDurationSec, 4.0);
      expect(plan.expectedOutputSampleRateHz, 48000);
      expect(plan.expectedOutputChannelCount, 2);
      expectNoForbidden(plan.filterGraph);
      expect(plan.segments, hasLength(2));
      expect(plan.segments.first.sourceFilterGraph.contains('[dn_out]'), isTrue);
      expect(plan.segments.last.sourceFilterGraph.contains('[ap_out]'), isTrue);
      expect(
        plan.segments.first.rewrittenFilterGraph.contains('[dn_out]'),
        isFalse,
      );
      expect(
        plan.segments.last.rewrittenFilterGraph.contains('[ap_out]'),
        isFalse,
      );
    });

    test('planPreset matches plan() for catalog ids', () {
      for (final id in AudioFinisherBakePresetId.catalog) {
        final via = planner.planPreset(id, durationSec: 3);
        final direct = planner.plan(input: bakeInput(), presetId: id);
        expect(via.filterGraph, direct.filterGraph);
        expect(via.toCanonicalJson(), direct.toCanonicalJson());
      }
    });

    test('ordered segment ids dynaudnorm_mild then apad_1s match locked chain',
        () {
      final plan = planner.plan(
        input: bakeInput(
          segmentPresetIds: const ['dynaudnorm_mild', 'apad_1s'],
        ),
      );
      expect(plan.filterGraph, audioBakeDynaudnormMildThenApad1sGraph);
      expect(plan.ok, isTrue);
    });

    test('single dynaudnorm_mild ends at aout without dn_out', () {
      final plan = planner.plan(
        input: bakeInput(segmentPresetIds: const ['dynaudnorm_mild']),
      );
      expect(plan.ok, isTrue);
      expect(
        plan.filterGraph,
        '[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=10:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[aout]',
      );
      expect(plan.filterGraph.contains('[dn_out]'), isFalse);
      expect(plan.expectedOutputDurationSec, 3.0);
      expectNoForbidden(plan.filterGraph);
    });

    test('single apad_1s ends at aout without ap_out', () {
      final plan = planner.plan(
        input: bakeInput(segmentPresetIds: const ['apad_1s']),
      );
      expect(plan.ok, isTrue);
      expect(plan.filterGraph, '[0:a]apad=pad_dur=1[aout]');
      expect(plan.filterGraph.contains('[ap_out]'), isFalse);
      expect(plan.expectedOutputDurationSec, 4.0);
      expectNoForbidden(plan.filterGraph);
    });

    test('dynaudnorm_strong then apad_whole_4s rewrites pads', () {
      final plan = planner.plan(
        input: bakeInput(
          segmentPresetIds: const ['dynaudnorm_strong', 'apad_whole_4s'],
        ),
      );
      expect(plan.ok, isTrue);
      expect(
        plan.filterGraph,
        '[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=100:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[a1];'
        '[a1]apad=whole_dur=4[aout]',
      );
      expect(plan.expectedOutputDurationSec, 4.0);
      expectNoForbidden(plan.filterGraph);
    });

    test('pad rewrite helper keeps child body intact', () {
      const source =
          '[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=10:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[dn_out]';
      final rewritten = rewriteAudioFinisherBakePads(
        sourceGraph: source,
        childOutputLabel: 'dn_out',
        inputPad: '0:a',
        outputPad: 'a1',
      );
      expect(
        rewritten,
        '[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=10:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[a1]',
      );
    });

    test('accepts mono geometry without rewriting channel count', () {
      final plan = planner.plan(
        input: bakeInput(
          channelCount: 1,
          segmentPresetIds: const ['dynaudnorm_mild', 'apad_1s'],
        ),
      );
      expect(plan.ok, isTrue);
      expect(plan.expectedOutputChannelCount, 1);
      expect(plan.expectedOutputSampleRateHz, 48000);
      expect(plan.filterGraph.contains('[aout]'), isTrue);
      expectNoForbidden(plan.filterGraph);
    });
  });

  group('skip / invalid / insufficient paths', () {
    test('report_only bake preset emits empty graph and warning', () {
      final plan = planner.plan(
        input: bakeInput(),
        presetId: AudioFinisherBakePresetId.reportOnly,
      );
      expect(plan.ok, isTrue);
      expect(plan.isReportOnly, isTrue);
      expect(plan.appliesBake, isFalse);
      expect(plan.filterGraph, isEmpty);
      expect(plan.warnings, isNotEmpty);
      expect(plan.warnings.first.code, 'report_only_no_filter');
      expectNoForbidden(plan.filterGraph);
    });

    test('all report_only segments → insufficientBakeSpec', () {
      final plan = planner.plan(
        input: bakeInput(
          segmentPresetIds: const ['report_only', 'report_only'],
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.errorCode, 'insufficientBakeSpec');
      expect(plan.filterGraph, isEmpty);
      expect(plan.skippedSegmentPresetIds, ['report_only', 'report_only']);
    });

    test('empty segment list → insufficientBakeSpec', () {
      final plan = planner.plan(
        input: bakeInput(segmentPresetIds: const []),
      );
      expect(plan.ok, isFalse);
      expect(plan.errorCode, 'insufficientBakeSpec');
      expect(plan.filterGraph, isEmpty);
    });

    test('missing segments and no preset → insufficientBakeSpec', () {
      final plan = planner.plan(input: bakeInput());
      expect(plan.ok, isFalse);
      expect(plan.errorCode, 'insufficientBakeSpec');
      expect(plan.filterGraph, isEmpty);
    });

    test('apad before dynaudnorm → invalidBakeSpec empty graph', () {
      final plan = planner.plan(
        input: bakeInput(
          segmentPresetIds: const ['apad_1s', 'dynaudnorm_mild'],
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.errorCode, 'invalidBakeSpec');
      expect(plan.filterGraph, isEmpty);
      expect(plan.appliesBake, isFalse);
    });

    test('unknown segment id → invalidBakeSpec empty graph', () {
      final plan = planner.plan(
        input: bakeInput(segmentPresetIds: const ['loudnorm_fake']),
      );
      expect(plan.ok, isFalse);
      expect(plan.errorCode, 'invalidBakeSpec');
      expect(plan.filterGraph, isEmpty);
    });

    test('unknown bake preset id → invalidBakeSpec empty graph', () {
      final plan = planner.plan(
        input: bakeInput(),
        bakePresetId: 'not_a_real_bake',
      );
      expect(plan.ok, isFalse);
      expect(plan.errorCode, 'invalidBakeSpec');
      expect(plan.filterGraph, isEmpty);
    });

    test('unsupported 5.1 layout → empty graph', () {
      final plan = planner.plan(
        input: bakeInput(
          channelCount: 6,
          segmentPresetIds: const ['apad_1s'],
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.errorCode, 'unsupportedChannelLayout');
      expect(plan.filterGraph, isEmpty);
    });
  });

  group('JSON round-trip and isolation', () {
    test('successful plan round-trips with fixed key order', () {
      final plan = planner.plan(
        input: bakeInput(),
        presetId: AudioFinisherBakePresetId.audioBakeDynaudnormMildThenApad1s,
      );
      final encoded = plan.toCanonicalJson();
      final restored = AudioFinisherBakePlan.fromJson(
        jsonDecode(encoded) as Map<String, dynamic>,
      );
      expect(restored, plan);
      expect(encoded.indexOf('"presetId"'), lessThan(encoded.indexOf('"preset"')));
      expect(encoded.indexOf('"filter"'), greaterThan(encoded.indexOf('"error"')));
      expectNoForbidden(restored.filterGraph);
    });

    test('does not occupy sibling workbench / child prefixes', () {
      expect(audioFinisherBakeStatePrefix, 'audioFinisherBake');
      expect(audioFinisherBakePackagePrefix, 'p36-audio-bake-');
      expect(audioFinisherBakeStatePrefix.startsWith('audioPad'), isFalse);
      expect(audioFinisherBakeStatePrefix.startsWith('dynaudNorm'), isFalse);
      expect(audioFinisherBakePackagePrefix.startsWith('p35-apad-'), isFalse);
      expect(
        audioFinisherBakePackagePrefix.startsWith('p34-dynaudnorm-'),
        isFalse,
      );
      // Workbench finisherBake* / p36-bake-* reserved for 36.05.
      expect(audioFinisherBakeStatePrefix, isNot('finisherBake'));
      expect(audioFinisherBakePackagePrefix.startsWith('p36-bake-'), isFalse);
    });

    test('required segment catalog covers the Increment 36.04 brief', () {
      expect(
        audioFinisherBakeRequiredSegmentIds,
        containsAll([
          'dynaudnorm_mild',
          'dynaudnorm_strong',
          'apad_1s',
          'apad_whole_4s',
        ]),
      );
    });
  });
}
