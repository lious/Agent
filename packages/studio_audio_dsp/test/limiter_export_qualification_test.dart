import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

final class _FakeQualifiedGate implements LimiterAdvancedDspGate {
  @override
  bool get isQualified => true;
}

void main() {
  group('LimiterExportAdmission', () {
    test('official gate keeps option unavailable with reason', () {
      final admission = LimiterExportAdmission();
      final state = admission.optionState();
      expect(state.available, isFalse);
      expect(state.defaultEnabled, isFalse);
      expect(state.advancedDspQualified, isFalse);
      expect(state.reasonEn, contains('V-024'));
      expect(admission.defaultExportUsesLimiter, isFalse);
      expect(admission.v024Claimed, isFalse);
      expect(admission.i060Claimed, isFalse);
      expect(admission.nodeAdvancedDspQualified, isFalse);
    });

    test('user off means limiter does not enter the export', () {
      final admission = LimiterExportAdmission();
      final receipt = admission.admit(const LimiterExportRequest());
      expect(receipt.limiterApplied, isFalse);
      expect(receipt.userOptIn, isFalse);
    });

    test('user opt-in is refused while unqualified', () {
      final admission = LimiterExportAdmission();
      expect(
        () => admission.admit(const LimiterExportRequest(userOptIn: true)),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            advancedDspNotQualified,
          ),
        ),
      );
    });

    test('forcing default-on is refused', () {
      final admission = LimiterExportAdmission();
      expect(
        () => admission.admit(
          const LimiterExportRequest(forceDefaultOn: true),
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            advancedDspNotDefaultExport,
          ),
        ),
      );
    });

    test('after fake qualification still optional and default off', () {
      final admission = LimiterExportAdmission(gate: _FakeQualifiedGate());
      final state = admission.optionState();
      expect(state.available, isTrue);
      expect(state.defaultEnabled, isFalse);
      expect(state.advancedDspQualified, isTrue);

      final off = admission.admit(const LimiterExportRequest());
      expect(off.limiterApplied, isFalse);

      final on = admission.admit(const LimiterExportRequest(userOptIn: true));
      expect(on.limiterApplied, isTrue);
      expect(on.userOptIn, isTrue);
      expect(on.sharedPreviewExportNode, isTrue);
      expect(admission.defaultExportUsesLimiter, isFalse);
      // Honesty flags on the node stay false; fake gate is test-only.
      expect(admission.v024Claimed, isFalse);
      expect(admission.i060Claimed, isFalse);
      expect(admission.nodeAdvancedDspQualified, isFalse);
    });
  });

  group('TruePeakLimiterStream flush', () {
    test('pulse and under-ceiling sine meet length/phase/ceiling', () {
      final stream = TruePeakLimiterStream();
      for (final input in [
        GoldenSignals.impulsePulse(),
        GoldenSignals.sine(
          frequencyHz: 440,
          peak: 0.25,
          sampleRate: 48000,
          seconds: 0.5,
        ),
      ]) {
        final (output, report) = stream.processWithFlush(input);
        expect(report.meetsV024Length, isTrue, reason: report.toJson().toString());
        expect(report.meetsV024Phase, isTrue, reason: report.toJson().toString());
        expect(report.meetsV024NaN, isTrue);
        expect(report.meetsV024Ceiling, isTrue);
        expect(output.frames, input.frames);
      }
    });
  });

  group('LimiterFallbackProcessor', () {
    test('keeps basic gain and warns instead of enabling advanced limiter', () {
      final fallback = LimiterFallbackProcessor();
      final hot = GoldenSignals.sine(
        frequencyHz: 1000,
        peak: 2.0,
        sampleRate: 48000,
        seconds: 0.25,
      );
      final result = fallback.applyBasicGain(
        hot,
        manualGainDb: -0.5,
        ceilingDbTp: -1.0,
      );
      expect(result.advancedLimiterEnabled, isFalse);
      expect(result.manualGainDb, -0.5);
      expect(result.warning, isNotNull);
      expect(result.warning!.code, limiterClipWarning);
    });
  });

  group('AudioDspRegistry', () {
    test('preview and export share one node and stay off default export', () {
      final registry = AudioDspRegistry();
      expect(registry.samePreviewExportNode, isTrue);
      expect(
        identical(registry.nodeFor('preview'), registry.nodeFor('export')),
        isTrue,
      );
      expect(registry.descriptorFor('preview').defaultExportUsesLimiter, isFalse);
      expect(registry.descriptorFor('export').v024Claimed, isFalse);
      expect(registry.descriptorFor('export').i060Claimed, isFalse);
      expect(registry.admission.defaultExportUsesLimiter, isFalse);
    });
  });

  group('LocalCpuLimiterQualification', () {
    test('local covered checks pass without claiming official gate', () {
      final report = LocalCpuLimiterQualification().run();
      expect(report.defaultExportUsesLimiter, isFalse);
      expect(report.advancedDspQualified, isFalse);
      expect(report.v024Claimed, isFalse);
      expect(report.i060Claimed, isFalse);
      expect(report.toJson()['officialGatePassed'], isFalse);
      expect(report.gaps, isNotEmpty);
      expect(report.allCoveredLocalChecksPassed, isTrue, reason: report.toPrettyJson());
      final uncovered = report.checks.where((c) => !c.coveredLocally);
      expect(uncovered, isNotEmpty);
      expect(uncovered.every((c) => !c.passed), isTrue);
    });
  });
}
