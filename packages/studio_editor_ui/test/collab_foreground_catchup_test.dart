import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/ai_project_writeback.dart';
import 'package:studio_editor_ui/collab_edit_panel.dart';
import 'package:studio_editor_ui/collab_peer_sync_bridge.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';

void main() {
  testWidgets(
      'foreground resume requests one gap catch-up and does not apply queued proposals',
      (tester) async {
    final bridge = CollabPeerSyncBridge();
    await tester.pumpWidget(
      StudioDesktopShellApp(
        kindOverride: StudioPlatformUxKind.linuxDesktop,
        drafts: CreationDraftsController(seed: const []),
        initialWidth: 1280,
        peerSyncBridge: bridge,
      ),
    );
    await tester.pumpAndSettle();
    final state = tester.state<StudioDesktopShellAppState>(
      find.byType(StudioDesktopShellApp),
    );
    final collab = state.controllers.collab;
    final queued = collab.session.proposalFromIntent(
      intent: const RenameTitleIntent('Queued remote'),
      proposalId: 'queued-remote',
      idempotencyKey: 'idem-queued-remote',
    );
    collab.enqueueRemote(queued);

    var catchUps = 0;
    collab.attachPeerSync(
      catchUp: (since) async {
        catchUps++;
        return [
          {
            'type': 'sync.event',
            'seq': since + 1,
            'kind': 'proposalAvailable',
            'refs': {'proposalId': 'queued-remote'},
          },
        ];
      },
      fetchById: (id) async => queued,
    );
    final titleBefore = collab.project.title;
    final revisionBefore = collab.project.revision;

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(catchUps, 0);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump();

    expect(catchUps, 1);
    expect(collab.remoteInbox, hasLength(1));
    expect(collab.remoteInbox.single.proposalId, 'queued-remote');
    expect(collab.project.title, titleBefore);
    expect(collab.project.revision, revisionBefore);
  });

  test('confirmed live seq advances watermark only when contiguous', () {
    final port = MemoryProjectCommandPort(
      ProjectDocument.empty(
        namespace: Namespace('studio', 'local', 'fg'),
        projectId: 'fg',
        title: 'Fg',
      ),
    );
    final controller = EditorCollabEditController(
      port: ProjectCommandCollabPort(port),
      deviceId: 'joiner',
    );
    controller.noteConfirmedSyncSeq(1);
    expect(controller.lastCatchUpSeq, 1);
    controller.noteConfirmedSyncSeq(3);
    expect(controller.lastCatchUpSeq, 1);
    controller.noteConfirmedSyncSeq(2);
    expect(controller.lastCatchUpSeq, 2);
  });
}
