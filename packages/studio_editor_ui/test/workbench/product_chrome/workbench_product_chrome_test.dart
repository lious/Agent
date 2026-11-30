import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_editor_ui/workbench_product_chrome.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';

/// Increment 4.30 official workbench product-chrome DEV interface.
/// This is not a FoundationApp four-zone rewrite and not a claim that
/// the Linux command workbench is finished product UI.

Matcher code(String value) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', value));

void main() {
  test(
    'official chrome admits §1 zone order, 8H shot-list fields, and 8J entries',
    () {
      final chrome = WorkbenchProductChrome(
        regions: officialProductChromeRegions(),
        shots: officialShotListFixture(confirmed: true),
      );
      expect(officialZoneOrder, [
        'sessionSidebar',
        'briefScript',
        'storyboardCandidates',
        'timelineCanvas',
        'exportArchive',
      ]);
      expect(
        chrome.regions.map((r) => r.id),
        containsAll(requiredRegionsByZone.values.expand((e) => e)),
      );
      expect(chrome.verticalEntries, officialVerticalWorkbenchEntries);
      expect(
        chrome.shots.single.fields.keys,
        containsAll(officialShotListFields),
      );
      chrome.requestPaidStart();
      expect(chrome.foundationAppRewritten, isFalse);
      expect(chrome.finishedProductUiClaimed, isFalse);
      expect(chrome.playRecipeInvented, isFalse);
      expect(chrome.schemaV10Merged, isFalse);
      expect(chrome.i055MarkedComplete, isFalse);
      expect(chrome.i061MarkedComplete, isFalse);
      expect(chrome.v026GltfPreviewClaimed, isFalse);
      expect(chrome.nerfOr3dgsOpened, isFalse);
      expect(chrome.realDeviceScreenReaderClaimed, isFalse);
      expect(chrome.paidApiCalled, isFalse);
      expect(chrome.userVersion, 9);
    },
  );

  test('a missing required region is ZONE_REGION_MISSING', () {
    final regions = officialProductChromeRegions()
        .where((r) => r.id != 'inspector')
        .toList();
    expect(
      () => WorkbenchProductChrome(regions: regions),
      code(zoneRegionMissing),
    );
  });

  test('the command workbench may only sit in the timeline or export zone', () {
    final regions = officialProductChromeRegions()
        .map(
          (r) => r.id == 'commandWorkbench'
              ? WorkbenchRegion(
                  id: r.id,
                  zone: 'briefScript',
                  commandWorkbench: true,
                )
              : r,
        )
        .toList();
    expect(
      () => WorkbenchProductChrome(regions: regions),
      code(commandWorkbenchZoneForbidden),
    );
  });

  test('an unknown zone is refused; a missing shot-list field is SHOT_LIST_FIELD_MISSING', () {
    expect(
      () => WorkbenchProductChrome(
        regions: [
          ...officialProductChromeRegions(),
          const WorkbenchRegion(id: 'extra', zone: 'unknown-zone'),
        ],
      ),
      code('INVALID_ID'),
    );
    expect(
      () => WorkbenchProductChrome(
        regions: officialProductChromeRegions(),
        shots: const [
          ShotListEntry(
            id: 'shot-1',
            fields: {
              'purpose': 'hero',
              'character': 'lead',
              'action': 'turn',
              'mediaRoute': 'i2v',
              'timeBudget': '4s',
              'sound': 'vo',
            },
          ),
        ],
      ),
      code(shotListFieldMissing),
    );
  });

  test('an agent suggestion cannot auto-apply; unconfirmed shots cannot start a paid phase', () {
    expect(
      () => WorkbenchProductChrome(
        regions: officialProductChromeRegions(autoApplyAgent: true),
      ),
      code(agentImplicitAuthority),
    );
    final chrome = WorkbenchProductChrome(
      regions: officialProductChromeRegions(),
      shots: officialShotListFixture(confirmed: false),
    );
    expect(chrome.requestPaidStart, code(unconfirmedPaidStart));
  });

  test('declared chrome passes the 12D workbench visual auditor at 200%', () {
    final chrome = WorkbenchProductChrome(
      regions: officialProductChromeRegions(),
      shots: officialShotListFixture(confirmed: true),
    );
    chrome.auditVisualLanguage(typeScale: maxTypeScale);
  });
}
