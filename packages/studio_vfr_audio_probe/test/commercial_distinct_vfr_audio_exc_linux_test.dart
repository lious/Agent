import 'package:studio_vfr_audio_probe/studio_vfr_audio_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0604 — VfrAudioDurationAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = VfrAudioDurationAdmission();

  test('L0604 EXC.RATE_INVALID', () {
    expect(
      () => a.admit(const VfrAudioNormalizeRequest(
        frameCount: 30, nominalFpsNum: 0, nominalFpsDen: 1, actualAudioSamples: 48000, sampleRate: 48000, outputAudioSamples: 48000,
      )),
      code('RATE_INVALID'),
    );
  });

  test('L0604 EXC.AUDIO_STRETCHED_TO_NOMINAL_FPS', () {
    expect(
      () => a.admit(const VfrAudioNormalizeRequest(
        frameCount: 30, nominalFpsNum: 30, nominalFpsDen: 1, actualAudioSamples: 48000, sampleRate: 48000, outputAudioSamples: 48000, stretchAudioToNominal: true,
      )),
      code('AUDIO_STRETCHED_TO_NOMINAL_FPS'),
    );
  });

  test('L0604 VfrAudioDurationAdmission happy', () {
    final r = a.admit(const VfrAudioNormalizeRequest(
      frameCount: 30, nominalFpsNum: 30, nominalFpsDen: 1, actualAudioSamples: 48000, sampleRate: 48000, outputAudioSamples: 48000,
    ));
    expect(r, isNotNull);
  });

}
