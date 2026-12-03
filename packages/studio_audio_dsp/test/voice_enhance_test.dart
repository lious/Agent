import 'dart:convert';

import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:test/test.dart';

void main() {
  group('VoiceEnhancePreset', () {
    test('catalog covers the four official presets and their parameters', () {
      expect(VoiceEnhancePreset.catalog, hasLength(4));
      expect(
        VoiceEnhancePreset.catalog.map((preset) => preset.id).toList(),
        [
          'podcast',
          'outdoor_interview',
          'strong_denoise',
          'light_fidelity',
        ],
      );

      expect(VoiceEnhancePreset.podcast.label, '播客口播');
      expect(VoiceEnhancePreset.podcast.highpassHz, 80);
      expect(VoiceEnhancePreset.podcast.denoiseMix, 1.0);
      expect(VoiceEnhancePreset.podcast.presenceGainDb, 2.0);
      expect(VoiceEnhancePreset.podcast.compressorRatio, 2.5);

      expect(VoiceEnhancePreset.outdoorInterview.label, '户外采访');
      expect(VoiceEnhancePreset.outdoorInterview.highpassHz, 120);
      expect(VoiceEnhancePreset.outdoorInterview.denoiseMix, 1.0);
      expect(VoiceEnhancePreset.outdoorInterview.compressorRatio, 3.0);

      expect(VoiceEnhancePreset.strongDenoise.label, '强力降噪');
      expect(VoiceEnhancePreset.strongDenoise.highpassHz, 150);
      expect(VoiceEnhancePreset.strongDenoise.denoiseMix, 1.0);
      expect(VoiceEnhancePreset.strongDenoise.compressorRatio, 4.0);
      expect(
        VoiceEnhancePreset.strongDenoise.highpassHz,
        greaterThan(VoiceEnhancePreset.lightFidelity.highpassHz),
      );

      expect(VoiceEnhancePreset.lightFidelity.label, '轻度保真');
      expect(VoiceEnhancePreset.lightFidelity.highpassHz, 60);
      expect(VoiceEnhancePreset.lightFidelity.denoiseMix, 0.65);
      expect(
        VoiceEnhancePreset.lightFidelity.denoiseMix,
        lessThan(VoiceEnhancePreset.podcast.denoiseMix),
      );
      expect(VoiceEnhancePreset.lightFidelity.compressorRatio, 1.5);
      expect(
        VoiceEnhancePreset.lightFidelity.limiterCeiling,
        greaterThan(VoiceEnhancePreset.podcast.limiterCeiling),
      );
    });

    test('parse, fromJson and toJson round-trip every catalog preset', () {
      for (final preset in VoiceEnhancePreset.catalog) {
        expect(VoiceEnhancePreset.parse(preset.id), same(preset));
        expect(VoiceEnhancePreset.fromJson(preset.id), same(preset));
        final encoded = preset.toJson();
        expect(encoded['id'], preset.id);
        expect(encoded['label'], preset.label);
        expect(encoded['highpassHz'], preset.highpassHz);
        expect(encoded['denoiseMix'], preset.denoiseMix);
        expect(VoiceEnhancePreset.fromJson(encoded), same(preset));
        expect(
          VoiceEnhancePreset.fromJson({'preset': preset.id}),
          same(preset),
        );
      }
    });

    test('unknown preset ids are rejected', () {
      expect(
        () => VoiceEnhancePreset.parse('not-a-preset'),
        throwsA(isA<FormatException>()),
      );
      expect(VoiceEnhancePreset.tryParse('not-a-preset'), isNull);
      expect(VoiceEnhancePreset.tryParse(''), isNull);
      expect(
        () => VoiceEnhancePreset.fromJson({'id': 'limiter'}),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('VoiceEnhanceRequest', () {
    test('JSON round-trips a legal request', () {
      final request = VoiceEnhanceRequest(
        inputPath: '/tmp/noisy.wav',
        outputPath: '/tmp/enhanced.wav',
        reportPath: '/tmp/report.json',
        preset: VoiceEnhancePreset.outdoorInterview,
        strength: 0.75,
        modelDir: '/workspace/models/audio',
        modelId: 'std',
      );
      final encoded = request.toJson();
      expect(encoded['preset'], 'outdoor_interview');
      expect(encoded['strength'], 0.75);
      final copy = VoiceEnhanceRequest.fromJson(encoded);
      expect(copy.inputPath, request.inputPath);
      expect(copy.outputPath, request.outputPath);
      expect(copy.reportPath, request.reportPath);
      expect(copy.preset, VoiceEnhancePreset.outdoorInterview);
      expect(copy.strength, 0.75);
      expect(copy.modelDir, '/workspace/models/audio');
      expect(copy.modelId, 'std');
    });

    test('empty or NUL paths are rejected', () {
      expect(
        () => VoiceEnhanceRequest(inputPath: '  ', outputPath: '/tmp/out.wav'),
        throwsA(
          isA<VoiceEnhanceException>().having(
            (error) => error.code,
            'code',
            VoiceEnhanceCodes.invalidRequest,
          ),
        ),
      );
      expect(
        () => VoiceEnhanceRequest(inputPath: '/tmp/in.wav', outputPath: ''),
        throwsA(
          isA<VoiceEnhanceException>().having(
            (error) => error.code,
            'code',
            VoiceEnhanceCodes.invalidRequest,
          ),
        ),
      );
      expect(
        () => VoiceEnhanceRequest(
          inputPath: '/tmp/in\u0000.wav',
          outputPath: '/tmp/out.wav',
        ),
        throwsA(isA<VoiceEnhanceException>()),
      );
    });

    test('out-of-range and non-finite strengths are rejected', () {
      VoiceEnhanceRequest valid(double strength) => VoiceEnhanceRequest(
            inputPath: '/tmp/in.wav',
            outputPath: '/tmp/out.wav',
            strength: strength,
          );
      expect(valid(0).strength, 0);
      expect(valid(1).strength, 1);
      expect(
        () => valid(-0.01),
        throwsA(
          isA<VoiceEnhanceException>().having(
            (error) => error.code,
            'code',
            VoiceEnhanceCodes.invalidStrength,
          ),
        ),
      );
      expect(
        () => valid(1.01),
        throwsA(
          isA<VoiceEnhanceException>().having(
            (error) => error.code,
            'code',
            VoiceEnhanceCodes.invalidStrength,
          ),
        ),
      );
      expect(
        () => valid(double.nan),
        throwsA(isA<VoiceEnhanceException>()),
      );
      expect(
        () => valid(double.infinity),
        throwsA(isA<VoiceEnhanceException>()),
      );
    });

    test('unknown preset ids in request JSON are rejected', () {
      expect(
        () => VoiceEnhanceRequest.fromJson({
          'inputPath': '/tmp/in.wav',
          'outputPath': '/tmp/out.wav',
          'preset': 'magic-ai',
        }),
        throwsA(
          isA<VoiceEnhanceException>().having(
            (error) => error.code,
            'code',
            VoiceEnhanceCodes.invalidPreset,
          ),
        ),
      );
    });
  });

  group('VoiceEnhanceResult', () {
    VoiceEnhanceResult successful({
      String engineId = 'ffmpeg-arnndn-xiph-rnnoise-std',
      bool performsModelInference = true,
      double noiseFloorReductionDb = 18.5,
      int sampleRate = 48000,
      double durationSec = 10.34,
      int channels = 1,
      VoiceEnhancePreset preset = VoiceEnhancePreset.podcast,
      String outputPath = '/tmp/enhanced.wav',
      String errorCode = '',
      double strength = 1.0,
    }) =>
        VoiceEnhanceResult(
          ok: true,
          engineId: engineId,
          performsModelInference: performsModelInference,
          noiseFloorReductionDb: noiseFloorReductionDb,
          sampleRate: sampleRate,
          durationSec: durationSec,
          channels: channels,
          preset: preset,
          outputPath: outputPath,
          errorCode: errorCode,
          message: 'Local RNNoise inference via FFmpeg arnndn',
          strength: strength,
          inputNoiseFloorDbFs: -30.8,
          outputNoiseFloorDbFs: -49.3,
          modelId: 'std',
        );

    test('successful report JSON round-trips runner fields', () {
      final result = successful();
      final encoded = result.toJson();
      expect(encoded['ok'], isTrue);
      expect(encoded['engineId'], 'ffmpeg-arnndn-xiph-rnnoise-std');
      expect(encoded['performsModelInference'], isTrue);
      expect(encoded['noiseFloorReductionDb'], 18.5);
      expect(encoded['sampleRate'], 48000);
      expect(encoded['durationSec'], 10.34);
      expect(encoded['channels'], 1);
      expect(encoded['preset'], 'podcast');
      expect(encoded['schemaVersion'], localVoiceEnhanceSchemaVersion);

      final copy = VoiceEnhanceResult.fromJson(encoded);
      expect(copy.ok, isTrue);
      expect(copy.engineId, result.engineId);
      expect(copy.performsModelInference, isTrue);
      expect(copy.noiseFloorReductionDb, 18.5);
      expect(copy.sampleRate, 48000);
      expect(copy.durationSec, 10.34);
      expect(copy.channels, 1);
      expect(copy.preset, VoiceEnhancePreset.podcast);
      expect(copy.outputPath, '/tmp/enhanced.wav');
      expect(copy.modelId, 'std');
      expect(copy.inputNoiseFloorDbFs, closeTo(-30.8, 1e-9));
      expect(copy.outputNoiseFloorDbFs, closeTo(-49.3, 1e-9));

      final parsed = VoiceEnhanceResult.parseString(jsonEncode(encoded));
      expect(parsed.engineId, result.engineId);
      expect(parsed.preset.id, 'podcast');
    });

    test('failed report JSON round-trips without claiming inference', () {
      final result = VoiceEnhanceResult.unavailable(
        preset: VoiceEnhancePreset.strongDenoise,
      );
      expect(result.ok, isFalse);
      expect(result.performsModelInference, isFalse);
      expect(result.errorCode, VoiceEnhanceCodes.unavailable);
      expect(result.noiseFloorReductionDb, 0);
      final copy = VoiceEnhanceResult.fromJson(result.toJson());
      expect(copy.ok, isFalse);
      expect(copy.performsModelInference, isFalse);
      expect(copy.errorCode, VoiceEnhanceCodes.unavailable);
      expect(copy.preset, VoiceEnhancePreset.strongDenoise);
      expect(copy.message, isNotEmpty);
    });

    test('illegal sample rates are rejected', () {
      expect(
        () => successful(sampleRate: 0),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => successful(sampleRate: -48000),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => successful(sampleRate: 123),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => successful(sampleRate: 384000),
        throwsA(isA<FormatException>()),
      );
    });

    test('illegal durations are rejected', () {
      expect(
        () => successful(durationSec: 0),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => successful(durationSec: -1),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => successful(durationSec: double.nan),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => successful(durationSec: double.negativeInfinity),
        throwsA(isA<FormatException>()),
      );
    });

    test('successful results reject empty output paths', () {
      expect(
        () => successful(outputPath: '  '),
        throwsA(isA<FormatException>()),
      );
    });

    test('unknown presets and dishonest inference claims are rejected', () {
      expect(
        () => VoiceEnhanceResult.fromJson({
          'ok': true,
          'engineId': 'ffmpeg-arnndn-xiph-rnnoise-std',
          'performsModelInference': true,
          'noiseFloorReductionDb': 12.0,
          'sampleRate': 48000,
          'durationSec': 2.0,
          'channels': 1,
          'preset': 'unknown-preset',
          'outputPath': '/tmp/out.wav',
        }),
        throwsA(
          isA<VoiceEnhanceException>().having(
            (error) => error.code,
            'code',
            VoiceEnhanceCodes.invalidReport,
          ),
        ),
      );
      expect(
        () => successful(performsModelInference: true, engineId: ''),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => VoiceEnhanceResult(
          ok: false,
          engineId: 'ffmpeg-arnndn-xiph-rnnoise-std',
          performsModelInference: true,
          noiseFloorReductionDb: 0,
          sampleRate: 0,
          durationSec: 0,
          channels: 0,
          preset: VoiceEnhancePreset.podcast,
          errorCode: VoiceEnhanceCodes.processFailed,
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('UnavailableLocalVoiceEnhancer', () {
    test('honestly refuses inference and does not invent a reduction', () async {
      const enhancer = UnavailableLocalVoiceEnhancer();
      expect(enhancer.isAvailable, isFalse);
      expect(enhancer.performsModelInference, isFalse);
      expect(enhancer.engineId, 'studio.local_voice_enhance.unavailable');
      expect(enhancer.capabilityNote, isNotEmpty);

      final result = await enhancer.enhance(
        VoiceEnhanceRequest(
          inputPath: '/tmp/in.wav',
          outputPath: '/tmp/out.wav',
          preset: VoiceEnhancePreset.lightFidelity,
          strength: 0.5,
        ),
      );
      expect(result.ok, isFalse);
      expect(result.performsModelInference, isFalse);
      expect(result.errorCode, VoiceEnhanceCodes.unavailable);
      expect(result.message, enhancer.capabilityNote);
      expect(result.noiseFloorReductionDb, 0);
      expect(result.sampleRate, 0);
      expect(result.durationSec, 0);
      expect(result.preset, VoiceEnhancePreset.lightFidelity);
      expect(result.outputPath, '/tmp/out.wav');
      expect(result.engineId, enhancer.engineId);
    });
  });
}
