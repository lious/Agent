import 'dart:io';
import 'dart:ui' show Tristate;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/creation_hub.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

void main() {
  CreationDraftsController seedDrafts() => CreationDraftsController(
    seed: [
      CreationDraft(
        id: 'm41-draft-1',
        title: '剪映风格开箱片',
        kind: CreationDraftKind.marketing,
        updatedAt: DateTime(2026, 12, 31, 10, 0),
      ),
      CreationDraft(
        id: 'm41-draft-2',
        title: '旅行短片草稿',
        kind: CreationDraftKind.video,
        updatedAt: DateTime(2026, 12, 31, 11, 30),
      ),
    ],
  );

  Widget wrapHub({
    required CreationDraftsController drafts,
    required StudioPlatformUxProfile profile,
    ValueChanged<CreationDraft>? onOpenDraft,
  }) {
    return MaterialApp(
      theme: EditingBayTokens.themeData(),
      home: Scaffold(
        body: CreationHubScreen(
          drafts: drafts,
          profile: profile,
          onOpenDraft: onOpenDraft ?? (_) {},
          onHubAction: (_) {},
          onOpenSettings: () {},
          onOpenHandoff: () {},
        ),
      ),
    );
  }

  bool hasLiveRegion(WidgetTester tester, Finder finder) {
    final data = tester.getSemantics(finder).getSemanticsData();
    return data.flagsCollection.isLiveRegion;
  }

  bool hasButtonFlag(WidgetTester tester, Finder finder) {
    final data = tester.getSemantics(finder).getSemanticsData();
    return data.flagsCollection.isButton;
  }

  bool hasSelectedFlag(WidgetTester tester, Finder finder) {
    final data = tester.getSemantics(finder).getSemanticsData();
    return data.flagsCollection.isSelected == Tristate.isTrue;
  }

  bool hasEnabledFlag(WidgetTester tester, Finder finder) {
    final data = tester.getSemantics(finder).getSemanticsData();
    return data.flagsCollection.isEnabled == Tristate.isTrue;
  }

  group('Slice M41: CreationHubScreen CapCut dark home & a11y polish', () {
    testWidgets(
      'T1: static public Keys, legacy Keys, antiAlias Material shell & 4 liveRegions',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        expect(
          CreationHubScreen.screenKey,
          const Key('creation-hub-screen'),
        );
        expect(
          CreationHubScreen.honestyBadgeKey,
          const Key('creation-hub-honesty-badge'),
        );
        expect(
          CreationHubScreen.webBannerKey,
          const Key('creation-hub-web-banner'),
        );
        expect(
          CreationHubScreen.draftsEmptyKey,
          const Key('creation-hub-drafts-empty'),
        );
        expect(
          CreationHubScreen.draftsSearchEmptyKey,
          const Key('creation-hub-drafts-search-empty'),
        );
        expect(
          CreationHubScreen.draftCardKey('m41-draft-1'),
          const Key('creation-hub-draft-m41-draft-1'),
        );
        expect(
          CreationHubScreen.draftMenuKey('m41-draft-1'),
          const Key('creation-hub-draft-menu-m41-draft-1'),
        );
        expect(
          CreationHubScreen.inlineDraftPanelKey('m41-draft-1'),
          const Key('creation-hub-inline-draft-panel-m41-draft-1'),
        );

        final semantics = tester.ensureSemantics();
        final drafts = seedDrafts();
        addTearDown(drafts.dispose);

        await tester.pumpWidget(
          wrapHub(
            drafts: drafts,
            profile: StudioPlatformUxProfile.resolve(
              width: 1280,
              isWeb: true,
            ),
          ),
        );

        final outerMaterial = tester.widget<Material>(
          find
              .descendant(
                of: find.byKey(CreationHubScreen.screenKey),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(outerMaterial.clipBehavior, Clip.antiAlias);

        expect(
          hasLiveRegion(tester, find.byKey(CreationHubScreen.honestyBadgeKey)),
          isTrue,
        );
        expect(
          hasLiveRegion(tester, find.byKey(CreationHubScreen.webBannerKey)),
          isTrue,
        );

        drafts.setQuery('__no_match_m41__');
        await tester.pumpAndSettle();
        expect(
          hasLiveRegion(
            tester,
            find.byKey(CreationHubScreen.draftsSearchEmptyKey),
          ),
          isTrue,
        );

        final emptyDrafts = CreationDraftsController(seed: const []);
        addTearDown(emptyDrafts.dispose);
        await tester.pumpWidget(
          wrapHub(
            drafts: emptyDrafts,
            profile: StudioPlatformUxProfile.resolve(width: 1280),
          ),
        );
        expect(
          hasLiveRegion(tester, find.byKey(CreationHubScreen.draftsEmptyKey)),
          isTrue,
        );

        semantics.dispose();
      },
    );

    testWidgets(
      'T2: start, agent, newDraft & scenesToggle expose MergeSemantics + button/enabled/selected & >=48x48dp',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final semantics = tester.ensureSemantics();
        final drafts = seedDrafts();
        addTearDown(drafts.dispose);

        await tester.pumpWidget(
          wrapHub(
            drafts: drafts,
            profile: StudioPlatformUxProfile.resolve(width: 1280),
          ),
        );

        for (final key in const [
          CreationHubScreen.startKey,
          CreationHubScreen.agentKey,
          CreationHubScreen.newDraftKey,
          CreationHubScreen.scenesToggleKey,
        ]) {
          final finder = find.byKey(key);
          await tester.ensureVisible(finder);
          await tester.pumpAndSettle();
          expect(hasButtonFlag(tester, finder), isTrue, reason: '$key button');
          expect(
            hasEnabledFlag(tester, finder),
            isTrue,
            reason: '$key enabled',
          );
          final size = tester.getSize(finder);
          expect(
            size.width,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$key width >= 48dp',
          );
          expect(
            size.height,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$key height >= 48dp',
          );
        }

        final scenesFinder = find.byKey(CreationHubScreen.scenesToggleKey);
        await tester.ensureVisible(scenesFinder);
        await tester.pumpAndSettle();
        final initialExpanded = drafts.scenesExpanded;
        expect(hasSelectedFlag(tester, scenesFinder), initialExpanded);

        await tester.tap(scenesFinder);
        await tester.pumpAndSettle();
        expect(hasSelectedFlag(tester, scenesFinder), !initialExpanded);

        semantics.dispose();
      },
    );

    testWidgets(
      'T3: 6 permanentHonestyLocks & zero-clock buildDeterministicSummaryText idempotence',
      (tester) async {
        expect(CreationHubScreen.permanentHonestyLocks, <String, bool>{
          'cloudAccountSyncClaimed': false,
          'paidRemoteApiEnabled': false,
          'directRtcAvailable': false,
          'verifiedOnCloudLinuxOnly': true,
          'sixPlatformVerified': false,
          'previewExportConsistent': false,
        });

        final drafts = seedDrafts();
        addTearDown(drafts.dispose);
        final profile = StudioPlatformUxProfile.resolve(width: 1280);

        final first = CreationHubScreen.buildDeterministicSummaryText(
          drafts.drafts,
          profile,
        );
        final second = CreationHubScreen.buildDeterministicSummaryText(
          drafts.drafts,
          profile,
        );
        expect(first, equals(second));
        expect(first, contains('drafts=2'));
        expect(first, contains('verifiedOnCloudLinuxOnly=true'));
        expect(first, contains('sixPlatformVerified=false'));
        expect(first, contains('previewExportConsistent=false'));
        expect(first, contains('directRtcAvailable=false'));
      },
    );

    testWidgets(
      'T4: three viewports (1280x800, 390x844, 844x390) zero overflow, zero dialogs & inline rename/delete cancel',
      (tester) async {
        const viewports = <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ];

        for (final size in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          final drafts = seedDrafts();
          await tester.pumpWidget(
            wrapHub(
              drafts: drafts,
              profile: StudioPlatformUxProfile.resolve(width: size.width),
            ),
          );
          await tester.pumpAndSettle();

          drafts.setSection(CreationHubSection.drafts);
          await tester.pumpAndSettle();
          final menuBtn = find.byKey(
            CreationHubScreen.draftMenuKey('m41-draft-1'),
          );
          await tester.ensureVisible(menuBtn);
          await tester.pumpAndSettle();
          await tester.tap(menuBtn);
          await tester.pumpAndSettle();
          expect(
            find.byKey(CreationHubScreen.inlineDraftPanelKey('m41-draft-1')),
            findsOneWidget,
          );
          expect(find.byType(Dialog), findsNothing);

          await tester.tap(find.byKey(const Key('draft-menu-rename')));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('creation-hub-rename-field')),
            findsOneWidget,
          );
          await tester.tap(find.byKey(const Key('creation-hub-inline-cancel')));
          await tester.pumpAndSettle();

          await tester.ensureVisible(menuBtn);
          await tester.pumpAndSettle();
          await tester.tap(menuBtn);
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('draft-menu-delete')));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('creation-hub-confirm-delete')),
            findsOneWidget,
          );
          await tester.tap(find.byKey(const Key('creation-hub-inline-cancel')));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull, reason: 'overflow at $size');
          drafts.dispose();
        }
        tester.view.reset();
      },
    );

    test(
      'T5: static Web-safe, redline & Clip.antiAlias guard on lib/creation_hub.dart',
      () {
        final raw = File('lib/creation_hub.dart').readAsStringSync();
        final codeOnly = raw
            .split('\n')
            .where((line) => !line.trimLeft().startsWith('//'))
            .join('\n');

        for (final forbidden in const [
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'package:studio_sdk/studio_sdk.dart',
          'Color(0x',
          'DateTime.now',
          'Timer.',
          'showDialog(',
          'AlertDialog(',
          'SimpleDialog(',
          'showModalBottomSheet(',
        ]) {
          expect(
            codeOnly.contains(forbidden),
            isFalse,
            reason: 'Forbidden token found: $forbidden',
          );
        }

        expect(codeOnly.contains('Clip.antiAlias'), isTrue);
        expect(codeOnly.contains('permanentHonestyLocks'), isTrue);
        expect(codeOnly.contains('liveRegion: true'), isTrue);
        expect(codeOnly.contains('MergeSemantics'), isTrue);
      },
    );
  });
}
