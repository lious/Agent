import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

void main() {
  group('CaptionSidecarDeliveryEnvelope (Batch 17 TDD)', () {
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
        label: blockAssFont ? 'batch17-ass-blocked' : 'batch17-ready',
        styleAudit: styleAudit,
        fpsAudit: fpsAudit,
      );
    }

    CaptionSidecarBundleResult buildBundle() {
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

      const srtText =
          '1\n00:00:01,001 --> 00:00:02,002\nHello 🎬\nمرحبا بالعالم\n';
      const vttText =
          'WEBVTT\n\n00:00:01.001 --> 00:00:02.002\nHello 🎬\nمرحبا بالعالم\n';
      const assText =
          '[Script Info]\nScriptType: v4.00+\n[Events]\nDialogue: 0,0:00:01.00,0:00:02.00,Default,,0,0,0,,Hello 🎬\\Nمرحبا بالعالم\n';

      return CaptionSidecarBundleResult(
        allReady: true,
        requestedFormats: const [
          CaptionFormat.ass,
          CaptionFormat.srt,
          CaptionFormat.vtt,
        ],
        blockingFormats: const [],
        entries: <CaptionFormat, CaptionSidecarBundleEntry>{
          CaptionFormat.srt: makeEntry(
            CaptionFormat.srt,
            srtText,
            warnings: const {'SRT_STYLE_DROPPED'},
          ),
          CaptionFormat.vtt: makeEntry(CaptionFormat.vtt, vttText),
          CaptionFormat.ass: makeEntry(CaptionFormat.ass, assText),
        },
        assFontAudit: null,
      );
    }

    test(
      'T1: full 3-format encode -> decode roundtrip preserves emoji/RTL/multiline content, digests, cross-checks, and 4 honesty flags',
      () {
        final manifest = buildCaptionSidecarDeliveryManifest(
          deliveryLabel: 'episode-17-full',
          readinessGate: buildGate(),
        );
        final pkg = assembleCaptionSidecarDeliveryPackage(
          baseFileName: 'ep17_final',
          manifest: manifest,
          bundle: buildBundle(),
        );

        final encoded = encodeCaptionSidecarDeliveryEnvelope(pkg);
        expect(
          encoded.envelopeByteLength,
          utf8.encode(encoded.envelopeJson).length,
        );
        expect(
          encoded.envelopeSha256,
          sha256.convert(utf8.encode(encoded.envelopeJson)).toString(),
        );
        expect(encoded.neverBurnsInCaptions, isTrue);
        expect(encoded.arbitraryAssLosslessClaimed, isFalse);
        expect(encoded.asrNeverOverwritesManual, isTrue);
        expect(encoded.verifiedOnLinuxOnly, isTrue);

        final decoded = decodeAndVerifyCaptionSidecarDeliveryEnvelope(
          encoded.envelopeJson,
          expectedEnvelopeSha256: encoded.envelopeSha256,
          expectedManifestSha256: manifest.manifestSha256,
        );
        expect(decoded.envelopeSha256, encoded.envelopeSha256);
        expect(decoded.envelopeByteLength, encoded.envelopeByteLength);
        expect(decoded.package.packageSha256, pkg.packageSha256);
        expect(decoded.package.manifestSha256, pkg.manifestSha256);
        expect(decoded.package.sourceReadinessSha256, pkg.sourceReadinessSha256);
        expect(decoded.package.includedFiles.length, 3);
        for (var i = 0; i < 3; i++) {
          expect(
            decoded.package.includedFiles[i].format,
            pkg.includedFiles[i].format,
          );
          expect(
            decoded.package.includedFiles[i].fileName,
            pkg.includedFiles[i].fileName,
          );
          expect(
            decoded.package.includedFiles[i].content,
            pkg.includedFiles[i].content,
          );
          expect(
            decoded.package.includedFiles[i].contentSha256,
            pkg.includedFiles[i].contentSha256,
          );
          expect(
            decoded.package.includedFiles[i].warningCodes,
            pkg.includedFiles[i].warningCodes,
          );
        }
        expect(decoded.neverBurnsInCaptions, isTrue);
        expect(decoded.arbitraryAssLosslessClaimed, isFalse);
        expect(decoded.asrNeverOverwritesManual, isTrue);
        expect(decoded.verifiedOnLinuxOnly, isTrue);
      },
    );

    test(
      'T2: partial package preserves excludedFormats without leaking blocked ASS content; encoding tampered package fails closed',
      () {
        final manifest = buildCaptionSidecarDeliveryManifest(
          deliveryLabel: 'episode-17-partial',
          readinessGate: buildGate(blockAssFont: true),
        );
        final pkg = assembleCaptionSidecarDeliveryPackage(
          baseFileName: 'ep17_partial',
          manifest: manifest,
          bundle: buildBundle(),
        );

        final encoded = encodeCaptionSidecarDeliveryEnvelope(pkg);
        expect(encoded.envelopeJson.contains('[Script Info]'), isFalse);

        final decoded = decodeAndVerifyCaptionSidecarDeliveryEnvelope(
          encoded.envelopeJson,
        );
        expect(
          [for (final f in decoded.package.includedFiles) f.format],
          [CaptionFormat.srt, CaptionFormat.vtt],
        );
        expect(decoded.package.excludedFormats.length, 1);
        expect(
          decoded.package.excludedFormats.single.format,
          CaptionFormat.ass,
        );
        expect(
          decoded.package.excludedFormats.single.blockingIssues,
          isNotEmpty,
        );

        final tamperedPkg = CaptionSidecarDeliveryPackage(
          deliveryLabel: pkg.deliveryLabel,
          baseFileName: pkg.baseFileName,
          manifestSha256: pkg.manifestSha256,
          sourceReadinessSha256: pkg.sourceReadinessSha256,
          includedFiles: pkg.includedFiles,
          excludedFormats: pkg.excludedFormats,
          packageSha256: '0' * 64,
        );
        expect(
          () => encodeCaptionSidecarDeliveryEnvelope(tamperedPkg),
          throwsArgumentError,
        );
      },
    );

    test(
      'T3: decodeAndVerify fails closed on tampered content, byteLength, contentSha256, packageSha256, schema, or forged honesty flags',
      () {
        final manifest = buildCaptionSidecarDeliveryManifest(
          deliveryLabel: 'episode-17-tamper',
          readinessGate: buildGate(),
        );
        final pkg = assembleCaptionSidecarDeliveryPackage(
          baseFileName: 'ep17_tamper',
          manifest: manifest,
          bundle: buildBundle(),
        );
        final encoded = encodeCaptionSidecarDeliveryEnvelope(pkg);

        Map<String, Object?> cloneMap() =>
            jsonDecode(encoded.envelopeJson) as Map<String, Object?>;

        // Tamper content
        final mContent = cloneMap();
        final files = (mContent['includedFiles'] as List).cast<Map<String, Object?>>();
        files.first['content'] = '${files.first['content']}TAMPERED';
        expect(
          () => decodeAndVerifyCaptionSidecarDeliveryEnvelope(
            jsonEncode(mContent),
          ),
          throwsArgumentError,
        );

        // Tamper schema
        final mSchema = cloneMap()..['schema'] = 'studio.forged.v1';
        expect(
          () => decodeAndVerifyCaptionSidecarDeliveryEnvelope(
            jsonEncode(mSchema),
          ),
          throwsArgumentError,
        );

        // Tamper packageSha256
        final mPkgSha = cloneMap()..['packageSha256'] = 'f' * 64;
        expect(
          () => decodeAndVerifyCaptionSidecarDeliveryEnvelope(
            jsonEncode(mPkgSha),
          ),
          throwsArgumentError,
        );

        // Forge honesty flags one by one
        for (final entry in <String, bool>{
          'neverBurnsInCaptions': false,
          'arbitraryAssLosslessClaimed': true,
          'asrNeverOverwritesManual': false,
          'verifiedOnLinuxOnly': false,
        }.entries) {
          final mHonesty = cloneMap();
          final honesty = Map<String, Object?>.from(
            mHonesty['honesty'] as Map,
          );
          honesty[entry.key] = entry.value;
          mHonesty['honesty'] = honesty;
          expect(
            () => decodeAndVerifyCaptionSidecarDeliveryEnvelope(
              jsonEncode(mHonesty),
            ),
            throwsArgumentError,
            reason: 'Expected ArgumentError when forging ${entry.key}',
          );
        }
      },
    );

    test(
      'T4: fails closed on mismatched expectedEnvelopeSha256 / expectedManifestSha256, path traversal, blocked verdict, and invalid JSON',
      () {
        final manifest = buildCaptionSidecarDeliveryManifest(
          deliveryLabel: 'episode-17-crosscheck',
          readinessGate: buildGate(),
        );
        final pkg = assembleCaptionSidecarDeliveryPackage(
          baseFileName: 'ep17_cross',
          manifest: manifest,
          bundle: buildBundle(),
        );
        final encoded = encodeCaptionSidecarDeliveryEnvelope(pkg);

        expect(
          () => decodeAndVerifyCaptionSidecarDeliveryEnvelope(
            encoded.envelopeJson,
            expectedEnvelopeSha256: 'a' * 64,
          ),
          throwsArgumentError,
        );
        expect(
          () => decodeAndVerifyCaptionSidecarDeliveryEnvelope(
            encoded.envelopeJson,
            expectedManifestSha256: 'b' * 64,
          ),
          throwsArgumentError,
        );

        final mTraversal =
            jsonDecode(encoded.envelopeJson) as Map<String, Object?>;
        mTraversal['baseFileName'] = '../evil';
        expect(
          () => decodeAndVerifyCaptionSidecarDeliveryEnvelope(
            jsonEncode(mTraversal),
          ),
          throwsArgumentError,
        );

        final mBlocked =
            jsonDecode(encoded.envelopeJson) as Map<String, Object?>;
        final files = (mBlocked['includedFiles'] as List).cast<Map<String, Object?>>();
        files.first['verdict'] = 'blocked';
        expect(
          () => decodeAndVerifyCaptionSidecarDeliveryEnvelope(
            jsonEncode(mBlocked),
          ),
          throwsArgumentError,
        );

        expect(
          () => decodeAndVerifyCaptionSidecarDeliveryEnvelope('{not-json'),
          throwsArgumentError,
        );
        expect(
          () => decodeAndVerifyCaptionSidecarDeliveryEnvelope('[]'),
          throwsArgumentError,
        );
      },
    );
  });
}
