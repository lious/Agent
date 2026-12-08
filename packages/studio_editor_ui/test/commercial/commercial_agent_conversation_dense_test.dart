import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/ai_project_writeback.dart';
import 'package:studio_editor_ui/ai_workbench_actions.dart';

/// Phase 40 density: Agent conversation / AI writeback multi-turn (ADR 0582).
/// Parameterized apply → assert → undo → redo → refuse paths. Far beyond
/// shallow UI taps. Does **not** mark V-017/V-025/XD formal acceptance.
EditorAiActionOutcome _ok(
  String capability, {
  String summary = 'ok',
  String? artifact,
}) {
  return EditorAiActionOutcome(
    capabilityId: capability,
    status: EditorAiActionStatus.succeeded,
    summary: summary,
    artifactPath: artifact,
    networkRequestCount: 0,
    licenseStatus: 'unknown',
    licenseDisposition: 'allow_with_warning',
    runnerInvoked: true,
  );
}

ProjectDocument _empty() => ProjectDocument.empty(
  namespace: Namespace('studio', 'local', 'dense'),
  projectId: 'dense-project',
  title: 'Dense',
);

List<Map> _captions(ProjectDocument p) =>
    (p.toJson()['captions'] as List).cast<Map>();
List<Map> _markers(ProjectDocument p) =>
    (p.toJson()['markers'] as List).cast<Map>();

void main() {
  final caps = [
    'audioStemSplit',
    'imageInpaint',
    'offlineMultimodalIngest',
  ];

  // 3 caps × 10 turns + ASR + refusals + manual protect → ≥50 cases.
  for (final cap in caps) {
    for (var turn = 0; turn < 10; turn++) {
      test('agent multi-turn $cap apply/undo/redo turn=$turn', () async {
        final port = MemoryProjectCommandPort(_empty());
        final wb = EditorAiWritebackController(port: port);
        final id = 'ai-$cap-$turn';
        await wb.applySucceededOutcome(
          _ok(cap, summary: 'turn-$turn', artifact: '/tmp/$id.bin'),
          attachments: [
            AiIndexedAttachment(
              id: id,
              capabilityId: cap,
              label: 'lbl-$turn',
              artifactPath: '/tmp/$id.bin',
            ),
          ],
        );
        expect(wb.appliedCount, 1);
        expect(wb.lastStatus, 'applied');
        expect(_markers(wb.project).any((m) => m['id'] == id), isTrue);
        expect(wb.manualEditingAvailable, isTrue);

        final rev = wb.revision;
        await wb.undo();
        expect(wb.lastStatus, 'undone');
        expect(_markers(wb.project).any((m) => m['id'] == id), isFalse);
        expect(wb.revision, isNot(equals(rev)));

        await wb.redo();
        expect(wb.lastStatus, 'redone');
        expect(_markers(wb.project).any((m) => m['id'] == id), isTrue);
        expect(wb.appliedCount, greaterThan(0));
      });
    }
  }

  // ASR caption conversation turns with distinct non-overlapping windows.
  for (var turn = 0; turn < 10; turn++) {
    test('agent ASR caption turn=$turn apply then undo', () async {
      final port = MemoryProjectCommandPort(_empty());
      final wb = EditorAiWritebackController(port: port);
      final start = turn * 2;
      await wb.applySucceededOutcome(
        _ok('asrSubtitles', summary: 'asr-$turn'),
        captions: [
          CaptionCue(
            'asr-$turn',
            TimeRange(Q.of(start), Q.of(1)),
            'line-$turn',
          ),
        ],
      );
      expect(_captions(wb.project).any((c) => c['id'] == 'asr-$turn'), isTrue);
      await wb.undo();
      expect(_captions(wb.project).any((c) => c['id'] == 'asr-$turn'), isFalse);
      await wb.redo();
      expect(_captions(wb.project).any((c) => c['id'] == 'asr-$turn'), isTrue);
    });
  }

  // Multi-turn stacked conversation: apply 5 capabilities then undo all.
  test('agent stacked 5-turn conversation then full undo/redo', () async {
    final port = MemoryProjectCommandPort(_empty());
    final wb = EditorAiWritebackController(port: port);
    for (var i = 0; i < 5; i++) {
      final cap = caps[i % caps.length];
      await wb.applySucceededOutcome(
        _ok(cap, summary: 'stack-$i', artifact: '/tmp/stack-$i'),
        attachments: [
          AiIndexedAttachment(
            id: 'stack-$i',
            capabilityId: cap,
            label: 's$i',
            artifactPath: '/tmp/stack-$i',
          ),
        ],
      );
    }
    expect(wb.appliedCount, 5);
    expect(_markers(wb.project), hasLength(5));
    for (var i = 0; i < 5; i++) {
      await wb.undo();
    }
    expect(_markers(wb.project), isEmpty);
    for (var i = 0; i < 5; i++) {
      await wb.redo();
    }
    expect(_markers(wb.project), hasLength(5));
  });

  // Refusal matrix
  final refusals = <({String name, EditorAiActionOutcome outcome, String code})>[
    (
      name: 'failed',
      outcome: const EditorAiActionOutcome(
        capabilityId: 'asrSubtitles',
        status: EditorAiActionStatus.failed,
        refusalCode: 'MODEL_NOT_INSTALLED',
      ),
      code: aiWritebackNotApplied,
    ),
    (
      name: 'canceled',
      outcome: const EditorAiActionOutcome(
        capabilityId: 'asrSubtitles',
        status: EditorAiActionStatus.canceled,
      ),
      code: aiWritebackNotApplied,
    ),
    (
      name: 'gated',
      outcome: const EditorAiActionOutcome(
        capabilityId: 'localSfxGated',
        status: EditorAiActionStatus.succeeded,
        summary: 'gated',
        artifactPath: '/tmp/sfx.wav',
      ),
      code: aiWritebackGatedRefused,
    ),
    (
      name: 'idle-status',
      outcome: const EditorAiActionOutcome(
        capabilityId: 'asrSubtitles',
        status: EditorAiActionStatus.idle,
      ),
      code: aiWritebackNotApplied,
    ),
    (
      name: 'running-status',
      outcome: const EditorAiActionOutcome(
        capabilityId: 'imageInpaint',
        status: EditorAiActionStatus.running,
      ),
      code: aiWritebackNotApplied,
    ),
  ];

  for (final r in refusals) {
    test('agent refuse ${r.name} leaves document unchanged', () async {
      final port = MemoryProjectCommandPort(_empty());
      final wb = EditorAiWritebackController(port: port);
      final before = port.current.hash;
      await expectLater(
        wb.applySucceededOutcome(r.outcome),
        throwsA(
          isA<StudioException>().having((e) => e.code, 'code', r.code),
        ),
      );
      expect(port.current.hash, before);
      expect(wb.appliedCount, 0);
      expect(wb.manualEditingAvailable, isTrue);
    });
  }

  // Manual caption protection variants
  for (var i = 0; i < 5; i++) {
    test('agent ASR refuses clobber hand-edit window=$i', () async {
      final port = MemoryProjectCommandPort(_empty());
      final wb = EditorAiWritebackController(port: port);
      await port.edit(
        SetCaptions(
          CaptionStore([
            CaptionCue(
              'manual-$i',
              TimeRange(Q.of(i), Q.of(1)),
              'Hand-$i',
              manualFields: const {'text', 'timing'},
            ),
          ]),
        ),
        expectedRevision: port.current.revision,
      );
      final before = port.current.hash;
      await expectLater(
        wb.applySucceededOutcome(
          _ok('asrSubtitles'),
          captions: [
            CaptionCue(
              'ai-clobber-$i',
              TimeRange(Q.of(i), Q.of(1)),
              'clobber-$i',
            ),
          ],
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            aiWritebackManualCaptionProtected,
          ),
        ),
      );
      expect(port.current.hash, before);
      expect(wb.appliedCount, 0);
    });
  }

  // Empty ASR captions invalid
  test('agent ASR empty captions refused', () async {
    final port = MemoryProjectCommandPort(_empty());
    final wb = EditorAiWritebackController(port: port);
    final before = port.current.hash;
    await expectLater(
      wb.applySucceededOutcome(_ok('asrSubtitles'), captions: const []),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          aiWritebackInvalid,
        ),
      ),
    );
    expect(port.current.hash, before);
  });

  // Sequential multi-turn ASR conversation into gaps
  test('agent ASR 6-turn append conversation then undo stack', () async {
    final port = MemoryProjectCommandPort(_empty());
    final wb = EditorAiWritebackController(port: port);
    for (var i = 0; i < 6; i++) {
      await wb.applySucceededOutcome(
        _ok('asrSubtitles', summary: 'seq-$i'),
        captions: [
          CaptionCue('seq-$i', TimeRange(Q.of(i * 2), Q.of(1)), 'seq-$i'),
        ],
      );
    }
    expect(_captions(wb.project), hasLength(6));
    for (var i = 0; i < 6; i++) {
      await wb.undo();
    }
    expect(_captions(wb.project), isEmpty);
  });
}
