import 'dart:convert';
import 'dart:math' as math;

import 'package:json_canonicalizer/json_canonicalizer.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

Matcher throwsCode(String code) => throwsA(
  isA<BrandKitException>().having((error) => error.code, 'code', code),
);

void expectCanonicalRoundtrip<T>(
  T original,
  T Function(Map<String, Object?> json) fromJson,
  String Function(T value) hashOf,
  Map<String, Object?> Function(T value) toJson,
) {
  final restored = fromJson(toJson(original));
  expect(hashOf(restored), hashOf(original));
  expect(canonicalize(toJson(restored)), canonicalize(toJson(original)));
  expect(restored, equals(original));

  final decoded = Map<String, dynamic>.from(
    jsonDecode(canonicalize(toJson(original))) as Map<String, dynamic>,
  );
  final reordered = {
    for (final key in decoded.keys.toList().reversed) key: decoded[key],
  };
  expect(hashOf(fromJson(reordered)), hashOf(original));
  expect(hashOf(original), startsWith('sha256:'));
  expect(hashOf(original).length, 7 + 64);
}

BrandUsageSnapshot compliantUsage(BrandKitProfile profile) {
  final width = profile.watermark.recommendedWidthFraction;
  final rect = placeWatermarkRect(
    anchor: profile.watermark.defaultAnchor,
    width: width,
    height: width,
    insets: profile.watermark.safeInsets,
  );
  return BrandUsageSnapshot(
    usedColors: [
      profile.palette.primary,
      profile.palette.text,
      profile.palette.background,
    ],
    contrastPairs: [
      BrandContrastPair(
        foreground: profile.palette.text,
        background: profile.palette.background,
        id: 'title',
      ),
    ],
    usedFonts: [
      profile.typography.primaryFontFamily,
      if (profile.typography.fallbackFontFamilies.isNotEmpty)
        profile.typography.fallbackFontFamilies.first,
    ],
    watermark: BrandWatermarkUsage(
      anchor: profile.watermark.defaultAnchor,
      opacity: profile.watermark.defaultOpacity,
      widthFraction: width,
      heightFraction: width,
      rect: rect,
    ),
    introDurationMs: profile.bumper.recommendedIntroDurationMs ?? 2000,
    outroDurationMs: profile.bumper.recommendedOutroDurationMs ?? 2000,
  );
}

void main() {
  group('Brand hex and WCAG 2.1 contrast', () {
    test('normalizes #RRGGBB / #RRGGBBAA to uppercase #RRGGBB', () {
      expect(normalizeBrandHex('#1a2b3c'), '#1A2B3C');
      expect(normalizeBrandHex('#AABBCC'), '#AABBCC');
      expect(normalizeBrandHex('#ff00aa80'), '#FF00AA');
      expect(BrandRgb.parse('#00ff00ff').hex, '#00FF00');
      expect(BrandRgb.parse('#00FF00').r, 0);
      expect(BrandRgb.parse('#00FF00').g, 255);
      expect(BrandRgb.parse('#00FF00').b, 0);
    });

    test('rejects illegal hex spellings', () {
      expect(
        () => normalizeBrandHex('1A2B3C'),
        throwsCode(BrandKitCodes.invalidHex),
      );
      expect(
        () => normalizeBrandHex('#FFF'),
        throwsCode(BrandKitCodes.invalidHex),
      );
      expect(
        () => normalizeBrandHex('#GG0000'),
        throwsCode(BrandKitCodes.invalidHex),
      );
      expect(() => normalizeBrandHex(''), throwsCode(BrandKitCodes.invalidHex));
      expect(
        () => normalizeBrandHex('#12345'),
        throwsCode(BrandKitCodes.invalidHex),
      );
      expect(
        () => normalizeBrandHex('#AABBCCDDFF'),
        throwsCode(BrandKitCodes.invalidHex),
      );
      expect(
        () => normalizeBrandHex('#ff00aa8'),
        throwsCode(BrandKitCodes.invalidHex),
      );
    });

    test('computes exact WCAG 2.1 contrast ratios', () {
      expect(
        BrandContrast.contrastRatio('#000000', '#FFFFFF'),
        closeTo(21.0, 1e-12),
      );
      expect(
        BrandContrast.contrastRatio('#FFFFFF', '#000000'),
        closeTo(21.0, 1e-12),
      );
      expect(
        BrandContrast.contrastRatio('#FFFFFF', '#FFFFFF'),
        closeTo(1.0, 1e-12),
      );
      expect(
        BrandContrast.contrastRatio('#000000', '#000000'),
        closeTo(1.0, 1e-12),
      );

      // Independent evaluation of the sRGB / Rec. 709 transfer.
      double lin(int channel) {
        final v = channel / 255.0;
        return v <= 0.04045
            ? v / 12.92
            : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
      }

      double luminance(int r, int g, int b) =>
          0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b);

      final expected = (1.0 + 0.05) / (luminance(0x76, 0x76, 0x76) + 0.05);
      expect(
        BrandContrast.contrastRatio('#FFFFFF', '#767676'),
        closeTo(expected, 1e-12),
      );
    });
  });

  group('BrandKitProfile built-in presets', () {
    test('creator_clean_dark and editorial_warm_light pass self-check', () {
      for (final profile in BrandKitProfile.builtInPresets) {
        expect(profile.palette.textMeetsMinContrast, isTrue);
        expect(
          profile.palette.textOnBackgroundContrast,
          greaterThanOrEqualTo(brandKitDefaultMinContrastRatio),
        );
        expect(
          profile.palette.minContrastRatio,
          brandKitDefaultMinContrastRatio,
        );
        expect(profile.canonicalHash, startsWith('sha256:'));
        expect(
          BrandKitProfile.builtInById(profile.id)?.canonicalHash,
          profile.canonicalHash,
        );
      }

      final dark = BrandKitProfile.creatorCleanDark;
      expect(dark.id, 'creator_clean_dark');
      expect(dark.palette.primary, '#4DA3FF');
      expect(dark.palette.background, '#0B1220');
      expect(dark.palette.text, '#F8FAFC');
      expect(dark.typography.primaryFontFamily, 'Inter');
      expect(dark.watermark.defaultAnchor, BrandWatermarkAnchor.bottomRight);
      expect(dark.bumper.maxIntroDurationMs, 5000);

      final light = BrandKitProfile.editorialWarmLight;
      expect(light.id, 'editorial_warm_light');
      expect(light.palette.background, '#FFF7ED');
      expect(light.palette.text, '#1C1917');
      expect(light.typography.primaryFontFamily, 'Source Serif 4');
      expect(light.watermark.defaultAnchor, BrandWatermarkAnchor.bottomLeft);
      expect(light.bumper.maxIntroDurationMs, 8000);
    });

    test(
      'rejects illegal palette, typography, watermark and bumper values',
      () {
        final base = BrandKitProfile.creatorCleanDark;
        expect(
          () => BrandColorPalette(
            primary: 'red',
            secondary: base.palette.secondary,
            accent: base.palette.accent,
            background: base.palette.background,
            text: base.palette.text,
          ),
          throwsCode(BrandKitCodes.invalidHex),
        );
        expect(
          () => BrandColorPalette(
            primary: base.palette.primary,
            secondary: base.palette.secondary,
            accent: base.palette.accent,
            background: base.palette.background,
            text: base.palette.text,
            minContrastRatio: 1.0,
          ),
          throwsCode(BrandKitCodes.invalidContrast),
        );
        expect(
          () => BrandKitProfile(
            id: 'low_contrast',
            displayName: 'Low contrast',
            palette: BrandColorPalette(
              primary: '#CCCCCC',
              secondary: '#DDDDDD',
              accent: '#EEEEEE',
              background: '#FFFFFF',
              text: '#F5F5F5',
            ),
            typography: base.typography,
            watermark: base.watermark,
            bumper: base.bumper,
          ),
          throwsCode(BrandKitCodes.selfCheckFailed),
        );
        expect(
          () => BrandTypographySpec(
            primaryFontFamily: 'Inter',
            titleSizePx: 14,
            subtitleSizePx: 22,
            captionSizePx: 36,
          ),
          throwsCode(BrandKitCodes.invalidTypography),
        );
        expect(
          () => BrandTypographySpec(
            primaryFontFamily: 'Inter',
            titleSizePx: 20,
            subtitleSizePx: 20,
            captionSizePx: 20,
          ),
          throwsCode(BrandKitCodes.invalidTypography),
        );
        expect(
          () => BrandWatermarkSpec(
            allowedAnchors: const [],
            minWidthFraction: 0.06,
            maxWidthFraction: 0.22,
            maxOpacity: 0.4,
            defaultOpacity: 0.25,
            safeInsets: BrandSafeInsets.uniform(0.05),
          ),
          throwsCode(BrandKitCodes.invalidWatermark),
        );
        expect(
          () => BrandWatermarkSpec(
            allowedAnchors: const [BrandWatermarkAnchor.center],
            minWidthFraction: 0.3,
            maxWidthFraction: 0.2,
            maxOpacity: 0.4,
            defaultOpacity: 0.25,
            safeInsets: BrandSafeInsets.uniform(0.05),
          ),
          throwsCode(BrandKitCodes.invalidWatermark),
        );
        expect(
          () => BrandWatermarkSpec(
            allowedAnchors: const [BrandWatermarkAnchor.center],
            minWidthFraction: 0.06,
            maxWidthFraction: 0.22,
            maxOpacity: 0,
            defaultOpacity: 0,
            safeInsets: BrandSafeInsets.uniform(0.05),
          ),
          throwsCode(BrandKitCodes.invalidWatermark),
        );
        expect(
          () => BrandBumperSpec(
            maxIntroDurationMs: 0,
            maxOutroDurationMs: 5000,
            titleSafe: BrandSafeInsets.uniform(0.1),
            actionSafe: BrandSafeInsets.uniform(0.05),
          ),
          throwsCode(BrandKitCodes.invalidBumper),
        );
      },
    );
  });

  group('BrandComplianceAuditor', () {
    final profile = BrandKitProfile.creatorCleanDark;
    const auditor = BrandComplianceAuditor();

    test('all-green usage yields a pass verdict', () {
      for (final preset in BrandKitProfile.builtInPresets) {
        final report = auditor.audit(
          profile: preset,
          usage: compliantUsage(preset),
        );
        expect(report.verdict, BrandComplianceVerdict.pass);
        expect(report.stats.failCount, 0);
        expect(report.stats.warnCount, 0);
        expect(report.stats.colorDeviationCount, 0);
        expect(report.stats.contrastFailureCount, 0);
        expect(report.stats.unauthorizedFontCount, 0);
        expect(report.stats.watermarkIssueCount, 0);
        expect(report.stats.bumperIssueCount, 0);
        expect(
          report.findings.every(
            (item) => item.verdict == BrandComplianceVerdict.pass,
          ),
          isTrue,
        );
        expect(
          report.findings.map((item) => item.ruleCode),
          containsAll([
            BrandKitCodes.colorPaletteOk,
            BrandKitCodes.contrastOk,
            BrandKitCodes.fontOk,
            BrandKitCodes.watermarkOk,
            BrandKitCodes.bumperOk,
          ]),
        );
      }
    });

    test('flags color deviation and suggests the nearest brand swatch', () {
      final report = auditor.audit(
        profile: profile,
        usage: BrandUsageSnapshot(usedColors: const ['#FF1000', '#4da3ff']),
      );
      expect(report.verdict, BrandComplianceVerdict.fail);
      expect(report.stats.colorDeviationCount, 1);
      final finding = report.failures.single;
      expect(finding.ruleCode, BrandKitCodes.colorDeviation);
      expect(finding.subject, '#FF1000');
      expect(finding.suggestion!.action, 'replaceColor');
      final needle = BrandRgb.parse('#FF1000');
      final expected = profile.palette.nearestAllowed('#FF1000');
      expect(finding.suggestion!.payload['to'], expected.hex);
      var best = double.infinity;
      for (final rgb in profile.palette.allowedRgbs) {
        best = math.min(best, needle.euclideanDistance(rgb));
      }
      expect(needle.euclideanDistance(expected), closeTo(best, 1e-12));
    });

    test(
      'flags insufficient contrast and suggests a brand high-contrast pair',
      () {
        final report = auditor.audit(
          profile: profile,
          usage: BrandUsageSnapshot(
            contrastPairs: [
              BrandContrastPair(
                foreground: '#CCCCCC',
                background: '#FFFFFF',
                id: 'caption',
              ),
            ],
          ),
        );
        expect(report.verdict, BrandComplianceVerdict.fail);
        expect(report.stats.contrastFailureCount, 1);
        final finding = report.failures.single;
        expect(finding.ruleCode, BrandKitCodes.contrastInsufficient);
        expect(finding.subject, 'caption');
        expect(finding.suggestion!.action, 'replaceContrastPair');
        expect(
          finding.suggestion!.payload['toForeground'],
          profile.palette.text,
        );
        expect(
          finding.suggestion!.payload['toBackground'],
          profile.palette.background,
        );
        expect(
          (finding.suggestion!.payload['toRatio'] as double) + 1e-12,
          greaterThanOrEqualTo(profile.palette.minContrastRatio),
        );
      },
    );

    test(
      'flags unauthorized fonts case-insensitively and suggests primary',
      () {
        final ok = auditor.audit(
          profile: profile,
          usage: BrandUsageSnapshot(usedFonts: const ['inter', 'Noto Sans']),
        );
        expect(ok.verdict, BrandComplianceVerdict.pass);

        final report = auditor.audit(
          profile: profile,
          usage: BrandUsageSnapshot(
            usedFonts: const ['Comic Sans MS', 'Inter'],
          ),
        );
        expect(report.verdict, BrandComplianceVerdict.fail);
        expect(report.stats.unauthorizedFontCount, 1);
        final finding = report.failures.single;
        expect(finding.ruleCode, BrandKitCodes.fontUnauthorized);
        expect(finding.subject, 'Comic Sans MS');
        expect(finding.suggestion!.payload['to'], 'Inter');
      },
    );

    test('flags watermark overflow and excessive opacity with clamp fixes', () {
      final report = auditor.audit(
        profile: profile,
        usage: BrandUsageSnapshot(
          watermark: BrandWatermarkUsage(
            anchor: BrandWatermarkAnchor.center,
            opacity: 0.95,
            widthFraction: 0.5,
            rect: BrandNormalizedRect(
              x: -0.1,
              y: -0.1,
              width: 0.5,
              height: 0.4,
            ),
          ),
        ),
      );
      expect(report.verdict, BrandComplianceVerdict.fail);
      expect(report.stats.watermarkIssueCount, greaterThanOrEqualTo(3));
      final codes = report.failures.map((item) => item.ruleCode).toSet();
      expect(codes, contains(BrandKitCodes.watermarkAnchorUnauthorized));
      expect(codes, contains(BrandKitCodes.watermarkSizeOutOfRange));
      expect(codes, contains(BrandKitCodes.watermarkOpacityExceeded));
      expect(codes, contains(BrandKitCodes.watermarkOutOfSafeArea));

      final opacity = report.failures.firstWhere(
        (item) => item.ruleCode == BrandKitCodes.watermarkOpacityExceeded,
      );
      expect(opacity.suggestion!.payload['to'], profile.watermark.maxOpacity);

      final size = report.failures.firstWhere(
        (item) => item.ruleCode == BrandKitCodes.watermarkSizeOutOfRange,
      );
      expect(
        size.suggestion!.payload['to'],
        profile.watermark.maxWidthFraction,
      );

      final area = report.failures.firstWhere(
        (item) => item.ruleCode == BrandKitCodes.watermarkOutOfSafeArea,
      );
      final clamped = BrandNormalizedRect.fromJson(
        Map<String, Object?>.from(area.suggestion!.payload['to']! as Map),
      );
      expect(profile.watermark.safeInsets.containsRect(clamped), isTrue);
    });

    test('flags intro/outro overflow as fail and below-min as warn', () {
      final overflow = auditor.audit(
        profile: profile,
        usage: BrandUsageSnapshot(
          introDurationMs: profile.bumper.maxIntroDurationMs + 1500,
          outroDurationMs: profile.bumper.maxOutroDurationMs + 800,
        ),
      );
      expect(overflow.verdict, BrandComplianceVerdict.fail);
      expect(overflow.stats.bumperIssueCount, 2);
      expect(
        overflow.failures.map((item) => item.ruleCode),
        containsAll([
          BrandKitCodes.introDurationExceeded,
          BrandKitCodes.outroDurationExceeded,
        ]),
      );
      expect(
        overflow.failures
            .firstWhere(
              (item) => item.ruleCode == BrandKitCodes.introDurationExceeded,
            )
            .suggestion!
            .payload['toMs'],
        profile.bumper.maxIntroDurationMs,
      );

      final short = auditor.audit(
        profile: profile,
        usage: BrandUsageSnapshot(introDurationMs: 200, outroDurationMs: 200),
      );
      expect(short.verdict, BrandComplianceVerdict.warn);
      expect(short.stats.failCount, 0);
      expect(short.stats.warnCount, 2);
      expect(
        short.warnings.map((item) => item.ruleCode),
        containsAll([
          BrandKitCodes.introDurationBelowMin,
          BrandKitCodes.outroDurationBelowMin,
        ]),
      );
    });
  });

  group('canonical JSON roundtrip', () {
    test('profile, usage and report hashes are stable under key reorder', () {
      final profile = BrandKitProfile.editorialWarmLight;
      expectCanonicalRoundtrip(
        profile,
        BrandKitProfile.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );

      final usage = compliantUsage(profile);
      expectCanonicalRoundtrip(
        usage,
        BrandUsageSnapshot.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );

      final report = const BrandComplianceAuditor().audit(
        profile: profile,
        usage: BrandUsageSnapshot(
          usedColors: const ['#FF00FF'],
          contrastPairs: [
            BrandContrastPair(foreground: '#EEEEEE', background: '#FFFFFF'),
          ],
          usedFonts: const ['Impact'],
          watermark: BrandWatermarkUsage(
            opacity: 0.9,
            widthFraction: 0.4,
            rect: BrandNormalizedRect(x: 0.9, y: 0.9, width: 0.4, height: 0.2),
          ),
          introDurationMs: 20000,
        ),
      );
      expect(report.verdict, BrandComplianceVerdict.fail);
      expectCanonicalRoundtrip(
        report,
        BrandComplianceReport.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
      expect(
        BrandComplianceReport.fromJson(report.toJson()).canonicalJson,
        report.canonicalJson,
      );
    });
  });
}
