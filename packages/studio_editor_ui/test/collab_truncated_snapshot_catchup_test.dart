import 'package:flutter_test/flutter_test.dart';
import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/ai_project_writeback.dart';
import 'package:studio_editor_ui/collab_edit_panel.dart';

EditorCollabEditController _controller() {
  final port = MemoryProjectCommandPort(
    ProjectDocument.empty(
      namespace: Namespace('studio', 'local', 'snap'),
      projectId: 'snap',
      title: 'Snap',
    ),
  );
  return EditorCollabEditController(
    port: ProjectCommandCollabPort(port),
    deviceId: 'joiner',
  );
}

void main() {
  test('joiner catch-up keeps truncated inline snapshot and follows retained tail',
      () async {
    final controller = _controller();
    final calls = <int>[];
    controller.attachPeerSync(
      catchUp: (since) async {
        calls.add(since);
        if (since == 0) {
          return [
            {
              'type': 'sync.snapshot',
              'snapshot': {'id': 'snap-1', 'title': 'truncated-state'},
              'retainedFromSeq': 5,
            },
          ];
        }
        return [
          {
            'type': 'sync.event',
            'seq': 5,
            'kind': 'proposalAvailable',
            'refs': {'proposalId': 'after-snapshot'},
          },
        ];
      },
      fetchById: (id) async => null,
    );

    await controller.pullCatchUpGaps();
    expect(controller.catchUpHistoryTruncated, isTrue);
    expect(controller.truncatedCatchUpSnapshot?['id'], 'snap-1');
    expect(calls, [0, 4]);
    expect(controller.remoteInbox, isEmpty);
    expect(controller.project.title, 'Snap');
  });

  test('joiner catch-up keeps page-level snapshot ref instead of dropping it',
      () async {
    final controller = _controller();
    controller.attachPeerSync(
      catchUp: (since) async {
        return [
          {
            'type': 'sync.snapshot.ref',
            'snapshotId': 'snap-big',
            'retainedFromSeq': 3,
          },
        ];
      },
    );
    await controller.pullCatchUpGaps();
    expect(controller.catchUpHistoryTruncated, isTrue);
    expect(controller.truncatedCatchUpSnapshotRef?['snapshotId'], 'snap-big');
    expect(controller.remoteInbox, isEmpty);
  });
}
