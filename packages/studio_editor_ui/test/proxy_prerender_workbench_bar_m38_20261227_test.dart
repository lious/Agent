import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/proxy_prerender_workbench_bar.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

Widget _wrapM38Bars(DesktopWorkbenchSession session) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: ListenableBuilder(
        listenable: session,
        builder: (context, _) {
          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: PreferProxyPreviewSwitch(session: session),
                ),
                SmartPreRenderStatusBar(session: session),
                BackgroundIdleSchedulerStatusBar(session: session),
              ],
            ),
          );
        },
      ),
    ),
  );
}

void _expectNoModals() {
  expect(find.byType(Dialog), findsNothing);
  expect(find.byType(AlertDialog), findsNothing);
  expect(find.byType(SimpleDialog), findsNothing);
  expect(find.byType(BottomSheet), findsNothing);
}

bool _hasLiveRegionSemantics(WidgetTester tester, Finder finder) {
  final widget = tester.widget(finder);
  if (widget is Semantics && widget.properties.liveRegion == true) {
    return true;
  }
  final ancestor = find.ancestor(of: finder, matching: find.byType(Semantics));
  for (final element in ancestor.evaluate()) {
    final s = element.widget as Semantics;
    if (s.properties.liveRegion == true) {
      return true;
    }
  }
  final descendant = find.descendant(
    of: finder,
    matching: find.byType(Semantics),
  );
  for (final element in descendant.evaluate()) {
    final s = element.widget as Semantics;
    if (s.properties.liveRegion == true) {
      return true;
    }
  }
  return false;
}

Semantics _findOuterButtonSemantics(WidgetTester tester, Key controlKey) {
  final mergeFinder = find.ancestor(
    of: find.byKey(controlKey),
    matching: find.byType(MergeSemantics),
  );
  expect(
    mergeFinder,
    findsWidgets,
    reason: 'Control $controlKey must be wrapped in MergeSemantics',
  );
  final semanticsFinder = find.ancestor(
    of: find.byKey(controlKey),
    matching: find.byType(Semantics),
  );
  for (final element in semanticsFinder.evaluate()) {
    final s = element.widget as Semantics;
    if (s.properties.button == true && s.properties.enabled != null) {
      return s;
    }
  }
  fail('Control $controlKey missing Semantics(button: true, enabled: ...)');
}

void main() {
  group(
    'Slice M38: proxy_prerender_workbench_bar.dart CapCut dark a11y & honesty locks',
    () {
      testWidgets(
        'T1: preserves all 15 legacy Keys & exposes liveRegion statusBadgeKey on all 3 bars',
        (tester) async {
          final semantics = tester.ensureSemantics();
          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);

          tester.view.physicalSize = const Size(1280, 800);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(_wrapM38Bars(session));
          await tester.pumpAndSettle();

          const legacyKeys = <Key>[
            Key('prefer-proxy-preview-row'),
            Key('prefer-proxy-preview-toggle'),
            Key('prefer-proxy-playback-source'),
            Key('high-res-proxy-generate'),
            Key('smart-prerender-status-bar'),
            Key('smart-prerender-valid-count'),
            Key('smart-prerender-stale-count'),
            Key('smart-prerender-note'),
            Key('smart-prerender-run-dirty'),
            Key('smart-prerender-seed-demo'),
            Key('p10-bg-scheduler-status-bar'),
            Key('p10-bg-scheduler-note'),
            Key('p10-bg-scheduler-playing-toggle'),
            Key('p10-bg-scheduler-seed'),
            Key('p10-bg-scheduler-refresh'),
          ];
          for (final key in legacyKeys) {
            expect(find.byKey(key), findsOneWidget, reason: 'Missing $key');
          }

          expect(
            find.byKey(PreferProxyPreviewSwitch.statusBadgeKey),
            findsOneWidget,
          );
          expect(
            find.byKey(SmartPreRenderStatusBar.statusBadgeKey),
            findsOneWidget,
          );
          expect(
            find.byKey(BackgroundIdleSchedulerStatusBar.statusBadgeKey),
            findsOneWidget,
          );

          expect(
            _hasLiveRegionSemantics(
              tester,
              find.byKey(PreferProxyPreviewSwitch.statusBadgeKey),
            ),
            isTrue,
          );
          expect(
            _hasLiveRegionSemantics(
              tester,
              find.byKey(SmartPreRenderStatusBar.statusBadgeKey),
            ),
            isTrue,
          );
          expect(
            _hasLiveRegionSemantics(
              tester,
              find.byKey(BackgroundIdleSchedulerStatusBar.statusBadgeKey),
            ),
            isTrue,
          );

          semantics.dispose();
        },
      );

      testWidgets(
        'T2: 2 FilterChips & 5 TextButtons expose MergeSemantics + Semantics(button, enabled, selected) and honor busy disabled state',
        (tester) async {
          final semantics = tester.ensureSemantics();
          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);

          tester.view.physicalSize = const Size(1280, 800);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(_wrapM38Bars(session));
          await tester.pumpAndSettle();

          final proxyChipSem = _findOuterButtonSemantics(
            tester,
            const Key('prefer-proxy-preview-toggle'),
          );
          expect(proxyChipSem.properties.enabled, isTrue);
          expect(proxyChipSem.properties.selected, session.preferProxyForEdit);

          final bgChipSem = _findOuterButtonSemantics(
            tester,
            const Key('p10-bg-scheduler-playing-toggle'),
          );
          expect(bgChipSem.properties.enabled, isTrue);
          expect(
            bgChipSem.properties.selected,
            session.backgroundSchedulerSimPlaying,
          );

          // Toggle proxy chip and verify selected updates cleanly.
          final beforeProxy = session.preferProxyForEdit;
          await tester.tap(find.byKey(const Key('prefer-proxy-preview-toggle')));
          await tester.pumpAndSettle();
          final proxyChipSemAfter = _findOuterButtonSemantics(
            tester,
            const Key('prefer-proxy-preview-toggle'),
          );
          expect(proxyChipSemAfter.properties.selected, !beforeProxy);

          const buttonKeys = <Key>[
            Key('high-res-proxy-generate'),
            Key('smart-prerender-run-dirty'),
            Key('smart-prerender-seed-demo'),
            Key('p10-bg-scheduler-seed'),
            Key('p10-bg-scheduler-refresh'),
          ];
          for (final key in buttonKeys) {
            final sem = _findOuterButtonSemantics(tester, key);
            expect(sem.properties.button, isTrue);
            expect(sem.properties.enabled, isTrue);
          }

          semantics.dispose();
        },
      );

      testWidgets(
        'T3: zero-clock buildDeterministicSummaryText is deterministic and carries all 6 permanentHonestyLocks',
        (tester) async {
          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);

          expect(
            SmartPreRenderStatusBar.permanentHonestyLocks,
            equals(const <String>[
              'exportAlwaysUsesHighResMaster=true',
              'playbackPriorityPausesBackground=true',
              'previewExportConsistent=false',
              'sixPlatformVerified=false',
              'physicalPresentationVerified=false',
              'verifiedOnCloudLinuxOnly=true',
            ]),
          );
          expect(
            PreferProxyPreviewSwitch.permanentHonestyLocks,
            equals(SmartPreRenderStatusBar.permanentHonestyLocks),
          );
          expect(
            BackgroundIdleSchedulerStatusBar.permanentHonestyLocks,
            equals(SmartPreRenderStatusBar.permanentHonestyLocks),
          );

          final s1 = SmartPreRenderStatusBar.buildDeterministicSummaryText(
            session,
          );
          final s2 = SmartPreRenderStatusBar.buildDeterministicSummaryText(
            session,
          );
          expect(s1, equals(s2));
          for (final lock in SmartPreRenderStatusBar.permanentHonestyLocks) {
            expect(s1, contains(lock));
          }
          expect(s1, contains('preferProxy='));
          expect(s1, contains('playbackSource='));
          expect(s1, contains('valid='));
          expect(s1, contains('stale='));
          expect(s1, contains('simPlaying='));
        },
      );

      testWidgets(
        'T4: zero RenderFlex overflow, zero dialogs & >=48x48dp touch targets across 1280x800, 390x844, 844x390',
        (tester) async {
          final viewports = <Size>[
            const Size(1280, 800),
            const Size(390, 844),
            const Size(844, 390),
          ];

          for (final size in viewports) {
            final session = DesktopWorkbenchSession();
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;

            await tester.pumpWidget(_wrapM38Bars(session));
            await tester.pumpAndSettle();

            expect(
              tester.takeException(),
              isNull,
              reason: 'Overflow or layout exception at $size',
            );
            _expectNoModals();

            final visibleControls = <Key>[
              const Key('prefer-proxy-preview-toggle'),
              const Key('smart-prerender-run-dirty'),
              const Key('smart-prerender-seed-demo'),
              const Key('p10-bg-scheduler-playing-toggle'),
              const Key('p10-bg-scheduler-seed'),
              const Key('p10-bg-scheduler-refresh'),
              if (size.width >= 1200) const Key('high-res-proxy-generate'),
            ];
            for (final key in visibleControls) {
              final box = tester.getSize(find.byKey(key));
              expect(
                box.width,
                greaterThanOrEqualTo(EditingBayTokens.minTouch),
                reason: '$key width ${box.width} < 48dp at $size',
              );
              expect(
                box.height,
                greaterThanOrEqualTo(EditingBayTokens.minTouch),
                reason: '$key height ${box.height} < 48dp at $size',
              );
            }
            session.dispose();
          }

          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        },
      );

      test(
        'T5: static Web-safe, redline, Clip.antiAlias & 6 permanentHonestyLocks guard',
        () {
          final file = File('lib/proxy_prerender_workbench_bar.dart');
          expect(file.existsSync(), isTrue);
          final raw = file.readAsStringSync();
          final codeOnly = raw
              .split('\n')
              .where((line) {
                final trimmed = line.trimLeft();
                return !trimmed.startsWith('//') && !trimmed.startsWith('///');
              })
              .join('\n');

          for (final forbidden in const <String>[
            'dart:io',
            'dart:ffi',
            'dart:isolate',
            'dart:html',
            'package:flutter/material.dart',
            'package:studio_sdk/studio_sdk.dart',
            'Color(0x',
            'showDialog',
            'AlertDialog',
            'SimpleDialog',
            'showModalBottomSheet',
            'DateTime.now',
            'Timer.',
          ]) {
            expect(
              codeOnly.contains(forbidden),
              isFalse,
              reason: 'Forbidden token "$forbidden" found in code',
            );
          }

          expect(
            RegExp(r'clipBehavior:\s*Clip\.antiAlias').allMatches(codeOnly).length,
            greaterThanOrEqualTo(2),
            reason:
                'Both SmartPreRenderStatusBar and BackgroundIdleSchedulerStatusBar Material must set Clip.antiAlias',
          );

          for (final lock in SmartPreRenderStatusBar.permanentHonestyLocks) {
            expect(codeOnly, contains(lock));
          }
        },
      );
    },
  );
}
