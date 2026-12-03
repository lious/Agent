import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart';

void main() {
  const applier = BrandKitApplier();
  final kit = BuiltInBrandKits.starter;

  test('MOGRT-style title card JSON honestly declares no Adobe binary compatibility', () {
    expect(BuiltInTitleCardTemplates.all, hasLength(3));
    for (final template in BuiltInTitleCardTemplates.all) {
      expect(template.schema, titleCardSchema);
      expect(template.adobeMogrtBinaryCompatible, isFalse);
      expect(template.rights.license, prefabLicenseId);
      expect(template.rights.thirdPartyCapture, isFalse);
      final encoded =
          jsonDecode(jsonEncode(template.toJson())) as Map<String, Object?>;
      expect(encoded['adobeMogrtBinaryCompatible'], isFalse);
      final copy = TitleCardTemplate.fromJson(encoded);
      expect(copy.toJson(), template.toJson());
      expect(copy.parameter('title').type, TitleCardParameterType.text);
      expect(copy.parameter('font').type, TitleCardParameterType.fontPolicy);
      expect(copy.parameter('fill').type, TitleCardParameterType.colorSlot);
    }
    final forged = Map<String, Object?>.from(
      BuiltInTitleCardTemplates.centerCard.toJson(),
    );
    forged['adobeMogrtBinaryCompatible'] = true;
    expect(
      () => TitleCardTemplate.fromJson(forged),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          titleCardTemplateInvalid,
        ),
      ),
    );
  });

  test('one-click apply writes brand + title card and returns a structured project diff', () {
    final before = BrandProjectSnapshot(
      projectId: 'film.demo',
      licenseFields: const {
        'license': 'CC0-1.0',
        'commercialRights': true,
        'thirdPartyCapture': false,
      },
      extra: const {'director': 'Ada'},
    );
    final result = applier.apply(
      kit: kit,
      template: BuiltInTitleCardTemplates.lowerThird,
      project: before,
      parameterValues: const {'title': 'Ada Chen', 'subtitle': 'Host'},
    );
    expect(result.after.projectId, 'film.demo');
    expect(result.after.licenseFields, before.licenseFields);
    expect(result.diff.licenseFieldsPreserved, isTrue);
    expect(result.diff.preservedLicensePaths, [
      'licenseFields.license',
      'licenseFields.commercialRights',
      'licenseFields.thirdPartyCapture',
    ]);
    expect(result.after.brand['kitId'], kit.id);
    expect(result.after.extra['director'], 'Ada');
    final card = result.after.titleCards.single;
    expect(card['templateId'], 'title.lower-third');
    expect(card['adobeMogrtBinaryCompatible'], isFalse);
    final bindings = card['bindings']! as Map;
    expect(bindings['title'], 'Ada Chen');
    expect(bindings['subtitle'], 'Host');
    expect((bindings['fill'] as Map)['role'], 'accent');
    expect((bindings['font'] as Map)['familyName'], kit.fontPolicy!.familyName);
    expect(result.diff.changes, isNotEmpty);
    expect(
      result.diff.changes.map((c) => c.path),
      isNot(contains('licenseFields.license')),
    );
    expect(
      result.diff.changes.map((c) => c.path),
      isNot(anyElement(startsWith('licenseFields.'))),
    );
    final encoded =
        jsonDecode(jsonEncode(result.after.toJson())) as Map<String, Object?>;
    expect(
      BrandProjectSnapshot.fromJson(encoded).toJson(),
      result.after.toJson(),
    );
  });

  test(
    'authorization fields are not washed even when the kit rights differ',
    () {
      final before = BrandProjectSnapshot(
        projectId: 'film.rights',
        licenseFields: const {
          'license': 'ALL-RIGHTS-RESERVED-PROJECT',
          'commercialRights': false,
          'thirdPartyCapture': false,
          'origin': 'user-project',
        },
      );
      final result = applier.apply(
        kit: kit,
        template: BuiltInTitleCardTemplates.endSlate,
        project: before,
      );
      expect(
        result.after.licenseFields['license'],
        'ALL-RIGHTS-RESERVED-PROJECT',
      );
      expect(result.after.licenseFields['commercialRights'], isFalse);
      expect(result.after.licenseFields['thirdPartyCapture'], isFalse);
      expect(result.after.licenseFields['origin'], 'user-project');
      expect(result.diff.licenseFieldsPreserved, isTrue);
      expect(
        (result.after.brand['kitRights'] as Map)['license'],
        prefabLicenseId,
      );
      expect(
        (result.after.brand['kitRights'] as Map)['commercialRights'],
        isTrue,
      );
    },
  );

  test('rollback of the structured diff restores the prior snapshot with no side effects', () {
    final before = BrandProjectSnapshot(
      projectId: 'film.rollback',
      licenseFields: const {'license': 'CC0-1.0', 'thirdPartyCapture': false},
      brand: const {'kitId': 'old.kit'},
      titleCards: const [
        {
          'templateId': 'title.center-card',
          'bindings': {'title': 'Old'},
        },
      ],
      extra: const {'keep': 1},
    );
    final result = applier.apply(
      kit: kit,
      template: BuiltInTitleCardTemplates.centerCard,
      project: before,
      parameterValues: const {'title': 'New Title'},
    );
    expect(result.after.brand['kitId'], kit.id);
    expect(
      result.after.titleCards.single['bindings'],
      containsPair('title', 'New Title'),
    );
    final restored = applier.rollback(result.after, result.diff);
    expect(restored.toJson(), before.toJson());
    expect(result.after.toJson(), isNot(before.toJson()));
  });

  test('apply still refuses a missing font policy and never mutates the input snapshot', () {
    final before = BrandProjectSnapshot(
      projectId: 'film.frozen',
      licenseFields: const {'license': 'CC0-1.0'},
    );
    final frozen = jsonEncode(before.toJson());
    final missing = BrandKit(
      id: 'brand.missing',
      name: 'Missing',
      palette: kit.palette,
      watermark: kit.watermark,
      intro: kit.intro,
      outro: kit.outro,
      rights: kit.rights,
    );
    expect(
      () => applier.apply(
        kit: missing,
        template: BuiltInTitleCardTemplates.centerCard,
        project: before,
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          brandKitFontPolicyMissing,
        ),
      ),
    );
    expect(jsonEncode(before.toJson()), frozen);
  });
}
