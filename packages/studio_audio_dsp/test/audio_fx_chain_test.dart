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

void main() {
  const planner = AudioFxChainPlanner();

  group('ParametricEqBand', () {
    test('compiles each band type to the matching FFmpeg 7.1.5 filter', () {
      final highPass = ParametricEqBand(
        type: ParametricEqBandType.highPass,
        frequencyHz: 80,
        q: 0.707,
      );
      expect(
        highPass.toFilterFragment(),
        'highpass=frequency=80.0:width_type=q:width=0.707',
      );

      final lowShelf = ParametricEqBand(
        type: ParametricEqBandType.lowShelf,
        frequencyHz: 120,
        gainDb: 2.5,
        q: 0.7,
      );
      expect(
        lowShelf.toFilterFragment(),
        'lowshelf=frequency=120.0:width_type=q:width=0.7:gain=2.5',
      );

      final peak = ParametricEqBand(
        type: ParametricEqBandType.peak,
        frequencyHz: 1000,
        gainDb: -3,
        q: 1.4,
      );
      expect(
        peak.toFilterFragment(),
        'equalizer=frequency=1000.0:width_type=q:width=1.4:gain=-3.0',
      );

      final highShelf = ParametricEqBand(
        type: ParametricEqBandType.highShelf,
        frequencyHz: 8000,
        gainDb: 3,
        q: 0.7,
      );
      expect(
        highShelf.toFilterFragment(),
        'highshelf=frequency=8000.0:width_type=q:width=0.7:gain=3.0',
      );

      final lowPass = ParametricEqBand(
        type: ParametricEqBandType.lowPass,
        frequencyHz: 12000,
        q: 0.707,
      );
      expect(
        lowPass.toFilterFragment(),
        'lowpass=frequency=12000.0:width_type=q:width=0.707',
      );
    });

    test('bypass skips the filter fragment', () {
      final band = ParametricEqBand(
        type: ParametricEqBandType.peak,
        frequencyHz: 1000,
        gainDb: 3,
        bypass: true,
      );
      expect(band.toFilterFragment(), isNull);
    });

    test('toJson / fromJson / toCanonicalJson are deterministic', () {
      final band = ParametricEqBand(
        type: ParametricEqBandType.peak,
        frequencyHz: 3500,
        gainDb: 2,
        q: 1.2,
      );
      final encoded = band.toCanonicalJson();
      expectKeyOrder(encoded, ParametricEqBand.jsonKeys);
      final restored = ParametricEqBand.fromJson(decodeMap(encoded));
      expect(restored, band);
      expect(restored.toCanonicalJson(), encoded);
    });

    test('rejects out-of-range frequency, gain, Q and non-finite values', () {
      expect(
        () => ParametricEqBand(
          type: ParametricEqBandType.highPass,
          frequencyHz: 19.9,
        ),
        throwsArgumentError,
      );
      expect(
        () => ParametricEqBand(
          type: ParametricEqBandType.highPass,
          frequencyHz: 20000.1,
        ),
        throwsArgumentError,
      );
      expect(
        () => ParametricEqBand(
          type: ParametricEqBandType.peak,
          frequencyHz: 1000,
          gainDb: 24.1,
        ),
        throwsArgumentError,
      );
      expect(
        () => ParametricEqBand(
          type: ParametricEqBandType.peak,
          frequencyHz: 1000,
          q: 0.09,
        ),
        throwsArgumentError,
      );
      expect(
        () => ParametricEqBand(
          type: ParametricEqBandType.peak,
          frequencyHz: double.nan,
        ),
        throwsArgumentError,
      );
      expect(
        () => ParametricEqBand(
          type: ParametricEqBandType.peak,
          frequencyHz: 1000,
          gainDb: double.infinity,
        ),
        throwsArgumentError,
      );
      expect(
        () => ParametricEqBandType.fromId('not-a-band'),
        throwsArgumentError,
      );
    });
  });

  group('DynamicsCompressorSpec', () {
    test('compiles dB threshold, makeup and knee to linear acompressor args', () {
      final spec = DynamicsCompressorSpec(
        thresholdDb: -18,
        ratio: 4,
        attackMs: 10,
        releaseMs: 100,
        makeupDb: 6,
        kneeDb: 6,
      );
      // 10^(-18/20) ≈ 0.12589254; 10^(6/20) ≈ 1.99526231
      expect(spec.thresholdLinear, closeTo(math.pow(10, -18 / 20), 1e-12));
      expect(spec.makeupLinear, closeTo(math.pow(10, 6 / 20), 1e-12));
      expect(spec.kneeLinear, closeTo(math.pow(10, 6 / 20), 1e-12));
      final fragment = spec.toFilterFragment()!;
      expect(fragment, startsWith('acompressor='));
      expect(fragment, contains('threshold=0.12589254'));
      expect(fragment, contains('ratio=4.0'));
      expect(fragment, contains('attack=10.0'));
      expect(fragment, contains('release=100.0'));
      expect(fragment, contains('makeup=1.99526231'));
      expect(fragment, contains('knee=1.99526231'));
      expect(fragment, isNot(contains('threshold=-18')));
    });

    test('0 dB makeup and knee compile to linear 1.0', () {
      final spec = DynamicsCompressorSpec(
        thresholdDb: 0,
        ratio: 1,
        attackMs: 0.01,
        releaseMs: 0.01,
        makeupDb: 0,
        kneeDb: 0,
      );
      expect(spec.thresholdLinear, 1.0);
      expect(spec.makeupLinear, 1.0);
      expect(spec.kneeLinear, 1.0);
      expect(
        spec.toFilterFragment(),
        'acompressor=threshold=1.0:ratio=1.0:attack=0.01:release=0.01:makeup=1.0:knee=1.0',
      );
    });

    test('toJson / fromJson / toCanonicalJson are deterministic', () {
      final spec = DynamicsCompressorSpec(
        thresholdDb: -18,
        ratio: 3,
        attackMs: 15,
        releaseMs: 120,
        makeupDb: 3,
        kneeDb: 6,
      );
      final encoded = spec.toCanonicalJson();
      expectKeyOrder(encoded, DynamicsCompressorSpec.jsonKeys);
      final restored = DynamicsCompressorSpec.fromJson(decodeMap(encoded));
      expect(restored, spec);
      expect(restored.toCanonicalJson(), encoded);
    });

    test('rejects values outside the FFmpeg 7.1.5 acompressor ranges', () {
      expect(
        () => DynamicsCompressorSpec(
          thresholdDb: -61,
          ratio: 2,
          attackMs: 10,
          releaseMs: 100,
        ),
        throwsArgumentError,
      );
      expect(
        () => DynamicsCompressorSpec(
          thresholdDb: 0.1,
          ratio: 2,
          attackMs: 10,
          releaseMs: 100,
        ),
        throwsArgumentError,
      );
      expect(
        () => DynamicsCompressorSpec(
          thresholdDb: -18,
          ratio: 0.9,
          attackMs: 10,
          releaseMs: 100,
        ),
        throwsArgumentError,
      );
      expect(
        () => DynamicsCompressorSpec(
          thresholdDb: -18,
          ratio: 20.1,
          attackMs: 10,
          releaseMs: 100,
        ),
        throwsArgumentError,
      );
      expect(
        () => DynamicsCompressorSpec(
          thresholdDb: -18,
          ratio: 2,
          attackMs: 0,
          releaseMs: 100,
        ),
        throwsArgumentError,
      );
      expect(
        () => DynamicsCompressorSpec(
          thresholdDb: -18,
          ratio: 2,
          attackMs: 10,
          releaseMs: 100,
          makeupDb: -0.1,
        ),
        throwsArgumentError,
      );
      expect(
        () => DynamicsCompressorSpec(
          thresholdDb: -18,
          ratio: 2,
          attackMs: 10,
          releaseMs: 100,
          makeupDb: 36.13,
        ),
        throwsArgumentError,
      );
      expect(
        () => DynamicsCompressorSpec(
          thresholdDb: -18,
          ratio: 2,
          attackMs: 10,
          releaseMs: 100,
          kneeDb: 18.07,
        ),
        throwsArgumentError,
      );
      expect(
        () => DynamicsCompressorSpec(
          thresholdDb: double.nan,
          ratio: 2,
          attackMs: 10,
          releaseMs: 100,
        ),
        throwsArgumentError,
      );
    });

    test('bypass skips the filter fragment', () {
      final spec = DynamicsCompressorSpec(
        thresholdDb: -18,
        ratio: 3,
        attackMs: 10,
        releaseMs: 100,
        bypass: true,
      );
      expect(spec.toFilterFragment(), isNull);
    });
  });

  group('NoiseGateSpec', () {
    test('compiles dB threshold and range to linear agate args', () {
      final spec = NoiseGateSpec(
        thresholdDb: -40,
        ratio: 10,
        rangeDb: -50,
        attackMs: 5,
        releaseMs: 120,
      );
      expect(spec.thresholdLinear, closeTo(math.pow(10, -40 / 20), 1e-12));
      expect(spec.rangeLinear, closeTo(math.pow(10, -50 / 20), 1e-12));
      final fragment = spec.toFilterFragment()!;
      expect(fragment, startsWith('agate='));
      expect(fragment, contains('threshold=0.01'));
      expect(fragment, contains('ratio=10.0'));
      expect(fragment, contains('range=0.00316228'));
      expect(fragment, contains('attack=5.0'));
      expect(fragment, contains('release=120.0'));
    });

    test('toJson / fromJson / toCanonicalJson are deterministic', () {
      final spec = NoiseGateSpec(
        thresholdDb: -42,
        ratio: 8,
        rangeDb: -48,
        attackMs: 6,
        releaseMs: 90,
      );
      final encoded = spec.toCanonicalJson();
      expectKeyOrder(encoded, NoiseGateSpec.jsonKeys);
      final restored = NoiseGateSpec.fromJson(decodeMap(encoded));
      expect(restored, spec);
      expect(restored.toCanonicalJson(), encoded);
    });

    test('rejects out-of-range and non-finite values', () {
      expect(
        () => NoiseGateSpec(
          thresholdDb: -90.1,
          ratio: 2,
          rangeDb: -20,
          attackMs: 5,
          releaseMs: 50,
        ),
        throwsArgumentError,
      );
      expect(
        () => NoiseGateSpec(
          thresholdDb: -40,
          ratio: 0.5,
          rangeDb: -20,
          attackMs: 5,
          releaseMs: 50,
        ),
        throwsArgumentError,
      );
      expect(
        () => NoiseGateSpec(
          thresholdDb: -40,
          ratio: 2,
          rangeDb: 0.1,
          attackMs: 5,
          releaseMs: 50,
        ),
        throwsArgumentError,
      );
      expect(
        () => NoiseGateSpec(
          thresholdDb: -40,
          ratio: 2,
          rangeDb: -20,
          attackMs: double.infinity,
          releaseMs: 50,
        ),
        throwsArgumentError,
      );
    });

    test('bypass skips the filter fragment', () {
      final spec = NoiseGateSpec(
        thresholdDb: -40,
        ratio: 8,
        rangeDb: -40,
        attackMs: 5,
        releaseMs: 80,
        bypass: true,
      );
      expect(spec.toFilterFragment(), isNull);
    });
  });

  group('DeEsserSpec', () {
    test('compiles to FFmpeg deesser using 0..1 i/m/f units', () {
      final spec = DeEsserSpec(
        centerFrequencyHz: 6500,
        intensity: 0.4,
        maxReductionDb: 8,
        frequencyKeep: 0.5,
        mode: DeEsserMode.output,
      );
      // 8 / 24 = 1/3 ≈ 0.33333333
      expect(spec.maxDeessLinear, closeTo(8 / 24, 1e-12));
      expect(
        spec.toFilterFragment(),
        'deesser=i=0.4:m=0.33333333:f=0.5:s=o',
      );
    });

    test('mode maps to s=i / s=o / s=e and 24 dB maps to m=1', () {
      expect(
        DeEsserSpec(
          centerFrequencyHz: 7000,
          intensity: 1,
          maxReductionDb: 24,
          frequencyKeep: 0,
          mode: DeEsserMode.input,
        ).toFilterFragment(),
        'deesser=i=1.0:m=1.0:f=0.0:s=i',
      );
      expect(
        DeEsserSpec(
          centerFrequencyHz: 7000,
          intensity: 0,
          maxReductionDb: 0,
          frequencyKeep: 1,
          mode: DeEsserMode.ess,
        ).toFilterFragment(),
        'deesser=i=0.0:m=0.0:f=1.0:s=e',
      );
    });

    test('toJson preserves centerFrequencyHz and is deterministic', () {
      final spec = DeEsserSpec(
        centerFrequencyHz: 7500,
        intensity: 0.6,
        maxReductionDb: 12,
      );
      final encoded = spec.toCanonicalJson();
      expectKeyOrder(encoded, DeEsserSpec.jsonKeys);
      expect(encoded, contains('"centerFrequencyHz":7500.0'));
      final restored = DeEsserSpec.fromJson(decodeMap(encoded));
      expect(restored, spec);
      expect(restored.centerFrequencyHz, 7500);
      expect(restored.toCanonicalJson(), encoded);
    });

    test('rejects out-of-range values and unknown modes', () {
      expect(
        () => DeEsserSpec(centerFrequencyHz: 19, intensity: 0.5),
        throwsArgumentError,
      );
      expect(
        () => DeEsserSpec(centerFrequencyHz: 6500, intensity: 1.1),
        throwsArgumentError,
      );
      expect(
        () => DeEsserSpec(
          centerFrequencyHz: 6500,
          intensity: 0.5,
          maxReductionDb: 24.1,
        ),
        throwsArgumentError,
      );
      expect(
        () => DeEsserSpec(
          centerFrequencyHz: 6500,
          intensity: 0.5,
          frequencyKeep: -0.1,
        ),
        throwsArgumentError,
      );
      expect(() => DeEsserMode.fromId('widen'), throwsArgumentError);
    });

    test('bypass skips the filter fragment', () {
      expect(
        DeEsserSpec(
          centerFrequencyHz: 6500,
          intensity: 0.4,
          bypass: true,
        ).toFilterFragment(),
        isNull,
      );
    });
  });

  group('AudioFxLimiterSpec', () {
    test('compiles dB ceiling to linear alimiter with latency compensation', () {
      final spec = AudioFxLimiterSpec(limitDb: -1);
      expect(spec.limitLinear, closeTo(math.pow(10, -1 / 20), 1e-12));
      expect(
        spec.toFilterFragment(),
        'alimiter=limit=0.89125094:attack=5.0:release=50.0:level=false:latency=true',
      );
    });

    test('toJson / fromJson / toCanonicalJson are deterministic', () {
      final spec = AudioFxLimiterSpec(
        limitDb: -1.5,
        attackMs: 4,
        releaseMs: 40,
        autoLevel: false,
        compensateLatency: true,
      );
      final encoded = spec.toCanonicalJson();
      expectKeyOrder(encoded, AudioFxLimiterSpec.jsonKeys);
      final restored = AudioFxLimiterSpec.fromJson(decodeMap(encoded));
      expect(restored, spec);
      expect(restored.toCanonicalJson(), encoded);
    });

    test('rejects ceilings outside -24..0 dB and illegal envelopes', () {
      expect(() => AudioFxLimiterSpec(limitDb: -24.1), throwsArgumentError);
      expect(() => AudioFxLimiterSpec(limitDb: 0.1), throwsArgumentError);
      expect(
        () => AudioFxLimiterSpec(limitDb: -1, attackMs: 0.09),
        throwsArgumentError,
      );
      expect(
        () => AudioFxLimiterSpec(limitDb: -1, releaseMs: 0.9),
        throwsArgumentError,
      );
    });
  });

  group('AudioFxChainPlanner', () {
    test('compiles an ordered chain as a comma-separated FFmpeg graph', () {
      final spec = AudioFxChainSpec(
        stages: [
          EqAudioFxStage(
            ParametricEqBand(
              type: ParametricEqBandType.highPass,
              frequencyHz: 80,
            ),
          ),
          GateAudioFxStage(
            NoiseGateSpec(
              thresholdDb: -40,
              ratio: 10,
              rangeDb: -50,
              attackMs: 5,
              releaseMs: 120,
            ),
          ),
          CompressorAudioFxStage(
            DynamicsCompressorSpec(
              thresholdDb: -18,
              ratio: 3,
              attackMs: 15,
              releaseMs: 120,
              makeupDb: 3,
              kneeDb: 6,
            ),
          ),
          DeEsserAudioFxStage(
            DeEsserSpec(centerFrequencyHz: 6500, intensity: 0.4),
          ),
          LimiterAudioFxStage(AudioFxLimiterSpec(limitDb: -1)),
        ],
      );
      final compiled = planner.compile(spec);
      expect(compiled.bypassed, isFalse);
      expect(compiled.activeFilters, hasLength(5));
      expect(compiled.activeFilters.first, startsWith('highpass='));
      expect(compiled.activeFilters[1], startsWith('agate='));
      expect(compiled.activeFilters[2], startsWith('acompressor='));
      expect(compiled.activeFilters[3], startsWith('deesser='));
      expect(compiled.activeFilters.last, startsWith('alimiter='));
      expect(compiled.filterGraph, compiled.activeFilters.join(','));
      expect(compiled.filterGraph.split(',').length, 5);
    });

    test('skips bypassed stages and returns anull when everything is bypassed', () {
      final mixed = AudioFxChainSpec(
        stages: [
          EqAudioFxStage(
            ParametricEqBand(
              type: ParametricEqBandType.highPass,
              frequencyHz: 80,
              bypass: true,
            ),
          ),
          CompressorAudioFxStage(
            DynamicsCompressorSpec(
              thresholdDb: -18,
              ratio: 3,
              attackMs: 10,
              releaseMs: 100,
            ),
          ),
          LimiterAudioFxStage(AudioFxLimiterSpec(limitDb: -1, bypass: true)),
        ],
      );
      final compiled = planner.compile(mixed);
      expect(compiled.activeFilters, hasLength(1));
      expect(compiled.filterGraph, startsWith('acompressor='));
      expect(compiled.bypassed, isFalse);

      final silent = AudioFxChainSpec(
        stages: [
          EqAudioFxStage(
            ParametricEqBand(
              type: ParametricEqBandType.highPass,
              frequencyHz: 80,
              bypass: true,
            ),
          ),
        ],
      );
      final bypassed = planner.compile(silent);
      expect(bypassed.filterGraph, 'anull');
      expect(bypassed.bypassed, isTrue);
      expect(bypassed.activeFilters, isEmpty);

      final empty = planner.compile(AudioFxChainSpec(stages: const []));
      expect(empty.filterGraph, 'anull');
      expect(empty.bypassed, isTrue);
    });

    test('catalog covers the four named voice presets', () {
      expect(AudioFxPreset.catalog, hasLength(4));
      expect(AudioFxPreset.podcastVoice.nameEn, 'Podcast Voice');
      expect(AudioFxPreset.podcastVoice.nameZh, '播客口播');
      expect(AudioFxPreset.cinematicDialogue.nameEn, 'Cinematic Dialogue');
      expect(AudioFxPreset.cinematicDialogue.nameZh, '电影对白');
      expect(AudioFxPreset.cleanNarration.nameEn, 'Clean Narration');
      expect(AudioFxPreset.cleanNarration.nameZh, '纯净旁白');
      expect(AudioFxPreset.brightVocal.nameEn, 'Bright Vocal');
      expect(AudioFxPreset.brightVocal.nameZh, '明亮人声');
      expect(AudioFxPreset.fromId('podcast-voice'), AudioFxPreset.podcastVoice);
      expect(() => AudioFxPreset.fromId('not-a-preset'), throwsArgumentError);
    });

    test('each preset compiles a legal, non-empty filter graph', () {
      for (final preset in AudioFxPreset.catalog) {
        final compiled = planner.compilePreset(preset);
        expect(compiled.spec.presetId, preset.id);
        expect(compiled.spec.nameEn, preset.nameEn);
        expect(compiled.spec.nameZh, preset.nameZh);
        expect(compiled.bypassed, isFalse);
        expect(compiled.activeFilters, isNotEmpty);
        expect(compiled.filterGraph, isNot(equals('anull')));
        expect(compiled.filterGraph, contains('highpass='));
        expect(compiled.filterGraph, contains('agate='));
        expect(compiled.filterGraph, contains('acompressor='));
        expect(compiled.filterGraph, contains('deesser='));
        expect(compiled.filterGraph, contains('alimiter='));
        expect(compiled.filterGraph, endsWith(compiled.activeFilters.last));
        // Deterministic: compiling twice yields the same graph and JSON.
        expect(planner.compilePreset(preset).filterGraph, compiled.filterGraph);
        expect(
          planner.compilePresetId(preset.id).toCanonicalJson(),
          compiled.toCanonicalJson(),
        );
      }
    });

    test('Podcast Voice uses the documented starting points', () {
      final spec = AudioFxChainSpec.preset(AudioFxPreset.podcastVoice);
      expect(spec.stages.first, isA<EqAudioFxStage>());
      final highPass = (spec.stages.first as EqAudioFxStage).eq;
      expect(highPass.type, ParametricEqBandType.highPass);
      expect(highPass.frequencyHz, 80);
      expect(spec.stages.whereType<GateAudioFxStage>(), hasLength(1));
      expect(spec.stages.whereType<CompressorAudioFxStage>(), hasLength(1));
      expect(spec.stages.whereType<DeEsserAudioFxStage>(), hasLength(1));
      expect(spec.stages.last, isA<LimiterAudioFxStage>());
      expect((spec.stages.last as LimiterAudioFxStage).limiter.limitDb, -1);
      final compiled = planner.compile(spec);
      expect(
        compiled.activeFilters.first,
        'highpass=frequency=80.0:width_type=q:width=0.707',
      );
    });

    test('chain and compiled JSON round-trip with fixed key order', () {
      final compiled = planner.compilePreset(AudioFxPreset.podcastVoice);
      final chainEncoded = compiled.spec.toCanonicalJson();
      expectKeyOrder(chainEncoded, AudioFxChainSpec.jsonKeys);
      final restoredSpec = AudioFxChainSpec.fromJson(decodeMap(chainEncoded));
      expect(restoredSpec, compiled.spec);
      expect(restoredSpec.toCanonicalJson(), chainEncoded);

      final encoded = compiled.toCanonicalJson();
      expectKeyOrder(encoded, CompiledAudioFxChain.jsonKeys);
      final restored = CompiledAudioFxChain.fromJson(decodeMap(encoded));
      expect(restored, compiled);
      expect(restored.toCanonicalJson(), encoded);
      expect(restored.filterGraph, compiled.filterGraph);
    });

    test('fromJson rejects illegal stage payloads with ArgumentError', () {
      expect(
        () => AudioFxChainSpec(presetId: '', stages: const []),
        throwsArgumentError,
      );
      expect(
        () => AudioFxChainSpec.fromJson({
          'presetId': 1,
          'nameZh': '',
          'nameEn': '',
          'stages': <Object?>[],
        }),
        throwsArgumentError,
      );
      expect(
        () => AudioFxStage.fromJson({'kind': 'reverb'}),
        throwsArgumentError,
      );
      expect(
        () => CompiledAudioFxChain.fromJson({
          'filterGraph': 'anull',
          'bypassed': true,
          'activeFilters': <Object?>[1],
          'spec': {
            'presetId': null,
            'nameZh': '',
            'nameEn': '',
            'stages': <Object?>[],
          },
        }),
        throwsArgumentError,
      );
    });
  });
}
