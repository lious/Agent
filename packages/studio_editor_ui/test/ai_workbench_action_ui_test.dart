import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/ai_workbench_actions.dart';
import 'package:studio_editor_ui/model_pack_manager.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_model_install/studio_model_install_catalog.dart';

final class _ScriptedRunner implements EditorAiActionRunner {
  _ScriptedRunner({this.throwCode, this.holdForCancel = false});

  EditorAiActionOutcome? outcome;
  String? throwCode;
  final bool holdForCancel;
  var calls = 0;
  final requests = <EditorAiActionRequest>[];

  @override
  Future<EditorAiActionOutcome> run(
    EditorAiActionRequest request, {
    required Future<void> cancelled,
  }) async {
    calls++;
    requests.add(request);
    if (holdForCancel) {
      await cancelled;
      return EditorAiActionOutcome(
        capabilityId: request.capabilityId,
        status: EditorAiActionStatus.canceled,
        summary: 'Scripted cancel',
        runnerInvoked: true,
      );
    }
    if (throwCode != null) {
      throw StudioException(throwCode!);
    }
    return outcome ??
        EditorAiActionOutcome(
          capabilityId: request.capabilityId,
          status: EditorAiActionStatus.succeeded,
          summary: 'Scripted success',
          artifactPath: '/tmp/studio-ai-action-out',
          networkRequestCount: 0,
          licenseStatus: 'unknown',
          licenseDisposition: 'allow_with_warning',
          runnerInvoked: true,
        );
  }
}

Widget _host(EditorAiActionController controller) => MaterialApp(
  home: Scaffold(
    body: SingleChildScrollView(
      child: Column(
        children: [
          ModelPackManagerPanel(controller: controller.catalog),
          AiWorkbenchActionPanel(controller: controller),
        ],
      ),
    ),
  ),
);

Future<void> _openActions(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('ai-workbench-action-panel')));
  await tester.tap(find.byKey(const Key('ai-workbench-action-panel')));
  await tester.pumpAndSettle();
}

void main() {
  test('missing pack refuses immediately with MODEL_NOT_INSTALLED and 0 runner calls', () async {
    final runner = _ScriptedRunner();
    final catalog = EditorModelCatalogController();
    final actions = EditorAiActionController(catalog: catalog, runner: runner);
    await actions.run('asrSubtitles');
    expect(runner.calls, 0);
    expect(actions.status, EditorAiActionStatus.failed);
    expect(actions.outcome?.refusalCode, modelNotInstalled);
    expect(actions.outcome?.runnerInvoked, isFalse);
    expect(actions.manualEditingAvailable, isTrue);
    expect(actions.outcome?.manualEditingAvailable, isTrue);
    expect(actions.outcome?.networkRequestCount, 0);
    expect(actions.runnerInvocationCount, 0);
  });

  test('unready pack refuses with MODEL_PACK_NOT_READY and 0 runner calls', () async {
    final runner = _ScriptedRunner();
    final catalog = EditorModelCatalogController(
      packStatuses: {packWhisperBase: ModelPackUiStatus.installed},
    );
    final actions = EditorAiActionController(catalog: catalog, runner: runner);
    await actions.run('asrSubtitles');
    expect(runner.calls, 0);
    expect(actions.outcome?.refusalCode, modelPackNotReady);
    expect(actions.manualEditingAvailable, isTrue);
  });

  test('gated SFX refuses with GATED_TOKEN_REQUIRED and 0 runner calls', () async {
    final runner = _ScriptedRunner();
    final catalog = EditorModelCatalogController();
    final actions = EditorAiActionController(catalog: catalog, runner: runner);
    await actions.run('localSfxGated');
    expect(runner.calls, 0);
    expect(actions.outcome?.refusalCode, gatedTokenRequired);
    expect(actions.manualEditingAvailable, isTrue);
  });

  test('Web runner fails closed with LOCAL_RUNTIME_UNAVAILABLE', () async {
    final catalog = EditorModelCatalogController(
      packStatuses: {packWhisperBase: ModelPackUiStatus.ready},
    );
    final actions = EditorAiActionController(
      catalog: catalog,
      runner: const LocalRuntimeUnavailableRunner(),
    );
    await actions.run('asrSubtitles');
    expect(actions.status, EditorAiActionStatus.failed);
    expect(actions.outcome?.refusalCode, localRuntimeUnavailable);
    expect(actions.outcome?.runnerInvoked, isTrue);
    expect(actions.outcome?.networkRequestCount, 0);
    expect(actions.manualEditingAvailable, isTrue);
    expect(actions.runnerInvocationCount, 1);
  });

  test('ready pack transitions idle -> running -> succeeded', () async {
    final held = Completer<EditorAiActionOutcome>();
    final runner = _HoldUntilCompleteRunner(held);
    final catalog = EditorModelCatalogController(
      packStatuses: {packWhisperBase: ModelPackUiStatus.ready},
    );
    final actions = EditorAiActionController(catalog: catalog, runner: runner);
    expect(actions.status, EditorAiActionStatus.idle);
    final future = actions.run('asrSubtitles', inputPath: '/tmp/sample.wav');
    expect(actions.status, EditorAiActionStatus.running);
    expect(runner.calls, 1);
    held.complete(
      const EditorAiActionOutcome(
        capabilityId: 'asrSubtitles',
        status: EditorAiActionStatus.succeeded,
        summary: 'Scripted transcript',
        artifactPath: '/tmp/studio-asr.srt',
        licenseStatus: 'unknown',
        licenseDisposition: 'allow_with_warning',
        runnerInvoked: true,
      ),
    );
    await future;
    expect(actions.status, EditorAiActionStatus.succeeded);
    expect(actions.outcome?.artifactPath, '/tmp/studio-asr.srt');
    expect(actions.outcome?.networkRequestCount, 0);
    expect(actions.outcome?.licenseStatus, 'unknown');
    expect(actions.outcome?.licenseDisposition, 'allow_with_warning');
    expect(actions.manualEditingAvailable, isTrue);
    actions.clear();
    expect(actions.status, EditorAiActionStatus.idle);
    expect(actions.outcome, isNull);
  });

  test('cancel completes a running action without a late success', () async {
    final runner = _ScriptedRunner(holdForCancel: true);
    final catalog = EditorModelCatalogController(
      packStatuses: {packDemucsHtdemucs: ModelPackUiStatus.ready},
    );
    final actions = EditorAiActionController(catalog: catalog, runner: runner);
    final future = actions.run('audioStemSplit', inputPath: '/tmp/mix.wav');
    expect(actions.status, EditorAiActionStatus.running);
    actions.cancel();
    await future;
    expect(actions.status, EditorAiActionStatus.canceled);
    expect(actions.outcome?.status, EditorAiActionStatus.canceled);
    expect(actions.manualEditingAvailable, isTrue);
    expect(runner.calls, 1);
  });

  test('runner failure is recorded and retry is available', () async {
    final runner = _ScriptedRunner(throwCode: 'MODEL_ABI_UNVERIFIED');
    final catalog = EditorModelCatalogController(
      packStatuses: {packWhisperBase: ModelPackUiStatus.ready},
    );
    final actions = EditorAiActionController(catalog: catalog, runner: runner);
    await actions.run('asrSubtitles', inputPath: '/tmp/sample.wav');
    expect(actions.status, EditorAiActionStatus.failed);
    expect(actions.outcome?.refusalCode, 'MODEL_ABI_UNVERIFIED');
    expect(actions.manualEditingAvailable, isTrue);
    runner.throwCode = null;
    runner.outcome = const EditorAiActionOutcome(
      capabilityId: 'asrSubtitles',
      status: EditorAiActionStatus.succeeded,
      summary: 'Retry ok',
      runnerInvoked: true,
    );
    await actions.run('asrSubtitles', inputPath: '/tmp/sample.wav');
    expect(actions.status, EditorAiActionStatus.succeeded);
    expect(runner.calls, 2);
  });

  testWidgets('panel refuses missing, unready, and gated packs with 0 runner calls', (
    tester,
  ) async {
    final runner = _ScriptedRunner();
    final catalog = EditorModelCatalogController(
      packStatuses: {packWhisperBase: ModelPackUiStatus.installed},
    );
    final actions = EditorAiActionController(catalog: catalog, runner: runner);
    await tester.pumpWidget(_host(actions));
    await _openActions(tester);
    expect(find.byKey(const Key('ai-action-manual-edit')), findsOneWidget);
    expect(find.textContaining('Manual editing available: true'), findsWidgets);

    await tester.ensureVisible(find.byKey(const Key('ai-action-run-imageSmartMask')));
    await tester.tap(find.byKey(const Key('ai-action-run-imageSmartMask')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ai-action-banner')), findsOneWidget);
    expect(find.textContaining(modelNotInstalled), findsWidgets);
    expect(runner.calls, 0);

    await tester.ensureVisible(find.byKey(const Key('ai-action-run-asrSubtitles')));
    await tester.tap(find.byKey(const Key('ai-action-run-asrSubtitles')));
    await tester.pumpAndSettle();
    expect(find.textContaining(modelPackNotReady), findsWidgets);
    expect(runner.calls, 0);

    await tester.ensureVisible(find.byKey(const Key('ai-action-run-localSfxGated')));
    await tester.tap(find.byKey(const Key('ai-action-run-localSfxGated')));
    await tester.pumpAndSettle();
    expect(find.textContaining(gatedTokenRequired), findsWidgets);
    expect(find.textContaining('Status: failed'), findsOneWidget);
    expect(find.textContaining('allow_with_warning'), findsWidgets);
    expect(runner.calls, 0);
    expect(actions.manualEditingAvailable, isTrue);
  });

  testWidgets('Web unavailable runner shows LOCAL_RUNTIME_UNAVAILABLE', (
    tester,
  ) async {
    final catalog = EditorModelCatalogController(
      packStatuses: {packWhisperBase: ModelPackUiStatus.ready},
    );
    final actions = EditorAiActionController(
      catalog: catalog,
      runner: const LocalRuntimeUnavailableRunner(),
    );
    await tester.pumpWidget(_host(actions));
    await _openActions(tester);
    await tester.ensureVisible(find.byKey(const Key('ai-action-run-asrSubtitles')));
    await tester.tap(find.byKey(const Key('ai-action-run-asrSubtitles')));
    await tester.pumpAndSettle();
    expect(find.textContaining(localRuntimeUnavailable), findsWidgets);
    expect(find.textContaining('Status: failed'), findsOneWidget);
    expect(find.textContaining('networkRequestCount=0'), findsOneWidget);
    expect(find.textContaining('Manual editing available: true'), findsWidgets);
  });

  testWidgets('ready pack run shows license warning and success, then clear', (
    tester,
  ) async {
    final held = Completer<EditorAiActionOutcome>();
    final runner = _HoldUntilCompleteRunner(held);
    final catalog = EditorModelCatalogController(
      packStatuses: {packWhisperBase: ModelPackUiStatus.ready},
    );
    final actions = EditorAiActionController(catalog: catalog, runner: runner);
    await tester.pumpWidget(_host(actions));
    await _openActions(tester);
    await tester.ensureVisible(find.byKey(const Key('ai-action-license-banner')));
    expect(find.textContaining('allow_with_warning'), findsWidgets);
    await tester.enterText(
      find.byKey(const Key('ai-action-input')),
      '/tmp/sample.wav',
    );
    await tester.ensureVisible(find.byKey(const Key('ai-action-run-asrSubtitles')));
    await tester.tap(find.byKey(const Key('ai-action-run-asrSubtitles')));
    await tester.pump();
    expect(find.textContaining('Status: running'), findsOneWidget);
    held.complete(
      const EditorAiActionOutcome(
        capabilityId: 'asrSubtitles',
        status: EditorAiActionStatus.succeeded,
        summary: 'Scripted transcript',
        artifactPath: '/tmp/studio-asr.srt',
        licenseStatus: 'unknown',
        licenseDisposition: 'allow_with_warning',
        runnerInvoked: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Status: succeeded'), findsOneWidget);
    expect(find.textContaining('artifact=/tmp/studio-asr.srt'), findsOneWidget);
    expect(find.textContaining('networkRequestCount=0'), findsOneWidget);
    expect(find.textContaining('licenseStatus=unknown'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('ai-action-clear')));
    await tester.tap(find.byKey(const Key('ai-action-clear')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Status: idle'), findsOneWidget);
    expect(find.byKey(const Key('ai-action-banner')), findsNothing);
    expect(find.textContaining('Manual editing available: true'), findsWidgets);
  });

  testWidgets('cancel button stops a running action', (tester) async {
    final runner = _ScriptedRunner(holdForCancel: true);
    final catalog = EditorModelCatalogController(
      packStatuses: {packDemucsHtdemucs: ModelPackUiStatus.ready},
    );
    final actions = EditorAiActionController(catalog: catalog, runner: runner);
    await tester.pumpWidget(_host(actions));
    await _openActions(tester);
    await tester.ensureVisible(find.byKey(const Key('ai-action-run-audioStemSplit')));
    await tester.tap(find.byKey(const Key('ai-action-run-audioStemSplit')));
    await tester.pump();
    expect(find.textContaining('Status: running'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('ai-action-cancel')));
    await tester.tap(find.byKey(const Key('ai-action-cancel')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Status: canceled'), findsOneWidget);
    expect(find.textContaining('Manual editing available: true'), findsWidgets);
  });

  testWidgets('failure banner stays honest and editing stays unblocked', (
    tester,
  ) async {
    final runner = _ScriptedRunner(throwCode: 'AI_ACTION_FAILED');
    final catalog = EditorModelCatalogController(
      packStatuses: {packWhisperBase: ModelPackUiStatus.ready},
    );
    final actions = EditorAiActionController(catalog: catalog, runner: runner);
    await tester.pumpWidget(_host(actions));
    await _openActions(tester);
    await tester.ensureVisible(find.byKey(const Key('ai-action-run-asrSubtitles')));
    await tester.tap(find.byKey(const Key('ai-action-run-asrSubtitles')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Status: failed'), findsOneWidget);
    expect(find.textContaining('AI_ACTION_FAILED'), findsWidgets);
    expect(find.textContaining('Manual editing available: true'), findsWidgets);
    expect(find.byKey(const Key('ai-action-retry')), findsOneWidget);
  });

  testWidgets('offline multimodal ingest capability is visible and stays editable', (
    tester,
  ) async {
    final runner = _ScriptedRunner();
    final catalog = EditorModelCatalogController();
    final actions = EditorAiActionController(catalog: catalog, runner: runner);
    expect(catalog.preflight('offlineMultimodalIngest').ready, isTrue);
    expect(catalog.preflight('offlineMultimodalIngest').manualEditingAvailable, isTrue);
    await tester.pumpWidget(_host(actions));
    await _openActions(tester);
    await tester.ensureVisible(
      find.byKey(const Key('ai-action-run-offlineMultimodalIngest')),
    );
    expect(
      find.byKey(const Key('ai-action-row-offlineMultimodalIngest')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('ai-action-run-offlineMultimodalIngest')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ai-action-banner')), findsOneWidget);
    expect(find.textContaining('Status: succeeded'), findsOneWidget);
    expect(find.textContaining('succeeded'), findsWidgets);
    expect(actions.outcome?.refusalCode, isNot(localRuntimeUnavailable));
    expect(find.textContaining('Manual editing available: true'), findsWidgets);
    expect(runner.calls, 1);
  });

}

final class _HoldUntilCompleteRunner implements EditorAiActionRunner {
  _HoldUntilCompleteRunner(this.held);
  final Completer<EditorAiActionOutcome> held;
  var calls = 0;

  @override
  Future<EditorAiActionOutcome> run(
    EditorAiActionRequest request, {
    required Future<void> cancelled,
  }) async {
    calls++;
    return held.future;
  }
}
