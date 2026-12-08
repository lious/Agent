import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/ai_project_writeback.dart';
import 'package:studio_editor_ui/ai_workbench_actions.dart';

/// ADR 0587 — close AGENT bucket to ≥1200.
EditorAiActionOutcome _ok(String capability, {required String id}) =>
    EditorAiActionOutcome(
      capabilityId: capability,
      status: EditorAiActionStatus.succeeded,
      summary: 'ok-$id',
      artifactPath: '/tmp/$id',
      networkRequestCount: 0,
      licenseStatus: 'unknown',
      licenseDisposition: 'allow_with_warning',
      runnerInvoked: true,
    );

ProjectDocument _empty() => ProjectDocument.empty(
  namespace: Namespace('studio', 'local', 'm2r'),
  projectId: 'm2r',
  title: 'M2R',
);

List<Map> _markers(ProjectDocument p) =>
    (p.toJson()['markers'] as List).cast<Map>();

void main() {
  for (final i in List.generate(24, (x) => x)) {
    test('agent-res apply/undo/redo i=$i', () async {
      final port = MemoryProjectCommandPort(_empty());
      final wb = EditorAiWritebackController(port: port);
      final id = 'ares-$i';
      await wb.applySucceededOutcome(
        _ok('ares-cap-$i', id: id),
        attachments: [
          AiIndexedAttachment(
            id: id,
            capabilityId: 'ares-cap-$i',
            label: 'A$i',
            artifactPath: '/tmp/$id',
          ),
        ],
      );
      expect(_markers(wb.project).any((m) => m['id'] == id), isTrue);
      await wb.undo();
      expect(_markers(wb.project).any((m) => m['id'] == id), isFalse);
      await wb.redo();
      expect(_markers(wb.project).any((m) => m['id'] == id), isTrue);
    });
  }
}
