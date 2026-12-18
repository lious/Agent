import 'dart:convert';

import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:test/test.dart';

void main() {
  group('V-024 / I-060 Slice 5: qualification evidence bundle evaluator', () {
    test(
      'T1: aggregates real Slices 1-4 Linux CPU runs into deterministic bundle while keeping official gate locked',
      () {
        final slice1Report = V024LimiterQualificationRunner().runAll();
        final slice2Report = const V024BusMixParityRunner().runAll();
        final slice3Report = V024AutomationManualGainParityHarness.run();
        final slice4Report = V024DuckingLoudnessParityHarness.run();

        final records = <V024SliceEvidenceRecord>[
          V024SliceEvidenceRecord.fromSlice1Report(slice1Report),
          V024SliceEvidenceRecord.fromSlice2Report(slice2Report),
          V024SliceEvidenceRecord.fromSlice3Report(slice3Report),
          V024SliceEvidenceRecord.fromSlice4Report(slice4Report),
        ];

        final bundleA = V024QualificationEvidenceBundleEvaluator.evaluate(
          records,
        );
        // Reversed input order must yield byte-identical JSON and bundleSha256.
        final bundleB = V024QualificationEvidenceBundleEvaluator.evaluate(
          records.reversed.toList(),
        );

        expect(bundleA.schema, V024QualificationEvidenceBundle.schemaVersion);
        expect(bundleA.allFourLinuxCpuSlicesPassed, isTrue);
        expect(bundleA.canFlipOfficialExportGate, isFalse);
        expect(bundleA.defaultExportUsesLimiter, isFalse);
        expect(bundleA.v024OfficialGateFlipped, isFalse);
        expect(bundleA.verifiedOnLinuxCpuOnly, isTrue);
        expect(bundleA.platformReviewAccepted, isFalse);
        expect(
          bundleA.remainingBlockingGates,
          equals(const <String>[
            'OFFICIAL_GATE_FLIP_UNAUTHORIZED',
            'PHYSICAL_DEVICE_LISTENING_PENDING',
            'PLATFORM_REVIEW_PENDING',
            'SIX_PLATFORM_PARITY_PENDING',
          ]),
        );
        expect(bundleA.slices.map((s) => s.sliceId).toList(), <String>[
          'slice1',
          'slice2',
          'slice3',
          'slice4',
        ]);
        expect(bundleA.bundleSha256.length, 64);
        expect(bundleA.bundleSha256, bundleB.bundleSha256);
        expect(jsonEncode(bundleA.toJson()), jsonEncode(bundleB.toJson()));
      },
    );

    test(
      'T2: missing or failed slice keeps allFourLinuxCpuSlicesPassed=false and appends exact blocking gates',
      () {
        final ok1 = const V024SliceEvidenceRecord(
          sliceId: 'slice1',
          schema: 'studio.audio.v024Slice1.v1',
          passed: true,
          verifiedOnLinuxCpuOnly: true,
          defaultExportUsesLimiter: false,
          v024OfficialGateFlipped: false,
          evidenceSha256:
              '1111111111111111111111111111111111111111111111111111111111111111',
        );
        final ok2 = const V024SliceEvidenceRecord(
          sliceId: 'slice2',
          schema: 'studio.audio.v024Slice2.v1',
          passed: true,
          verifiedOnLinuxCpuOnly: true,
          defaultExportUsesLimiter: false,
          v024OfficialGateFlipped: false,
          evidenceSha256:
              '2222222222222222222222222222222222222222222222222222222222222222',
        );
        final failed4 = const V024SliceEvidenceRecord(
          sliceId: 'slice4',
          schema: 'studio.audio.v024Slice4.v1',
          passed: false,
          verifiedOnLinuxCpuOnly: true,
          defaultExportUsesLimiter: false,
          v024OfficialGateFlipped: false,
          evidenceSha256:
              '4444444444444444444444444444444444444444444444444444444444444444',
        );

        final bundle = V024QualificationEvidenceBundleEvaluator.evaluate(
          <V024SliceEvidenceRecord>[ok1, ok2, failed4],
        );

        expect(bundle.allFourLinuxCpuSlicesPassed, isFalse);
        expect(bundle.canFlipOfficialExportGate, isFalse);
        expect(bundle.remainingBlockingGates, contains('SLICE_MISSING:slice3'));
        expect(bundle.remainingBlockingGates, contains('SLICE_FAILED:slice4'));
        expect(
          bundle.remainingBlockingGates,
          containsAll(V024QualificationEvidenceBundle.externalBlockingGates),
        );
      },
    );

    test(
      'T3: fail-closed negative matrix rejects forged gate flips / invalid inputs and official LimiterExportAdmission stays closed',
      () {
        const valid1 = V024SliceEvidenceRecord(
          sliceId: 'slice1',
          schema: 'studio.audio.v024Slice1.v1',
          passed: true,
          verifiedOnLinuxCpuOnly: true,
          defaultExportUsesLimiter: false,
          v024OfficialGateFlipped: false,
          evidenceSha256:
              'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
        );

        // Duplicate sliceId
        expect(
          () => V024QualificationEvidenceBundleEvaluator.evaluate([
            valid1,
            valid1,
          ]),
          throwsArgumentError,
        );

        // Unknown sliceId
        expect(
          () => V024QualificationEvidenceBundleEvaluator.evaluate(const [
            V024SliceEvidenceRecord(
              sliceId: 'slice99',
              schema: 'studio.audio.v024Slice99.v1',
              passed: true,
              verifiedOnLinuxCpuOnly: true,
              defaultExportUsesLimiter: false,
              v024OfficialGateFlipped: false,
              evidenceSha256:
                  'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
            ),
          ]),
          throwsArgumentError,
        );

        // Empty evidenceSha256
        expect(
          () => V024QualificationEvidenceBundleEvaluator.evaluate(const [
            V024SliceEvidenceRecord(
              sliceId: 'slice1',
              schema: 'studio.audio.v024Slice1.v1',
              passed: true,
              verifiedOnLinuxCpuOnly: true,
              defaultExportUsesLimiter: false,
              v024OfficialGateFlipped: false,
              evidenceSha256: '   ',
            ),
          ]),
          throwsArgumentError,
        );

        // Forged defaultExportUsesLimiter == true
        expect(
          () => V024QualificationEvidenceBundleEvaluator.evaluate(const [
            V024SliceEvidenceRecord(
              sliceId: 'slice1',
              schema: 'studio.audio.v024Slice1.v1',
              passed: true,
              verifiedOnLinuxCpuOnly: true,
              defaultExportUsesLimiter: true,
              v024OfficialGateFlipped: false,
              evidenceSha256:
                  'cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc',
            ),
          ]),
          throwsArgumentError,
        );

        // Forged v024OfficialGateFlipped == true
        expect(
          () => V024QualificationEvidenceBundleEvaluator.evaluate(const [
            V024SliceEvidenceRecord(
              sliceId: 'slice1',
              schema: 'studio.audio.v024Slice1.v1',
              passed: true,
              verifiedOnLinuxCpuOnly: true,
              defaultExportUsesLimiter: false,
              v024OfficialGateFlipped: true,
              evidenceSha256:
                  'dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd',
            ),
          ]),
          throwsArgumentError,
        );

        // Official LimiterExportAdmission remains untouched and closed.
        final admission = LimiterExportAdmission();
        final optionState = admission.optionState();
        expect(admission.advancedDspQualified, isFalse);
        expect(optionState.available, isFalse);
        expect(optionState.defaultEnabled, isFalse);
        expect(optionState.v024Claimed, isFalse);
        expect(optionState.i060Claimed, isFalse);
      },
    );
  });
}
