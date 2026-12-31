import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/qa_erase_workbench_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_qa_loop/studio_qa_loop.dart';

Widget _host({
  required EditorQaLoopController qa,
  required EditorEraseSessionController erase,
}) => MaterialApp(
  theme: EditingBayTokens.themeData(),
  home: Scaffold(
    body: SingleChildScrollView(
      child: QaAndEraseWorkbenchPanel(qa: qa, erase: erase),
    ),
  ),
);

Future<void> _pumpViewport(
  WidgetTester tester, {
  required Size size,
  required EditorQaLoopController qa,
  required EditorEraseSessionController erase,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(_host(qa: qa, erase: erase));
}

Future<void> _expand(WidgetTester tester) async {
  final panel = find.byKey(const Key('qa-erase-workbench-panel'));
  await tester.ensureVisible(panel);
  await tester.tap(panel);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'T1: live status badge transitions and permanent honesty locks stay intact',
    (tester) async {
      final qa = EditorQaLoopController();
      final erase = EditorEraseSessionController();
      addTearDown(qa.dispose);
      addTearDown(erase.dispose);

      await _pumpViewport(
        tester,
        size: const Size(1280, 800),
        qa: qa,
        erase: erase,
      );

      final badgeFinder = find.byKey(const Key('qa-erase-status-badge'));
      expect(badgeFinder, findsOneWidget);
      expect(
        find.descendant(of: badgeFinder, matching: find.text('Idle')),
        findsOneWidget,
      );

      await _expand(tester);
      expect(find.byKey(const Key('qa-erase-honesty-badge')), findsOneWidget);
      expect(
        find.text('code-layer QA & erase wiring / I-035 planned, I-045 partial'),
        findsOneWidget,
      );
      expect(qa.i035Claimed, isFalse);
      expect(qa.autoPassEnabled, isFalse);
      expect(erase.i045Claimed, isFalse);
      expect(erase.proposeSmartMaskInvoked, isFalse);

      await tester.ensureVisible(find.byKey(const Key('qa-evaluate')));
      await tester.tap(find.byKey(const Key('qa-evaluate')));
      await tester.pumpAndSettle();
      final count = qa.coordinator.lastReport!.proposals.length;
      expect(
        find.descendant(
          of: badgeFinder,
          matching: find.text('QA · $count proposals'),
        ),
        findsOneWidget,
      );

      await tester.ensureVisible(find.byKey(const Key('erase-propose-brush')));
      await tester.tap(find.byKey(const Key('erase-propose-brush')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: badgeFinder, matching: find.text('Erase staged')),
        findsOneWidget,
      );

      // Ungated accept must fail-closed and flip badge to Refused.
      await tester.ensureVisible(find.byKey(const Key('erase-accept')));
      await tester.tap(find.byKey(const Key('erase-accept')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: badgeFinder, matching: find.text('Refused')),
        findsOneWidget,
      );

      // Review clears error and shows Erase reviewed.
      await tester.ensureVisible(find.byKey(const Key('erase-review')));
      await tester.tap(find.byKey(const Key('erase-review')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: badgeFinder, matching: find.text('Erase reviewed')),
        findsOneWidget,
      );

      // Accept after review commits and shows Erase committed.
      await tester.ensureVisible(find.byKey(const Key('erase-accept')));
      await tester.tap(find.byKey(const Key('erase-accept')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: badgeFinder,
          matching: find.text('Erase committed'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'T2: QA proposals render as Material cards with locked-caption refusal and undoable accept',
    (tester) async {
      final qa = EditorQaLoopController();
      final erase = EditorEraseSessionController();
      addTearDown(qa.dispose);
      addTearDown(erase.dispose);

      await _pumpViewport(
        tester,
        size: const Size(390, 844),
        qa: qa,
        erase: erase,
      );
      await _expand(tester);
      await tester.ensureVisible(find.byKey(const Key('qa-evaluate')));
      await tester.tap(find.byKey(const Key('qa-evaluate')));
      await tester.pumpAndSettle();

      final proposals = qa.coordinator.lastReport!.proposals;
      final locked = proposals.firstWhere((p) => p.mutatesLockedCaption);
      final loudness = proposals.firstWhere(
        (p) => p.kind == QaIssueKind.loudnessCeiling,
      );

      // Proposal card must be a Material widget (no ListTile.trailing squeeze).
      final lockedCard = find.byKey(Key('qa-proposal-${locked.id}'));
      expect(lockedCard, findsOneWidget);
      expect(
        tester.widget<Material>(lockedCard).shape,
        isA<RoundedRectangleBorder>().having(
          (r) => r.side.color,
          'locked caption border',
          const Color(EditingBayTokens.statusWarn),
        ),
      );

      await tester.ensureVisible(find.byKey(Key('qa-accept-${locked.id}')));
      await tester.tap(find.byKey(Key('qa-accept-${locked.id}')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('qa-error')), findsOneWidget);
      expect(qa.lastError.toString(), contains('QA_LOCKED_CAPTION_PROTECTED'));
      expect(find.byType(Dialog), findsNothing);

      await tester.ensureVisible(find.byKey(Key('qa-accept-${loudness.id}')));
      await tester.tap(find.byKey(Key('qa-accept-${loudness.id}')));
      await tester.pumpAndSettle();
      expect(qa.coordinator.snapshot.audio.single.truePeakDbtpMilli, -1000);

      await tester.ensureVisible(find.byKey(const Key('qa-undo')));
      await tester.tap(find.byKey(const Key('qa-undo')));
      await tester.pumpAndSettle();
      expect(qa.coordinator.snapshot.audio.single.truePeakDbtpMilli, 500);
    },
  );

  testWidgets(
    'T3: erase gate enforces review before accept with semantic Material frames and undo',
    (tester) async {
      final qa = EditorQaLoopController();
      final erase = EditorEraseSessionController();
      addTearDown(qa.dispose);
      addTearDown(erase.dispose);

      await _pumpViewport(
        tester,
        size: const Size(1280, 800),
        qa: qa,
        erase: erase,
      );
      await _expand(tester);

      await tester.ensureVisible(find.byKey(const Key('erase-lock')));
      await tester.tap(find.byKey(const Key('erase-lock')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('erase-propose-smart')));
      await tester.tap(find.byKey(const Key('erase-propose-smart')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('erase-staged')), findsOneWidget);
      expect(erase.proposeSmartMaskInvoked, isFalse);

      await tester.ensureVisible(find.byKey(const Key('erase-accept')));
      await tester.tap(find.byKey(const Key('erase-accept')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('erase-error')), findsOneWidget);
      expect(erase.lastError.toString(), contains('ERASE_REVIEW_REQUIRED'));

      await tester.ensureVisible(find.byKey(const Key('erase-review')));
      await tester.tap(find.byKey(const Key('erase-review')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('erase-accept')));
      await tester.tap(find.byKey(const Key('erase-accept')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('erase-committed')), findsOneWidget);
      expect(erase.engine.committed, isTrue);

      await tester.ensureVisible(find.byKey(const Key('erase-undo')));
      await tester.tap(find.byKey(const Key('erase-undo')));
      await tester.pumpAndSettle();
      expect(erase.engine.committed, isFalse);
      expect(find.byType(Dialog), findsNothing);
    },
  );

  testWidgets(
    'T4: three viewports (1280x800, 390x844, 844x390) zero overflow and >=48x48dp touch targets',
    (tester) async {
      final errors = <FlutterErrorDetails>[];
      final previousOnError = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = previousOnError);

      for (final size in const [
        Size(1280, 800),
        Size(390, 844),
        Size(844, 390),
      ]) {
        final qa = EditorQaLoopController();
        final erase = EditorEraseSessionController();
        addTearDown(qa.dispose);
        addTearDown(erase.dispose);

        await _pumpViewport(tester, size: size, qa: qa, erase: erase);
        await _expand(tester);
        await tester.ensureVisible(find.byKey(const Key('qa-evaluate')));
        await tester.tap(find.byKey(const Key('qa-evaluate')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const Key('erase-propose-polygon')));
        await tester.tap(find.byKey(const Key('erase-propose-polygon')));
        await tester.pumpAndSettle();

        final staticKeys = const [
          Key('qa-evaluate'),
          Key('qa-undo'),
          Key('erase-lock'),
          Key('erase-propose-brush'),
          Key('erase-propose-polygon'),
          Key('erase-propose-smart'),
          Key('erase-review'),
          Key('erase-accept'),
          Key('erase-reject'),
          Key('erase-undo'),
        ];
        for (final key in staticKeys) {
          final rect = tester.getSize(find.byKey(key));
          expect(
            rect.width,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$key width < 48dp on $size',
          );
          expect(
            rect.height,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$key height < 48dp on $size',
          );
        }

        for (final proposal in qa.coordinator.lastReport!.proposals) {
          for (final key in [
            Key('qa-accept-${proposal.id}'),
            Key('qa-reject-${proposal.id}'),
          ]) {
            final rect = tester.getSize(find.byKey(key));
            expect(
              rect.width,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$key width < 48dp on $size',
            );
            expect(
              rect.height,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$key height < 48dp on $size',
            );
          }
        }
      }

      expect(
        errors.where((e) => e.toString().contains('overflowed')),
        isEmpty,
        reason: 'Unexpected RenderFlex overflow: $errors',
      );
    },
  );

  test('T5: static Web-safe, EditingBayTokens and UI redline guard', () {
    final source = File('lib/qa_erase_workbench_panel.dart').readAsStringSync();
    final codeLines = source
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
      'showDialog',
      'AlertDialog',
      'SimpleDialog',
      'showModalBottomSheet',
      'DateTime.now',
      'Timer.',
    ]) {
      expect(
        codeLines.contains(forbidden),
        isFalse,
        reason: 'Forbidden token found in qa_erase_workbench_panel.dart: $forbidden',
      );
    }

    expect(codeLines.contains('EditingBayTokens.minTouch'), isTrue);
    expect(codeLines.contains('EditingBayPalette.of(context)'), isTrue);
    expect(codeLines.contains('palette.surface'), isTrue);
    expect(codeLines.contains('palette.surfaceRaised'), isTrue);
    expect(codeLines.contains('palette.accent'), isTrue);
    expect(codeLines.contains('palette.statusError'), isTrue);
    expect(codeLines.contains('palette.statusWarn'), isTrue);
    expect(codeLines.contains('palette.statusOk'), isTrue);
  });
}
