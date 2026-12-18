import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

void main() {
  group('CaptionSidecarDeliveryPackage (Batch 16 TDD)', () {
    CaptionExportReadinessGateReport buildGate({
      List<CaptionFormat> formats = const [
        CaptionFormat.srt,
        CaptionFormat.vtt,
        CaptionFormat.ass,
      ],
      bool blockAssFont = false,
    }) {
      final styleAudit = auditCaptionStyleSubsetCompatibility(
        profile: CaptionStyleProfileInput(
          fontFamily: blockAssFont ? 'MissingFont' : 'DejaVu Sans',
          fontSize: 42,
          hasOutlineOrShadow: true,
          sampleText: 'Hello',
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
            startUs: 1000000,
            endUs: 2000000,
          ),
        ],
        formats: formats,
        maxAllowedDriftUs: 5000,
      );
      return evaluateCaptionExportReadinessGate(
        label: blockAssFont ? 'batch16-ass-blocked' : 'batch16-ready',
        styleAudit: styleAudit,
        fpsAudit: fpsAudit,
      );
    }

    CaptionSidecarBundleResult buildBundle({
      bool omitAssExport = false,
    }) {
      CaptionSidecarBundleEntry makeEntry(
        CaptionFormat format,
        String? text, {
        Set<String> warnings = const <String>{},
      }) {
        final preflight = CaptionSidecarPreflightReport(
          format: format,
          includeMotion: false,
          exportReady: text != null,
          blockingIssues: text == null
              ? const [
                  CaptionSidecarPreflightIssue(
                    code: 'CAPTION_EXPORT_MISSING',
                    description: 'Missing export',
                    blocking: true,
                  ),
                ]
              : const [],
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
          export: text == null ? null : CaptionExport(text, warnings),
        );
      }

      const srtText = '1\n00:00:01,000 --> 00:00:02,000\nHello Studio\n';
      const vttText = 'WEBVTT\n\n00:00:01.000 --> 00:00:02.000\nHello Studio\n';
      const assText =
          '[Script Info]\nScriptType: v4.00+\n[Events]\nDialogue: 0,0:00:01.00,0:00:02.00,Default,,0,0,0,,Hello Studio\n';

      return CaptionSidecarBundleResult(
        allReady: !omitAssExport,
        requestedFormats: const [
          CaptionFormat.ass,
          CaptionFormat.srt,
          CaptionFormat.vtt,
        ],
        blockingFormats: omitAssExport ? const [CaptionFormat.ass] : const [],
        entries: <CaptionFormat, CaptionSidecarBundleEntry>{
          CaptionFormat.srt: makeEntry(
            CaptionFormat.srt,
            srtText,
            warnings: const {'SRT_STYLE_DROPPED'},
          ),
          CaptionFormat.vtt: makeEntry(CaptionFormat.vtt, vttText),
          CaptionFormat.ass: makeEntry(
            CaptionFormat.ass,
            omitAssExport ? null : assText,
          ),
        },
        assFontAudit: null,
      );
    }

    test(
      'T1: packages all deliverable formats in canonical [srt, vtt, ass] order with deterministic SHA-256, valid verification, and 4 honesty flags',
      () {
        final manifest = buildCaptionSidecarDeliveryManifest(
          deliveryLabel: 'episode-01',
          readinessGate: buildGate(),
        );
        final bundle = buildBundle();

        final pkg1 = assembleCaptionSidecarDeliveryPackage(
          baseFileName: 'episode_01-final',
          manifest: manifest,
          bundle: bundle,
        );
        final pkg2 = assembleCaptionSidecarDeliveryPackage(
          baseFileName: 'episode_01-final',
          manifest: manifest,
          bundle: bundle,
        );

        expect(pkg1.deliveryLabel, 'episode-01');
        expect(pkg1.baseFileName, 'episode_01-final');
        expect(pkg1.manifestSha256, manifest.manifestSha256);
        expect(pkg1.sourceReadinessSha256, manifest.sourceReadinessSha256);
        expect(
          [for (final f in pkg1.includedFiles) f.format],
          [CaptionFormat.srt, CaptionFormat.vtt, CaptionFormat.ass],
        );
        expect(
          [for (final f in pkg1.includedFiles) f.fileName],
          [
            'episode_01-final.srt',
            'episode_01-final.vtt',
            'episode_01-final.ass',
          ],
        );
        expect(pkg1.excludedFormats, isEmpty);

        for (final file in pkg1.includedFiles) {
          final bytes = utf8.encode(file.content);
          expect(file.byteLength, bytes.length);
          expect(file.contentSha256, sha256.convert(bytes).toString());
          expect(file.verdict, isNot(CaptionSidecarDeliveryVerdict.blocked));
        }

        expect(pkg1.packageSha256, matches(RegExp(r'^[0-9a-f]{64}$')));
        expect(pkg1.packageSha256, pkg2.packageSha256);
        expect(pkg1.neverBurnsInCaptions, isTrue);
        expect(pkg1.arbitraryAssLosslessClaimed, isFalse);
        expect(pkg1.asrNeverOverwritesManual, isTrue);
        expect(pkg1.verifiedOnLinuxOnly, isTrue);

        final verification = verifyCaptionSidecarDeliveryPackage(pkg1);
        expect(verification.valid, isTrue);
        expect(verification.mismatchReasons, isEmpty);
        expect(verification.expectedPackageSha256, pkg1.packageSha256);
        expect(
          pkg1.toJson()['schema'],
          'studio.captionSidecarDeliveryPackage.v1',
        );
        expect(
          verification.toJson()['schema'],
          'studio.captionSidecarPackageVerification.v1',
        );
      },
    );

    test(
      'T2: excludes blocked ASS format without leaking content and records blockingIssues',
      () {
        final manifest = buildCaptionSidecarDeliveryManifest(
          deliveryLabel: 'episode-02-partial',
          readinessGate: buildGate(blockAssFont: true),
        );
        final bundle = buildBundle();

        final pkg = assembleCaptionSidecarDeliveryPackage(
          baseFileName: 'episode_02',
          manifest: manifest,
          bundle: bundle,
        );

        expect(
          [for (final f in pkg.includedFiles) f.format],
          [CaptionFormat.srt, CaptionFormat.vtt],
        );
        expect(pkg.excludedFormats.length, 1);
        expect(pkg.excludedFormats.single.format, CaptionFormat.ass);
        expect(pkg.excludedFormats.single.blockingIssues, isNotEmpty);

        final verification = verifyCaptionSidecarDeliveryPackage(pkg);
        expect(verification.valid, isTrue);
        expect(verification.mismatchReasons, isEmpty);
      },
    );

    test(
      'T3: verifyCaptionSidecarDeliveryPackage detects tampered content, byteLength, contentSha256, and packageSha256',
      () {
        final manifest = buildCaptionSidecarDeliveryManifest(
          deliveryLabel: 'episode-03-tamper',
          readinessGate: buildGate(),
        );
        final pkg = assembleCaptionSidecarDeliveryPackage(
          baseFileName: 'episode_03',
          manifest: manifest,
          bundle: buildBundle(),
        );

        final originalSrt = pkg.includedFiles.first;
        final tamperedContentPkg = CaptionSidecarDeliveryPackage(
          deliveryLabel: pkg.deliveryLabel,
          baseFileName: pkg.baseFileName,
          manifestSha256: pkg.manifestSha256,
          sourceReadinessSha256: pkg.sourceReadinessSha256,
          includedFiles: [
            CaptionSidecarPackagedFile(
              format: originalSrt.format,
              fileName: originalSrt.fileName,
              verdict: originalSrt.verdict,
              content: '${originalSrt.content}TAMPERED',
              byteLength: originalSrt.byteLength,
              contentSha256: originalSrt.contentSha256,
              warningCodes: originalSrt.warningCodes,
            ),
            ...pkg.includedFiles.skip(1),
          ],
          excludedFormats: pkg.excludedFormats,
          packageSha256: pkg.packageSha256,
        );
        final contentCheck = verifyCaptionSidecarDeliveryPackage(
          tamperedContentPkg,
        );
        expect(contentCheck.valid, isFalse);
        expect(
          contentCheck.mismatchReasons,
          containsAll(<String>[
            'FILE_BYTE_LENGTH_MISMATCH:srt',
            'FILE_SHA256_MISMATCH:srt',
            'PACKAGE_SHA256_MISMATCH',
          ]),
        );

        final tamperedDigestPkg = CaptionSidecarDeliveryPackage(
          deliveryLabel: pkg.deliveryLabel,
          baseFileName: pkg.baseFileName,
          manifestSha256: pkg.manifestSha256,
          sourceReadinessSha256: pkg.sourceReadinessSha256,
          includedFiles: pkg.includedFiles,
          excludedFormats: pkg.excludedFormats,
          packageSha256: '0' * 64,
        );
        final digestCheck = verifyCaptionSidecarDeliveryPackage(
          tamperedDigestPkg,
        );
        expect(digestCheck.valid, isFalse);
        expect(digestCheck.mismatchReasons, ['PACKAGE_SHA256_MISMATCH']);
      },
    );

    test(
      'T4: fail-closed rejects all-blocked manifest, invalid/path-traversal baseFileName, and missing bundle export',
      () {
        final readyManifest = buildCaptionSidecarDeliveryManifest(
          deliveryLabel: 'episode-04',
          readinessGate: buildGate(),
        );
        final bundle = buildBundle();

        for (final badName in const [
          '',
          '   ',
          '../evil',
          'dir/file',
          r'dir\file',
          'bad name with spaces',
        ]) {
          expect(
            () => assembleCaptionSidecarDeliveryPackage(
              baseFileName: badName,
              manifest: readyManifest,
              bundle: bundle,
            ),
            throwsArgumentError,
            reason: 'Expected ArgumentError for baseFileName="$badName"',
          );
        }

        final allBlockedManifest = buildCaptionSidecarDeliveryManifest(
          deliveryLabel: 'episode-04-blocked',
          readinessGate: buildGate(
            formats: const [CaptionFormat.ass],
            blockAssFont: true,
          ),
        );
        expect(allBlockedManifest.manifestSha256, isNull);
        expect(
          () => assembleCaptionSidecarDeliveryPackage(
            baseFileName: 'episode_04',
            manifest: allBlockedManifest,
            bundle: bundle,
          ),
          throwsArgumentError,
        );

        expect(
          () => assembleCaptionSidecarDeliveryPackage(
            baseFileName: 'episode_04',
            manifest: readyManifest,
            bundle: buildBundle(omitAssExport: true),
          ),
          throwsArgumentError,
        );
      },
    );
  });
}
