import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/ai_project_writeback.dart';
import 'package:studio_editor_ui/ai_workbench_actions.dart';
import 'package:studio_editor_ui/model_pack_manager.dart';
import 'package:studio_model_install/studio_model_install_catalog.dart';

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
  namespace: Namespace('studio', 'local', 'test'),
  projectId: 'demo-project',
  title: 'Untitled',
);

List<Map> _captions(ProjectDocument p) =>
    (p.toJson()['captions'] as List).cast<Map>();
List<Map> _markers(ProjectDocument p) =>
    (p.toJson()['markers'] as List).cast<Map>();

void main() {
  test('ASR subtitle writeback is one revision and undoes cleanly', () async {
    final port = MemoryProjectCommandPort(_empty());
    final writeback = EditorAiWritebackController(port: port);
    final before = writeback.revision;
    await writeback.applySucceededOutcome(
      _ok('asrSubtitles', summary: 'Hello from ASR', artifact: '/tmp/asr.srt'),
      captions: [
        CaptionCue('ai-asr-1', TimeRange(Q.of(0), Q.of(1)), 'Hello from ASR'),
      ],
    );
    expect(writeback.revision, before + BigInt.one);
    expect(writeback.appliedCount, 1);
    expect(_captions(writeback.project), hasLength(1));
    expect(_captions(writeback.project).single['text'], 'Hello from ASR');
    await writeback.undo();
    expect(_captions(writeback.project), isEmpty);
    expect(writeback.appliedCount, 0);
    expect(writeback.revision, before + BigInt.two);
    await writeback.redo();
    expect(_captions(writeback.project), hasLength(1));
    expect(_captions(writeback.project).single['text'], 'Hello from ASR');
    expect(writeback.appliedCount, 1);
    expect(writeback.manualEditingAvailable, isTrue);
  });

  test('Demucs stems, image inpaint layer, and V-025 index are single transactions', () async {
    final port = MemoryProjectCommandPort(_empty());
    final writeback = EditorAiWritebackController(port: port);
    await writeback.applySucceededOutcome(
      _ok('audioStemSplit', summary: 'Demucs stems', artifact: '/tmp/vocals.wav'),
      attachments: const [
        AiIndexedAttachment(
          id: 'ai-stem-vocals',
          capabilityId: 'audioStemSplit',
          label: 'vocals',
          artifactPath: '/tmp/vocals.wav',
        ),
        AiIndexedAttachment(
          id: 'ai-stem-drums',
          capabilityId: 'audioStemSplit',
          label: 'drums',
          artifactPath: '/tmp/drums.wav',
        ),
      ],
    );
    expect(_markers(writeback.project), hasLength(2));
    expect(writeback.appliedCount, 1);
    final afterStems = writeback.revision;

    await writeback.applySucceededOutcome(
      _ok('imageInpaint', summary: 'LaMa inpaint', artifact: '/tmp/inpaint.png'),
      attachments: const [
        AiIndexedAttachment(
          id: 'ai-layer-inpaint',
          capabilityId: 'imageInpaint',
          label: 'inpaint',
          artifactPath: '/tmp/inpaint.png',
        ),
      ],
    );
    expect(_markers(writeback.project), hasLength(3));
    expect(writeback.revision, afterStems + BigInt.one);

    await writeback.applySucceededOutcome(
      _ok(
        'offlineMultimodalIngest',
        summary: 'V-025 index',
        artifact: '/tmp/notes.txt',
      ),
      attachments: const [
        AiIndexedAttachment(
          id: 'ai-v025-notes',
          capabilityId: 'offlineMultimodalIngest',
          label: 'notes',
          artifactPath: '/tmp/notes.txt',
        ),
      ],
    );
    expect(_markers(writeback.project), hasLength(4));
    expect(writeback.aiMarkersOf(writeback.project), hasLength(4));
    expect(writeback.appliedCount, 3);

    await writeback.undo();
    expect(_markers(writeback.project), hasLength(3));
    expect(
      _markers(writeback.project).any((m) => m['id'] == 'ai-v025-notes'),
      isFalse,
    );
    await writeback.undo();
    expect(_markers(writeback.project), hasLength(2));
    await writeback.redo();
    expect(_markers(writeback.project), hasLength(3));
    expect(
      _markers(writeback.project).any((m) => m['id'] == 'ai-layer-inpaint'),
      isTrue,
    );
  });

  test('ASR writeback refuses to overwrite manually edited subtitles', () async {
    final port = MemoryProjectCommandPort(_empty());
    final writeback = EditorAiWritebackController(port: port);
    await port.edit(
      SetCaptions(
        CaptionStore([
          CaptionCue(
            'manual-1',
            TimeRange(Q.of(0), Q.of(2)),
            'Hand edited',
            manualFields: const {'text', 'timing'},
          ),
        ]),
      ),
      expectedRevision: port.current.revision,
    );
    final before = port.current;
    expect(
      () => writeback.applySucceededOutcome(
        _ok('asrSubtitles'),
        captions: [
          CaptionCue('ai-asr-1', TimeRange(Q.of(0), Q.of(1)), 'clobber'),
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
    expect(port.current.hash, before.hash);
    expect(port.current.revision, before.revision);
    expect(_captions(port.current), hasLength(1));
    expect(_captions(port.current).single['text'], 'Hand edited');
    expect(writeback.appliedCount, 0);
    expect(writeback.manualEditingAvailable, isTrue);
  });

  test('ASR writeback appends into a gap beside a hand-edited cue without rewriting it', () async {
    final port = MemoryProjectCommandPort(_empty());
    final writeback = EditorAiWritebackController(port: port);
    await port.edit(
      SetCaptions(
        CaptionStore([
          CaptionCue(
            'manual-1',
            TimeRange(Q.of(0), Q.of(1)),
            'Hand edited',
            manualFields: const {'text', 'timing'},
          ),
        ]),
      ),
      expectedRevision: port.current.revision,
    );
    await writeback.applySucceededOutcome(
      _ok('asrSubtitles'),
      captions: [
        CaptionCue('ai-asr-gap', TimeRange(Q.of(1), Q.of(1)), 'ASR gap'),
      ],
    );
    final captions = _captions(writeback.project);
    expect(captions, hasLength(2));
    expect(
      captions.singleWhere((c) => c['id'] == 'manual-1')['text'],
      'Hand edited',
    );
    expect(
      captions.singleWhere((c) => c['id'] == 'ai-asr-gap')['text'],
      'ASR gap',
    );
    expect(writeback.appliedCount, 1);
  });

  test('non-succeeded outcomes are rejected with 0 project mutations', () async {
    final port = MemoryProjectCommandPort(_empty());
    final writeback = EditorAiWritebackController(port: port);
    final before = port.current.hash;
    Future<void> refuse(EditorAiActionOutcome outcome) async {
      await expectLater(
        writeback.applySucceededOutcome(outcome),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            anyOf(aiWritebackNotApplied, aiWritebackGatedRefused),
          ),
        ),
      );
      expect(port.current.hash, before);
      expect(writeback.appliedCount, 0);
    }

    await refuse(
      const EditorAiActionOutcome(
        capabilityId: 'asrSubtitles',
        status: EditorAiActionStatus.failed,
        refusalCode: 'MODEL_NOT_INSTALLED',
      ),
    );
    await refuse(
      const EditorAiActionOutcome(
        capabilityId: 'asrSubtitles',
        status: EditorAiActionStatus.canceled,
      ),
    );
    await refuse(
      const EditorAiActionOutcome(
        capabilityId: 'localSfxGated',
        status: EditorAiActionStatus.succeeded,
        summary: 'should still refuse',
        artifactPath: '/tmp/sfx.wav',
      ),
    );
  });

  test('invalid writeback leaves the document unchanged', () async {
    final port = MemoryProjectCommandPort(_empty());
    final writeback = EditorAiWritebackController(port: port);
    final before = port.current;
    await expectLater(
      writeback.applySucceededOutcome(
        _ok('imageInpaint', summary: '', artifact: null),
        attachments: const [],
      ),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', aiWritebackInvalid),
      ),
    );
    expect(port.current.hash, before.hash);
    expect(port.current.revision, before.revision);
    expect(_markers(port.current), isEmpty);
    expect(writeback.appliedCount, 0);
  });

  testWidgets('Apply, Undo, and Redo update revision badges and keep editing', (
    tester,
  ) async {
    final catalog = EditorModelCatalogController(
      packStatuses: {packWhisperBase: ModelPackUiStatus.ready},
    );
    final actions = EditorAiActionController(
      catalog: catalog,
      runner: _SucceedRunner(),
    );
    final writeback = EditorAiWritebackController(
      port: MemoryProjectCommandPort(_empty()),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: AiWorkbenchActionPanel(
              controller: actions,
              writeback: writeback,
            ),
          ),
        ),
      ),
    );
    await tester.ensureVisible(find.byKey(const Key('ai-workbench-action-panel')));
    await tester.tap(find.byKey(const Key('ai-workbench-action-panel')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('ai-action-run-asrSubtitles')));
    await tester.tap(find.byKey(const Key('ai-action-run-asrSubtitles')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Status: succeeded'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('ai-writeback-apply')));
    expect(find.byKey(const Key('ai-writeback-revision')), findsOneWidget);
    expect(find.textContaining('Applied entries: 0'), findsOneWidget);
    await tester.tap(find.byKey(const Key('ai-writeback-apply')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Applied entries: 1'), findsOneWidget);
    expect(find.textContaining('Writeback: applied'), findsOneWidget);
    expect(find.textContaining('Project revision: 1'), findsOneWidget);
    await tester.tap(find.byKey(const Key('ai-writeback-undo')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Applied entries: 0'), findsOneWidget);
    expect(find.textContaining('Writeback: undone'), findsOneWidget);
    expect(_captions(writeback.project), isEmpty);
    await tester.tap(find.byKey(const Key('ai-writeback-redo')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Applied entries: 1'), findsOneWidget);
    expect(find.textContaining('Writeback: redone'), findsOneWidget);
    expect(_captions(writeback.project), hasLength(1));
    expect(find.textContaining('Manual editing available: true'), findsWidgets);
    expect(writeback.manualEditingAvailable, isTrue);
  });
}

final class _SucceedRunner implements EditorAiActionRunner {
  @override
  Future<EditorAiActionOutcome> run(
    EditorAiActionRequest request, {
    required Future<void> cancelled,
  }) async {
    return _ok(
      request.capabilityId,
      summary: 'Scripted transcript',
      artifact: '/tmp/studio-asr.srt',
    );
  }
}
