import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/panel_edit_session_bar.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

const _cancelKey = Key('panel-session-cancel-btn');
const _applyKey = Key('panel-session-apply-btn');
const _desktopKey = Key('panel-session-desktop-banner');
const _mobileKey = Key('panel-session-mobile-bar');
const _statusBadgeKey = Key('panel-session-u11-status-badge');

Widget _host(Widget child) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      backgroundColor: const Color(EditingBayTokens.canvas),
      body: Align(alignment: Alignment.topCenter, child: child),
    ),
  );
}

PanelEditSessionBar _bar({
  String label = '调色',
  int opCount = 2,
  bool hasChanges = true,
  bool compact = false,
  String? pendingTabLabel,
  VoidCallback? onCancel,
  VoidCallback? onApply,
}) {
  return PanelEditSessionBar(
    label: label,
    opCount: opCount,
    hasChanges: hasChanges,
    compact: compact,
    pendingTabLabel: pendingTabLabel,
    onCancel: onCancel ?? () {},
    onApply: onApply ?? () {},
  );
}

void _setViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void _expectNoDialogs() {
  expect(find.byType(Dialog), findsNothing);
  expect(find.byType(AlertDialog), findsNothing);
  expect(find.byType(SimpleDialog), findsNothing);
  expect(find.byType(BottomSheet), findsNothing);
}

void main() {
  group('Slice U11: PanelEditSessionBar CapCut polish', () {
    testWidgets(
      'T1: keeps 4 existing keys and labels; three-state statusBadgeKey with liveRegion',
      (tester) async {
        _setViewport(tester, const Size(1280, 800));
        final semanticsHandle = tester.ensureSemantics();
        try {
          for (final compact in [false, true]) {
            final rootKey = compact ? _mobileKey : _desktopKey;
            final otherKey = compact ? _desktopKey : _mobileKey;

            // Priority 1: pending tab.
            await tester.pumpWidget(
              _host(_bar(compact: compact, pendingTabLabel: '音频')),
            );
            await tester.pumpAndSettle();
            expect(find.byKey(rootKey), findsOneWidget);
            expect(find.byKey(otherKey), findsNothing);
            expect(find.byKey(_cancelKey), findsOneWidget);
            expect(find.byKey(_applyKey), findsOneWidget);
            expect(tester.widget(find.byKey(_cancelKey)), isA<InkWell>());
            expect(tester.widget(find.byKey(_applyKey)), isA<InkWell>());
            expect(find.text('✕ 取消'), findsOneWidget);
            expect(find.text('✓ 应用'), findsOneWidget);
            expect(find.byKey(_statusBadgeKey), findsOneWidget);
            expect(
              find.descendant(
                of: find.byKey(_statusBadgeKey),
                matching: find.text('切换至「音频」前请先应用或取消当前修改'),
              ),
              findsOneWidget,
            );
            expect(
              tester
                  .getSemantics(find.byKey(_statusBadgeKey))
                  .flagsCollection
                  .isLiveRegion,
              isTrue,
            );

            // Priority 2: unapplied changes.
            await tester.pumpWidget(
              _host(_bar(compact: compact, hasChanges: true, opCount: 3)),
            );
            await tester.pumpAndSettle();
            expect(
              find.descendant(
                of: find.byKey(_statusBadgeKey),
                matching: find.text('调色面板 · 未应用修改（3 项预览）'),
              ),
              findsOneWidget,
            );
            expect(
              tester
                  .getSemantics(find.byKey(_statusBadgeKey))
                  .flagsCollection
                  .isLiveRegion,
              isTrue,
            );

            // Priority 3: live preview.
            await tester.pumpWidget(
              _host(_bar(compact: compact, hasChanges: false, opCount: 0)),
            );
            await tester.pumpAndSettle();
            expect(
              find.descendant(
                of: find.byKey(_statusBadgeKey),
                matching: find.text('调色面板 · 实时预览中'),
              ),
              findsOneWidget,
            );
            expect(
              tester
                  .getSemantics(find.byKey(_statusBadgeKey))
                  .flagsCollection
                  .isLiveRegion,
              isTrue,
            );
          }
        } finally {
          semanticsHandle.dispose();
        }
      },
    );

    testWidgets(
      'T2: cancel/apply have MergeSemantics + button/enabled semantics, keys stay tappable',
      (tester) async {
        _setViewport(tester, const Size(1280, 800));
        final semanticsHandle = tester.ensureSemantics();
        try {
          for (final compact in [false, true]) {
            var cancels = 0;
            var applies = 0;
            await tester.pumpWidget(
              _host(
                _bar(
                  compact: compact,
                  onCancel: () => cancels++,
                  onApply: () => applies++,
                ),
              ),
            );
            await tester.pumpAndSettle();

            for (final k in [_cancelKey, _applyKey]) {
              final finder = find.byKey(k);
              expect(
                find.ancestor(
                  of: finder,
                  matching: find.byType(MergeSemantics),
                ),
                findsOneWidget,
                reason: 'MergeSemantics missing for $k (compact=$compact)',
              );
              final node = tester.getSemantics(finder);
              expect(node.flagsCollection.isButton, isTrue);
              expect(node.flagsCollection.isEnabled, Tristate.isTrue);
              final size = tester.getSize(finder);
              expect(size.width, greaterThanOrEqualTo(48));
              expect(size.height, greaterThanOrEqualTo(48));
            }

            await tester.tap(find.byKey(_cancelKey));
            await tester.pumpAndSettle();
            await tester.tap(find.byKey(_applyKey));
            await tester.pumpAndSettle();
            expect(cancels, 1);
            expect(applies, 1);
          }
        } finally {
          semanticsHandle.dispose();
        }
      },
    );

    test('T3: deterministic zero-clock summary and 4 honesty locks', () {
      final source = File('lib/panel_edit_session_bar.dart').readAsStringSync();
      expect(
        source,
        contains(
          "static const Key statusBadgeKey = Key('panel-session-u11-status-badge');",
        ),
      );
      expect(
        source,
        contains('static const List<String> permanentHonestyLocks'),
      );
      final locksBlock = RegExp(
        r'permanentHonestyLocks = <String>\[(.*?)\];',
        dotAll: true,
      ).firstMatch(source)?.group(1);
      expect(locksBlock, isNotNull, reason: 'permanentHonestyLocks missing');
      final locks = RegExp("'([^']+)'")
          .allMatches(locksBlock ?? '')
          .map((m) => m.group(1))
          .toList();
      expect(
        locks,
        equals(const <String>[
          'sixPlatformVerified=false',
          'physicalPresentationVerified=false',
          'previewExportConsistent=false',
          'verifiedOnCloudLinuxOnly=true',
        ]),
      );
      expect(source, contains('String buildDeterministicSummaryText()'));
      final body = source.substring(
        source.indexOf('String buildDeterministicSummaryText()'),
      );
      final method = body.substring(0, body.indexOf('\n  }') + 4);
      for (final needle in const [
        'label',
        'opCount',
        'hasChanges',
        'pendingTabLabel',
        'permanentHonestyLocks',
      ]) {
        expect(method, contains(needle), reason: 'summary missing $needle');
      }
      expect(source, isNot(contains('Timer.')));
      expect(source, isNot(contains('DateTime.now')));
      // No new copy button: existing layout width is preserved.
      expect(source, isNot(contains('copySummary')));

      // Runtime determinism through the public instance API.
      final dynamic bar = _bar(label: '调色', opCount: 3, hasChanges: true);
      final dynamic a = bar.buildDeterministicSummaryText();
      final dynamic b = bar.buildDeterministicSummaryText();
      expect(a, b);
      for (final lock in const [
        'sixPlatformVerified=false',
        'physicalPresentationVerified=false',
        'previewExportConsistent=false',
        'verifiedOnCloudLinuxOnly=true',
      ]) {
        expect(a as String, contains(lock));
      }
      expect(a as String, contains('调色'));
      expect(a, contains('opCount=3'));
      expect(a, contains('hasChanges=true'));
      final dynamic pending = (_bar(pendingTabLabel: '音频') as dynamic)
          .buildDeterministicSummaryText();
      expect(pending as String, contains('音频'));
      expect(pending, isNot(a));
    });

    testWidgets(
      'T4: three viewports have no overflow, no dialogs, >=48x48dp buttons',
      (tester) async {
        const cases = <(Size, bool)>[
          (Size(1280, 800), false),
          (Size(390, 844), true),
          (Size(844, 390), true),
        ];
        for (final (size, compact) in cases) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          for (final pending in <String?>[null, '音频与字幕样式']) {
            await tester.pumpWidget(
              _host(
                SizedBox(
                  width: size.width,
                  child: _bar(
                    compact: compact,
                    pendingTabLabel: pending,
                    opCount: 12,
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: 'overflow at $size pending=$pending',
            );
            _expectNoDialogs();
            expect(
              find.byKey(compact ? _mobileKey : _desktopKey),
              findsOneWidget,
            );
            for (final k in [_cancelKey, _applyKey]) {
              final s = tester.getSize(find.byKey(k));
              expect(s.width, greaterThanOrEqualTo(48), reason: '$k @ $size');
              expect(s.height, greaterThanOrEqualTo(48), reason: '$k @ $size');
            }
          }
        }
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();

        // Desktop banner outer is a clipped Material.
        _setViewport(tester, const Size(1280, 800));
        await tester.pumpWidget(_host(_bar(compact: false)));
        await tester.pumpAndSettle();
        final banner = tester.widget(find.byKey(_desktopKey));
        expect(banner, isA<Material>());
        expect((banner as Material).clipBehavior, Clip.antiAlias);
      },
    );

    test('T5: static Web-safe and redline guard', () {
      final source = File('lib/panel_edit_session_bar.dart').readAsStringSync();
      final codeOnly = source
          .split('\n')
          .where((line) => !line.trimLeft().startsWith('//'))
          .join('\n');
      expect(codeOnly, contains('package:material_ui/material_ui.dart'));
      final imports = RegExp(
        r"^import\s+'([^']+)';",
        multiLine: true,
      ).allMatches(codeOnly).map((m) => m.group(1)).toList();
      expect(
        imports,
        equals(<String>[
          'package:material_ui/material_ui.dart',
          'workbench_editing_bay_theme.dart',
        ]),
      );
      for (final forbidden in const [
        'package:flutter/material.dart',
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'Color(0x',
        'showDialog',
        'AlertDialog',
        'SimpleDialog',
        'showModalBottomSheet',
        'DateTime.now',
        'Timer.',
        'syncLock = true',
      ]) {
        expect(
          codeOnly,
          isNot(contains(forbidden)),
          reason: 'Forbidden token found: $forbidden',
        );
      }
      expect(codeOnly, contains('MergeSemantics'));
      expect(codeOnly, contains('liveRegion: true'));
    });
  });
}
