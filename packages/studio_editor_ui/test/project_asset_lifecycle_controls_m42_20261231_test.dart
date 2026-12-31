import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/project_asset_lifecycle_controls.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

DesktopWorkbenchSession _emptySession() {
  final session = DesktopWorkbenchSession();
  for (final clip in List<WorkbenchClip>.of(session.clips)) {
    session.selectClip(clip.id);
    session.deleteSelected();
  }
  return session;
}

void main() {
  Widget wrapStrip({
    required DesktopWorkbenchSession session,
    AppendVideoAssetCallback? onRequestAppendVideoAsset,
    AttachPreviewProxiesCallback? onRequestAttachPreviewProxies,
  }) {
    return MaterialApp(
      theme: EditingBayTokens.themeData(),
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: ProjectAssetLifecycleStrip(
            session: session,
            onRequestAppendVideoAsset: onRequestAppendVideoAsset,
            onRequestAttachPreviewProxies: onRequestAttachPreviewProxies,
          ),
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

  bool hasEnabledFlag(WidgetTester tester, Finder finder) {
    final data = tester.getSemantics(finder).getSemanticsData();
    return data.flagsCollection.isEnabled == Tristate.isTrue;
  }

  group('Slice M42: ProjectAssetLifecycleStrip CapCut dark & a11y polish', () {
    testWidgets(
      'T1: static public Keys, legacy Keys, antiAlias Material shell & 3 liveRegions',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        expect(
          ProjectAssetLifecycleStrip.stripKey,
          const Key('project-asset-lifecycle-strip'),
        );
        expect(
          ProjectAssetLifecycleStrip.statusBadgeKey,
          const Key('lifecycle-status-badge'),
        );
        expect(
          ProjectAssetLifecycleStrip.appendVideoAssetKey,
          const Key('lifecycle-append-video-asset'),
        );
        expect(
          ProjectAssetLifecycleStrip.attachProxiesKey,
          const Key('lifecycle-attach-proxies'),
        );
        expect(
          ProjectAssetLifecycleStrip.discardProxiesKey,
          const Key('lifecycle-discard-proxies'),
        );
        expect(
          ProjectAssetLifecycleStrip.emptyHintKey,
          const Key('lifecycle-empty-hint'),
        );
        expect(
          ProjectAssetLifecycleStrip.inlineFeedbackKey,
          const Key('lifecycle-inline-feedback'),
        );
        expect(
          ProjectAssetLifecycleStrip.assetChipKey('vid-1'),
          const Key('lifecycle-asset-chip-vid-1'),
        );

        final semantics = tester.ensureSemantics();
        final session = _emptySession();
        addTearDown(session.dispose);

        await tester.pumpWidget(wrapStrip(session: session));

        final outer = tester.widget<Material>(
          find.byKey(ProjectAssetLifecycleStrip.stripKey),
        );
        expect(outer.clipBehavior, Clip.antiAlias);

        expect(
          hasLiveRegion(
            tester,
            find.byKey(ProjectAssetLifecycleStrip.statusBadgeKey),
          ),
          isTrue,
        );
        expect(
          hasLiveRegion(
            tester,
            find.byKey(ProjectAssetLifecycleStrip.emptyHintKey),
          ),
          isTrue,
        );

        await tester.tap(
          find.byKey(ProjectAssetLifecycleStrip.appendVideoAssetKey),
        );
        await tester.pumpAndSettle();
        expect(
          hasLiveRegion(
            tester,
            find.byKey(ProjectAssetLifecycleStrip.inlineFeedbackKey),
          ),
          isTrue,
        );

        semantics.dispose();
      },
    );

    testWidgets(
      'T2: 3 action buttons (including disabled state) expose MergeSemantics + button/enabled & >=48x48dp',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final semantics = tester.ensureSemantics();
        final session = _emptySession();
        addTearDown(session.dispose);

        await tester.pumpWidget(wrapStrip(session: session));

        final appendFinder = find.byKey(
          ProjectAssetLifecycleStrip.appendVideoAssetKey,
        );
        final attachFinder = find.byKey(
          ProjectAssetLifecycleStrip.attachProxiesKey,
        );
        final discardFinder = find.byKey(
          ProjectAssetLifecycleStrip.discardProxiesKey,
        );

        expect(hasButtonFlag(tester, appendFinder), isTrue);
        expect(hasEnabledFlag(tester, appendFinder), isTrue);

        expect(hasButtonFlag(tester, attachFinder), isTrue);
        expect(hasEnabledFlag(tester, attachFinder), isFalse);

        expect(hasButtonFlag(tester, discardFinder), isTrue);
        expect(hasEnabledFlag(tester, discardFinder), isFalse);

        for (final finder in [appendFinder, attachFinder, discardFinder]) {
          final size = tester.getSize(finder);
          expect(size.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
          expect(size.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        }

        semantics.dispose();
      },
    );

    testWidgets(
      'T3: 6 permanentHonestyLocks & zero-clock buildDeterministicLifecycleSummary idempotence',
      (tester) async {
        expect(
          ProjectAssetLifecycleStrip.permanentHonestyLocks,
          <String, bool>{
            'localDiskBytesReadByUi': false,
            'paidRemoteTranscodeEnabled': false,
            'directRtcAvailable': false,
            'verifiedOnCloudLinuxOnly': true,
            'sixPlatformVerified': false,
            'previewExportConsistent': false,
          },
        );

        final a = ProjectAssetLifecycleStrip.buildDeterministicLifecycleSummary(
          2,
          3,
          false,
        );
        final b = ProjectAssetLifecycleStrip.buildDeterministicLifecycleSummary(
          2,
          3,
          false,
        );
        expect(a, equals(b));
        expect(a, contains('assets=2'));
        expect(a, contains('proxies=3'));
        expect(a, contains('busy=false'));
        expect(a, contains('localDiskBytesReadByUi=false'));
        expect(a, contains('verifiedOnCloudLinuxOnly=true'));
      },
    );

    testWidgets(
      'T4: three viewports (1280x800, 390x844, 844x390) zero overflow, zero dialogs & >=48x48dp',
      (tester) async {
        const viewports = <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ];

        for (final size in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          final session = _emptySession();
          await tester.pumpWidget(wrapStrip(session: session));
          await tester.pumpAndSettle();

          await tester.tap(
            find.byKey(ProjectAssetLifecycleStrip.appendVideoAssetKey),
          );
          await tester.pumpAndSettle();

          expect(find.byType(Dialog), findsNothing);
          for (final key in const [
            ProjectAssetLifecycleStrip.appendVideoAssetKey,
            ProjectAssetLifecycleStrip.attachProxiesKey,
            ProjectAssetLifecycleStrip.discardProxiesKey,
          ]) {
            final btnSize = tester.getSize(find.byKey(key));
            expect(
              btnSize.width,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
            );
            expect(
              btnSize.height,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
            );
          }

          expect(tester.takeException(), isNull, reason: 'overflow at $size');
          session.dispose();
        }
        tester.view.reset();
      },
    );

    test(
      'T5: static Web-safe, redline, Clip.antiAlias & 6 honesty locks guard',
      () {
        final raw = File(
          'lib/project_asset_lifecycle_controls.dart',
        ).readAsStringSync();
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
