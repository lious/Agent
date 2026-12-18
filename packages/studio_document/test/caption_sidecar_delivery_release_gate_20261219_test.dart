import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

CaptionExportReadinessGateReport _buildGate({
  bool blockAssFont = false,
  bool clean = false,
  List<CaptionFormat> formats = const [
    CaptionFormat.srt,
    CaptionFormat.vtt,
    CaptionFormat.ass,
  ],
}) {
  final styleAudit = auditCaptionStyleSubsetCompatibility(
    profile: CaptionStyleProfileInput(
      fontFamily: blockAssFont ? 'MissingFont' : 'DejaVu Sans',
      fontSize: 42,
      hasOutlineOrShadow: !clean,
      sampleText: clean ? 'Hello world' : 'Hello مرحبا 🎬',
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
    frameRate: clean
        ? CaptionRationalFrameRate.fps24
        : CaptionRationalFrameRate.fps2997,
    cues: [
      CaptionTimingCueInput(
        cueId: 'c1',
        startUs: clean ? 1000000 : 1001000,
        endUs: clean ? 2000000 : 2002000,
      ),
    ],
    formats: formats,
    maxAllowedDriftUs: 5000,
  );
  return evaluateCaptionExportReadinessGate(
    label: blockAssFont
        ? 'batch19-ass-blocked'
        : (clean ? 'batch19-clean' : 'batch19-ready'),
    styleAudit: styleAudit,
    fpsAudit: fpsAudit,
  );
}

CaptionSidecarBundleResult _buildBundle({
  List<CaptionFormat> formats = const [
    CaptionFormat.srt,
    CaptionFormat.vtt,
    CaptionFormat.ass,
  ],
  String suffix = '',
  Map<CaptionFormat, Set<String>> warningsByFormat =
      const <CaptionFormat, Set<String>>{},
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
      detectedScripts: const ['Latn'],
      hasRtl: false,
      hasEmoji: false,
      hasMultiline: false,
      hasNonIntegerTimecodes: false,
    );
    return CaptionSidecarBundleEntry(
      format: format,
      preflight: preflight,
      export: CaptionExport(text, warnings),
    );
  }

  final entries = <CaptionFormat, CaptionSidecarBundleEntry>{};
  for (final format in formats) {
    final warnings = warningsByFormat[format] ?? const <String>{};
    switch (format) {
      case CaptionFormat.srt:
        entries[CaptionFormat.srt] = makeEntry(
          CaptionFormat.srt,
          '1\n00:00:01,000 --> 00:00:02,000\nHello$suffix\n',
          warnings: warnings,
        );
        break;
      case CaptionFormat.vtt:
        entries[CaptionFormat.vtt] = makeEntry(
          CaptionFormat.vtt,
          'WEBVTT\n\n00:00:01.000 --> 00:00:02.000\nHello$suffix\n',
          warnings: warnings,
        );
        break;
      case CaptionFormat.ass:
        entries[CaptionFormat.ass] = makeEntry(
          CaptionFormat.ass,
          '[Script Info]\nScriptType: v4.00+\n[Events]\nDialogue: 0,0:00:01.00,0:00:02.00,Default,,0,0,0,,Hello$suffix\n',
          warnings: warnings,
        );
        break;
    }
  }
  return CaptionSidecarBundleResult(
    allReady: true,
    requestedFormats: formats,
    blockingFormats: const [],
    entries: entries,
    assFontAudit: null,
  );
}

CaptionSidecarDeliveryPackage _buildPackage({
  String label = 'v1',
  bool blockAssFont = false,
  bool clean = false,
  List<CaptionFormat> formats = const [
    CaptionFormat.srt,
    CaptionFormat.vtt,
    CaptionFormat.ass,
  ],
  String suffix = '',
  Map<CaptionFormat, Set<String>> warningsByFormat =
      const <CaptionFormat, Set<String>>{},
}) {
  final gate = _buildGate(
    blockAssFont: blockAssFont,
    clean: clean,
    formats: formats,
  );
  final manifest = buildCaptionSidecarDeliveryManifest(
    deliveryLabel: label,
    readinessGate: gate,
  );
  return assembleCaptionSidecarDeliveryPackage(
    baseFileName: 'episode_19',
    manifest: manifest,
    bundle: _buildBundle(
      formats: formats,
      suffix: suffix,
      warningsByFormat: warningsByFormat,
    ),
  );
}

void main() {
  group('CaptionSidecarDeliveryReleaseGate (Batch 19 TDD)', () {
    test(
      'T1: approves clean package and warning-bearing package with deterministic gateSha256 and 4 honesty locks',
      () {
        final cleanPkg = _buildPackage(
          label: 'clean-v1',
          clean: true,
          formats: const [CaptionFormat.ass],
        );
        final report1 = evaluateCaptionSidecarDeliveryReleaseGate(
          candidate: cleanPkg,
        );
        final report2 = evaluateCaptionSidecarDeliveryReleaseGate(
          candidate: cleanPkg,
        );

        expect(report1.decision, CaptionSidecarDeliveryGateDecision.approved);
        expect(report1.canRelease, isTrue);
        expect(report1.violations, isEmpty);
        expect(report1.totalWarningCount, 0);
        expect(report1.candidatePackageSha256, cleanPkg.packageSha256);
        expect(report1.candidateManifestSha256, cleanPkg.manifestSha256);
        expect(report1.baselinePackageSha256, isNull);
        expect(report1.diffSha256, isNull);
        expect(report1.deliverableFormats, const [CaptionFormat.ass]);
        expect(report1.excludedFormats, isEmpty);
        expect(report1.gateJson, report2.gateJson);
        expect(report1.gateSha256, report2.gateSha256);
        expect(
          report1.gateSha256,
          sha256.convert(utf8.encode(report1.gateJson)).toString(),
        );
        expect(report1.burnedIntoMp4, isFalse);
        expect(report1.burnedIntoPreview, isFalse);
        expect(report1.arbitraryAssLosslessRoundtripClaimed, isFalse);
        expect(report1.verifiedOnLinuxOnly, isTrue);

        final warningPkg = _buildPackage(
          label: 'warn-v1',
          warningsByFormat: const {
            CaptionFormat.ass: {'ASS_FONT_FALLBACK'},
          },
        );
        final warnReport = evaluateCaptionSidecarDeliveryReleaseGate(
          candidate: warningPkg,
        );
        expect(
          warnReport.decision,
          CaptionSidecarDeliveryGateDecision.approvedWithWarnings,
        );
        expect(warnReport.canRelease, isTrue);
        expect(warnReport.violations, isEmpty);
        expect(warnReport.totalWarningCount, greaterThan(0));
      },
    );

    test(
      'T2: policy violations block release with deterministic ordering (missing/blocked required format, disallowed warning, warning limit)',
      () {
        final missingAssPkg = _buildPackage(
          label: 'no-ass',
          clean: true,
          formats: const [CaptionFormat.srt, CaptionFormat.vtt],
          warningsByFormat: const {
            CaptionFormat.srt: {'STYLE_STRIPPED_IN_SRT', 'NON_INTEGER_FPS'},
          },
        );
        final report = evaluateCaptionSidecarDeliveryReleaseGate(
          candidate: missingAssPkg,
          policy: const CaptionSidecarDeliveryGatePolicy(
            requiredFormats: [CaptionFormat.ass, CaptionFormat.srt],
            disallowedWarningCodes: ['STYLE_STRIPPED_IN_SRT'],
            maxTotalWarnings: 1,
          ),
        );
        expect(report.decision, CaptionSidecarDeliveryGateDecision.blocked);
        expect(report.canRelease, isFalse);
        final codes = [for (final v in report.violations) v.code];
        expect(codes, [
          'DISALLOWED_WARNING_CODE',
          'MISSING_REQUIRED_FORMAT',
          'TOTAL_WARNING_LIMIT_EXCEEDED',
        ]);
        expect(
          report.violations.every(
            (v) =>
                v.severity ==
                CaptionSidecarDeliveryGateViolationSeverity.blocking,
          ),
          isTrue,
        );

        final blockedAssPkg = _buildPackage(
          label: 'blocked-ass',
          blockAssFont: true,
        );
        final blockedReport = evaluateCaptionSidecarDeliveryReleaseGate(
          candidate: blockedAssPkg,
          policy: const CaptionSidecarDeliveryGatePolicy(
            requiredFormats: [CaptionFormat.ass],
          ),
        );
        expect(
          blockedReport.decision,
          CaptionSidecarDeliveryGateDecision.blocked,
        );
        expect(blockedReport.canRelease, isFalse);
        expect(
          blockedReport.violations.map((v) => v.code),
          contains('REQUIRED_FORMAT_BLOCKED'),
        );
      },
    );

    test(
      'T3: baseline regression gating and envelope entrypoint parity',
      () {
        final blockedBase = _buildPackage(
          label: 'base-blocked',
          blockAssFont: true,
        );
        final cleanCandidate = _buildPackage(
          label: 'cand-unblocked',
          blockAssFont: false,
        );

        final improvedReport = evaluateCaptionSidecarDeliveryReleaseGate(
          candidate: cleanCandidate,
          baseline: blockedBase,
        );
        expect(improvedReport.canRelease, isTrue);
        expect(improvedReport.baselinePackageSha256, blockedBase.packageSha256);
        expect(improvedReport.diffSha256, isNotNull);
        expect(improvedReport.violations, isEmpty);

        final baseEnv = encodeCaptionSidecarDeliveryEnvelope(blockedBase);
        final candEnv = encodeCaptionSidecarDeliveryEnvelope(cleanCandidate);
        final envReport = evaluateCaptionSidecarDeliveryEnvelopeReleaseGate(
          candidateEnvelopeJson: candEnv.envelopeJson,
          baselineEnvelopeJson: baseEnv.envelopeJson,
          expectedCandidateEnvelopeSha256: candEnv.envelopeSha256,
          expectedBaselineEnvelopeSha256: baseEnv.envelopeSha256,
        );
        expect(envReport.gateSha256, improvedReport.gateSha256);
        expect(envReport.gateJson, improvedReport.gateJson);

        final regressedReport = evaluateCaptionSidecarDeliveryReleaseGate(
          candidate: blockedBase,
          baseline: cleanCandidate,
        );
        expect(
          regressedReport.decision,
          CaptionSidecarDeliveryGateDecision.blocked,
        );
        expect(regressedReport.canRelease, isFalse);
        expect(
          regressedReport.violations.map((v) => v.code),
          containsAll(<String>[
            'BASELINE_REGRESSION_DETECTED',
            'NEWLY_BLOCKED_FORMAT',
          ]),
        );
      },
    );

    test(
      'T4: fails closed on tampered package/envelope and invalid policy',
      () {
        final validPkg = _buildPackage(label: 'valid');
        final tamperedPkg = CaptionSidecarDeliveryPackage(
          deliveryLabel: validPkg.deliveryLabel,
          baseFileName: validPkg.baseFileName,
          manifestSha256: validPkg.manifestSha256,
          sourceReadinessSha256: validPkg.sourceReadinessSha256,
          includedFiles: validPkg.includedFiles,
          excludedFormats: validPkg.excludedFormats,
          packageSha256: '0' * 64,
        );

        expect(
          () => evaluateCaptionSidecarDeliveryReleaseGate(
            candidate: tamperedPkg,
          ),
          throwsArgumentError,
        );
        expect(
          () => evaluateCaptionSidecarDeliveryReleaseGate(
            candidate: validPkg,
            baseline: tamperedPkg,
          ),
          throwsArgumentError,
        );
        expect(
          () => evaluateCaptionSidecarDeliveryEnvelopeReleaseGate(
            candidateEnvelopeJson: '{not valid json',
          ),
          throwsArgumentError,
        );
        expect(
          () => evaluateCaptionSidecarDeliveryReleaseGate(
            candidate: validPkg,
            policy: const CaptionSidecarDeliveryGatePolicy(
              maxTotalWarnings: -1,
            ),
          ),
          throwsArgumentError,
        );
        expect(
          () => evaluateCaptionSidecarDeliveryReleaseGate(
            candidate: validPkg,
            policy: const CaptionSidecarDeliveryGatePolicy(
              requiredFormats: [CaptionFormat.srt, CaptionFormat.srt],
            ),
          ),
          throwsArgumentError,
        );
        expect(
          () => evaluateCaptionSidecarDeliveryReleaseGate(
            candidate: validPkg,
            policy: const CaptionSidecarDeliveryGatePolicy(
              disallowedWarningCodes: ['   '],
            ),
          ),
          throwsArgumentError,
        );
      },
    );
  });
}
