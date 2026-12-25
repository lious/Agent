// Slice M23 (2026-12-25): InspectorDipToColorTransitionControls (G8 Dip to Color)
// EditingBayTokens dark bay card, live status badge, >=48x48dp touch & static guard.
// Cloud Linux Flutter widget tests only; not physical device or six-platform acceptance.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/inspector_dip_to_color_controls.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

import 'professional/project_fixture.dart';

doc.ProjectDocument _threeClips() {
  final raw = jsonDecode(projectFixture) as Map<String, dynamic>;
  final track = raw['sequences'][0]['tracks'][0] as Map;
  final template = track['items'][0];
  track['locked'] = false;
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

Future<void> _pumpControls(
  WidgetTester tester,
  DesktopWorkbenchSession session, {
  Size viewport = const Size(1280, 800),
  double? constrainedWidth,
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: EditingBayTokens.themeData(),
      home: Scaffold(
        backgroundColor: const Color(EditingBayTokens.canvas),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(8),
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: constrainedWidth ?? viewport.width - 16,
              child: ListenableBuilder(
                listenable: session,
                builder: (context, _) => InspectorDipToColorTransitionControls(
                  controller: session.professional,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  group('Slice M23: InspectorDipToColorTransitionControls dark bay & touch TDD', () {
    testWidgets(
      'T1: dark EditingBayTokens.surface Material card & live inspector-dip-status-badge',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        session.professional.bindNleDocument(_threeClips());
        session.selectClip('clip-0');

        await _pumpControls(tester, session);

        final sectionFinder = find.byKey(const Key('inspector-dip-section'));
        expect(sectionFinder, findsOneWidget);
        final material = tester.widget<Material>(sectionFinder);
        expect(material.color, const Color(EditingBayTokens.surface));
        expect(material.clipBehavior, Clip.antiAlias);

        final badgeFinder = find.byKey(const Key('inspector-dip-status-badge'));
        expect(badgeFinder, findsOneWidget);
        expect(
          find.descendant(of: badgeFinder, matching: find.text('未添加')),
          findsOneWidget,
        );

        await _tapKey(tester, 'inspector-dip-preset-white');
        await _tapKey(tester, 'inspector-dip-apply');

        expect(
          find.descendant(
            of: badgeFinder,
            matching: find.textContaining('已启用'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: badgeFinder,
            matching: find.textContaining('RGB(255, 255, 255)'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T2: zero overflow at 240dp narrow inspector & three viewports (1280x800, 390x844, 844x390)',
      (tester) async {
        final cases = <(Size, double?)>[
          (const Size(320, 800), 240),
          (const Size(1280, 800), null),
          (const Size(390, 844), null),
          (const Size(844, 390), null),
        ];

        for (final (viewport, width) in cases) {
          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);
          session.professional.bindNleDocument(_threeClips());
          session.selectClip('clip-0');

          final errors = <FlutterErrorDetails>[];
          final prev = FlutterError.onError;
          FlutterError.onError = (details) => errors.add(details);
          try {
            await _pumpControls(
              tester,
              session,
              viewport: viewport,
              constrainedWidth: width,
            );
          } finally {
            FlutterError.onError = prev;
          }

          expect(
            errors,
            isEmpty,
            reason:
                'Overflow or layout error at viewport=$viewport width=$width: '
                '${errors.map((e) => e.exceptionAsString()).join('\n')}',
          );
          expect(find.byKey(const Key('inspector-dip-status-badge')), findsOneWidget);
        }
      },
    );

    testWidgets(
      'T3: all interactive controls meet >=48x48dp EditingBayTokens.minTouch',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        session.professional.bindNleDocument(_threeClips());
        session.selectClip('clip-0');

        await _pumpControls(tester, session, viewport: const Size(390, 844));

        for (final key in const [
          'inspector-dip-preset-black',
          'inspector-dip-preset-white',
          'inspector-dip-apply',
          'inspector-dip-remove',
        ]) {
          final size = tester.getSize(find.byKey(Key(key)));
          expect(
            size.width,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$key width ${size.width} < ${EditingBayTokens.minTouch}',
          );
          expect(
            size.height,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$key height ${size.height} < ${EditingBayTokens.minTouch}',
          );
        }
      },
    );

    testWidgets(
      'T4: black/white presets, custom RGB, out-of-range rejection & remove preserve all 15 legacy Keys',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        session.professional.bindNleDocument(_threeClips());
        session.selectClip('clip-0');

        await _pumpControls(tester, session);

        for (final key in const [
          'inspector-dip-section',
          'inspector-dip-pair',
          'inspector-dip-state',
          'inspector-dip-preset-black',
          'inspector-dip-preset-white',
          'inspector-dip-swatch',
          'inspector-dip-rgb-r',
          'inspector-dip-rgb-g',
          'inspector-dip-rgb-b',
          'inspector-dip-before',
          'inspector-dip-after',
          'inspector-dip-apply',
          'inspector-dip-remove',
        ]) {
          expect(find.byKey(Key(key)), findsOneWidget, reason: 'missing $key');
        }

        // Custom RGB [12, 128, 240]
        await tester.enterText(find.byKey(const Key('inspector-dip-rgb-r')), '12');
        await tester.enterText(find.byKey(const Key('inspector-dip-rgb-g')), '128');
        await tester.enterText(find.byKey(const Key('inspector-dip-rgb-b')), '240');
        await _tapKey(tester, 'inspector-dip-apply');

        expect(find.byKey(const Key('inspector-dip-status')), findsOneWidget);
        expect(
          tester.widget<Text>(find.byKey(const Key('inspector-dip-state'))).data,
          contains('12, 128, 240'),
        );

        // Out-of-range RGB refuses inline via inspector-dip-error
        await tester.enterText(find.byKey(const Key('inspector-dip-rgb-r')), '300');
        await _tapKey(tester, 'inspector-dip-apply');
        expect(find.byKey(const Key('inspector-dip-error')), findsOneWidget);
        expect(
          tester.widget<Text>(find.byKey(const Key('inspector-dip-error'))).data,
          contains('UNSUPPORTED_EDIT_TECHNIQUE'),
        );

        // Remove transition restores badge to 未添加
        await _tapKey(tester, 'inspector-dip-remove');
        expect(
          find.descendant(
            of: find.byKey(const Key('inspector-dip-status-badge')),
            matching: find.text('未添加'),
          ),
          findsOneWidget,
        );
      },
    );

    test('T5: static Web-safe & UI redline guard on inspector_dip_to_color_controls.dart', () {
      final src = File('lib/inspector_dip_to_color_controls.dart').readAsStringSync();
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
        expect(src.contains(banned), isFalse, reason: 'Found banned token: $banned');
      }
      expect(src.contains('EditingBayTokens.surface'), isTrue);
      expect(src.contains('EditingBayTokens.minTouch'), isTrue);
      expect(src.contains('Clip.antiAlias'), isTrue);
      expect(src.contains("Key('inspector-dip-status-badge')"), isTrue);
    });
  });
}
