import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/ai_project_writeback.dart';
import 'package:studio_editor_ui/collab_edit_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

ProjectDocument _emptyProject() => ProjectDocument.empty(
      namespace: Namespace('studio', 'local', 'test'),
      projectId: 'x15-project',
      title: 'Untitled',
    );

CaptionCue _cue(String id, int start, int dur, String text) =>
    CaptionCue(id, TimeRange(Q.of(start), Q.of(dur)), text);

Widget _wrapPanel(
  EditorCollabEditController controller, {
  bool persisted = false,
  bool usingMemoryPort = false,
}) {
  return MaterialApp(
    theme: ThemeData(splashFactory: NoSplash.splashFactory),
    home: Scaffold(
      body: SingleChildScrollView(
        child: CollabEditPanel(
          controller: controller,
          persisted: persisted,
          usingMemoryPort: usingMemoryPort,
        ),
      ),
    ),
  );
}

Future<void> _seedConflict(
  EditorCollabEditController controller, {
  String remoteId = 'prop-remote-b',
  String cueId = 'cue-a',
  int start = 0,
  String text = 'Remote B',
  int clockTick = 2,
}) async {
  await controller.ingestRemote(
    EditProposal(
      proposalId: remoteId,
      idempotencyKey: 'idem-$remoteId',
      actorDeviceId: 'web-peer',
      actorKind: CollabActorKind.editor,
      baseRevision: BigInt.zero,
      clock: LogicalClock(clockTick, 'web-peer'),
      intent: UpsertCaptionsIntent([_cue(cueId, start, 2, text)]),
    ),
  );
}

void main() {
  testWidgets(
    'T1: dark layering, status badge 3-state transitions, legacy Keys & 1-step Undo/Redo',
    (tester) async {
      final port = MemoryProjectCommandPort(_emptyProject());
      final controller = EditorCollabEditController(
        port: ProjectCommandCollabPort(port),
        deviceId: 'linux-desktop',
        deviceLabel: 'Linux desktop',
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrapPanel(controller, persisted: true));
      // ExpansionTile stays collapsed by default (compatibility with existing tests).
      expect(find.byKey(const Key('collab-lease-status')), findsNothing);
      await tester.tap(find.byKey(const Key('collab-edit-panel')));
      await tester.pumpAndSettle();

      // State 1: no lease -> 只读待租约
      expect(find.byKey(const Key('collab-edit-status-badge')), findsOneWidget);
      expect(find.text('只读待租约'), findsOneWidget);
      expect(find.byKey(const Key('collab-persistence-status')), findsOneWidget);
      expect(find.byKey(const Key('collab-sync-path')), findsOneWidget);
      expect(find.byKey(const Key('collab-submit-local')), findsOneWidget);
      expect(find.byKey(const Key('collab-receive-remote')), findsOneWidget);
      expect(find.byKey(const Key('collab-lease-status')), findsOneWidget);
      expect(find.byKey(const Key('collab-revision')), findsOneWidget);
      expect(find.byKey(const Key('collab-pending-count')), findsOneWidget);

      // State 2: acquire lease -> 持有写租约
      await tester.tap(find.byKey(const Key('collab-lease-toggle')));
      await tester.pumpAndSettle();
      expect(find.text('持有写租约'), findsOneWidget);
      expect(
        find.textContaining('Writer lease held by linux-desktop'),
        findsOneWidget,
      );

      // Submit local & ingest conflicting remote -> 有冲突 1
      await controller.submitIntent(
        UpsertCaptionsIntent([_cue('cue-a', 0, 2, 'Local')]),
        proposalId: 'prop-local',
        idempotencyKey: 'idem-local',
      );
      await _seedConflict(
        controller,
        remoteId: 'prop-remote-1',
        text: 'Remote',
        clockTick: 3,
      );
      await tester.pumpAndSettle();
      expect(find.text('有冲突 1'), findsOneWidget);
      expect(
        find.byKey(const Key('collab-conflict-row-prop-remote-1')),
        findsOneWidget,
      );

      // Accept remote -> 1-step Undo / Redo remains on official command stack
      final acceptRemote =
          find.byKey(const Key('collab-accept-remote-prop-remote-1'));
      await tester.ensureVisible(acceptRemote);
      await tester.pumpAndSettle();
      await tester.tap(acceptRemote);
      await tester.pumpAndSettle();
      expect(controller.conflicts, isEmpty);
      expect(find.text('持有写租约'), findsOneWidget);
      expect(
        captionsOf(controller.project).any((c) => c.text == 'Remote'),
        isTrue,
      );

      await controller.undo();
      await tester.pump();
      expect(captionsOf(controller.project).single.text, 'Local');
      await controller.redo();
      await tester.pump();
      expect(
        captionsOf(controller.project).any((c) => c.text == 'Remote'),
        isTrue,
      );
    },
  );

  testWidgets(
    'T2: 3 >=48x48dp filter chips (all/conflicts/sync) and in-place empty state',
    (tester) async {
      final port = MemoryProjectCommandPort(_emptyProject());
      final controller = EditorCollabEditController(
        port: ProjectCommandCollabPort(port),
        deviceId: 'linux-desktop',
      );
      controller.acquireLease();
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrapPanel(controller));
      await tester.tap(find.byKey(const Key('collab-edit-panel')));
      await tester.pumpAndSettle();

      for (final key in const [
        Key('collab-filter-all'),
        Key('collab-filter-conflicts'),
        Key('collab-filter-sync'),
      ]) {
        final size = tester.getSize(find.byKey(key));
        expect(size.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        expect(size.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
      }

      // No conflicts -> filtering to conflicts shows honest in-place empty state
      await tester.tap(find.byKey(const Key('collab-filter-conflicts')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('collab-filter-empty')), findsOneWidget);
      expect(find.byKey(const Key('collab-sync-path')), findsNothing);

      // Seed conflict -> conflict row appears and empty state disappears
      await controller.submitIntent(
        UpsertCaptionsIntent([_cue('cue-a', 0, 2, 'Local')]),
        proposalId: 'prop-local',
        idempotencyKey: 'idem-local',
      );
      await _seedConflict(controller, remoteId: 'prop-remote-x');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('collab-filter-empty')), findsNothing);
      expect(
        find.byKey(const Key('collab-conflict-row-prop-remote-x')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('collab-lease-status')), findsNothing);

      // Switch to sync -> hides conflict rows, shows lease & sync
      await tester.tap(find.byKey(const Key('collab-filter-sync')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('collab-conflict-row-prop-remote-x')),
        findsNothing,
      );
      expect(find.byKey(const Key('collab-lease-status')), findsOneWidget);
      expect(find.byKey(const Key('collab-sync-path')), findsOneWidget);

      // Switch back to all -> both visible
      await tester.tap(find.byKey(const Key('collab-filter-all')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('collab-conflict-row-prop-remote-x')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('collab-lease-status')), findsOneWidget);
    },
  );

  testWidgets(
    'T3: deterministic collab summary copy, 5 honesty locks, and auto-reset receipt badge',
    (tester) async {
      String? copiedText;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            final args = call.arguments as Map<dynamic, dynamic>;
            copiedText = args['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
      });

      final port = MemoryProjectCommandPort(_emptyProject());
      final controller = EditorCollabEditController(
        port: ProjectCommandCollabPort(port),
        deviceId: 'linux-desktop',
        deviceLabel: 'Linux Bay',
      );
      controller.acquireLease();
      addTearDown(controller.dispose);

      await controller.submitIntent(
        UpsertCaptionsIntent([_cue('cue-a', 0, 2, 'Local')]),
        proposalId: 'prop-local',
        idempotencyKey: 'idem-local',
      );
      await _seedConflict(
        controller,
        remoteId: 'prop-z',
        text: 'Remote Z',
        clockTick: 2,
      );
      await _seedConflict(
        controller,
        remoteId: 'prop-a',
        text: 'Remote A',
        clockTick: 3,
      );

      final s1 = CollabEditPanel.buildDeterministicCollabSummary(
        controller: controller,
        persisted: true,
        usingMemoryPort: false,
      );
      final s2 = CollabEditPanel.buildDeterministicCollabSummary(
        controller: controller,
        persisted: true,
        usingMemoryPort: false,
      );
      expect(s1, equals(s2));
      expect(s1.indexOf('prop-a'), lessThan(s1.indexOf('prop-z')));
      for (final lock in const [
        'directRtcAvailable=false',
        'sixPlatformVerified=false',
        'previewExportConsistent=false',
        'i023Closed=false',
        'physicalPresentationVerified=false',
      ]) {
        expect(s1, contains(lock));
      }

      await tester.pumpWidget(_wrapPanel(controller, persisted: true));
      await tester.tap(find.byKey(const Key('collab-edit-panel')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('collab-copied-badge')), findsNothing);
      await tester.tap(find.byKey(const Key('collab-copy-summary')));
      await tester.pumpAndSettle();
      expect(copiedText, equals(s1));
      expect(find.byKey(const Key('collab-copied-badge')), findsOneWidget);

      // Auto-reset on filter switch
      await tester.tap(find.byKey(const Key('collab-filter-sync')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('collab-copied-badge')), findsNothing);

      // Copy again, then auto-reset on controller change (releaseLease)
      await tester.tap(find.byKey(const Key('collab-copy-summary')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('collab-copied-badge')), findsOneWidget);

      controller.releaseLease();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('collab-copied-badge')), findsNothing);
    },
  );

  testWidgets(
    'T4: three viewports (1280x800, 390x844, 844x390) zero overflow and >=48x48dp touch targets',
    (tester) async {
      for (final viewport in const [
        Size(1280, 800),
        Size(390, 844),
        Size(844, 390),
      ]) {
        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final port = MemoryProjectCommandPort(_emptyProject());
        final controller = EditorCollabEditController(
          port: ProjectCommandCollabPort(port),
          deviceId: 'mobile-peer',
          deviceLabel: 'Mobile Peer',
        );
        controller.acquireLease();
        controller.truncatedCatchUpSnapshotRef = <String, Object?>{
          'type': 'sync.snapshot.ref',
          'retainedFromSeq': 10,
        };
        await controller.submitIntent(
          UpsertCaptionsIntent([_cue('cue-a', 0, 2, 'Local')]),
          proposalId: 'prop-local',
          idempotencyKey: 'idem-local',
        );
        await _seedConflict(controller, remoteId: 'prop-vp');

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          _wrapPanel(controller, persisted: false, usingMemoryPort: true),
        );
        await tester.tap(find.byKey(const Key('collab-edit-panel')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        for (final key in const [
          Key('collab-filter-all'),
          Key('collab-filter-conflicts'),
          Key('collab-filter-sync'),
          Key('collab-copy-summary'),
          Key('collab-submit-button'),
          Key('collab-receive-button'),
          Key('collab-lease-toggle'),
          Key('collab-accept-local-prop-vp'),
          Key('collab-accept-remote-prop-vp'),
          Key('collab-rebase-prop-vp'),
          Key('collab-manual-merge-prop-vp'),
        ]) {
          final finder = find.byKey(key);
          expect(finder, findsOneWidget, reason: 'Missing $key on $viewport');
          final size = tester.getSize(finder);
          expect(
            size.width,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$key width < 48 on $viewport',
          );
          expect(
            size.height,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$key height < 48 on $viewport',
          );
        }

        controller.dispose();
      }
    },
  );

  test('T5: static Web-safe & redline guard on collab_edit_panel.dart', () {
    final source = File('lib/collab_edit_panel.dart').readAsStringSync();
    final codeOnly = source
        .split('\n')
        .where((line) => !line.trimLeft().startsWith('//'))
        .join('\n');

    expect(codeOnly, contains('EditingBayTokens'));
    for (final forbidden in [
      'dart:io',
      'dart:ffi',
      'dart:html',
      'dart:isolate',
      'package:flutter/material.dart',
      'package:studio_sdk/studio_sdk.dart',
      'Color(0x',
      'showDialog',
      'AlertDialog',
      'showModalBottomSheet',
      'DateTime.now',
      'Timer.',
    ]) {
      expect(
        codeOnly.contains(forbidden),
        isFalse,
        reason: 'Forbidden token found: $forbidden',
      );
    }
    expect(RegExp(r'\bDialog\b').hasMatch(codeOnly), isFalse);
  });
}
