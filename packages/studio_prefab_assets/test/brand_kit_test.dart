import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart';

void main() {
  test(
    'the starter kit validates, signs, and keeps CC0 authorization fields',
    () {
      final kit = BuiltInBrandKits.starter;
      expect(kit.validate().isOk, isTrue);
      expect(kit.rights.license, prefabLicenseId);
      expect(kit.rights.commercialRights, isTrue);
      expect(kit.rights.thirdPartyCapture, isFalse);
      expect(kit.fontPolicy!.fontFileEmbedded, isFalse);
      final signature = BrandKitSignature.sign(kit);
      expect(signature, hasLength(64));
      expect(BrandKitSignature.sign(kit), signature);
      final copy = BrandKit.fromJson(
        jsonDecode(jsonEncode(kit.toJson())) as Map<String, Object?>,
      );
      expect(copy.toJson(), kit.toJson());
      expect(BrandKitSignature.sign(copy), signature);
      final contrast = kit.palette.contrast(
        BrandSwatch(role: 'ink', hex: '#F4F1EA'),
        kit.palette.primary,
      );
      expect(contrast.passesAa, isTrue);
      expect(contrast.ratio, greaterThanOrEqualTo(4.5));
    },
  );

  test('missing or incomplete font policy is a deterministic BRAND_KIT_FONT_POLICY_MISSING refusal', () {
    BrandKit incomplete({FontPolicy? fontPolicy}) => BrandKit(
      id: 'brand.incomplete',
      name: 'Incomplete',
      palette: BuiltInBrandKits.starter.palette,
      fontPolicy: fontPolicy,
      watermark: BuiltInBrandKits.starter.watermark,
      intro: BuiltInBrandKits.starter.intro,
      outro: BuiltInBrandKits.starter.outro,
      rights: BuiltInBrandKits.starter.rights,
    );

    Matcher refuses() => throwsA(
      isA<StudioException>().having(
        (e) => e.code,
        'code',
        brandKitFontPolicyMissing,
      ),
    );

    final missing = incomplete();
    expect(missing.validate().isOk, isFalse);
    expect(
      missing.validate().fontPolicyIssue!.errorCode,
      brandKitFontPolicyMissing,
    );
    expect(missing.requireValid, refuses());
    expect(() => BrandKitSignature.sign(missing), refuses());
    expect(
      () => const BrandCaptionBurnInGate().requireFontPolicy(missing),
      refuses(),
    );
    expect(
      () => const BrandKitApplier().apply(
        kit: missing,
        template: BuiltInTitleCardTemplates.centerCard,
        project: BrandProjectSnapshot(projectId: 'p1'),
      ),
      refuses(),
    );

    final emptyFamily = incomplete(
      fontPolicy: FontPolicy(familyName: '  ', license: 'SIL OFL 1.1'),
    );
    expect(() => BrandKitSignature.sign(emptyFamily), refuses());

    final emptyLicense = incomplete(
      fontPolicy: FontPolicy(familyName: 'Source Sans 3', license: ''),
    );
    expect(() => emptyLicense.requireValid(), refuses());
    expect(
      () => const BrandCaptionBurnInGate().requireFontPolicy(emptyLicense),
      refuses(),
    );
  });

  test('watermark opacity is validated in [0, 1] and can be clamped', () {
    expect(
      () => LogoWatermark(anchor: WatermarkAnchor.center, opacity: 1.2),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', brandKitInvalid),
      ),
    );
    expect(
      LogoWatermark.clamped(
        anchor: WatermarkAnchor.center,
        opacity: 1.2,
      ).opacity,
      1,
    );
    expect(
      LogoWatermark.clamped(
        anchor: WatermarkAnchor.center,
        opacity: -0.3,
      ).opacity,
      0,
    );
  });

  test('embedded font files and invalid rights are rejected without washing authorization', () {
    expect(
      () => FontPolicy(
        familyName: 'Stolen',
        license: 'none',
        fontFileEmbedded: true,
      ),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', brandKitInvalid),
      ),
    );
    expect(
      () => BrandKitRights(
        license: '',
        commercialRights: true,
        thirdPartyCapture: false,
        origin: 'original',
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          brandKitLicenseInvalid,
        ),
      ),
    );
    final json = Map<String, Object?>.from(BuiltInBrandKits.starter.toJson());
    final rights = Map<String, Object?>.from(json['rights']! as Map);
    expect(rights.containsKey('license'), isTrue);
    expect(rights.containsKey('commercialRights'), isTrue);
    expect(rights.containsKey('thirdPartyCapture'), isTrue);
    rights.remove('thirdPartyCapture');
    json['rights'] = rights;
    expect(
      () => BrandKit.fromJson(json),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          brandKitLicenseInvalid,
        ),
      ),
    );
  });
}
