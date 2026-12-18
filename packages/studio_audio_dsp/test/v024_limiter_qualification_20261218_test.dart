import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:test/test.dart';

void main() {
  group('V-024 / I-060 Slice 1 deterministic limiter qualification harness', () {
    test('default preset x signal matrix passes all V-024 numeric thresholds', () {
      final runner = V024LimiterQualificationRunner();
      final report = runner.runAll();

      expect(report.results, isNotEmpty);
      expect(report.sampleRate, 48000);
      expect(report.channels, 2);
      expect(report.allFixturesPassed, isTrue,
          reason: 'Expected all V-024 fixtures to pass: ${report.toJson()}');

      for (final item in report.results) {
        expect(item.hasNonFinite, isFalse, reason: '${item.caseId}/${item.signalName}');
        expect(item.lengthDeltaSamples, 0, reason: '${item.caseId}/${item.signalName}');
        expect(item.phaseErrorSamples.abs(), lessThanOrEqualTo(1),
            reason: '${item.caseId}/${item.signalName}');
        expect(item.measuredTruePeakDbtp, lessThanOrEqualTo(item.ceilingDb + 0.1),
            reason: '${item.caseId}/${item.signalName}');
        expect(item.chunkedVsOneShotMaxDiff, lessThanOrEqualTo(1e-6),
            reason: '${item.caseId}/${item.signalName}');
        expect(item.passed, isTrue, reason: '${item.caseId}/${item.signalName}');
      }
    });

    test('two independent runs produce identical deterministic toJson() output', () {
      final first = V024LimiterQualificationRunner().runAll().toJson();
      final second = V024LimiterQualificationRunner().runAll().toJson();
      expect(first, equals(second));
    });

    test('honesty flags and default-off official LimiterExportAdmission stay intact', () {
      final report = V024LimiterQualificationRunner().runAll();
      expect(report.defaultExportUsesLimiter, isFalse);
      expect(report.verifiedOnLinuxCpuOnly, isTrue);
      expect(report.crossPlatformVerified, isFalse);
      expect(report.externalPaidOrGplDependency, isFalse);
      expect(report.licenseDisclosure, 'pure-dart-local-cpu-no-paid-api');

      final admission = LimiterExportAdmission();
      expect(admission.optionState().available, isFalse);
      expect(admission.optionState().defaultEnabled, isFalse);
      expect(admission.defaultExportUsesLimiter, isFalse);
      expect(admission.v024Claimed, isFalse);
      expect(admission.i060Claimed, isFalse);
    });
  });
}
