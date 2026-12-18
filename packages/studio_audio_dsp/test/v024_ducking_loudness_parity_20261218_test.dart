import 'dart:convert';

import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:test/test.dart';

void main() {
  group('V-024 / I-060 Slice 4: AutoDuckingProcessor + PlatformLoudnessPreset parity', () {
    test(
      'T1: all three PlatformLoudnessPresets duck music bed, bound true peak, and match 512/1024 preview vs export with zero length drift',
      () {
        final report = V024DuckingLoudnessParityHarness.run(
          sampleRate: 48000,
          durationSeconds: 2.0,
        );

        expect(report.sampleRate, equals(48000));
        expect(report.durationSeconds, equals(2.0));
        expect(report.scenarios, hasLength(3));
        expect(
          report.scenarios.map((s) => s.presetId).toList(),
          equals(['youtube', 'apple-podcasts', 'ebu-r128']),
        );
        expect(report.allPassed, isTrue);

        for (final s in report.scenarios) {
          expect(s.passed, isTrue, reason: 'preset ${s.presetId} failed');
          expect(s.maxDuckingReductionDb, greaterThan(1.0));
          expect(s.measuredIntegratedLufs.isFinite, isTrue);
          expect(
            s.measuredTruePeakDbtp,
            lessThanOrEqualTo(
              s.ceilingDbTp + V024DuckingLoudnessParityHarness.maxTruePeakOvershootDb,
            ),
          );
          expect(
            s.preview512VsExportMaxDiff,
            lessThanOrEqualTo(V024DuckingLoudnessParityHarness.maxParityTolerance),
          );
          expect(
            s.preview1024VsExportMaxDiff,
            lessThanOrEqualTo(V024DuckingLoudnessParityHarness.maxParityTolerance),
          );
          expect(s.preview512Sha256, equals(s.exportSha256));
          expect(s.preview1024Sha256, equals(s.exportSha256));
          expect(s.lengthDeltaSamples, equals(0));
          expect(s.hasNonFinite, isFalse);
        }
      },
    );

    test(
      'T2: default-off limiter bypass is bit-identical to ducked mix, honesty flags stay closed, and toJson() is deterministic',
      () {
        final first = V024DuckingLoudnessParityHarness.run(
          sampleRate: 48000,
          durationSeconds: 1.5,
        );
        final second = V024DuckingLoudnessParityHarness.run(
          sampleRate: 48000,
          durationSeconds: 1.5,
        );

        expect(first.defaultExportUsesLimiter, isFalse);
        expect(first.v024OfficialGateFlipped, isFalse);
        expect(first.verifiedOnLinuxCpuOnly, isTrue);
        expect(first.platformReviewAccepted, isFalse);

        for (final s in first.scenarios) {
          expect(s.defaultExportBypassMaxDiff, equals(0.0));
          expect(s.defaultExportSha256, isNotEmpty);
        }

        final json1 = jsonEncode(first.toJson());
        final json2 = jsonEncode(second.toJson());
        expect(json1, equals(json2));
        expect(first.toJson()['defaultExportUsesLimiter'], isFalse);
        expect(first.toJson()['v024OfficialGateFlipped'], isFalse);
        expect(first.toJson()['verifiedOnLinuxCpuOnly'], isTrue);
        expect(first.toJson()['platformReviewAccepted'], isFalse);
      },
    );

    test(
      'T3: negative fail-closed matrix rejects invalid arguments and official LimiterExportAdmission gate remains closed',
      () {
        expect(
          () => V024DuckingLoudnessParityHarness.run(sampleRate: 0),
          throwsArgumentError,
        );
        expect(
          () => V024DuckingLoudnessParityHarness.run(sampleRate: -48000),
          throwsArgumentError,
        );
        expect(
          () => V024DuckingLoudnessParityHarness.run(durationSeconds: 0.0),
          throwsArgumentError,
        );
        expect(
          () => V024DuckingLoudnessParityHarness.run(durationSeconds: double.nan),
          throwsArgumentError,
        );
        expect(
          () => V024DuckingLoudnessParityHarness.run(presets: const []),
          throwsArgumentError,
        );

        final admission = LimiterExportAdmission();
        expect(admission.gate.isQualified, isFalse);
      },
    );
  });
}
