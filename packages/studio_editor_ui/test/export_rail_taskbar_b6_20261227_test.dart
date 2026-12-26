import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/background_task_center_panel.dart';
import 'package:studio_editor_ui/background_task_pipeline_panel.dart';
import 'package:studio_editor_ui/export_rail_taskbar.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart' as exchange;

const _presetIds = ['h264', 'prores', 'webm', 'audioOnly'];
const _jobActions = ['开始', '暂停', '恢复', '取消', '重试'];

Finder _mergeAncestor(Finder f) =>
    find.ancestor(of: f, matching: find.byType(MergeSemantics));

Finder _jobAction(String jobId, String label) => find.descendant(
  of: find.byKey(Key('pro-queue-job-$jobId')),
  matching: find.widgetWithText(TextButton, label),
);

void _expectTouch(WidgetTester tester, Finder f, String reason) {
  final size = tester.getSize(f);
  expect(
    size.width,
    greaterThanOrEqualTo(EditingBayTokens.minTouch),
    reason: 'width $reason',
  );
  expect(
    size.height,
    greaterThanOrEqualTo(EditingBayTokens.minTouch),
    reason: 'height $reason',
  );
}

void _expectButtonSemantics(
  WidgetTester tester,
  Finder f,
  String reason, {
  bool enabled = true,
}) {
  expect(_mergeAncestor(f), findsWidgets, reason: 'no MergeSemantics: $reason');
  final flags = tester.getSemantics(f).flagsCollection;
  expect(flags.isButton, isTrue, reason: 'not a button: $reason');
  expect(
    flags.isEnabled,
    enabled ? Tristate.isTrue : Tristate.isFalse,
    reason: 'enabled mismatch: $reason',
  );
}

bool _isLive(WidgetTester tester, Finder f) =>
    tester.getSemantics(f).flagsCollection.isLiveRegion;

Widget _app(Widget child) => MaterialApp(
  theme: EditingBayTokens.themeData(),
  home: Scaffold(body: child),
);

Widget _exportRail(ProfessionalWorkbenchController c) => _app(
  Align(
    alignment: Alignment.centerRight,
    child: SizedBox(
      width: 420,
      child: ProfessionalExportRail(
        controller: c,
        onChanged: c.session.refreshUi,
        onClose: () {},
        onOpenDelivery: () {},
      ),
    ),
  ),
);

Widget _taskBar(ProfessionalWorkbenchController c) => _app(
  Align(
    alignment: Alignment.bottomCenter,
    child: ProfessionalTaskBar(
      controller: c,
      onOpenExport: () {},
      initiallyExpanded: true,
    ),
  ),
);

void main() {
  group('Slice B6: ExportRailTaskbar CapCut polish', () {
    test('T1: six honesty locks and zero-clock deterministic summary across empty, queued and stale states', () {
      expect(
        ProfessionalRenderQueueCore.permanentHonestyLocks,
        const <String, bool>{
          'subtitleBurnInActive': false,
          'defaultLimiterEnabled': false,
          'previewExportConsistent': false,
          'verifiedOnCloudLinuxOnly': true,
          'sixPlatformVerified': false,
          'directRtcAvailable': false,
        },
      );
      expect(ProfessionalRenderQueueCore.permanentHonestyLocks, hasLength(6));

      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final c = ProfessionalWorkbenchController(s);

      final empty = ProfessionalRenderQueueCore.buildDeterministicSummaryText(
        c,
      );
      expect(
        empty,
        ProfessionalRenderQueueCore.buildDeterministicSummaryText(c),
      );
      expect(empty, contains('totalCount=0'));
      expect(empty, contains('staleCount=0'));
      for (final e
          in ProfessionalRenderQueueCore.permanentHonestyLocks.entries) {
        expect(empty, contains('${e.key}=${e.value}'));
      }

      final id = c.enqueue(exchange.ExportPreset.h264);
      final queued = ProfessionalRenderQueueCore.buildDeterministicSummaryText(
        c,
      );
      expect(queued, contains('totalCount=1'));
      expect(queued, contains('queuedCount=1'));
      expect(queued, isNot(empty));
      expect(
        queued,
        ProfessionalRenderQueueCore.buildDeterministicSummaryText(c),
      );

      s.setClipGain(s.clips.first.id, -3.0);
      expect(s.staleExportJobIds, contains(id));
      final stale = ProfessionalRenderQueueCore.buildDeterministicSummaryText(
        c,
      );
      expect(stale, contains('totalCount=1'));
      expect(stale, contains('staleCount=1'));
      expect(stale, isNot(queued));
      for (final status in exchange.RenderJobStatus.values) {
        expect(stale, contains('${status.name}Count='));
      }
    });

    testWidgets(
      'T2: preset enqueue, run, per-job actions and delivery-check open are >=48dp merged buttons; legacy keys and labels stay',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final semantics = tester.ensureSemantics();

        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        final c = ProfessionalWorkbenchController(s);

        await tester.pumpWidget(_exportRail(c));
        await tester.pumpAndSettle();

        for (final p in _presetIds) {
          final f = find.byKey(Key('pro-queue-enqueue-$p'));
          expect(f, findsOneWidget, reason: p);
          expect(find.text('入队 $p'), findsOneWidget);
          _expectTouch(tester, f, 'enqueue $p');
          _expectButtonSemantics(tester, f, 'enqueue $p');
        }
        final run = find.byKey(const Key('pro-queue-run'));
        expect(find.text('执行队列'), findsOneWidget);
        _expectTouch(tester, run, 'run');
        _expectButtonSemantics(tester, run, 'run');

        final delivery = find.byKey(const Key('pro-delivery-check-open'));
        expect(find.text('交付检查'), findsOneWidget);
        _expectTouch(tester, delivery, 'delivery');
        _expectButtonSemantics(tester, delivery, 'delivery');

        await tester.tap(find.byKey(const Key('pro-queue-enqueue-h264')));
        await tester.pumpAndSettle();
        expect(c.queue.jobs, hasLength(1));
        final jobId = c.queue.jobs.single.id;

        for (final label in _jobActions) {
          final f = _jobAction(jobId, label);
          expect(f, findsOneWidget, reason: label);
          _expectTouch(tester, f, label);
          _expectButtonSemantics(tester, f, label);
        }

        // Existing behavior still works through the wrapped buttons.
        await tester.tap(_jobAction(jobId, '暂停'));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.byType(Dialog), findsNothing);
        semantics.dispose();
      },
    );

    testWidgets(
      'T3: capability, results, job status labels, burn honesty chips and task-bar summary are liveRegion; cards and shells are anti-aliased Material on EditingBayTokens',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final semantics = tester.ensureSemantics();

        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        final c = ProfessionalWorkbenchController(s);
        final id = c.enqueue(exchange.ExportPreset.h264);

        await tester.pumpWidget(_exportRail(c));
        await tester.pumpAndSettle();

        expect(
          _isLive(tester, find.byKey(const Key('pro-queue-capability'))),
          isTrue,
        );
        expect(
          _isLive(tester, find.byKey(Key('pro-queue-job-label-$id'))),
          isTrue,
        );

        final card = tester.widget(find.byKey(Key('pro-queue-job-$id')));
        expect(card, isA<Material>());
        final cardMaterial = card as Material;
        expect(cardMaterial.clipBehavior, Clip.antiAlias);
        expect(cardMaterial.color, const Color(EditingBayTokens.surfaceRaised));
        final shape = cardMaterial.shape;
        expect(shape, isA<RoundedRectangleBorder>());
        final rounded = shape! as RoundedRectangleBorder;
        expect(
          rounded.borderRadius,
          BorderRadius.circular(EditingBayTokens.cardRadius),
        );
        expect(rounded.side.color, const Color(EditingBayTokens.hairline));

        final rail = tester.widget<Material>(
          find.byKey(const Key('pro-export-rail')),
        );
        expect(rail.clipBehavior, Clip.antiAlias);
        expect(rail.color, const Color(EditingBayTokens.surface));

        // Stale label switches key and stays live.
        s.setClipGain(s.clips.first.id, -3.0);
        s.refreshUi();
        await tester.pumpAndSettle();
        expect(find.byKey(Key('pro-queue-job-stale-$id')), findsOneWidget);
        expect(
          _isLive(tester, find.byKey(Key('pro-queue-job-stale-$id'))),
          isTrue,
        );

        // Results note: seed a recorded job result (no encoder run needed).
        c.jobResults[id] = const exchange.RenderExecutionResult(
          outputPath: 'b6-out.mp4',
          cacheHit: false,
          durationUs: 1000000,
        );
        s.refreshUi();
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('pro-queue-results')), findsOneWidget);
        expect(
          _isLive(tester, find.byKey(const Key('pro-queue-results'))),
          isTrue,
        );

        // Burn honesty chips.
        await tester.tap(find.byKey(const Key('pro-export-caption-burn')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('pro-export-burn-unwired')),
          findsOneWidget,
        );
        expect(
          _isLive(tester, find.byKey(const Key('pro-export-burn-unwired'))),
          isTrue,
        );
        s.captionBurnWebLibassMissing = true;
        s.refreshUi();
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('pro-export-burn-web-fail')),
          findsOneWidget,
        );
        expect(
          _isLive(tester, find.byKey(const Key('pro-export-burn-web-fail'))),
          isTrue,
        );

        // Delivery check panel shell.
        await tester.pumpWidget(
          _app(
            ProfessionalDeliveryCheckPanel(
              controller: c,
              onClose: () {},
              onBackToExport: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        final delivery = tester.widget<Material>(
          find.byKey(const Key('pro-delivery-check-panel')),
        );
        expect(delivery.clipBehavior, Clip.antiAlias);
        expect(delivery.color, const Color(EditingBayTokens.surface));

        // Task bar shell and status summary.
        await tester.pumpWidget(_taskBar(c));
        await tester.pumpAndSettle();
        final bar = tester.widget<Material>(
          find.byKey(const Key('pro-task-bar')),
        );
        expect(bar.clipBehavior, Clip.antiAlias);
        expect(bar.color, const Color(EditingBayTokens.surfaceRaised));
        final summaryText = formatTaskBarPillSummary(buildTaskCenterSummary(c));
        final summaryFinder = find.descendant(
          of: find.byKey(const Key('pro-task-bar-toggle-center')),
          matching: find.text(summaryText),
        );
        expect(summaryFinder, findsOneWidget);
        expect(_isLive(tester, summaryFinder), isTrue);
        semantics.dispose();
      },
    );

    testWidgets(
      'T4: task-bar tabs and open-export are >=48dp merged buttons with selected semantics; switching to pipeline works',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final semantics = tester.ensureSemantics();

        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        final c = ProfessionalWorkbenchController(s);

        await tester.pumpWidget(_taskBar(c));
        await tester.pumpAndSettle();

        const summaryTab = Key('m4-taskbar-tab-summary');
        const pipelineTab = Key('m4-taskbar-tab-pipeline');
        const openExport = Key('pro-task-bar-open-export');
        for (final k in const [summaryTab, pipelineTab, openExport]) {
          expect(find.byKey(k), findsOneWidget, reason: '$k');
          _expectTouch(tester, find.byKey(k), '$k');
          _expectButtonSemantics(tester, find.byKey(k), '$k');
        }
        expect(find.text('队列摘要'), findsOneWidget);
        expect(find.text('管线依赖详情'), findsOneWidget);

        Tristate selected(Key k) =>
            tester.getSemantics(find.byKey(k)).flagsCollection.isSelected;
        expect(selected(summaryTab), Tristate.isTrue);
        expect(selected(pipelineTab), Tristate.isFalse);
        expect(find.byType(BackgroundTaskCenterPanel), findsOneWidget);

        await tester.tap(find.byKey(pipelineTab));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(selected(summaryTab), Tristate.isFalse);
        expect(selected(pipelineTab), Tristate.isTrue);
        expect(find.byType(BackgroundTaskPipelinePanel), findsOneWidget);
        expect(find.byType(BackgroundTaskCenterPanel), findsNothing);

        await tester.tap(find.byKey(summaryTab));
        await tester.pumpAndSettle();
        expect(selected(summaryTab), Tristate.isTrue);
        expect(find.byType(BackgroundTaskCenterPanel), findsOneWidget);
        expect(find.byType(AlertDialog), findsNothing);
        semantics.dispose();
      },
    );

    testWidgets(
      'T5: caption burn switch only shows an honesty hint and never burns; library source keeps red lines',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        final c = ProfessionalWorkbenchController(s);
        final id = c.enqueue(exchange.ExportPreset.h264);

        await tester.pumpWidget(_exportRail(c));
        await tester.pumpAndSettle();
        expect(s.captionBurnEnabled, isFalse);
        expect(find.byKey(const Key('pro-export-burn-unwired')), findsNothing);

        await tester.tap(find.byKey(const Key('pro-export-caption-burn')));
        await tester.pumpAndSettle();
        expect(s.captionBurnEnabled, isTrue);
        expect(
          find.byKey(const Key('pro-export-burn-unwired')),
          findsOneWidget,
        );
        expect(find.text('字幕烧录尚未接通，不会假装已烧录'), findsOneWidget);
        expect(s.captionBurnExecutionWired, isFalse);
        expect(c.jobResults[id], isNull);
        expect(c.queue.jobs.single.status, exchange.RenderJobStatus.queued);
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.byType(Dialog), findsNothing);

        await tester.tap(find.byKey(const Key('pro-export-caption-burn')));
        await tester.pumpAndSettle();
        expect(s.captionBurnEnabled, isFalse);
        expect(find.byKey(const Key('pro-export-burn-unwired')), findsNothing);

        final src = File('lib/export_rail_taskbar.dart').readAsStringSync();
        for (final forbidden in const [
          "import 'dart:io'",
          "import 'dart:ffi'",
          "import 'dart:isolate'",
          "import 'dart:html'",
          'package:flutter/material.dart',
          'Color(0x',
          'showDialog',
          'AlertDialog',
          'SimpleDialog',
          'showModalBottomSheet',
          'DateTime.now',
          'Timer.',
        ]) {
          expect(src.contains(forbidden), isFalse, reason: forbidden);
        }
        expect(
          src.contains("import 'package:material_ui/material_ui.dart';"),
          isTrue,
        );
        expect(src.contains('panelSurface'), isFalse);
        expect(src.contains('borderSubtle'), isFalse);
      },
    );
  });
}
