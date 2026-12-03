import 'dart:convert';
import 'dart:io';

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

void expectCanonicalRoundTrip(
  String encoded,
  List<String> keys,
  String Function(Map<String, Object?> json) restore,
) {
  expectKeyOrder(encoded, keys);
  expect(restore(decodeMap(encoded)), encoded);
  expect(restore(decodeMap(restore(decodeMap(encoded)))), encoded);
}

bool _isDucked(DuckingEnvelopeSegment segment) {
  if (segment.phase == DuckingEnvelopePhase.idle) return false;
  return segment.startGainDb <
          DialogueMusicBalanceAuditor.duckedGainCeilingDb ||
      segment.endGainDb < DialogueMusicBalanceAuditor.duckedGainCeilingDb;
}

void main() {
  const planner = SidechainDuckingPlanner();
  const auditor = DialogueMusicBalanceAuditor();

  group('AutoDuckingSpec', () {
    test('targetGainDb is the negative of duckAmountDb', () {
      final spec = AutoDuckingSpec(
        thresholdDb: -18,
        duckAmountDb: 12,
        attackMs: 20,
        holdMs: 50,
        releaseMs: 200,
        ratio: 4,
      );
      expect(spec.targetGainDb, -12);
      expect(spec.presetId, isNull);
    });

    test('thresholdLinear and kneeLinear use FFmpeg 7.1.5 linear units', () {
      final spec = AutoDuckingSpec.preset(AutoDuckingPreset.podcastDialogue);
      expect(spec.thresholdLinear, closeTo(0.063095734, 1e-9));
      expect(spec.kneeLinear, closeTo(1.995262315, 1e-9));
      expect(spec.thresholdLinear, greaterThanOrEqualTo(0.000976563));
      expect(spec.thresholdLinear, lessThanOrEqualTo(1.0));
      expect(spec.kneeLinear, greaterThanOrEqualTo(1.0));
      expect(spec.kneeLinear, lessThanOrEqualTo(8.0));
    });

    test('four catalogued presets validate and keep stable ids', () {
      expect(AutoDuckingPreset.catalog, hasLength(4));
      expect(AutoDuckingPreset.catalog.map((preset) => preset.id).toList(), [
        'podcast_dialogue',
        'vlog_voiceover',
        'cinematic_subtle',
        'aggressive_broadcast',
      ]);
      for (final preset in AutoDuckingPreset.catalog) {
        final spec = AutoDuckingSpec.preset(preset);
        expect(spec.presetId, preset.id);
        expect(spec.duckAmountDb, inInclusiveRange(0.5, 36.0));
        expect(spec.thresholdDb, inInclusiveRange(-60.0, 0.0));
        expect(spec.sidechainHighPassHz, isNotNull);
        expect(AutoDuckingPreset.fromId(preset.id), preset);
        expect(spec.targetGainDb, -spec.duckAmountDb);
      }
    });

    test('toJson / fromJson / toCanonicalJson are deterministic', () {
      final spec = AutoDuckingSpec.preset(AutoDuckingPreset.vlogVoiceover);
      final encoded = spec.toCanonicalJson();
      expectCanonicalRoundTrip(
        encoded,
        AutoDuckingSpec.jsonKeys,
        (json) => AutoDuckingSpec.fromJson(json).toCanonicalJson(),
      );
      expect(AutoDuckingSpec.fromJson(decodeMap(encoded)), spec);
    });

    test('custom specs with a disabled high-pass round-trip null', () {
      final spec = AutoDuckingSpec(
        thresholdDb: -30,
        duckAmountDb: 8,
        attackMs: 10,
        holdMs: 0,
        releaseMs: 120,
        sidechainHighPassHz: null,
        ratio: 5,
        kneeDb: 4,
      );
      final encoded = spec.toCanonicalJson();
      expect(encoded, contains('"sidechainHighPassHz":null'));
      expect(encoded, contains('"presetId":null'));
      expect(AutoDuckingSpec.fromJson(decodeMap(encoded)), spec);
      expect(spec.toCanonicalJson(), encoded);
    });

    test('rejects NaN, Infinity and out-of-range parameters', () {
      AutoDuckingSpec valid({
        double thresholdDb = -18,
        double duckAmountDb = 8,
        double attackMs = 20,
        double holdMs = 40,
        double releaseMs = 200,
        double? sidechainHighPassHz = 120,
        double ratio = 4,
        double kneeDb = 6,
      }) {
        return AutoDuckingSpec(
          thresholdDb: thresholdDb,
          duckAmountDb: duckAmountDb,
          attackMs: attackMs,
          holdMs: holdMs,
          releaseMs: releaseMs,
          sidechainHighPassHz: sidechainHighPassHz,
          ratio: ratio,
          kneeDb: kneeDb,
        );
      }

      expect(() => valid(thresholdDb: -60.1), throwsArgumentError);
      expect(() => valid(thresholdDb: 0.1), throwsArgumentError);
      expect(() => valid(duckAmountDb: 0.49), throwsArgumentError);
      expect(() => valid(duckAmountDb: 36.1), throwsArgumentError);
      expect(() => valid(attackMs: 0.0), throwsArgumentError);
      expect(() => valid(holdMs: -0.1), throwsArgumentError);
      expect(() => valid(releaseMs: 9000.1), throwsArgumentError);
      expect(() => valid(sidechainHighPassHz: 59.9), throwsArgumentError);
      expect(() => valid(sidechainHighPassHz: 1000.1), throwsArgumentError);
      expect(() => valid(ratio: 0.9), throwsArgumentError);
      expect(() => valid(ratio: 20.1), throwsArgumentError);
      expect(() => valid(kneeDb: -0.1), throwsArgumentError);
      expect(() => valid(kneeDb: 18.07), throwsArgumentError);
      expect(() => valid(thresholdDb: double.nan), throwsArgumentError);
      expect(() => valid(duckAmountDb: double.infinity), throwsArgumentError);
      expect(
        () => valid(attackMs: double.negativeInfinity),
        throwsArgumentError,
      );
    });

    test('ratioForDuckAmount is deterministic and clamped', () {
      expect(
        AutoDuckingSpec.ratioForDuckAmount(duckAmountDb: 12, thresholdDb: -24),
        2.0,
      );
      expect(
        AutoDuckingSpec.ratioForDuckAmount(duckAmountDb: 36, thresholdDb: -6),
        20.0,
      );
      final mapped = AutoDuckingSpec.withMappedDynamics(
        thresholdDb: -24,
        duckAmountDb: 12,
        attackMs: 20,
        holdMs: 50,
        releaseMs: 200,
      );
      expect(mapped.ratio, 2.0);
      expect(mapped.kneeDb, 6.0);
    });
  });

  group('DuckingSpeechRegion', () {
    test('rejects inverted, negative or out-of-bed intervals', () {
      expect(
        () => DuckingSpeechRegion(startSec: 1.0, endSec: 1.0),
        throwsArgumentError,
      );
      expect(
        () => DuckingSpeechRegion(startSec: -0.1, endSec: 1.0),
        throwsArgumentError,
      );
      expect(
        () => DuckingSpeechRegion(startSec: double.nan, endSec: 1.0),
        throwsArgumentError,
      );
      final region = DuckingSpeechRegion(startSec: 1.0, endSec: 6.1);
      expect(() => region.validateAgainstDuration(6.0), throwsArgumentError);
      expect(
        () => DuckingSpeechRegion(
          startSec: 0,
          endSec: 1,
        ).validateAgainstDuration(0),
        throwsArgumentError,
      );
    });

    test('canonical JSON round-trips', () {
      final region = DuckingSpeechRegion(startSec: 1.5, endSec: 3.5);
      final encoded = region.toCanonicalJson();
      expectCanonicalRoundTrip(
        encoded,
        DuckingSpeechRegion.jsonKeys,
        (json) => DuckingSpeechRegion.fromJson(json).toCanonicalJson(),
      );
    });
  });

  group('SidechainDuckingPlanner.envelope', () {
    final spec = AutoDuckingSpec.preset(AutoDuckingPreset.podcastDialogue);

    test('covers [0, duration] with continuous idle/attack/hold/release', () {
      final plan = planner.plan(
        spec: spec,
        musicDurationSec: 6.0,
        speechRegions: [DuckingSpeechRegion(startSec: 1.5, endSec: 3.5)],
      );
      expect(plan.envelope.first.startSec, 0.0);
      expect(plan.envelope.last.endSec, 6.0);
      expect(plan.envelope.first.phase, DuckingEnvelopePhase.idle);
      expect(plan.envelope.first.startGainDb, 0.0);
      expect(plan.envelope.first.endGainDb, 0.0);

      for (var i = 1; i < plan.envelope.length; i++) {
        final prev = plan.envelope[i - 1];
        final next = plan.envelope[i];
        expect(next.startSec, closeTo(prev.endSec, 1e-12));
        expect(next.startGainDb, closeTo(prev.endGainDb, 1e-9));
      }

      final phases = plan.envelope.map((s) => s.phase).toList();
      expect(phases, [
        DuckingEnvelopePhase.idle,
        DuckingEnvelopePhase.attack,
        DuckingEnvelopePhase.hold,
        DuckingEnvelopePhase.release,
        DuckingEnvelopePhase.idle,
      ]);

      final attack = plan.envelope[1];
      expect(attack.startSec, 1.5);
      expect(attack.endSec, closeTo(1.52, 1e-12));
      expect(attack.startGainDb, 0.0);
      expect(attack.endGainDb, -12.0);

      final hold = plan.envelope[2];
      expect(hold.startGainDb, -12.0);
      expect(hold.endGainDb, -12.0);
      expect(hold.endSec, closeTo(3.58, 1e-12));

      final release = plan.envelope[3];
      expect(release.startGainDb, -12.0);
      expect(release.endGainDb, 0.0);
      expect(release.endSec, closeTo(3.83, 1e-12));

      expect(plan.envelope.last.startSec, closeTo(3.83, 1e-12));
      expect(plan.envelope.last.endGainDb, 0.0);
    });

    test('sorts unordered input and merges overlaps and sub-hold gaps', () {
      final plan = planner.plan(
        spec: spec,
        musicDurationSec: 8.0,
        speechRegions: [
          DuckingSpeechRegion(startSec: 3.0, endSec: 4.0),
          DuckingSpeechRegion(startSec: 0.5, endSec: 1.2),
          DuckingSpeechRegion(
            startSec: 1.25,
            endSec: 1.8,
          ), // gap 50 ms < 80 ms hold
          DuckingSpeechRegion(startSec: 2.9, endSec: 3.2), // overlaps 3.0-4.0
        ],
      );
      expect(plan.speechRegions.map((r) => [r.startSec, r.endSec]).toList(), [
        [0.5, 1.2],
        [1.25, 1.8],
        [2.9, 3.2],
        [3.0, 4.0],
      ]);
      expect(plan.mergedSpeechRegions, hasLength(2));
      expect(plan.mergedSpeechRegions[0].startSec, 0.5);
      expect(plan.mergedSpeechRegions[0].endSec, 1.8);
      expect(plan.mergedSpeechRegions[1].startSec, 2.9);
      expect(plan.mergedSpeechRegions[1].endSec, 4.0);
    });

    test('does not merge a gap equal to holdMs', () {
      final tight = spec.copyWith(holdMs: 100);
      final plan = planner.plan(
        spec: tight,
        musicDurationSec: 5.0,
        speechRegions: [
          DuckingSpeechRegion(startSec: 1.0, endSec: 1.5),
          DuckingSpeechRegion(startSec: 1.6, endSec: 2.0),
        ],
      );
      expect(plan.mergedSpeechRegions, hasLength(2));
    });

    test('empty regions yield a single idle envelope', () {
      final plan = planner.plan(
        spec: spec,
        musicDurationSec: 4.0,
        speechRegions: const [],
      );
      expect(plan.envelope, hasLength(1));
      expect(plan.envelope.single.phase, DuckingEnvelopePhase.idle);
      expect(plan.envelope.single.startSec, 0.0);
      expect(plan.envelope.single.endSec, 4.0);
      expect(plan.envelope.single.startGainDb, 0.0);
      expect(plan.envelope.single.endGainDb, 0.0);
    });

    test('re-attacks from the in-flight release gain without a jump', () {
      // hold 80 ms, release 250 ms, gap 200 ms >= hold so not merged,
      // but 200 ms < hold+release (330 ms) so the second attack cuts
      // the first release short.
      final plan = planner.plan(
        spec: spec,
        musicDurationSec: 4.0,
        speechRegions: [
          DuckingSpeechRegion(startSec: 0.5, endSec: 1.0),
          DuckingSpeechRegion(startSec: 1.2, endSec: 1.8),
        ],
      );
      expect(plan.mergedSpeechRegions, hasLength(2));
      for (var i = 1; i < plan.envelope.length; i++) {
        final prev = plan.envelope[i - 1];
        final next = plan.envelope[i];
        expect(next.startSec, closeTo(prev.endSec, 1e-12));
        expect(next.startGainDb, closeTo(prev.endGainDb, 1e-9));
      }
      final releaseThenAttack = <DuckingEnvelopeSegment>[];
      for (var i = 1; i < plan.envelope.length; i++) {
        if (plan.envelope[i - 1].phase == DuckingEnvelopePhase.release &&
            plan.envelope[i].phase == DuckingEnvelopePhase.attack) {
          releaseThenAttack.add(plan.envelope[i - 1]);
          releaseThenAttack.add(plan.envelope[i]);
        }
      }
      expect(releaseThenAttack, hasLength(2));
      expect(releaseThenAttack.first.endGainDb, lessThan(-0.25));
      expect(releaseThenAttack.first.endGainDb, greaterThan(-12.0));
      expect(
        releaseThenAttack.last.startGainDb,
        releaseThenAttack.first.endGainDb,
      );
    });

    test('rejects a non-finite or out-of-range music duration', () {
      expect(
        () => planner.plan(
          spec: spec,
          musicDurationSec: 0,
          speechRegions: const [],
        ),
        throwsArgumentError,
      );
      expect(
        () => planner.plan(
          spec: spec,
          musicDurationSec: double.nan,
          speechRegions: const [],
        ),
        throwsArgumentError,
      );
      expect(
        () => planner.plan(
          spec: spec,
          musicDurationSec: 86400.1,
          speechRegions: const [],
        ),
        throwsArgumentError,
      );
    });
  });

  group('SidechainDuckingPlanner.filter graphs', () {
    test('compiles a legal FFmpeg 7.1.5 sidechaincompress graph', () {
      final spec = AutoDuckingSpec.preset(AutoDuckingPreset.podcastDialogue);
      final plan = planner.plan(
        spec: spec,
        musicDurationSec: 6.0,
        speechRegions: [DuckingSpeechRegion(startSec: 1.5, endSec: 3.5)],
      );
      expect(
        plan.sidechainFilterGraph,
        '[1:a]highpass=f=120.0,apad=pad_dur=1.0[sc];'
        '[0:a]apad=pad_dur=1.0[main];'
        '[main][sc]sidechaincompress=threshold=0.06309573:ratio=8.0:'
        'attack=20.0:release=250.0:makeup=1.0:knee=1.99526231:'
        'detection=rms:link=average[tmp];'
        '[tmp]atrim=start=0:end=6.0,asetpts=PTS-STARTPTS[ducked]',
      );
      expect(plan.sidechainMixFilterGraph, contains('asplit=2[scraw][voxraw]'));
      expect(
        plan.sidechainMixFilterGraph,
        contains('highpass=f=120.0,asplit=2'),
      );
      expect(
        plan.sidechainMixFilterGraph,
        contains('amix=inputs=2:duration=longest:normalize=0'),
      );
      expect(plan.sidechainMixFilterGraph, contains('atrim=start=0:end=6.0'));
    });

    test('omits highpass when the sidechain cutoff is disabled', () {
      final spec = AutoDuckingSpec.preset(AutoDuckingPreset.podcastDialogue)
          .copyWith(sidechainHighPassHz: null, presetId: null);
      expect(
        planner.compileSidechainFilterGraph(spec),
        startsWith('[0:a][1:a]sidechaincompress='),
      );
      expect(
        planner.compileSidechainFilterGraph(spec),
        isNot(contains('highpass')),
      );
      expect(
        planner.compileSidechainMixFilterGraph(spec),
        startsWith('[1:a]asplit=2[sc][vox]'),
      );
    });

    test('volume graph interpolates dB and escapes commas', () {
      final plan = planner.plan(
        spec: AutoDuckingSpec.preset(AutoDuckingPreset.podcastDialogue),
        musicDurationSec: 6.0,
        speechRegions: [DuckingSpeechRegion(startSec: 1.5, endSec: 3.5)],
      );
      expect(plan.volumeFilterGraph, startsWith('volume='));
      expect(plan.volumeFilterGraph, endsWith(':eval=frame'));
      expect(plan.volumeFilterGraph, contains(r'\,'));
      expect(plan.volumeFilterGraph, contains(r'pow(10\,'));
      expect(plan.volumeFilterGraph, contains('if(lt(t'));
      // Constant idle / hold spans use a constant linear gain or pow.
      expect(plan.volumeFilterGraph, contains('1.0'));
      expect(plan.volumeFilterGraph, contains(r'pow(10\,-12.0/20)'));
    });
  });

  group('SidechainDuckingPlan JSON', () {
    test('canonical JSON round-trips with fixed key order', () {
      final plan = planner.plan(
        spec: AutoDuckingSpec.preset(AutoDuckingPreset.cinematicSubtle),
        musicDurationSec: 5.0,
        speechRegions: [DuckingSpeechRegion(startSec: 1.0, endSec: 2.0)],
      );
      final encoded = plan.toCanonicalJson();
      expectCanonicalRoundTrip(
        encoded,
        SidechainDuckingPlan.jsonKeys,
        (json) => SidechainDuckingPlan.fromJson(json).toCanonicalJson(),
      );
      expect(SidechainDuckingPlan.fromJson(decodeMap(encoded)), plan);
    });
  });

  group('DialogueMusicBalanceAuditor', () {
    test('passes a well-balanced ducked bed with a smooth envelope', () {
      final plan = planner.plan(
        spec: AutoDuckingSpec.preset(AutoDuckingPreset.podcastDialogue),
        musicDurationSec: 6.0,
        speechRegions: [DuckingSpeechRegion(startSec: 1.5, endSec: 3.5)],
      );
      final report = auditor.audit(
        dialogueActiveLoudnessDb: -16.0,
        musicUnduckedLoudnessDb: -14.0,
        musicDuckedLoudnessDb: -26.0,
        plan: plan,
      );
      expect(report.status, DialogueMusicBalanceStatus.pass);
      expect(report.findings, isEmpty);
      expect(report.snrUnduckedDb, -2.0);
      expect(report.snrDuckedDb, 10.0);
      expect(report.duckingHeadroomDb, 12.0);
      expect(report.maxContinuousDuckSec, closeTo(2.33, 1e-9));
      expect(report.maxContinuousDuckRatio, closeTo(2.33 / 6.0, 1e-9));
      expect(report.maxSlopeDbPerSec, closeTo(12.0 / 0.02, 1e-6));

      final encoded = report.toCanonicalJson();
      expectCanonicalRoundTrip(
        encoded,
        DialogueMusicBalanceReport.jsonKeys,
        (json) => DialogueMusicBalanceReport.fromJson(json).toCanonicalJson(),
      );
      expect(
        DialogueMusicBalanceReport.fromJson(decodeMap(encoded))
            .toCanonicalJson(),
        encoded,
      );
    });

    test('fails a gain jump and a too-low ducked SNR', () {
      final broken = [
        DuckingEnvelopeSegment(
          phase: DuckingEnvelopePhase.idle,
          startSec: 0,
          endSec: 1,
          startGainDb: 0,
          endGainDb: 0,
        ),
        DuckingEnvelopeSegment(
          phase: DuckingEnvelopePhase.hold,
          startSec: 1,
          endSec: 2,
          startGainDb: -12,
          endGainDb: -12,
        ),
      ];
      final report = auditor.audit(
        dialogueActiveLoudnessDb: -20.0,
        musicUnduckedLoudnessDb: -14.0,
        musicDuckedLoudnessDb: -16.0,
        envelope: broken,
        musicDurationSec: 2.0,
      );
      expect(report.status, DialogueMusicBalanceStatus.fail);
      expect(
        report.findings.map((f) => f.code),
        containsAll(['envelope_gain_jump', 'snr_too_low']),
      );
    });

    test('warns on marginal SNR, short headroom and a long duck', () {
      final almostAlways = AutoDuckingSpec(
        thresholdDb: -24,
        duckAmountDb: 12,
        attackMs: 20,
        holdMs: 80,
        releaseMs: 250,
        ratio: 8,
        kneeDb: 6,
      );
      final plan = planner.plan(
        spec: almostAlways,
        musicDurationSec: 6.0,
        speechRegions: [DuckingSpeechRegion(startSec: 0.2, endSec: 4.8)],
      );
      // Duck window: 0.2 .. 4.8+0.08+0.25 = 5.13, ratio 4.93/6 ≈ 0.822.
      expect(plan.envelope, isNotEmpty);
      final ducked = plan.envelope
          .where(_isDucked)
          .map((s) => s.durationSec)
          .fold<double>(0, (a, b) => a + b);
      expect(ducked / 6.0, inInclusiveRange(0.80, 0.949));
      final report = auditor.audit(
        dialogueActiveLoudnessDb: -14.0,
        musicUnduckedLoudnessDb: -16.0,
        musicDuckedLoudnessDb: -19.0, // 3 dB headroom vs planned 12; SNR 5 dB
        plan: plan,
      );
      expect(report.status, DialogueMusicBalanceStatus.warn);
      expect(report.snrDuckedDb, 5.0);
      expect(report.duckingHeadroomDb, 3.0);
      expect(
        report.findings.map((f) => f.code).toSet(),
        containsAll({
          'snr_marginal',
          'insufficient_ducking_headroom',
          'long_continuous_duck',
        }),
      );
      expect(
        report.findings.every(
          (f) => f.severity == DialogueMusicBalanceSeverity.warn,
        ),
        isTrue,
      );
    });

    test('fails when a continuous duck covers almost the whole bed', () {
      final plan = planner.plan(
        spec: AutoDuckingSpec.preset(AutoDuckingPreset.podcastDialogue),
        musicDurationSec: 2.0,
        speechRegions: [DuckingSpeechRegion(startSec: 0.01, endSec: 1.99)],
      );
      final report = auditor.audit(
        dialogueActiveLoudnessDb: -10.0,
        musicUnduckedLoudnessDb: -16.0,
        musicDuckedLoudnessDb: -28.0,
        plan: plan,
      );
      expect(report.maxContinuousDuckRatio, greaterThanOrEqualTo(0.95));
      expect(report.status, DialogueMusicBalanceStatus.fail);
      expect(
        report.findings.any((f) => f.code == 'long_continuous_duck'),
        isTrue,
      );
    });
  });

  group('web safety', () {
    test(
      'ducking library sources do not import dart:io or use 64-bit literals',
      () {
        final root = Directory('packages/studio_audio_dsp/lib/src/ducking');
        final fallback = Directory('lib/src/ducking');
        final dir = root.existsSync() ? root : fallback;
        expect(dir.existsSync(), isTrue, reason: 'missing ${dir.path}');
        final dartFiles = dir
            .listSync()
            .whereType<File>()
            .where((file) => file.path.endsWith('.dart'))
            .toList();
        expect(dartFiles, isNotEmpty);
        final forbidden = RegExp(
          r"""import\s+['\"]dart:io['\"]|0x7fffffffffffffff|1\s*<<\s*6[2-9]|922337203685477""",
        );
        for (final file in dartFiles) {
          final source = file.readAsStringSync();
          expect(
            forbidden.hasMatch(source),
            isFalse,
            reason: '${file.path} contains a web-unsafe construct',
          );
        }
      },
    );

    test('existing AutoDuckingProcessor symbol remains distinct', () {
      final processor = AutoDuckingProcessor(sampleRate: 48000);
      final spec = AutoDuckingSpec.preset(AutoDuckingPreset.podcastDialogue);
      expect(processor.reductionDb, 9);
      expect(spec.duckAmountDb, 12);
    });
  });
}
