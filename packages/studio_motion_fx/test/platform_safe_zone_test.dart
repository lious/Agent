import 'dart:convert';

import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

void main() {
  test('four platform specs expose 9:16 safe rects from documented insets', () {
    expect(PlatformSafeZoneSpec.all, hasLength(4));
    expect(PlatformSafeZoneSpec.all.map((s) => s.id), [
      PlatformSafeZoneId.youtubeShorts,
      PlatformSafeZoneId.tiktok,
      PlatformSafeZoneId.instagramReels,
      PlatformSafeZoneId.x,
    ]);
    final expected = {
      PlatformSafeZoneId.youtubeShorts: (0.10, 0.22, 0.04, 0.16),
      PlatformSafeZoneId.tiktok: (0.14, 0.28, 0.04, 0.18),
      PlatformSafeZoneId.instagramReels: (0.12, 0.26, 0.04, 0.16),
      PlatformSafeZoneId.x: (0.10, 0.18, 0.06, 0.06),
    };
    for (final id in PlatformSafeZoneId.values) {
      final spec = PlatformSafeZoneSpec.of(id);
      final insets = expected[id]!;
      expect(spec.targetAspectWidth / spec.targetAspectHeight, 9 / 16);
      expect(spec.insets.top, insets.$1);
      expect(spec.insets.bottom, insets.$2);
      expect(spec.insets.left, insets.$3);
      expect(spec.insets.right, insets.$4);
      final rect = spec.safeRect;
      expect(rect.x, insets.$3);
      expect(rect.y, insets.$1);
      expect(rect.width, closeTo(1 - insets.$3 - insets.$4, 1e-15));
      expect(rect.height, closeTo(1 - insets.$1 - insets.$2, 1e-15));
      expect(rect.right, lessThanOrEqualTo(1));
      expect(rect.bottom, lessThanOrEqualTo(1));
      expect(spec.disclaimer, contains('Not official'));
      expect(spec.disclaimer, contains('No third-party brand'));
      expect(spec.occlusionNotes, isNotEmpty);
    }
  });

  test('WCAG AA 4.5:1 contrast metadata uses standard relative luminance', () {
    final white = Srgb8Color(255, 255, 255);
    final black = Srgb8Color(0, 0, 0);
    final pass = WcagContrast.evaluate(white, black);
    expect(pass.ratio, closeTo(21, 1e-12));
    expect(pass.passesAa, isTrue);
    expect(pass.minimum, 4.5);
    expect(pass.standard, 'WCAG 2.1 AA');
    expect(pass.foregroundLuminance, closeTo(1, 1e-12));
    expect(pass.backgroundLuminance, closeTo(0, 1e-12));

    // #767676 on white is the conventional AA boundary (~4.54:1).
    final boundary = WcagContrast.evaluate(
      Srgb8Color.fromHex('#767676'),
      white,
    );
    expect(boundary.ratio, greaterThanOrEqualTo(4.5));
    expect(boundary.passesAa, isTrue);
    final fail = WcagContrast.evaluate(Srgb8Color.fromHex('#888888'), white);
    expect(fail.ratio, lessThan(4.5));
    expect(fail.passesAa, isFalse);

    final overlay = PlatformSafeZoneSpec.tiktok.checkOverlayContrast(
      Srgb8Color.fromHex('#FFFFFF'),
      Srgb8Color.fromHex('#000000'),
    );
    expect(overlay.passesAa, isTrue);
    expect(overlay.ratio, closeTo(21, 1e-12));
    final copy = ContrastCheckMetadata.fromJson(
      jsonDecode(jsonEncode(overlay.toJson())) as Map<String, dynamic>,
    );
    expect(copy.toJson(), overlay.toJson());
  });

  test(
    'safe-zone and color contracts roundtrip and reject invalid geometry',
    () {
      for (final spec in PlatformSafeZoneSpec.all) {
        final copy = PlatformSafeZoneSpec.fromJson(
          jsonDecode(jsonEncode(spec.toJson())) as Map<String, dynamic>,
        );
        expect(copy.id, spec.id);
        expect(copy.toJson(), spec.toJson());
      }
      expect(() => Srgb8Color(256, 0, 0), throwsArgumentError);
      expect(() => Srgb8Color.fromHex('zzz'), throwsFormatException);
      expect(
        () => SafeZoneInsets(top: 0.6, bottom: 0.6, left: 0, right: 0),
        throwsArgumentError,
      );
      expect(() => NormalizedRect(-0.1, 0, 1, 1), throwsArgumentError);
      expect(() => NormalizedRect(0.8, 0, 0.3, 1), throwsArgumentError);
    },
  );
}
