import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

final class _FakeAsrTranscriber implements LocalAsrTranscriber {
  _FakeAsrTranscriber(this.nextResult);

  AsrTranscriptionResult nextResult;

  @override
  bool get supportsLocalInference => true;

  @override
  String get capabilityNote => 'fake local whisper';

  @override
  Future<AsrTranscriptionResult> transcribe(
    AsrTranscriptionRequest request,
  ) async => nextResult;
}

final class _FakeCaptionTranslator implements doc.LocalCaptionTranslator {
  final List<doc.CaptionTranslationRequest> requests = [];

  @override
  bool get isAvailable => true;

  @override
  bool get performsModelInference => true;

  @override
  String get engine => 'argostranslate-fake';

  @override
  String get capabilityNote => 'fake offline translator';

  @override
  Future<doc.CaptionTranslationResult> translate(
    doc.CaptionTranslationRequest request,
  ) async {
    requests.add(request);
    return doc.CaptionTranslationResult(
      ok: true,
      performsModelInference: true,
      engine: engine,
      modelId: 'translate-zh_en-test',
      sourceLang: request.sourceLang,
      targetLang: request.targetLang,
      elapsedMs: 5,
      segments: [
        for (final s in request.segments)
          doc.CaptionTranslationSegment(
            id: s.id,
            startMs: s.startMs,
            endMs: s.endMs,
            sourceText: s.sourceText,
            translatedText: 'Translated: ${s.sourceText}',
          ),
      ],
    );
  }
}

Future<void> _pumpCaptionPanel(
  WidgetTester tester,
  DesktopWorkbenchSession session, {
  Size size = const Size(960, 1200),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  await tester.binding.setSurfaceSize(size);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: size.width,
          height: size.height,
          child: AnimatedBuilder(
            animation: session,
            builder: (_, _) => ProfessionalInspector(
              controller: session.professional,
              tab: '动态字幕',
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('D6 Caption Capability (P-021..P-024)', () {
    testWidgets(
      'T1: word-level numerical editing updates highlight, marks manualEdited, undoes/redoes, and rejects invalid inputs',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final c = session.professional;
        final clip = c.clip!;
        final durMs = c.captionClipDurationMs;
        expect(durMs, greaterThanOrEqualTo(1000));

        // Seed two words via ASR config
        c.set('asrWords', [
          {
            'text': 'Hello',
            'startMs': 0,
            'endMs': 400,
            'manualEdited': false,
          },
          {
            'text': 'World',
            'startMs': 500,
            'endMs': 900,
            'manualEdited': false,
          },
        ]);
        // Place playhead at 450ms relative to clip start -> currently in gap (no active word)
        session.playheadUs = clip.startUs + 450 * 1000;

        await _pumpCaptionPanel(tester, session);
        expect(find.byKey(const Key('pro-caption-word-start-0')), findsOneWidget);
        expect(find.byKey(const Key('pro-caption-word-end-0')), findsOneWidget);
        expect(find.text('字级状态：null'), findsOneWidget);

        // Edit word 0 end to 480ms via numerical TextField -> now 450ms highlights word 0
        final end0 = find.byKey(const Key('pro-caption-word-end-0'));
        await tester.ensureVisible(end0);
        await tester.enterText(end0, '480');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();

        expect(c.caption().words[0].endMs, 480);
        expect(c.isCaptionWordManualEdited(0), isTrue);
        expect(find.byKey(const Key('pro-caption-word-manual-0')), findsOneWidget);
        expect(find.text('字级状态：0'), findsOneWidget);

        // Undo restores original endMs=400 and manualEdited=false
        session.undo();
        await tester.pumpAndSettle();
        expect(c.caption().words[0].endMs, 400);
        expect(c.isCaptionWordManualEdited(0), isFalse);
        expect(find.text('字级状态：null'), findsOneWidget);

        // Redo reapplies endMs=480 and manualEdited=true
        session.redo();
        await tester.pumpAndSettle();
        expect(c.caption().words[0].endMs, 480);
        expect(c.isCaptionWordManualEdited(0), isTrue);

        // Reject start >= end
        expect(
          c.updateCaptionWordTiming(0, startText: '480', endText: '480'),
          isFalse,
        );
        expect(c.caption().words[0].startMs, 0);
        expect(c.caption().words[0].endMs, 480);
        expect(c.captionWordEditError, contains('start < end'));

        expect(
          c.updateCaptionWordTiming(0, startText: '490', endText: '480'),
          isFalse,
        );
        expect(c.caption().words[0].startMs, 0);

        // Reject out-of-range (< 0 or > clipDurationMs)
        expect(
          c.updateCaptionWordTiming(0, startText: '-10', endText: '480'),
          isFalse,
        );
        expect(c.caption().words[0].startMs, 0);
        expect(c.captionWordEditError, contains('超出字幕片段区间'));

        expect(
          c.updateCaptionWordTiming(
            1,
            startText: '500',
            endText: '${durMs + 100}',
          ),
          isFalse,
        );
        expect(c.caption().words[1].endMs, 900);
        expect(c.captionWordEditError, contains('超出字幕片段区间'));

        // Reject overlap with adjacent word
        expect(
          c.updateCaptionWordTiming(0, startText: '0', endText: '550'),
          isFalse,
        );
        expect(c.caption().words[0].endMs, 480);
        expect(c.captionWordEditError, contains('重叠'));

        expect(
          c.updateCaptionWordTiming(1, startText: '450', endText: '900'),
          isFalse,
        );
        expect(c.caption().words[1].startMs, 500);
        expect(c.captionWordEditError, contains('重叠'));

        // Reject non-numeric & empty input
        expect(
          c.updateCaptionWordTiming(0, startText: 'abc', endText: '480'),
          isFalse,
        );
        expect(c.caption().words[0].startMs, 0);
        expect(c.captionWordEditError, contains('有效数字'));

        expect(
          c.updateCaptionWordTiming(0, startText: '', endText: '480'),
          isFalse,
        );
        expect(c.caption().words[0].startMs, 0);

        await tester.pumpAndSettle();
        expect(find.byKey(const Key('pro-caption-word-error')), findsOneWidget);
      },
    );

    testWidgets(
      'T2: re-running runLocalWhisperAsr preserves aligned manualEdited words and handles missing model with 均分',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final c = session.professional;
        c.set('asrMediaPath', '/tmp/fake.wav');

        // 1. Missing model keeps evenly divided timings and shows 均分 + unavailable reason
        final missingModelAsr = _FakeAsrTranscriber(
          AsrTranscriptionResult.unavailable(
            code: LocalAsrCodes.modelMissing,
            message: '缺少 Whisper 模型目录 /workspace/models/whisper',
          ),
        );
        c.asrTranscriber = missingModelAsr;
        c.set('primaryText', '你好世界');
        await c.runLocalWhisperAsr();

        await _pumpCaptionPanel(tester, session);
        expect(c.hasAsrWordTimings, isFalse);
        expect(c.asrNote, contains(LocalAsrCodes.modelMissing));
        expect(
          find.byKey(const Key('pro-caption-timing-source')),
          findsOneWidget,
        );
        expect(
          (tester.widget<Text>(
            find.byKey(const Key('pro-caption-timing-source')),
          )).data,
          contains('均分'),
        );

        // 2. First ASR run populates words
        final asr = _FakeAsrTranscriber(
          const AsrTranscriptionResult(
            status: LocalAsrStatus.ok,
            model: 'tiny.en',
            language: 'en',
            elapsedMs: 42,
            words: [
              AsrWordToken(text: 'Hello', startMs: 0, endMs: 400),
              AsrWordToken(text: 'World', startMs: 450, endMs: 900),
            ],
          ),
        );
        c.asrTranscriber = asr;
        await c.runLocalWhisperAsr();
        expect(c.caption().words[0].endMs, 400);

        // User manually edits word 0 timing
        expect(
          c.updateCaptionWordTiming(0, startText: 50.toString(), endText: '380'),
          isTrue,
        );
        expect(c.isCaptionWordManualEdited(0), isTrue);

        // 3. Re-run ASR with matching tokens but different timestamps
        asr.nextResult = const AsrTranscriptionResult(
          status: LocalAsrStatus.ok,
          model: 'tiny.en',
          language: 'en',
          elapsedMs: 38,
          words: [
            AsrWordToken(text: 'Hello', startMs: 10, endMs: 420),
            AsrWordToken(text: 'World', startMs: 460, endMs: 920),
          ],
        );
        await c.runLocalWhisperAsr();
        await tester.pumpAndSettle();

        // Word 0 kept manual timing & manualEdited=true; word 1 updated to new ASR timing
        expect(c.caption().words[0].startMs, 50);
        expect(c.caption().words[0].endMs, 380);
        expect(c.isCaptionWordManualEdited(0), isTrue);
        expect(c.caption().words[1].startMs, 460);
        expect(c.caption().words[1].endMs, 920);
        expect(c.isCaptionWordManualEdited(1), isFalse);
      },
    );

    testWidgets(
      'T6: manualPrimaryEdited protects primaryText on ASR re-run; dedicated 覆盖主字幕文字 button is separate from word-level 覆盖',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final c = session.professional;
        c.set('asrMediaPath', '/tmp/fake.wav');

        final asr = _FakeAsrTranscriber(
          const AsrTranscriptionResult(
            status: LocalAsrStatus.ok,
            model: 'tiny.en',
            language: 'en',
            elapsedMs: 20,
            words: [
              AsrWordToken(text: 'Alpha', startMs: 0, endMs: 400),
              AsrWordToken(text: 'Beta', startMs: 450, endMs: 850),
            ],
          ),
        );
        c.asrTranscriber = asr;
        await c.runLocalWhisperAsr();
        expect(c.text('primaryText', ''), 'Alpha Beta');
        expect(c.manualPrimaryEdited, isFalse);

        // User edits word 0 timing AND edits primaryText via UI
        expect(
          c.updateCaptionWordTiming(0, startText: '20', endText: '390'),
          isTrue,
        );
        await _pumpCaptionPanel(tester, session);
        final primaryField = find.byKey(ValueKey('${c.clipId}-primaryText'));
        await tester.ensureVisible(primaryField);
        await tester.enterText(primaryField, '人工精修主字幕');
        await tester.pumpAndSettle();

        expect(c.manualPrimaryEdited, isTrue);
        expect(c.text('primaryText', ''), '人工精修主字幕');
        // Button must NOT show before re-run produces differing text
        expect(
          find.byKey(const Key('pro-caption-overwrite-primary')),
          findsNothing,
        );

        // Re-run ASR with completely different text -> triggers BOTH primary protection AND word conflict
        asr.nextResult = const AsrTranscriptionResult(
          status: LocalAsrStatus.ok,
          model: 'tiny.en',
          language: 'en',
          elapsedMs: 25,
          words: [
            AsrWordToken(text: 'Gamma', startMs: 0, endMs: 300),
            AsrWordToken(text: 'Delta', startMs: 350, endMs: 700),
          ],
        );
        await c.runLocalWhisperAsr();
        await tester.pumpAndSettle();

        // Neither primaryText nor manual asrWords were overwritten yet
        expect(c.text('primaryText', ''), '人工精修主字幕');
        expect(c.manualPrimaryEdited, isTrue);
        expect(c.caption().words[0].text, 'Alpha');
        expect(c.caption().words[0].startMs, 20);

        // Both in-page controls appear simultaneously (no modal dialog)
        expect(
          find.byKey(const Key('pro-caption-overwrite-primary')),
          findsOneWidget,
        );
        expect(find.text('覆盖主字幕文字'), findsOneWidget);
        expect(
          find.byKey(const Key('pro-caption-asr-words-conflict')),
          findsOneWidget,
        );
        expect(find.textContaining('存在人工修订词条'), findsWidgets);
        expect(
          find.byKey(const Key('pro-caption-asr-words-overwrite')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('pro-caption-asr-words-keep')),
          findsOneWidget,
        );

        // Clicking word-level「覆盖」updates asrWords ONLY and does NOT modify primaryText or manualPrimaryEdited
        final wordOverwriteBtn = find.byKey(
          const Key('pro-caption-asr-words-overwrite'),
        );
        await tester.ensureVisible(wordOverwriteBtn);
        await tester.tap(wordOverwriteBtn);
        await tester.pumpAndSettle();

        expect(c.caption().words[0].text, 'Gamma');
        expect(c.text('primaryText', ''), '人工精修主字幕');
        expect(c.manualPrimaryEdited, isTrue);
        expect(
          find.byKey(const Key('pro-caption-overwrite-primary')),
          findsOneWidget,
        );

        // Clicking「覆盖主字幕文字」updates primaryText and resets manualPrimaryEdited to false
        final primaryOverwriteBtn = find.byKey(
          const Key('pro-caption-overwrite-primary'),
        );
        await tester.ensureVisible(primaryOverwriteBtn);
        await tester.tap(primaryOverwriteBtn);
        await tester.pumpAndSettle();

        expect(c.text('primaryText', ''), 'Gamma Delta');
        expect(c.manualPrimaryEdited, isFalse);
        expect(
          find.byKey(const Key('pro-caption-overwrite-primary')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'T3: translation reads real current caption (no Welcome aboard.), waits for confirmation, and is undoable',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final c = session.professional;
        final translator = _FakeCaptionTranslator();
        c.captionTranslator = translator;

        c.setPrimaryCaptionText('今日实拍素材导入');
        c.set('secondaryText', '原有副字幕');

        await _pumpCaptionPanel(tester, session);

        final runBtn = find.byKey(const Key('p9-caption-translate-run'));
        await tester.ensureVisible(runBtn);
        await tester.tap(runBtn);
        await tester.pumpAndSettle();

        // Reads real current caption, never "Welcome aboard."
        expect(translator.requests, hasLength(1));
        expect(
          translator.requests.single.segments.single.sourceText,
          '今日实拍素材导入',
        );
        expect(
          translator.requests.single.segments.any(
            (s) => s.sourceText.contains('Welcome aboard.'),
          ),
          isFalse,
        );

        // Before confirmation, secondaryText is NOT overwritten
        expect(c.text('secondaryText', ''), '原有副字幕');
        expect(
          find.byKey(const Key('p9-caption-translate-candidate')),
          findsOneWidget,
        );

        // Confirm in-page -> writes secondaryText
        final confirmBtn = find.byKey(const Key('p9-caption-translate-confirm'));
        await tester.ensureVisible(confirmBtn);
        await tester.tap(confirmBtn);
        await tester.pumpAndSettle();

        expect(c.text('secondaryText', ''), 'Translated: 今日实拍素材导入');
        expect(
          find.byKey(const Key('p9-caption-translate-candidate')),
          findsNothing,
        );

        // Undo restores previous secondaryText
        session.undo();
        await tester.pumpAndSettle();
        expect(c.text('secondaryText', ''), '原有副字幕');
      },
    );

    testWidgets(
      'T4: unavailable translator/Web keeps manual secondaryText intact and word-level editing usable',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final c = session.professional;
        c.asrTranscriber = const UnavailableLocalAsrTranscriber();
        c.captionTranslator = const doc.UnavailableLocalCaptionTranslator();

        c.setPrimaryCaptionText('你好');
        c.set('secondaryText', 'Manual bilingual line');

        await _pumpCaptionPanel(tester, session);

        // Attempt translation when unavailable
        final runBtn = find.byKey(const Key('p9-caption-translate-run'));
        await tester.ensureVisible(runBtn);
        await tester.tap(runBtn);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('p9-caption-translate-note')), findsOneWidget);
        expect(c.captionTranslateNote, isNotNull);
        expect(c.text('secondaryText', ''), 'Manual bilingual line');

        // Manual secondaryText input and word-level numerical editing remain usable
        final secField = find.byKey(ValueKey('${c.clipId}-secondaryText'));
        await tester.ensureVisible(secField);
        await tester.enterText(secField, 'Updated manual bilingual');
        await tester.pumpAndSettle();
        expect(c.text('secondaryText', ''), 'Updated manual bilingual');

        expect(
          c.updateCaptionWordTiming(0, startText: '10', endText: '300'),
          isTrue,
        );
        expect(c.caption().words[0].startMs, 10);
        expect(c.caption().words[0].endMs, 300);
        expect(c.isCaptionWordManualEdited(0), isTrue);
      },
    );

    testWidgets(
      'T5: export preview lists format loss items, ASS preserves font policy rejection, captionBurnExecutionWired remains false',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final c = session.professional;
        c.setPrimaryCaptionText('测试字幕');
        c.set('secondaryText', 'Test subtitle');

        expect(session.captionBurnExecutionWired, isFalse);

        await _pumpCaptionPanel(tester, session);

        // Style source & burn-in boundary shown in-page
        expect(find.byKey(const Key('pro-caption-style-source')), findsOneWidget);
        expect(
          find.byKey(const Key('pro-caption-style-diff-notice')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('pro-caption-burnin-boundary')),
          findsOneWidget,
        );

        // SRT loss list
        final srtBtn = find.byKey(const Key('pro-caption-export-srt'));
        await tester.ensureVisible(srtBtn);
        await tester.tap(srtBtn);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('pro-caption-export-loss-srt')),
          findsOneWidget,
        );
        expect(find.textContaining('格式损失项'), findsWidgets);

        // VTT loss list
        final vttBtn = find.byKey(const Key('pro-caption-export-vtt'));
        await tester.ensureVisible(vttBtn);
        await tester.tap(vttBtn);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('pro-caption-export-loss-vtt')),
          findsOneWidget,
        );

        // ASS loss list + preserved font policy rejection
        final assBtn = find.byKey(const Key('pro-caption-export-ass'));
        await tester.ensureVisible(assBtn);
        await tester.tap(assBtn);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('pro-caption-export-loss-ass')),
          findsOneWidget,
        );
        expect(
          find.textContaining('ASS 需注入实际字体准入策略'),
          findsOneWidget,
        );

        // Burn-in execution remains false
        expect(session.captionBurnExecutionWired, isFalse);
      },
    );

    testWidgets(
      'Compact layout keeps word-level numerical inputs >= 48x48dp with zero overflow',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final c = session.professional;
        c.set('asrWords', [
          {'text': '短词', 'startMs': 0, 'endMs': 400, 'manualEdited': false},
        ]);

        await _pumpCaptionPanel(tester, session, size: const Size(360, 800));
        expect(tester.takeException(), isNull);

        final startFinder = find.byKey(const Key('pro-caption-word-start-0'));
        final endFinder = find.byKey(const Key('pro-caption-word-end-0'));
        await tester.ensureVisible(startFinder);
        final startSize = tester.getSize(startFinder);
        final endSize = tester.getSize(endFinder);
        expect(startSize.width, greaterThanOrEqualTo(48));
        expect(startSize.height, greaterThanOrEqualTo(48));
        expect(endSize.width, greaterThanOrEqualTo(48));
        expect(endSize.height, greaterThanOrEqualTo(48));
      },
    );
    testWidgets(
      'T6/T3 edge cases: keepManualAsrWords, equal recognized text hides overwrite button, dismiss translation preserves secondaryText',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final c = session.professional;
        c.set('asrMediaPath', '/tmp/fake.wav');

        final asr = _FakeAsrTranscriber(
          const AsrTranscriptionResult(
            status: LocalAsrStatus.ok,
            model: 'tiny.en',
            language: 'en',
            elapsedMs: 15,
            words: [
              AsrWordToken(text: 'One', startMs: 0, endMs: 300),
              AsrWordToken(text: 'Two', startMs: 350, endMs: 700),
            ],
          ),
        );
        c.asrTranscriber = asr;
        await c.runLocalWhisperAsr();
        expect(c.updateCaptionWordTiming(0, startText: '15', endText: '280'), isTrue);
        c.setPrimaryCaptionText('One Two');
        expect(c.manualPrimaryEdited, isTrue);

        // Re-run ASR with SAME text -> overwrite primary button must NOT appear
        await c.runLocalWhisperAsr();
        await _pumpCaptionPanel(tester, session);
        expect(find.byKey(const Key('pro-caption-overwrite-primary')), findsNothing);

        // Re-run ASR with different text -> click 保留原词级时间
        asr.nextResult = const AsrTranscriptionResult(
          status: LocalAsrStatus.ok,
          model: 'tiny.en',
          language: 'en',
          elapsedMs: 15,
          words: [
            AsrWordToken(text: 'Three', startMs: 0, endMs: 300),
            AsrWordToken(text: 'Four', startMs: 350, endMs: 700),
          ],
        );
        await c.runLocalWhisperAsr();
        await tester.pumpAndSettle();

        final keepBtn = find.byKey(const Key('pro-caption-asr-words-keep'));
        await tester.ensureVisible(keepBtn);
        await tester.tap(keepBtn);
        await tester.pumpAndSettle();
        expect(c.caption().words[0].text, 'One');
        expect(c.caption().words[0].startMs, 15);
        expect(c.text('primaryText', ''), 'One Two');
        expect(c.hasPendingAsrWordConflict, isFalse);

        // Dismiss pending translation preserves original secondaryText
        c.captionTranslator = _FakeCaptionTranslator();
        c.set('secondaryText', '保留原副字幕');
        await c.runLocalCaptionTranslate();
        await tester.pumpAndSettle();
        expect(c.hasPendingCaptionTranslation, isTrue);
        final dismissBtn = find.byKey(const Key('p9-caption-translate-dismiss'));
        await tester.ensureVisible(dismissBtn);
        await tester.tap(dismissBtn);
        await tester.pumpAndSettle();
        expect(c.hasPendingCaptionTranslation, isFalse);
        expect(c.text('secondaryText', ''), '保留原副字幕');
      },
    );
  });
}
