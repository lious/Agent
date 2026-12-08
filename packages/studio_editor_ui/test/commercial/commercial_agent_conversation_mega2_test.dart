import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/ai_project_writeback.dart';
import 'package:studio_editor_ui/ai_workbench_actions.dart';
import 'package:studio_editor_ui/creation_drafts.dart';

/// ADR 0587 — mega2 agent matrices toward 1200.
EditorAiActionOutcome _ok(
  String capability, {
  String summary = 'ok',
  String? artifact,
}) =>
    EditorAiActionOutcome(
      capabilityId: capability,
      status: EditorAiActionStatus.succeeded,
      summary: summary,
      artifactPath: artifact,
      networkRequestCount: 0,
      licenseStatus: 'unknown',
      licenseDisposition: 'allow_with_warning',
      runnerInvoked: true,
    );

EditorAiActionOutcome _fail(String capability) => EditorAiActionOutcome(
      capabilityId: capability,
      status: EditorAiActionStatus.failed,
      summary: 'fail',
      networkRequestCount: 0,
      licenseStatus: 'unknown',
      licenseDisposition: 'allow_with_warning',
      runnerInvoked: true,
    );

ProjectDocument _empty() => ProjectDocument.empty(
  namespace: Namespace('studio', 'local', 'mega2'),
  projectId: 'mega2',
  title: 'Mega2',
);

List<Map> _markers(ProjectDocument p) =>
    (p.toJson()['markers'] as List).cast<Map>();
List<Map> _captions(ProjectDocument p) =>
    (p.toJson()['captions'] as List).cast<Map>();

void main() {
  final caps = [for (var i = 0; i < 36; i++) 'm2-cap-$i'];

  for (final cap in caps) {
    for (final turn in List.generate(12, (x) => x)) {
      test('agent-mega2 $cap turn=$turn apply/undo/redo', () async {
        final port = MemoryProjectCommandPort(_empty());
        final wb = EditorAiWritebackController(port: port);
        final id = '$cap-t$turn';
        await wb.applySucceededOutcome(
          _ok(cap, summary: 's-$turn', artifact: '/tmp/$id'),
          attachments: [
            AiIndexedAttachment(
              id: id,
              capabilityId: cap,
              label: 'L$turn',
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

  for (final kind in CreationDraftKind.values) {
    for (final i in List.generate(16, (x) => x)) {
      test('agent-mega2 draft lifecycle kind=${kind.name} i=$i', () {
        final c = CreationDraftsController(seed: const []);
        final d = c.create(kind: kind, title: 'T2-${kind.name}-$i', open: i.isEven);
        expect(d.kind, kind);
        c.rename(d.id, 'R2-$i');
        expect(c.drafts.singleWhere((x) => x.id == d.id).title, 'R2-$i');
        final dup = c.duplicate(d.id);
        expect(dup, isNotNull);
        c.setQuery('r2-$i');
        expect(c.visible, isNotEmpty);
        c.delete(dup!.id);
        c.delete(d.id);
        expect(c.drafts, isEmpty);
      });
    }
  }

  for (var i = 0; i < 80; i++) {
    test('agent-mega2 caption+marker stacked i=$i', () async {
      final port = MemoryProjectCommandPort(_empty());
      final wb = EditorAiWritebackController(port: port);
      await wb.applySucceededOutcome(
        _ok('asrSubtitles', summary: 'c-$i'),
        captions: [
          CaptionCue('cue2-$i', TimeRange(Q.of(i % 12), Q.of(1)), 'text2-$i'),
        ],
      );
      expect(_captions(wb.project).any((c) => c['id'] == 'cue2-$i'), isTrue);
      final mid = 'mk2-$i';
      await wb.applySucceededOutcome(
        _ok('marker-$i', summary: 'm-$i', artifact: '/tmp/$mid'),
        attachments: [
          AiIndexedAttachment(
            id: mid,
            capabilityId: 'marker-$i',
            label: 'M$i',
            artifactPath: '/tmp/$mid',
          ),
        ],
      );
      expect(_markers(wb.project).any((m) => m['id'] == mid), isTrue);
      await wb.undo();
      expect(_markers(wb.project).any((m) => m['id'] == mid), isFalse);
      expect(_captions(wb.project).any((c) => c['id'] == 'cue2-$i'), isTrue);
    });
  }

  for (var i = 0; i < 48; i++) {
    test('agent-mega2 refuse failed i=$i', () async {
      final port = MemoryProjectCommandPort(_empty());
      final wb = EditorAiWritebackController(port: port);
      await expectLater(
        wb.applySucceededOutcome(_fail('fail2-$i')),
        throwsA(isA<StudioException>()),
      );
      expect(wb.lastStatus, 'refused');
      expect(_markers(wb.project), isEmpty);
    });
  }
}
