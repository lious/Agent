import 'dart:convert';

import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

void main() {
  group('V-024 / I-060 Slice 3: automation & manual-gain parity', () {
    test(
      'dynamic linear/hold volume-pan automation preserves I-009 manual gain '
      'and matches chunked preview vs single-shot export across all 3 presets',
      () {
        final report = V024AutomationManualGainParityHarness.run(
          sampleRate: 48000,
          durationSeconds: 1.5,
        );

        expect(report.allPassed, isTrue);
        expect(report.defaultExportUsesLimiter, isFalse);
        expect(report.v024OfficialGateFlipped, isFalse);
        expect(report.verifiedOnLinuxCpuOnly, isTrue);
        expect(report.i009ManualGainPreserved, isTrue);
        expect(report.scenarios, hasLength(3));

        for (final s in report.scenarios) {
          expect(s.passed, isTrue, reason: 'scenario=${s.scenarioId}');
          expect(s.manualGainPreserved, isTrue, reason: s.scenarioId);
          expect(s.hasNonFinite, isFalse, reason: s.scenarioId);
          expect(s.lengthDeltaSamples, equals(0), reason: s.scenarioId);
          expect(
            s.preview512VsExportMaxDiff,
            lessThanOrEqualTo(1e-6),
            reason: s.scenarioId,
          );
          expect(
            s.preview1024VsExportMaxDiff,
            lessThanOrEqualTo(1e-6),
            reason: s.scenarioId,
          );
          expect(
            s.measuredTruePeakDbtp,
            lessThanOrEqualTo(s.ceilingDb + 0.15),
            reason: s.scenarioId,
          );
          expect(
            s.preview512Sha256,
            equals(s.exportSha256),
            reason: s.scenarioId,
          );
          expect(
            s.preview1024Sha256,
            equals(s.exportSha256),
            reason: s.scenarioId,
          );
          expect(
            s.defaultExportBypassMaxDiff,
            equals(0.0),
            reason: s.scenarioId,
          );
          expect(
            s.defaultExportSha256,
            equals(s.rawMixSha256),
            reason: s.scenarioId,
          );
        }
      },
    );

    test(
      'official LimiterExportAdmission gate stays closed and invalid inputs fail closed',
      () {
        final admission = LimiterExportAdmission(
          gate: const OfficialLimiterAdvancedDspGate(),
        );
        final state = admission.optionState();
        expect(state.available, isFalse);
        expect(state.defaultEnabled, isFalse);
        expect(state.v024Claimed, isFalse);
        expect(state.i060Claimed, isFalse);

        final defaultReceipt = admission.admit(
          const LimiterExportRequest(userOptIn: false),
        );
        expect(defaultReceipt.limiterApplied, isFalse);

        expect(
          () => admission.admit(
            const LimiterExportRequest(userOptIn: true),
          ),
          throwsA(isA<StudioException>()),
        );
        expect(
          () => admission.admit(
            const LimiterExportRequest(forceDefaultOn: true),
          ),
          throwsA(isA<StudioException>()),
        );

        expect(
          () => V024AutomationManualGainParityHarness.run(sampleRate: 0),
          throwsArgumentError,
        );
        expect(
          () => V024AutomationManualGainParityHarness.run(durationSeconds: 0.0),
          throwsArgumentError,
        );
      },
    );

    test(
      'harness output and JSON honesty flags are strictly deterministic across runs',
      () {
        final reportA = V024AutomationManualGainParityHarness.run(
          sampleRate: 48000,
          durationSeconds: 1.0,
        );
        final reportB = V024AutomationManualGainParityHarness.run(
          sampleRate: 48000,
          durationSeconds: 1.0,
        );

        final jsonA = reportA.toJson();
        final jsonB = reportB.toJson();
        expect(jsonEncode(jsonA), equals(jsonEncode(jsonB)));
        expect(jsonA['defaultExportUsesLimiter'], isFalse);
        expect(jsonA['v024OfficialGateFlipped'], isFalse);
        expect(jsonA['verifiedOnLinuxCpuOnly'], isTrue);
        expect(jsonA['i009ManualGainPreserved'], isTrue);
        expect((jsonA['scenarios'] as List<Object?>), hasLength(3));
      },
    );
  });
}
