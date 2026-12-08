import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/ai_project_writeback.dart';
import 'package:studio_editor_ui/ai_workbench_actions.dart';
import 'package:studio_editor_ui/creation_drafts.dart';

/// ADR 0586 — mega agent create/plan/apply/reject/revise/undo matrices.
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

EditorAiActionOutcome _fail(String capability, {String summary = 'fail'}) =>
    EditorAiActionOutcome(
      capabilityId: capability,
      status: EditorAiActionStatus.failed,
      summary: summary,
      networkRequestCount: 0,
      licenseStatus: 'unknown',
      licenseDisposition: 'allow_with_warning',
      runnerInvoked: true,
    );

ProjectDocument _empty() => ProjectDocument.empty(
  namespace: Namespace('studio', 'local', 'mega'),
  projectId: 'mega',
  title: 'Mega',
);

List<Map> _markers(ProjectDocument p) =>
    (p.toJson()['markers'] as List).cast<Map>();
List<Map> _captions(ProjectDocument p) =>
    (p.toJson()['captions'] as List).cast<Map>();

void main() {
  final markerCaps = [for (var i = 0; i < 20; i++) 'mega-marker-$i'];

  for (final cap in markerCaps) {
    for (final turn in [0, 1, 2, 3, 4, 5, 6, 7]) {
      test('agent-mega $cap turn=$turn apply/undo/redo', () async {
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
    for (final i in List.generate(8, (x) => x)) {
      test('agent-mega draft CRUD kind=${kind.name} i=$i', () {
        final c = CreationDraftsController(seed: const []);
        final d = c.create(kind: kind, title: 'T-${kind.name}-$i', open: true);
        expect(c.openDraftId, d.id);
        c.rename(d.id, 'R-${kind.name}-$i');
        expect(c.drafts.singleWhere((x) => x.id == d.id).title, 'R-${kind.name}-$i');
        final dup = c.duplicate(d.id);
        expect(dup, isNotNull);
        expect(c.drafts.length, 2);
        c.setKindFilter(kind);
        expect(c.visible.every((x) => x.kind == kind), isTrue);
        c.setQuery('r-${kind.name}');
        expect(c.visible, isNotEmpty);
        c.setQuery('zzz-no-hit-$i');
        expect(c.visible, isEmpty);
        c.setQuery('');
        c.setKindFilter(null);
        c.delete(dup!.id);
        c.delete(d.id);
        expect(c.drafts, isEmpty);
      });
    }
  }

  for (var i = 0; i < 48; i++) {
    test('agent-mega caption writeback roundtrip i=$i', () async {
      final drafts = CreationDraftsController(seed: const []);
      final draft = drafts.create(
        kind: CreationDraftKind.aiScript,
        title: 'Script-$i',
        open: true,
      );
      final port = MemoryProjectCommandPort(_empty());
      final wb = EditorAiWritebackController(port: port);
      await wb.applySucceededOutcome(
        _ok('asrSubtitles', summary: 'line-$i'),
        captions: [
          CaptionCue('cue-$i', TimeRange(Q.of(i % 10), Q.of(1)), 'text-$i'),
        ],
      );
      expect(_captions(wb.project).any((c) => c['id'] == 'cue-$i'), isTrue);
      drafts.saveProject(draft.id, Map<String, dynamic>.from(wb.project.toJson()));
      final saved = drafts.drafts.singleWhere((d) => d.id == draft.id).project;
      expect(saved, isNotNull);
      await wb.undo();
      expect(_captions(wb.project).any((c) => c['id'] == 'cue-$i'), isFalse);
    });
  }

  for (var i = 0; i < 40; i++) {
    test('agent-mega refuse failed outcome i=$i', () async {
      final port = MemoryProjectCommandPort(_empty());
      final wb = EditorAiWritebackController(port: port);
      final before = _markers(wb.project).length;
      await expectLater(
        wb.applySucceededOutcome(
          _fail('mega-fail-$i', summary: 'nope-$i'),
        ),
        throwsA(isA<StudioException>()),
      );
      expect(_markers(wb.project).length, before);
      expect(wb.lastStatus, 'refused');
    });
  }

  for (var i = 0; i < 32; i++) {
    test('agent-mega multi-marker stack revise i=$i', () async {
      final port = MemoryProjectCommandPort(_empty());
      final wb = EditorAiWritebackController(port: port);
      for (var t = 0; t < 3; t++) {
        final id = 'stack-$i-$t';
        await wb.applySucceededOutcome(
          _ok('stack-cap-$i', summary: 't$t', artifact: '/tmp/$id'),
          attachments: [
            AiIndexedAttachment(
              id: id,
              capabilityId: 'stack-cap-$i',
              label: 'S$t',
              artifactPath: '/tmp/$id',
            ),
          ],
        );
      }
      expect(_markers(wb.project).where((m) => (m['id'] as String).startsWith('stack-$i-')).length, 3);
      await wb.undo();
      expect(_markers(wb.project).where((m) => (m['id'] as String).startsWith('stack-$i-')).length, 2);
      await wb.redo();
      expect(_markers(wb.project).where((m) => (m['id'] as String).startsWith('stack-$i-')).length, 3);
    });
  }
}
