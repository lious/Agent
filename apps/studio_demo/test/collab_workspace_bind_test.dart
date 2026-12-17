import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:studio_editor_ui/collab_session_bind.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/studio_editor_ui.dart';
import 'package:studio_peer_io/sidecar_store.dart';
import 'package:studio_sdk/studio_sdk.dart';

void main() {
  test('desktop bind uses WorkspaceProjectCommandPort + file ledger sidecar',
      () async {
    final root = Directory.systemTemp.createTempSync('studio-demo-collab-bind-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    // GH Actions Flutter sqlite3 binaries are not the pinned approved
    // provenance (SQLITE_RUNTIME_NOT_APPROVED). Local box keeps strict check.
    final workspace = StudioWorkspace.open(
      profile: AppProfile(
        appId: 'studio_demo',
        region: 'local',
        features: {'project.metadata'},
      ),
      databasePath: '${root.path}/db.sqlite',
      tenantId: 'local',
      workspaceId: 'default',
      allowUnqualifiedSqliteForDevelopment:
          Platform.environment['CI'] == 'true',
    );
    addTearDown(workspace.close);
    expect(workspace.projectId, 'demo-project');

    final ledgerStore = CollabLedgerFileStore(Directory('${root.path}/sidecars'));
    final collabNs = workspace.peerStorageScope;

    Future<CollabSessionBinding> bind(CreationDraft draft) async {
      workspace.openOrCreateProject(projectId: draft.id, title: draft.title);
      final port =
          ProjectCommandCollabPort(WorkspaceProjectCommandPort(workspace));
      final existing = await ledgerStore.read(collabNs, draft.id);
      final ledger = CollabLedger(
        namespace: collabNs,
        projectId: draft.id,
        onFlush: ledgerStore.write,
      );
      if (existing != null) ledger.restore(existing);
      return CollabSessionBinding(
        port: port,
        ledger: ledger,
        ledgerPersisted: true,
      );
    }

    final draft = CreationDraft(
      id: 'user-draft-9',
      title: 'User draft',
      kind: CreationDraftKind.video,
      updatedAt: DateTime.utc(2026, 12, 8),
      project: const {'clips': <dynamic>[], 'tracks': <dynamic>[]},
    );
    final binding = await bind(draft);
    expect(workspace.projectId, 'user-draft-9');
    expect(binding.port.current.projectId, 'user-draft-9');
    expect(binding.ledgerPersisted, isTrue);
    expect(binding.ledger!.isPersistedBacking, isTrue);

    // Rename via workspace port and confirm durable project, not demo-project.
    final renamed = await WorkspaceProjectCommandPort(workspace).edit(
      const RenameProject('Collab title'),
      expectedRevision: workspace.current.revision,
    );
    expect(renamed.title, 'Collab title');
    expect(workspace.projectId, isNot('demo-project'));

    binding.ledger!.upsertProposal(
      proposal: EditProposal(
        proposalId: 'p-demo',
        idempotencyKey: 'idem-demo',
        actorDeviceId: 'desktop',
        actorKind: CollabActorKind.editor,
        baseRevision: renamed.revision,
        clock: LogicalClock.zero('desktop'),
        intent: const RenameTitleIntent('Collab title'),
      ),
      lifecycle: ProposalLifecycle.pending,
    );
    await binding.ledger!.flushIfNeeded(force: true);
    final restored = await ledgerStore.read(collabNs, 'user-draft-9');
    expect(restored, isNotNull);
    expect(restored!.proposals.containsKey('p-demo'), isTrue);

    // Re-open same draft id restores ledger without touching store user_version.
    final again = await bind(draft);
    expect(again.ledger!.proposalBodyById('p-demo'), isNotNull);
  });
}
