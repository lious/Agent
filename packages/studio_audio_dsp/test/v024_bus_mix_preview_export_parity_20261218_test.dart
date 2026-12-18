import 'dart:convert';

import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:test/test.dart';

void main() {
  group('V-024 / I-060 Slice 2 bus-mix preview/export parity harness', () {
    test('all 3 commercial bus-mix scenarios pass preview/export chunk parity and LUFS/true-peak bounds', () {
      final report = const V024BusMixParityRunner().runAll();

      expect(report.results, hasLength(3));
      expect(
        report.allScenariosPassed,
        isTrue,
        reason: 'Expected all bus-mix parity scenarios to pass: ${report.toJson()}',
      );

      for (final result in report.results) {
        expect(result.hasNonFinite, isFalse, reason: result.scenarioId);
        expect(result.lengthDeltaSamples, 0, reason: result.scenarioId);
        expect(
          result.preview256VsOneShotMaxDiff,
          lessThanOrEqualTo(1e-6),
          reason: result.scenarioId,
        );
        expect(
          result.preview512VsExport4096MaxDiff,
          lessThanOrEqualTo(1e-6),
          reason: result.scenarioId,
        );
        expect(
          result.measuredTruePeakDbtp,
          lessThanOrEqualTo(result.ceilingDb + 0.1),
          reason: result.scenarioId,
        );
        expect(
          (result.integratedLufs - result.targetLufs).abs(),
          lessThanOrEqualTo(0.5),
          reason: result.scenarioId,
        );
        expect(result.bypassMaxDiff, 0.0, reason: result.scenarioId);
        expect(result.manualGainPreserved, isTrue, reason: result.scenarioId);
        expect(result.passed, isTrue, reason: result.scenarioId);
      }
    });

    test('two independent runs produce byte-identical deterministic toJson() output', () {
      const runner = V024BusMixParityRunner();
      final first = jsonEncode(runner.runAll().toJson());
      final second = jsonEncode(runner.runAll().toJson());
      expect(second, equals(first));
    });

    test('honesty flags and default-off official LimiterExportAdmission remain intact', () {
      final report = const V024BusMixParityRunner().runAll();
      final json = report.toJson();

      expect(report.defaultExportUsesLimiter, isFalse);
      expect(report.officialGateFlipped, isFalse);
      expect(report.verifiedOnLinuxCpuOnly, isTrue);
      expect(report.crossPlatformVerified, isFalse);
      expect(report.externalPaidOrGplDependency, isFalse);
      expect(report.licenseDisclosure, 'pure-dart-local-cpu-no-paid-api');

      expect(json['defaultExportUsesLimiter'], isFalse);
      expect(json['officialGateFlipped'], isFalse);
      expect(json['verifiedOnLinuxCpuOnly'], isTrue);
      expect(json['crossPlatformVerified'], isFalse);
      expect(json['externalPaidOrGplDependency'], isFalse);

      // Existing official admission gate stays default-off.
      final option = LimiterExportAdmission().optionState();
      expect(option.available, isFalse);
      expect(option.defaultEnabled, isFalse);
      expect(option.v024Claimed, isFalse);
      expect(option.i060Claimed, isFalse);
    });
  });
}
