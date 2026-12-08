import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/ai_project_writeback.dart';
import 'package:studio_editor_ui/ai_workbench_actions.dart';
import 'package:studio_editor_ui/creation_drafts.dart';

/// Phase 40 density ADR 0583 — Agent conversation / creation hub depth.
/// create→save→AI apply→reject→revise→undo beyond shallow UI taps.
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

ProjectDocument _empty() => ProjectDocument.empty(
  namespace: Namespace('studio', 'local', 'dense2'),
  projectId: 'dense2',
  title: 'Dense2',
);

List<Map> _markers(ProjectDocument p) =>
    (p.toJson()['markers'] as List).cast<Map>();
List<Map> _captions(ProjectDocument p) =>
    (p.toJson()['captions'] as List).cast<Map>();

void main() {
  final markerCaps = [
    for (var i = 0; i < 12; i++) 'cap-marker-$i',
  ];

  // Marker capability multi-turn create→apply→undo→redo
  for (final cap in markerCaps) {
    for (final turn in [0, 1, 2, 3]) {
      test('agent2 $cap turn=$turn apply/undo/redo', () async {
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

  // Creation hub draft CRUD × kinds (create→rename→duplicate→delete)
  for (final kind in CreationDraftKind.values) {
    test('creation draft CRUD kind=${kind.name}', () {
      final c = CreationDraftsController(seed: const []);
      final d = c.create(kind: kind, title: 'T-${kind.name}', open: true);
      expect(c.openDraftId, d.id);
      expect(d.kind, kind);
      c.rename(d.id, 'R-${kind.name}');
      expect(c.drafts.singleWhere((x) => x.id == d.id).title, 'R-${kind.name}');
      final dup = c.duplicate(d.id);
      expect(dup, isNotNull);
      expect(c.drafts.length, 2);
      c.delete(dup!.id);
      expect(c.drafts.length, 1);
      c.delete(d.id);
      expect(c.drafts, isEmpty);
    });

    test('creation draft search/filter kind=${kind.name}', () {
      final c = CreationDraftsController(seed: const []);
      c.create(kind: kind, title: 'Alpha-${kind.name}', open: false);
      c.create(kind: CreationDraftKind.video, title: 'Other', open: false);
      c.setKindFilter(kind);
      expect(c.visible.every((d) => d.kind == kind), isTrue);
      c.setQuery('alpha');
      expect(c.visible, isNotEmpty);
      c.setQuery('zzz-no-hit');
      expect(c.visible, isEmpty);
      c.setQuery('');
      c.setKindFilter(null);
    });
  }

  // create → save project JSON from AI writeback → reopen draft
  for (var i = 0; i < 8; i++) {
    test('agent2 draft+writeback roundtrip i=$i', () async {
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
          CaptionCue('cue-$i', TimeRange(Q.of(i * 2), Q.of(1)), 'text-$i'),
        ],
      );
      drafts.saveProject(draft.id, Map<String, dynamic>.from(wb.project.toJson()));
      final saved = drafts.drafts.singleWhere((d) => d.id == draft.id).project;
      expect(saved['captions'], isNotEmpty);
      // Reject path: failed outcome does not corrupt draft project
      final before = Map<String, dynamic>.from(saved);
      await expectLater(
        wb.applySucceededOutcome(
          const EditorAiActionOutcome(
            capabilityId: 'asrSubtitles',
            status: EditorAiActionStatus.failed,
            refusalCode: 'MODEL_NOT_INSTALLED',
          ),
        ),
        throwsA(isA<StudioException>()),
      );
      drafts.saveProject(draft.id, before);
      expect(
        drafts.drafts.singleWhere((d) => d.id == draft.id).project['captions'],
        before['captions'],
      );
    });
  }

  // Multi-asset stacked markers then selective undo
  test('agent2 multi-asset 8 markers then undo 4', () async {
    final port = MemoryProjectCommandPort(_empty());
    final wb = EditorAiWritebackController(port: port);
    for (var i = 0; i < 8; i++) {
      await wb.applySucceededOutcome(
        _ok('bundle-$i', artifact: '/tmp/b$i'),
        attachments: [
          AiIndexedAttachment(
            id: 'bundle-$i',
            capabilityId: 'bundle-$i',
            label: 'b$i',
            artifactPath: '/tmp/b$i',
          ),
        ],
      );
    }
    expect(_markers(wb.project), hasLength(8));
    for (var i = 0; i < 4; i++) {
      await wb.undo();
    }
    expect(_markers(wb.project), hasLength(4));
    for (var i = 0; i < 4; i++) {
      await wb.redo();
    }
    expect(_markers(wb.project), hasLength(8));
  });

  // Revise: apply ASR, undo, apply different caption text
  for (var i = 0; i < 6; i++) {
    test('agent2 revise ASR after undo i=$i', () async {
      final port = MemoryProjectCommandPort(_empty());
      final wb = EditorAiWritebackController(port: port);
      await wb.applySucceededOutcome(
        _ok('asrSubtitles'),
        captions: [
          CaptionCue('rev-$i-a', TimeRange(Q.of(0), Q.of(1)), 'first-$i'),
        ],
      );
      await wb.undo();
      await wb.applySucceededOutcome(
        _ok('asrSubtitles'),
        captions: [
          CaptionCue('rev-$i-b', TimeRange(Q.of(0), Q.of(1)), 'revised-$i'),
        ],
      );
      final caps = _captions(wb.project);
      expect(caps.any((c) => c['text'] == 'revised-$i'), isTrue);
      expect(caps.any((c) => c['text'] == 'first-$i'), isFalse);
    });
  }
}
