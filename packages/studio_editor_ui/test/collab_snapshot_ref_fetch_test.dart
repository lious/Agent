import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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
  test('joiner fetches snapshot ref body and does not inbox it as a proposal',
      () async {
    final controller = _controller();
    addTearDown(controller.dispose);
    controller.truncatedCatchUpSnapshotRef = {
      'type': 'sync.snapshot.ref',
      'snapshotId': 'snap-big',
      'retainedFromSeq': 8,
    };
    final body = utf8.encode(jsonEncode({'id': 'snap-big', 'title': 'truncated-state'}));
    controller.fetchSnapshotById = (id, chunkIndex, transferId) async {
      expect(id, 'snap-big');
      return {
        'type': 'sync.snapshot.chunk',
        'snapshotId': id,
        'chunkIndex': 0,
        'chunkCount': 1,
        'transferId': 'transfer-1',
        'base64': base64.encode(body),
      };
    };
    await controller.fetchTruncatedSnapshotRef();
    expect(controller.truncatedCatchUpSnapshot?['title'], 'truncated-state');
    expect(controller.remoteInbox, isEmpty);
  });

  test('receiver discards when later chunkCount differs from first', () async {
    final controller = _controller();
    addTearDown(controller.dispose);
    controller.truncatedCatchUpSnapshotRef = {
      'type': 'sync.snapshot.ref',
      'snapshotId': 'snap-big',
      'retainedFromSeq': 8,
    };
    final part0 = utf8.encode('{"id":"snap-big","title":"');
    final part1 = utf8.encode('truncated-state"}');
    controller.fetchSnapshotById = (id, chunkIndex, transferId) async {
      if (chunkIndex == 0) {
        return {
          'type': 'sync.snapshot.chunk',
          'snapshotId': id,
          'chunkIndex': 0,
          'chunkCount': 2,
          'transferId': 'transfer-1',
          'base64': base64.encode(part0),
        };
      }
      return {
        'type': 'sync.snapshot.chunk',
        'snapshotId': id,
        'chunkIndex': 1,
        'chunkCount': 1, // differs from first
        'transferId': 'transfer-1',
        'base64': base64.encode(part1),
      };
    };
    await controller.fetchTruncatedSnapshotRef();
    expect(controller.truncatedCatchUpSnapshot, isNull);
    expect(controller.remoteInbox, isEmpty);
  });

  test('receiver discards on snapshotId chunkIndex or transferId mismatch',
      () async {
    Future<void> runMismatch({
      required Map<String, Object?> Function(int index) second,
    }) async {
      final controller = _controller();
      addTearDown(controller.dispose);
      controller.truncatedCatchUpSnapshotRef = {
        'type': 'sync.snapshot.ref',
        'snapshotId': 'snap-big',
        'retainedFromSeq': 2,
      };
      controller.fetchSnapshotById = (id, chunkIndex, transferId) async {
        if (chunkIndex == 0) {
          return {
            'type': 'sync.snapshot.chunk',
            'snapshotId': id,
            'chunkIndex': 0,
            'chunkCount': 2,
            'transferId': 'transfer-1',
            'base64': base64.encode(utf8.encode('{"a":')),
          };
        }
        return second(chunkIndex);
      };
      await controller.fetchTruncatedSnapshotRef();
      expect(controller.truncatedCatchUpSnapshot, isNull);
    }

    await runMismatch(
      second: (_) => {
        'type': 'sync.snapshot.chunk',
        'snapshotId': 'other',
        'chunkIndex': 1,
        'chunkCount': 2,
        'transferId': 'transfer-1',
        'base64': base64.encode(utf8.encode('1}')),
      },
    );
    await runMismatch(
      second: (_) => {
        'type': 'sync.snapshot.chunk',
        'snapshotId': 'snap-big',
        'chunkIndex': 9,
        'chunkCount': 2,
        'transferId': 'transfer-1',
        'base64': base64.encode(utf8.encode('1}')),
      },
    );
    await runMismatch(
      second: (_) => {
        'type': 'sync.snapshot.chunk',
        'snapshotId': 'snap-big',
        'chunkIndex': 1,
        'chunkCount': 2,
        'transferId': 'transfer-other',
        'base64': base64.encode(utf8.encode('1}')),
      },
    );
  });

  testWidgets('panel labels truncated snapshot as not applied edit',
      (tester) async {
    final controller = _controller();
    addTearDown(controller.dispose);
    controller.truncatedCatchUpSnapshot = {
      'id': 'snap-1',
      'title': 'truncated-state',
    };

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

    expect(find.byKey(const Key('collab-truncated-snapshot-status')), findsOneWidget);
    expect(find.text('截断历史的快照'), findsOneWidget);
    expect(find.text('这是截断前的协作状态，不是已应用的编辑。'), findsOneWidget);
    expect(controller.remoteInbox, isEmpty);
  });

  testWidgets('panel says body not fetched when only ref is present',
      (tester) async {
    final controller = _controller();
    addTearDown(controller.dispose);
    controller.truncatedCatchUpSnapshotRef = {
      'type': 'sync.snapshot.ref',
      'snapshotId': 'snap-big',
    };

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

    expect(find.byKey(const Key('collab-truncated-snapshot-status')), findsOneWidget);
    expect(find.text('正文尚未取回。这不是已应用的编辑。'), findsOneWidget);
  });
}
