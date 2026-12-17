import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/ai_project_writeback.dart';
import 'package:studio_editor_ui/collab_edit_panel.dart';

ProjectDocument _empty() => ProjectDocument.empty(
  namespace: Namespace('studio', 'local', 'test'),
  projectId: 'demo-project',
  title: 'Untitled',
);

CaptionCue _cue(String id, int start, int dur, String text) =>
    CaptionCue(id, TimeRange(Q.of(start), Q.of(dur)), text);

void main() {
  testWidgets('panel shows lease, auto-merge, conflict, and accept-local', (
    tester,
  ) async {
    final port = MemoryProjectCommandPort(_empty());
    final controller = EditorCollabEditController(
      port: ProjectCommandCollabPort(port),
      deviceId: 'linux-desktop',
      deviceLabel: 'Linux desktop',
    );
    controller.acquireLease();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(splashFactory: NoSplash.splashFactory),
        home: Scaffold(
          body: SingleChildScrollView(
            child: CollabEditPanel(controller: controller),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('collab-edit-panel')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('collab-lease-status')), findsOneWidget);
    expect(find.textContaining('Writer lease held by linux-desktop'), findsOneWidget);

    await controller.submitIntent(
      UpsertCaptionsIntent([_cue('cue-a', 0, 2, 'Local')]),
      proposalId: 'prop-local',
      idempotencyKey: 'key-local',
    );
    await tester.pump();
    expect(controller.revision, BigInt.one);
    expect(find.byKey(const Key('collab-last-outcome')), findsOneWidget);

    final remote = EditProposal(
      proposalId: 'prop-remote',
      idempotencyKey: 'key-remote',
      actorDeviceId: 'web-browser',
      actorKind: CollabActorKind.editor,
      baseRevision: BigInt.zero,
      clock: LogicalClock(2, 'web-browser'),
      intent: UpsertCaptionsIntent([_cue('cue-b', 1, 2, 'Remote')]),
    );
    await controller.ingestRemote(remote);
    await tester.pump();
    expect(controller.conflicts, hasLength(1));
    expect(find.byKey(const Key('collab-conflict-row-prop-remote')), findsOneWidget);

    final acceptLocal = find.byKey(const Key('collab-accept-local-prop-remote'));
    await tester.ensureVisible(acceptLocal);
    await tester.pumpAndSettle();
    await tester.tap(acceptLocal);
    await tester.pumpAndSettle();
    expect(controller.conflicts, isEmpty);
    expect(captionsOf(controller.project).single.text, 'Local');
    expect(controller.manualEditingAvailable, isTrue);
  });

  testWidgets('accept remote and undo stay on the official command stack', (
    tester,
  ) async {
    final port = MemoryProjectCommandPort(_empty());
    final controller = EditorCollabEditController(
      port: ProjectCommandCollabPort(port),
      deviceId: 'web-browser',
    );
    controller.acquireLease();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(splashFactory: NoSplash.splashFactory),
        home: Scaffold(
          body: SingleChildScrollView(
            child: CollabEditPanel(controller: controller),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('collab-edit-panel')));
    await tester.pumpAndSettle();

    await controller.submitIntent(
      UpsertCaptionsIntent([_cue('cue-a', 0, 2, 'Local')]),
      proposalId: 'prop-local',
      idempotencyKey: 'key-local',
    );
    await controller.ingestRemote(
      EditProposal(
        proposalId: 'prop-remote',
        idempotencyKey: 'key-remote',
        actorDeviceId: 'linux-desktop',
        actorKind: CollabActorKind.editor,
        baseRevision: BigInt.zero,
        clock: LogicalClock(3, 'linux-desktop'),
        intent: UpsertCaptionsIntent([_cue('cue-a', 0, 2, 'Remote')]),
      ),
    );
    await tester.pump();
    final acceptRemote = find.byKey(const Key('collab-accept-remote-prop-remote'));
    await tester.ensureVisible(acceptRemote);
    await tester.pumpAndSettle();
    await tester.tap(acceptRemote);
    await tester.pumpAndSettle();
    expect(captionsOf(controller.project).single.text, 'Remote');
    await controller.undo();
    await tester.pump();
    expect(captionsOf(controller.project).single.text, 'Local');
    await controller.redo();
    await tester.pump();
    expect(captionsOf(controller.project).single.text, 'Remote');
  });
}
