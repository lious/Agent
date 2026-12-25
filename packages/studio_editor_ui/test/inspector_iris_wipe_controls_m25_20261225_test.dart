// Slice M25 TDD (2026-12-25): InspectorIrisWipeTransitionControls dark bay, preview & >=48dp touch.
// Cloud Linux Flutter Widget tests only; not physical device or six-platform acceptance.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/inspector_iris_wipe_controls.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

import 'professional/project_fixture.dart';

doc.ProjectDocument _threeClips() {
  final raw = jsonDecode(projectFixture) as Map<String, dynamic>;
  final track = raw['sequences'][0]['tracks'][0] as Map;
  final template = track['items'][0];
  track['items'] = [
    for (var i = 0; i < 3; i++)
      {
        ...jsonDecode(jsonEncode(template)) as Map<String, dynamic>,
        'id': 'clip-$i',
        'sourceRange': {
          'start': doc.Q.of(i).toJson(),
          'duration': doc.Q.of(1).toJson(),
        },
        'timelineRange': {
          'start': doc.Q.of(i).toJson(),
          'duration': doc.Q.of(1).toJson(),
        },
      },
  ];
  return doc.ProjectDocument.fromJson(raw);
}

Future<void> _pumpCard(
  WidgetTester t,
  DesktopWorkbenchSession s, {
  Size viewport = const Size(1280, 800),
  double? constrainedWidth,
}) async {
  t.view.physicalSize = viewport;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  final child = ListenableBuilder(
    listenable: s,
    builder: (context, _) =>
        InspectorIrisWipeTransitionControls(controller: s.professional),
  );
  await t.pumpWidget(
    MaterialApp(
      theme: EditingBayTokens.themeData(),
      home: Scaffold(
        body: SingleChildScrollView(
          child: constrainedWidth == null
              ? child
              : SizedBox(width: constrainedWidth, child: child),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> _tapKey(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f);
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  group('Slice M25: InspectorIrisWipeTransitionControls dark bay & touch', () {
    testWidgets(
      'T1: dark EditingBayTokens surface card, live status badge & geometric preview',
      (t) async {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        s.professional.bindNleDocument(_threeClips());
        s.selectClip('clip-0');

        await _pumpCard(t, s);

        final section = find.byKey(const Key('inspector-iris-section'));
        expect(section, findsOneWidget);

        final materialFinder = find.descendant(
          of: section,
          matching: find.byWidgetPredicate(
            (w) =>
                w is Material &&
                w.color == const Color(EditingBayTokens.surface) &&
                w.clipBehavior == Clip.antiAlias,
          ),
        );
        expect(materialFinder, findsAtLeastNWidgets(1));

        final badge = find.byKey(const Key('inspector-iris-status-badge'));
        expect(badge, findsOneWidget);
        expect(
          find.descendant(of: badge, matching: find.textContaining('未添加')),
          findsOneWidget,
        );

        final preview = find.byKey(const Key('inspector-iris-preview'));
        expect(preview, findsOneWidget);
        expect(
          find.descendant(of: preview, matching: find.textContaining('共 12f')),
          findsOneWidget,
        );

        await _tapKey(t, 'inspector-iris-mode-open');
        await _tapKey(t, 'inspector-iris-apply');
        expect(
          find.descendant(
            of: badge,
            matching: find.textContaining('已启用 · 中心展开'),
          ),
          findsOneWidget,
        );

        await _tapKey(t, 'inspector-iris-mode-close');
        await _tapKey(t, 'inspector-iris-apply');
        expect(
          find.descendant(
            of: badge,
            matching: find.textContaining('已启用 · 中心收合'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T2: zero RenderFlex overflow across 240dp narrow inspector & 3 viewports',
      (t) async {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        s.professional.bindNleDocument(_threeClips());
        s.selectClip('clip-0');

        for (final entry in <(Size, double?)>[
          (const Size(1280, 800), 240),
          (const Size(1280, 800), null),
          (const Size(390, 844), null),
          (const Size(844, 390), null),
        ]) {
          await _pumpCard(
            t,
            s,
            viewport: entry.$1,
            constrainedWidth: entry.$2,
          );
          expect(t.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'T3: all 7 interactive controls enforce >=48x48dp touch targets',
      (t) async {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        s.professional.bindNleDocument(_threeClips());
        s.selectClip('clip-0');

        await _pumpCard(t, s);

        for (final k in const [
          'inspector-iris-mode-open',
          'inspector-iris-mode-close',
          'inspector-iris-preset-4',
          'inspector-iris-preset-6',
          'inspector-iris-preset-12',
          'inspector-iris-apply',
          'inspector-iris-remove',
        ]) {
          final f = find.byKey(Key(k));
          expect(f, findsOneWidget, reason: 'missing key $k');
          final sz = t.getSize(f);
          expect(sz.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
          expect(sz.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        }
      },
    );

    testWidgets(
      'T4: symmetric duration presets sync inputs & preview, invalid input refuses, remove resets badge',
      (t) async {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        s.professional.bindNleDocument(_threeClips());
        s.selectClip('clip-0');

        await _pumpCard(t, s);

        await _tapKey(t, 'inspector-iris-preset-4');
        expect(
          t
              .widget<TextField>(find.byKey(const Key('inspector-iris-before')))
              .controller
              ?.text,
          '4',
        );
        expect(
          t
              .widget<TextField>(find.byKey(const Key('inspector-iris-after')))
              .controller
              ?.text,
          '4',
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('inspector-iris-preview')),
            matching: find.textContaining('共 8f'),
          ),
          findsOneWidget,
        );

        await _tapKey(t, 'inspector-iris-preset-12');
        expect(
          t
              .widget<TextField>(find.byKey(const Key('inspector-iris-before')))
              .controller
              ?.text,
          '12',
        );
        await _tapKey(t, 'inspector-iris-apply');
        expect(
          t.widget<Text>(find.byKey(const Key('inspector-iris-status'))).data,
          isNotEmpty,
        );

        // Invalid frames refuse without mutating document.
        final beforeInvalid = s.professional.nleDocument.canonicalJson;
        await t.enterText(find.byKey(const Key('inspector-iris-before')), '0');
        await t.enterText(find.byKey(const Key('inspector-iris-after')), '0');
        await _tapKey(t, 'inspector-iris-apply');
        expect(
          t.widget<Text>(find.byKey(const Key('inspector-iris-error'))).data,
          contains('TRANSITION_RANGE'),
        );
        expect(s.professional.nleDocument.canonicalJson, beforeInvalid);

        // Remove resets badge to 未添加.
        await _tapKey(t, 'inspector-iris-remove');
        expect(
          find.descendant(
            of: find.byKey(const Key('inspector-iris-status-badge')),
            matching: find.textContaining('未添加'),
          ),
          findsOneWidget,
        );
      },
    );

    test('T5: static Web-safe & UI redline guard', () {
      final src = File('lib/inspector_iris_wipe_controls.dart').readAsStringSync();
      for (final banned in const [
        'package:flutter/material.dart',
        'Color(0x',
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'package:studio_sdk/studio_sdk.dart',
        'showDialog',
        'AlertDialog',
        'SimpleDialog',
        'showModalBottomSheet',
        'DateTime.now',
        'Timer.',
      ]) {
        expect(src.contains(banned), isFalse, reason: 'banned token: $banned');
      }
      expect(src.contains('EditingBayTokens.surface'), isTrue);
      expect(src.contains('EditingBayTokens.minTouch'), isTrue);
      expect(src.contains('Clip.antiAlias'), isTrue);
    });
  });
}
