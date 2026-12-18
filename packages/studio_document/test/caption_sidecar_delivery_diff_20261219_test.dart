import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

CaptionExportReadinessGateReport _buildGate({
  bool blockAssFont = false,
}) {
  const formats = [
    CaptionFormat.srt,
    CaptionFormat.vtt,
    CaptionFormat.ass,
  ];
  final styleAudit = auditCaptionStyleSubsetCompatibility(
    profile: CaptionStyleProfileInput(
      fontFamily: blockAssFont ? 'MissingFont' : 'DejaVu Sans',
      fontSize: 42,
      hasOutlineOrShadow: true,
      sampleText: 'Hello مرحبا 🎬',
    ),
    formats: formats,
    assFontPolicy: AssFontLayoutPolicy(
      requestedFontFamily: blockAssFont ? 'MissingFont' : 'DejaVu Sans',
      availableFontFamilies: blockAssFont
          ? const <String>{}
          : const <String>{'DejaVu Sans'},
    ),
  );
  final fpsAudit = auditCaptionFpsQuantization(
    frameRate: CaptionRationalFrameRate.fps2997,
    cues: const [
      CaptionTimingCueInput(
        cueId: 'c1',
        startUs: 1001000,
        endUs: 2002000,
      ),
    ],
    formats: formats,
    maxAllowedDriftUs: 5000,
  );
  return evaluateCaptionExportReadinessGate(
    label: blockAssFont ? 'batch18-ass-blocked' : 'batch18-ready',
    styleAudit: styleAudit,
    fpsAudit: fpsAudit,
  );
}

CaptionSidecarBundleResult _buildBundle({
  String suffix = '',
  Set<String> assWarnings = const <String>{},
}) {
  CaptionSidecarBundleEntry makeEntry(
    CaptionFormat format,
    String text, {
    Set<String> warnings = const <String>{},
  }) {
    final preflight = CaptionSidecarPreflightReport(
      format: format,
      includeMotion: false,
      exportReady: true,
      blockingIssues: const [],
      warnings: warnings,
      warningDescriptions: const [],
      overlaps: const [],
      detectedScripts: const ['Arab', 'Latn', 'Zsye'],
      hasRtl: true,
      hasEmoji: true,
      hasMultiline: true,
      hasNonIntegerTimecodes: true,
    );
    return CaptionSidecarBundleEntry(
      format: format,
      preflight: preflight,
      export: CaptionExport(text, warnings),
    );
  }

  final srtText =
      '1\n00:00:01,001 --> 00:00:02,002\nHello 🎬$suffix\nمرحبا بالعالم\n';
  final vttText =
      'WEBVTT\n\n00:00:01.001 --> 00:00:02.002\nHello 🎬$suffix\nمرحبا بالعالم\n';
  final assText =
      '[Script Info]\nScriptType: v4.00+\n[Events]\nDialogue: 0,0:00:01.00,0:00:02.00,Default,,0,0,0,,Hello 🎬$suffix\\Nمرحبا بالعالم\n';

  return CaptionSidecarBundleResult(
    allReady: true,
    requestedFormats: const [
      CaptionFormat.srt,
      CaptionFormat.vtt,
      CaptionFormat.ass,
    ],
    blockingFormats: const [],
    entries: <CaptionFormat, CaptionSidecarBundleEntry>{
      CaptionFormat.srt: makeEntry(CaptionFormat.srt, srtText),
      CaptionFormat.vtt: makeEntry(CaptionFormat.vtt, vttText),
      CaptionFormat.ass: makeEntry(
        CaptionFormat.ass,
        assText,
        warnings: assWarnings,
      ),
    },
    assFontAudit: null,
  );
}

CaptionSidecarDeliveryPackage _buildPackage({
  bool blockAssFont = false,
  String suffix = '',
  Set<String> assWarnings = const <String>{},
  String deliveryLabel = 'v1-release',
}) {
  final gate = _buildGate(blockAssFont: blockAssFont);
  final manifest = buildCaptionSidecarDeliveryManifest(
    deliveryLabel: deliveryLabel,
    readinessGate: gate,
  );
  return assembleCaptionSidecarDeliveryPackage(
    baseFileName: 'episode_18',
    manifest: manifest,
    bundle: _buildBundle(suffix: suffix, assWarnings: assWarnings),
  );
}

void main() {
  group('CaptionSidecarDeliveryDiff (Batch 18 TDD)', () {
    test(
      'T1: identical baseline and candidate produce zero drift, deterministic diffSha256 across package & envelope entrypoints, and 4 honesty locks',
      () {
        final baselinePkg = _buildPackage(deliveryLabel: 'v1');
        final candidatePkg = _buildPackage(deliveryLabel: 'v1');
        final baselineEnv = encodeCaptionSidecarDeliveryEnvelope(baselinePkg);
        final candidateEnv = encodeCaptionSidecarDeliveryEnvelope(candidatePkg);

        final pkgDiff = compareCaptionSidecarDeliveryPackages(
          baseline: baselinePkg,
          candidate: candidatePkg,
        );
        final envDiff = compareCaptionSidecarDeliveryEnvelopes(
          baselineEnvelopeJson: baselineEnv.envelopeJson,
          candidateEnvelopeJson: candidateEnv.envelopeJson,
          expectedBaselineEnvelopeSha256: baselineEnv.envelopeSha256,
          expectedCandidateEnvelopeSha256: candidateEnv.envelopeSha256,
        );

        expect(pkgDiff.identical, isTrue);
        expect(pkgDiff.isRegressionFree, isTrue);
        expect(
          pkgDiff.unchangedFormats,
          equals([CaptionFormat.srt, CaptionFormat.vtt, CaptionFormat.ass]),
        );
        expect(pkgDiff.addedFormats, isEmpty);
        expect(pkgDiff.removedFormats, isEmpty);
        expect(pkgDiff.contentChangedFormats, isEmpty);
        expect(pkgDiff.newlyBlockedFormats, isEmpty);
        expect(pkgDiff.unblockedFormats, isEmpty);
        expect(pkgDiff.stillBlockedFormats, isEmpty);
        expect(pkgDiff.formatDiffs, hasLength(3));
        for (final item in pkgDiff.formatDiffs) {
          expect(item.contentChanged, isFalse);
          expect(item.addedWarningCodes, isEmpty);
          expect(item.removedWarningCodes, isEmpty);
        }

        expect(envDiff.diffSha256, equals(pkgDiff.diffSha256));
        expect(envDiff.diffJson, equals(pkgDiff.diffJson));
        expect(
          pkgDiff.diffSha256,
          equals(sha256.convert(utf8.encode(pkgDiff.diffJson)).toString()),
        );

        expect(pkgDiff.neverBurnsInCaptions, isTrue);
        expect(pkgDiff.arbitraryAssLosslessClaimed, isFalse);
        expect(pkgDiff.asrNeverOverwritesManual, isTrue);
        expect(pkgDiff.verifiedOnLinuxOnly, isTrue);
      },
    );

    test(
      'T2: detects regression-free evolution (unblocking ASS) vs regressions (newly blocked ASS, content drift, and added warning codes)',
      () {
        final fullPkg = _buildPackage(deliveryLabel: 'full');
        final blockedAssPkg = _buildPackage(
          blockAssFont: true,
          deliveryLabel: 'partial-blocked-ass',
        );

        // Evolution: blocked ASS -> full 3-format clean package.
        final evolutionDiff = compareCaptionSidecarDeliveryPackages(
          baseline: blockedAssPkg,
          candidate: fullPkg,
        );
        expect(evolutionDiff.identical, isFalse);
        expect(evolutionDiff.addedFormats, equals([CaptionFormat.ass]));
        expect(evolutionDiff.unblockedFormats, equals([CaptionFormat.ass]));
        expect(evolutionDiff.removedFormats, isEmpty);
        expect(evolutionDiff.newlyBlockedFormats, isEmpty);
        expect(evolutionDiff.isRegressionFree, isTrue);

        // Regression 1: full 3-format -> ASS newly blocked.
        final blockedRegressionDiff = compareCaptionSidecarDeliveryPackages(
          baseline: fullPkg,
          candidate: blockedAssPkg,
        );
        expect(blockedRegressionDiff.identical, isFalse);
        expect(
          blockedRegressionDiff.removedFormats,
          equals([CaptionFormat.ass]),
        );
        expect(
          blockedRegressionDiff.newlyBlockedFormats,
          equals([CaptionFormat.ass]),
        );
        expect(blockedRegressionDiff.isRegressionFree, isFalse);

        // Regression 2: clean doc -> edited doc with content drift + added ASS warning.
        final editedPkg = _buildPackage(
          suffix: ' (edited)',
          assWarnings: const <String>{'ASS_OVERRIDE_DROPPED'},
          deliveryLabel: 'edited',
        );
        final warningRegressionDiff = compareCaptionSidecarDeliveryPackages(
          baseline: fullPkg,
          candidate: editedPkg,
        );
        expect(warningRegressionDiff.identical, isFalse);
        expect(
          warningRegressionDiff.contentChangedFormats,
          equals([CaptionFormat.srt, CaptionFormat.vtt, CaptionFormat.ass]),
        );
        final assDiff = warningRegressionDiff.formatDiffs.firstWhere(
          (d) => d.format == CaptionFormat.ass,
        );
        expect(assDiff.contentChanged, isTrue);
        expect(assDiff.addedWarningCodes, contains('ASS_OVERRIDE_DROPPED'));
        expect(warningRegressionDiff.isRegressionFree, isFalse);
      },
    );

    test(
      'T3: compareCaptionSidecarDeliveryPackages fails closed with ArgumentError when baseline or candidate is tampered',
      () {
        final validPkg = _buildPackage();
        final tamperedPkg = CaptionSidecarDeliveryPackage(
          deliveryLabel: validPkg.deliveryLabel,
          baseFileName: validPkg.baseFileName,
          manifestSha256: validPkg.manifestSha256,
          sourceReadinessSha256: validPkg.sourceReadinessSha256,
          includedFiles: [
            CaptionSidecarPackagedFile(
              format: validPkg.includedFiles.first.format,
              fileName: validPkg.includedFiles.first.fileName,
              verdict: validPkg.includedFiles.first.verdict,
              content: '${validPkg.includedFiles.first.content}\nTAMPERED',
              byteLength: validPkg.includedFiles.first.byteLength,
              contentSha256: validPkg.includedFiles.first.contentSha256,
              warningCodes: validPkg.includedFiles.first.warningCodes,
            ),
            ...validPkg.includedFiles.skip(1),
          ],
          excludedFormats: validPkg.excludedFormats,
          packageSha256: validPkg.packageSha256,
        );

        expect(
          () => compareCaptionSidecarDeliveryPackages(
            baseline: tamperedPkg,
            candidate: validPkg,
          ),
          throwsArgumentError,
        );
        expect(
          () => compareCaptionSidecarDeliveryPackages(
            baseline: validPkg,
            candidate: tamperedPkg,
          ),
          throwsArgumentError,
        );
      },
    );

    test(
      'T4: compareCaptionSidecarDeliveryEnvelopes fails closed on malformed JSON, forged honesty flags, wrong schema, or mismatched expected SHA-256',
      () {
        final pkg = _buildPackage();
        final env = encodeCaptionSidecarDeliveryEnvelope(pkg);

        expect(
          () => compareCaptionSidecarDeliveryEnvelopes(
            baselineEnvelopeJson: '{bad json',
            candidateEnvelopeJson: env.envelopeJson,
          ),
          throwsArgumentError,
        );

        final forgedMap =
            Map<String, Object?>.from(jsonDecode(env.envelopeJson) as Map);
        final honesty =
            Map<String, Object?>.from(forgedMap['honesty'] as Map);
        honesty['neverBurnsInCaptions'] = false;
        forgedMap['honesty'] = honesty;
        expect(
          () => compareCaptionSidecarDeliveryEnvelopes(
            baselineEnvelopeJson: env.envelopeJson,
            candidateEnvelopeJson: jsonEncode(forgedMap),
          ),
          throwsArgumentError,
        );

        final wrongSchemaMap =
            Map<String, Object?>.from(jsonDecode(env.envelopeJson) as Map);
        wrongSchemaMap['schema'] = 'studio.captionSidecarDeliveryEnvelope.v999';
        expect(
          () => compareCaptionSidecarDeliveryEnvelopes(
            baselineEnvelopeJson: jsonEncode(wrongSchemaMap),
            candidateEnvelopeJson: env.envelopeJson,
          ),
          throwsArgumentError,
        );

        expect(
          () => compareCaptionSidecarDeliveryEnvelopes(
            baselineEnvelopeJson: env.envelopeJson,
            candidateEnvelopeJson: env.envelopeJson,
            expectedBaselineEnvelopeSha256: '0' * 64,
          ),
          throwsArgumentError,
        );
        expect(
          () => compareCaptionSidecarDeliveryEnvelopes(
            baselineEnvelopeJson: env.envelopeJson,
            candidateEnvelopeJson: env.envelopeJson,
            expectedCandidateEnvelopeSha256: 'f' * 64,
          ),
          throwsArgumentError,
        );
      },
    );
  });
}
