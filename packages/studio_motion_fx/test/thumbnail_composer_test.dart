import 'dart:convert';

import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

void expectCode(ThumbnailComposerErrorCode code, void Function() body) {
  expect(
    body,
    throwsA(
      isA<ThumbnailComposerException>().having(
        (error) => error.code,
        'code',
        code,
      ),
    ),
  );
}

bool isNegativeZero(double value) => value == 0.0 && value.isNegative;

void expectNear(double actual, double expected, {double eps = 1e-9}) {
  expect(
    (actual - expected).abs(),
    lessThan(eps),
    reason: 'expected $expected, got $actual',
  );
}

void expectInsideSafe(ThumbnailCompositionPlan plan) {
  for (final element in plan.elements) {
    expect(
      element.normRect.isInside(plan.safeArea),
      isTrue,
      reason: '${element.role.name} escapes the safe area',
    );
  }
}

void expectPixelCorrespondence(ThumbnailCompositionPlan plan) {
  for (final element in plan.elements) {
    final expected = element.normRect.toPixelRect(
      plan.canvasWidthPx,
      plan.canvasHeightPx,
    );
    expect(element.pixelRect, expected);
    expectNear(element.pixelRect.left / plan.canvasWidthPx, element.normRect.left);
    expectNear(element.pixelRect.top / plan.canvasHeightPx, element.normRect.top);
    expectNear(
      element.pixelRect.width / plan.canvasWidthPx,
      element.normRect.width,
    );
    expectNear(
      element.pixelRect.height / plan.canvasHeightPx,
      element.normRect.height,
    );
  }
}

void expectCanonicalRoundTrip(ThumbnailCompositionPlan plan) {
  final encoded = plan.toCanonicalJson();
  final restored = ThumbnailCompositionPlan.fromJson(jsonDecode(encoded));
  expect(restored.toCanonicalJson(), encoded);
  expect(restored, plan);
}

ThumbnailLayoutRequest requestOf({
  required PlatformThumbnailPreset preset,
  required ThumbnailNormRect subject,
  String? subjectLabel,
  String headline = 'Tonight Only',
  String? subtitle = 'World Premiere',
  String? badgeText = 'NEW',
  ThumbnailRgbColor foreground = ThumbnailRgbColor.white,
  ThumbnailRgbColor background = ThumbnailRgbColor.black,
}) {
  return ThumbnailLayoutRequest(
    preset: preset,
    subject: ThumbnailFocalSubject(bounds: subject, label: subjectLabel),
    headline: headline,
    subtitle: subtitle,
    badgeText: badgeText,
    foregroundColor: foreground,
    backgroundColor: background,
  );
}

ThumbnailCompositionPlan composeOf({
  required PlatformThumbnailPreset preset,
  required ThumbnailNormRect subject,
  String? subjectLabel,
  String headline = 'Tonight Only',
  String? subtitle = 'World Premiere',
  String? badgeText = 'NEW',
  ThumbnailRgbColor foreground = ThumbnailRgbColor.white,
  ThumbnailRgbColor background = ThumbnailRgbColor.black,
}) {
  return const ThumbnailLayoutEngine().compose(
    requestOf(
      preset: preset,
      subject: subject,
      subjectLabel: subjectLabel,
      headline: headline,
      subtitle: subtitle,
      badgeText: badgeText,
      foreground: foreground,
      background: background,
    ),
  );
}

void main() {
  group('PlatformThumbnailPreset built-ins', () {
    test('four unique cover sizes, bilingual names, safe areas, and zones', () {
      final presets = PlatformThumbnailPreset.builtInPresets;
      expect(presets, hasLength(4));
      expect(
        presets.map((preset) => preset.id).toSet(),
        {'youtube_16x9', 'shorts_tiktok_9x16', 'instagram_feed_4x5', 'x_card_16x9'},
      );

      expect(PlatformThumbnailPreset.youtube16x9.widthPx, 1280);
      expect(PlatformThumbnailPreset.youtube16x9.heightPx, 720);
      expect(PlatformThumbnailPreset.youtube16x9.nameEn, 'YouTube 16:9');
      expect(PlatformThumbnailPreset.youtube16x9.nameZh, 'YouTube 16:9 横版封面');
      expect(
        PlatformThumbnailPreset.youtube16x9.safeArea,
        ThumbnailNormRect(left: 0.05, top: 0.05, width: 0.90, height: 0.90),
      );
      expect(PlatformThumbnailPreset.youtube16x9.exclusionZones, hasLength(1));
      final duration = PlatformThumbnailPreset.youtube16x9.exclusionZones.single;
      expect(duration.id, 'youtube_duration_badge');
      expect(duration.labelZh, contains('时长角标'));
      expect(duration.labelEn.toLowerCase(), contains('duration'));
      expect(
        duration.bounds,
        ThumbnailNormRect(left: 0.80, top: 0.82, width: 0.19, height: 0.16),
      );

      expect(PlatformThumbnailPreset.shortsTiktok9x16.widthPx, 1080);
      expect(PlatformThumbnailPreset.shortsTiktok9x16.heightPx, 1920);
      expect(
        PlatformThumbnailPreset.shortsTiktok9x16.exclusionZones.map((z) => z.id),
        ['top_status_nav', 'right_engagement_rail', 'bottom_caption_audio'],
      );

      expect(PlatformThumbnailPreset.instagramFeed4x5.widthPx, 1080);
      expect(PlatformThumbnailPreset.instagramFeed4x5.heightPx, 1350);
      expect(
        PlatformThumbnailPreset.instagramFeed4x5.exclusionZones.map((z) => z.id),
        ['top_grid_crop', 'bottom_grid_crop', 'corner_badge'],
      );
      expect(
        PlatformThumbnailPreset.instagramFeed4x5.exclusionZones[0].bounds.height,
        0.08,
      );
      expect(
        PlatformThumbnailPreset.instagramFeed4x5.exclusionZones[1].bounds.top,
        0.92,
      );

      expect(PlatformThumbnailPreset.xCard16x9.widthPx, 1200);
      expect(PlatformThumbnailPreset.xCard16x9.heightPx, 675);
      expect(
        PlatformThumbnailPreset.xCard16x9.exclusionZones.map((z) => z.id),
        ['bottom_left_attribution', 'bottom_right_media_badge'],
      );

      expect(
        PlatformThumbnailPreset.byId('youtube_16x9'),
        PlatformThumbnailPreset.youtube16x9,
      );
      expect(
        PlatformThumbnailPreset.forKind(PlatformThumbnailPresetKind.xCard16x9),
        PlatformThumbnailPreset.xCard16x9,
      );
      expectCode(
        ThumbnailComposerErrorCode.unknownPreset,
        () => PlatformThumbnailPreset.byId('not_a_preset'),
      );
    });

    test('built-in presets survive canonical JSON round-trip', () {
      for (final preset in PlatformThumbnailPreset.builtInPresets) {
        final encoded = preset.toCanonicalJson();
        final restored = PlatformThumbnailPreset.fromJson(jsonDecode(encoded));
        expect(restored.toCanonicalJson(), encoded);
        expect(restored, preset);
        expect(restored, PlatformThumbnailPreset.byId(preset.id));
        expect(restored, PlatformThumbnailPreset.forKind(preset.kind));
      }
    });
  });

  group('Geometry, color, and WCAG arithmetic', () {
    test('normalized rects fold -0.0, reject NaN, and convert to pixels', () {
      final folded = ThumbnailNormRect(
        left: -0.0,
        top: -0.0,
        width: 0.5,
        height: 0.25,
      );
      expect(folded.left, 0.0);
      expect(isNegativeZero(folded.left), isFalse);
      expect(isNegativeZero(folded.top), isFalse);
      expect(folded.right, 0.5);
      expect(folded.bottom, 0.25);
      expect(folded.area, 0.125);
      expect(folded.centerX, 0.25);
      expect(folded.centerY, 0.125);

      final other = ThumbnailNormRect(
        left: 0.4,
        top: 0.1,
        width: 0.3,
        height: 0.3,
      );
      expect(folded.intersects(other), isTrue);
      expectNear(folded.intersectionArea(other), 0.1 * 0.15);
      expect(folded.isInside(ThumbnailNormRect.unit), isTrue);
      expect(other.isInside(folded), isFalse);

      final pixels = folded.toPixelRect(1280, 720);
      expect(pixels.left, 0.0);
      expect(pixels.top, 0.0);
      expect(pixels.width, 640.0);
      expect(pixels.height, 180.0);
      expect(pixels.toNormRect(1280, 720), folded);

      expectCode(
        ThumbnailComposerErrorCode.invalidField,
        () => ThumbnailNormRect(left: double.nan, top: 0, width: 0.2, height: 0.2),
      );
      expectCode(
        ThumbnailComposerErrorCode.invalidField,
        () => ThumbnailNormRect(
          left: 0,
          top: 0,
          width: double.infinity,
          height: 0.2,
        ),
      );
      expectCode(
        ThumbnailComposerErrorCode.invalidField,
        () => ThumbnailNormRect(left: 0.6, top: 0, width: 0.5, height: 0.2),
      );
    });

    test('sRGB hex, luminance, and black/white contrast are 21:1', () {
      expect(ThumbnailRgbColor.black.toHex(), '#000000');
      expect(ThumbnailRgbColor.white.toHex(), '#FFFFFF');
      expect(ThumbnailRgbColor.fromHex('#abc123').toHex(), '#ABC123');
      expect(ThumbnailRgbColor.fromHex('0x00ff00'), ThumbnailRgbColor(r: 0, g: 255, b: 0));
      expect(ThumbnailRgbColor.black.relativeLuminance, 0.0);
      expect(ThumbnailRgbColor.white.relativeLuminance, 1.0);
      expect(ThumbnailRgbColor.black.contrastRatio(ThumbnailRgbColor.white), 21.0);
      expect(ThumbnailRgbColor.white.contrastRatio(ThumbnailRgbColor.black), 21.0);
      expect(ThumbnailRgbColor.black.contrastRatio(ThumbnailRgbColor.black), 1.0);

      final encoded = ThumbnailRgbColor.white.toCanonicalJson();
      expect(
        ThumbnailRgbColor.fromJson(jsonDecode(encoded)).toCanonicalJson(),
        encoded,
      );
      expectCode(
        ThumbnailComposerErrorCode.invalidField,
        () => ThumbnailRgbColor(r: -1, g: 0, b: 0),
      );
      expectCode(
        ThumbnailComposerErrorCode.invalidField,
        () => ThumbnailRgbColor.fromHex('zzz'),
      );
    });
  });

  group('Rule-of-thirds avoidance', () {
    test('YouTube 16:9: subject on the right puts the title in the left third', () {
      final plan = composeOf(
        preset: PlatformThumbnailPreset.youtube16x9,
        subject: ThumbnailNormRect(left: 0.58, top: 0.16, width: 0.37, height: 0.68),
        subjectLabel: 'hero',
      );
      expect(plan.presetId, 'youtube_16x9');
      expect(plan.canvasWidthPx, 1280);
      expect(plan.canvasHeightPx, 720);
      expect(plan.headline.ruleOfThirdsSlot, 'left_third');
      expect(plan.headline.normRect.centerX, lessThan(0.5));
      expect(
        plan.headline.normRect.intersects(
          ThumbnailNormRect(left: 0.58, top: 0.16, width: 0.37, height: 0.68),
        ),
        isFalse,
      );
      expect(plan.badge, isNotNull);
      final duration = PlatformThumbnailPreset.youtube16x9.exclusionZones.single;
      expect(plan.badge!.normRect.intersects(duration.bounds), isFalse);
      expect(plan.collision.isCollisionFree, isTrue);
      expect(plan.collision.hasSubjectCollision, isFalse);
      expect(plan.collision.hasExclusionZoneCollision, isFalse);
      expect(plan.collision.hasElementOverlap, isFalse);
      expectInsideSafe(plan);
      expectPixelCorrespondence(plan);
    });

    test('YouTube 16:9: subject on the left flips the title to the right third', () {
      final plan = composeOf(
        preset: PlatformThumbnailPreset.youtube16x9,
        subject: ThumbnailNormRect(left: 0.05, top: 0.16, width: 0.37, height: 0.68),
      );
      expect(plan.headline.ruleOfThirdsSlot, 'right_third');
      expect(plan.headline.normRect.centerX, greaterThan(0.5));
      expect(
        plan.headline.normRect.intersects(
          ThumbnailNormRect(left: 0.05, top: 0.16, width: 0.37, height: 0.68),
        ),
        isFalse,
      );
      expect(plan.collision.isCollisionFree, isTrue);
      expectInsideSafe(plan);
    });

    test('Shorts / TikTok 9:16 avoids the right rail, bottom caption, and subject', () {
      final preset = PlatformThumbnailPreset.shortsTiktok9x16;
      final subject = ThumbnailNormRect(
        left: 0.20,
        top: 0.40,
        width: 0.48,
        height: 0.32,
      );
      final plan = composeOf(preset: preset, subject: subject, subjectLabel: 'face');
      expectInsideSafe(plan);
      expect(plan.collision.isCollisionFree, isTrue);
      for (final element in plan.elements) {
        expect(element.normRect.intersects(subject), isFalse);
        for (final zone in preset.exclusionZones) {
          expect(
            element.normRect.intersects(zone.bounds),
            isFalse,
            reason: '${element.role.name} overlaps ${zone.id}',
          );
        }
      }
      expectPixelCorrespondence(plan);
    });

    test('Instagram 4:5 and X Card 16:9 map pixels exactly and stay in the safe area', () {
      for (final preset in [
        PlatformThumbnailPreset.instagramFeed4x5,
        PlatformThumbnailPreset.xCard16x9,
      ]) {
        final plan = composeOf(
          preset: preset,
          subject: ThumbnailNormRect(
            left: 0.30,
            top: 0.28,
            width: 0.40,
            height: 0.44,
          ),
        );
        expect(plan.canvasWidthPx, preset.widthPx);
        expect(plan.canvasHeightPx, preset.heightPx);
        expect(plan.safeArea, preset.safeArea);
        expectInsideSafe(plan);
        expectPixelCorrespondence(plan);
        expect(plan.collision.isCollisionFree, isTrue);
      }
    });

    test('an oversized subject reports an honest subject collision', () {
      final plan = composeOf(
        preset: PlatformThumbnailPreset.youtube16x9,
        subject: ThumbnailNormRect(
          left: 0.02,
          top: 0.02,
          width: 0.96,
          height: 0.96,
        ),
        subjectLabel: 'full_frame',
        badgeText: 'LIVE',
      );
      expect(plan.collision.isCollisionFree, isFalse);
      expect(plan.collision.hasSubjectCollision, isTrue);
      expect(plan.collision.details, isNotEmpty);
      final subjectHits = plan.collision.details.where(
        (detail) =>
            detail.kind == ThumbnailCollisionKind.subject &&
            detail.bId == 'full_frame',
      );
      expect(subjectHits, isNotEmpty);
      for (final detail in subjectHits) {
        expect(detail.overlapArea, greaterThan(0.0));
      }
      expectInsideSafe(plan);
    });
  });

  group('WCAG contrast and readability diagnosis', () {
    test('black on white reaches AAA and needs no stroke or backdrop', () {
      final plan = composeOf(
        preset: PlatformThumbnailPreset.youtube16x9,
        subject: ThumbnailNormRect(left: 0.58, top: 0.16, width: 0.37, height: 0.68),
        foreground: ThumbnailRgbColor.black,
        background: ThumbnailRgbColor.white,
      );
      final report = plan.readability;
      expect(report.contrastRatio, 21.0);
      expect(report.wcagLevel, ThumbnailWcagLevel.aaa);
      expect(report.passesAaa, isTrue);
      expect(report.passesAaNormal, isTrue);
      expect(report.passesAaLarge, isTrue);
      expect(report.diagnosisCode, 'wcag_aaa');
      expect(report.diagnosisEn, contains('AAA'));
      expect(report.diagnosisZh, contains('AAA'));
      expect(report.recommendation.recommendedScrimNeeded, isFalse);
      expect(report.recommendation.strokeWidthPx, 0.0);
      expect(report.recommendation.backdropOpacity, 0.0);
    });

    test('light gray on white fails and recommends a high-contrast scrim', () {
      final foreground = ThumbnailRgbColor(r: 204, g: 204, b: 204);
      final background = ThumbnailRgbColor.white;
      final ratio = foreground.contrastRatio(background);
      expect(ratio, lessThan(3.0));

      final plan = composeOf(
        preset: PlatformThumbnailPreset.youtube16x9,
        subject: ThumbnailNormRect(left: 0.58, top: 0.16, width: 0.37, height: 0.68),
        foreground: foreground,
        background: background,
      );
      final report = plan.readability;
      expect(report.contrastRatio, ratio);
      expect(report.wcagLevel, ThumbnailWcagLevel.fail);
      expect(report.passesAaa, isFalse);
      expect(report.passesAaNormal, isFalse);
      expect(report.passesAaLarge, isFalse);
      expect(report.diagnosisCode, 'wcag_fail');
      expect(report.diagnosisEn, contains('fails'));
      expect(report.diagnosisZh, contains('未达到'));
      expect(report.recommendation.recommendedScrimNeeded, isTrue);
      expect(report.recommendation.strokeWidthPx, greaterThan(0.0));
      expect(report.recommendation.backdropOpacity, greaterThan(0.0));

      final plate = _blend(
        background,
        report.recommendation.backdropColor,
        report.recommendation.backdropOpacity,
      );
      expect(
        foreground.contrastRatio(plate),
        greaterThanOrEqualTo(ThumbnailReadabilityReport.aaNormalMin),
      );
    });

    test('mid contrast distinguishes aaLarge from aaNormal', () {
      // #777777 on white is a well-known mid/low gray (~4.48:1, just under AA).
      final largeOnly = ThumbnailRgbColor(r: 119, g: 119, b: 119);
      final largeRatio = largeOnly.contrastRatio(ThumbnailRgbColor.white);
      expect(largeRatio, greaterThanOrEqualTo(3.0));
      expect(largeRatio, lessThan(4.5));
      final largeReport = ThumbnailReadabilityReport.evaluate(
        foreground: largeOnly,
        background: ThumbnailRgbColor.white,
      );
      expect(largeReport.wcagLevel, ThumbnailWcagLevel.aaLarge);
      expect(largeReport.passesAaLarge, isTrue);
      expect(largeReport.passesAaNormal, isFalse);
      expect(largeReport.passesAaa, isFalse);
      expect(largeReport.diagnosisCode, 'wcag_aa_large');
      expect(largeReport.diagnosisEn, contains('large text'));
      expect(largeReport.diagnosisZh, contains('大号文本'));
      expect(largeReport.recommendation.recommendedScrimNeeded, isTrue);

      // #666666 on white is comfortably above 4.5:1 and below 7:1.
      final aaNormal = ThumbnailRgbColor(r: 102, g: 102, b: 102);
      final aaRatio = aaNormal.contrastRatio(ThumbnailRgbColor.white);
      expect(aaRatio, greaterThanOrEqualTo(4.5));
      expect(aaRatio, lessThan(7.0));
      final aaReport = ThumbnailReadabilityReport.evaluate(
        foreground: aaNormal,
        background: ThumbnailRgbColor.white,
      );
      expect(aaReport.wcagLevel, ThumbnailWcagLevel.aaNormal);
      expect(aaReport.passesAaNormal, isTrue);
      expect(aaReport.passesAaa, isFalse);
      expect(aaReport.diagnosisCode, 'wcag_aa_normal');
      expect(aaReport.recommendation.recommendedScrimNeeded, isFalse);
    });
  });

  group('Determinism and canonical JSON', () {
    test('the same request composes to a byte-identical canonical payload', () {
      final request = requestOf(
        preset: PlatformThumbnailPreset.youtube16x9,
        subject: ThumbnailNormRect(left: 0.58, top: 0.16, width: 0.37, height: 0.68),
        headline: 'Opening Night',
        subtitle: 'A new season',
        badgeText: '4K',
      );
      const engine = ThumbnailLayoutEngine();
      final first = engine.compose(request);
      final second = engine.compose(request);
      expect(first.toCanonicalJson(), second.toCanonicalJson());
      expect(first, second);
      expectCanonicalRoundTrip(first);
    });

    test('fromJson(jsonDecode(toCanonicalJson())) re-encodes identically', () {
      for (final preset in PlatformThumbnailPreset.builtInPresets) {
        final plan = composeOf(
          preset: preset,
          subject: ThumbnailNormRect(
            left: 0.22,
            top: 0.24,
            width: 0.36,
            height: 0.40,
          ),
          headline: 'Field Test',
          subtitle: 'Canonical JSON',
          badgeText: 'OK',
        );
        expectCanonicalRoundTrip(plan);
        final encoded = plan.toCanonicalJson();
        // Keys in every object are lexicographically sorted.
        final tree = jsonDecode(encoded);
        _assertKeysSorted(tree);
      }
    });

    test('layout request validation rejects empty copy and missing subjects', () {
      expectCode(
        ThumbnailComposerErrorCode.invalidLayout,
        () => ThumbnailLayoutRequest(
          preset: PlatformThumbnailPreset.youtube16x9,
          headline: '   ',
          foregroundColor: ThumbnailRgbColor.white,
          backgroundColor: ThumbnailRgbColor.black,
          subject: ThumbnailFocalSubject(
            bounds: ThumbnailNormRect(left: 0.2, top: 0.2, width: 0.3, height: 0.3),
          ),
        ),
      );
      expectCode(
        ThumbnailComposerErrorCode.invalidLayout,
        () => ThumbnailLayoutRequest(
          preset: PlatformThumbnailPreset.youtube16x9,
          headline: 'Title',
          foregroundColor: ThumbnailRgbColor.white,
          backgroundColor: ThumbnailRgbColor.black,
        ),
      );
      expectCode(
        ThumbnailComposerErrorCode.invalidField,
        () => ThumbnailFocalSubject(
          bounds: ThumbnailNormRect(left: 0.2, top: 0.2, width: 0.0, height: 0.3),
        ),
      );
    });
  });
}

ThumbnailRgbColor _blend(
  ThumbnailRgbColor background,
  ThumbnailRgbColor backdrop,
  double opacity,
) {
  int mix(int under, int over) {
    final value = ((1.0 - opacity) * under + opacity * over).round();
    if (value < 0) {
      return 0;
    }
    if (value > 255) {
      return 255;
    }
    return value;
  }

  return ThumbnailRgbColor(
    r: mix(background.r, backdrop.r),
    g: mix(background.g, backdrop.g),
    b: mix(background.b, backdrop.b),
  );
}

void _assertKeysSorted(Object? value) {
  if (value is Map) {
    final keys = value.keys.map((key) => '$key').toList();
    final sorted = [...keys]..sort();
    expect(keys, sorted);
    for (final item in value.values) {
      _assertKeysSorted(item);
    }
  } else if (value is List) {
    for (final item in value) {
      _assertKeysSorted(item);
    }
  }
}
