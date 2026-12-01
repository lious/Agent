import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/qa_erase_workbench_panel.dart';
import 'package:studio_qa_loop/studio_qa_loop.dart';

Widget _host({
  required EditorQaLoopController qa,
  required EditorEraseSessionController erase,
}) => MaterialApp(
  theme: ThemeData(splashFactory: NoSplash.splashFactory),
  home: Scaffold(
    body: SingleChildScrollView(
      child: QaAndEraseWorkbenchPanel(qa: qa, erase: erase),
    ),
  ),
);

Future<void> _pump(
  WidgetTester tester, {
  required EditorQaLoopController qa,
  required EditorEraseSessionController erase,
}) async {
  tester.view.physicalSize = const Size(800, 2000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(_host(qa: qa, erase: erase));
}

Future<void> _expand(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('qa-erase-workbench-panel')));
  await tester.tap(find.byKey(const Key('qa-erase-workbench-panel')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('panel shows the planned/partial honesty badge', (tester) async {
    final qa = EditorQaLoopController();
    final erase = EditorEraseSessionController();
    addTearDown(qa.dispose);
    addTearDown(erase.dispose);
    await _pump(tester, qa: qa, erase: erase);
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
  });

  testWidgets('QA evaluate lists proposals and accept is undoable', (
    tester,
  ) async {
    final qa = EditorQaLoopController();
    final erase = EditorEraseSessionController();
    addTearDown(qa.dispose);
    addTearDown(erase.dispose);
    await _pump(tester, qa: qa, erase: erase);
    await _expand(tester);
    await tester.ensureVisible(find.byKey(const Key('qa-evaluate')));
    await tester.tap(find.byKey(const Key('qa-evaluate')));
    await tester.pumpAndSettle();
    expect(qa.coordinator.lastReport, isNotNull);
    expect(qa.coordinator.lastReport!.proposals, isNotEmpty);
    final loudness = qa.coordinator.lastReport!.proposals.firstWhere(
      (p) => p.kind == QaIssueKind.loudnessCeiling,
    );
    await tester.ensureVisible(find.byKey(Key('qa-accept-${loudness.id}')));
    await tester.tap(find.byKey(Key('qa-accept-${loudness.id}')));
    await tester.pumpAndSettle();
    expect(qa.coordinator.snapshot.audio.single.truePeakDbtpMilli, -1000);
    await tester.ensureVisible(find.byKey(const Key('qa-undo')));
    await tester.tap(find.byKey(const Key('qa-undo')));
    await tester.pumpAndSettle();
    expect(qa.coordinator.snapshot.audio.single.truePeakDbtpMilli, 500);
  });

  testWidgets('locked-caption accept is refused in the workbench', (
    tester,
  ) async {
    final qa = EditorQaLoopController();
    final erase = EditorEraseSessionController();
    addTearDown(qa.dispose);
    addTearDown(erase.dispose);
    await _pump(tester, qa: qa, erase: erase);
    await _expand(tester);
    await tester.tap(find.byKey(const Key('qa-evaluate')));
    await tester.pumpAndSettle();
    final locked = qa.coordinator.lastReport!.proposals.firstWhere(
      (p) => p.mutatesLockedCaption,
    );
    await tester.ensureVisible(find.byKey(Key('qa-accept-${locked.id}')));
    await tester.tap(find.byKey(Key('qa-accept-${locked.id}')));
    await tester.pumpAndSettle();
    expect(qa.lastError, isA<Object>());
    expect(qa.lastError.toString(), contains('QA_LOCKED_CAPTION_PROTECTED'));
  });

  testWidgets('erase review gate and single-transaction accept', (
    tester,
  ) async {
    final qa = EditorQaLoopController();
    final erase = EditorEraseSessionController();
    addTearDown(qa.dispose);
    addTearDown(erase.dispose);
    await _pump(tester, qa: qa, erase: erase);
    await _expand(tester);
    await tester.ensureVisible(find.byKey(const Key('erase-propose-smart')));
    await tester.tap(find.byKey(const Key('erase-propose-smart')));
    await tester.pumpAndSettle();
    expect(erase.engine.staged, isNotNull);
    expect(erase.proposeSmartMaskInvoked, isFalse);
    await tester.tap(find.byKey(const Key('erase-accept')));
    await tester.pumpAndSettle();
    expect(erase.engine.committed, isFalse);
    expect(erase.lastError.toString(), contains('ERASE_REVIEW_REQUIRED'));
    await tester.tap(find.byKey(const Key('erase-review')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('erase-accept')));
    await tester.pumpAndSettle();
    expect(erase.engine.committed, isTrue);
    expect(find.byKey(const Key('erase-committed')), findsOneWidget);
    await tester.tap(find.byKey(const Key('erase-undo')));
    await tester.pumpAndSettle();
    expect(erase.engine.committed, isFalse);
  });
}
