import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

Matcher throwsCode(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

TimedWord tw(String text, int start, int end, [int index = 0]) =>
    TimedWord(text: text, startMs: start, endMs: end, index: index);

WordTimedCaption cue({
  String id = 'c1',
  required List<TimedWord> words,
  String language = 'en',
  String? text,
}) {
  final start = words.first.startMs;
  var end = words.last.endMs;
  if (end <= start) end = start + 1;
  return WordTimedCaption(
    id: id,
    startMs: start,
    endMs: end,
    language: language,
    text: text,
    words: words,
  );
}

CaptionAlignmentCue alignCue({
  required String id,
  required int startMs,
  required int endMs,
  required String text,
  int index = 0,
  bool manuallyEdited = false,
  bool editedByUser = false,
  bool handEdited = false,
  bool locked = false,
  bool protected = false,
  Set<String> manualFields = const {},
}) => CaptionAlignmentCue(
  id: id,
  startMs: startMs,
  endMs: endMs,
  text: text,
  index: index,
  manuallyEdited: manuallyEdited,
  editedByUser: editedByUser,
  handEdited: handEdited,
  locked: locked,
  protected: protected,
  manualFields: manualFields,
);

void main() {
  group('CaptionLineBreakPolicy and typographic width', () {
    test('CJK fullwidth is 2.0 and Latin / ASCII is 1.0, mixed sums', () {
      const policy = CaptionLineBreakPolicy();
      expect(CaptionPostProcessor.equivalentWidth('A', policy), 1);
      expect(CaptionPostProcessor.equivalentWidth('你好', policy), 4);
      expect(CaptionPostProcessor.equivalentWidth('Hi你好', policy), 6);
      expect(CaptionPostProcessor.equivalentWidth('A B', policy), 3);
      expect(CaptionPostProcessor.equivalentWidth('，', policy), 2);
      expect(CaptionPostProcessor.equivalentWidth(',', policy), 1);
      expect(CaptionPostProcessor.equivalentWidth('。', policy), 2);
      expect(CaptionPostProcessor.equivalentWidth('\u3000', policy), 2);
      expect(CaptionPostProcessor.equivalentWidth('\uFF01', policy), 2); // ！
      expect(
        CaptionPostProcessor.equivalentWidth('\uFF61', policy),
        1,
      ); // halfwidth
    });

    test('rejects a non-positive policy', () {
      expect(
        () => CaptionPostProcessor.equivalentWidth(
          'a',
          const CaptionLineBreakPolicy(maxCps: 0),
        ),
        throwsCode(CaptionPostProcessCodes.policyInvalid),
      );
      expect(
        () => CaptionPostProcessor(
          policy: const CaptionLineBreakPolicy(maxLineWidth: -1),
        ).processWords([tw('a', 0, 100)]),
        throwsCode(CaptionPostProcessCodes.policyInvalid),
      );
      expect(
        () => GlossaryRule(from: '', to: 'x'),
        throwsCode(CaptionPostProcessCodes.glossaryInvalid),
      );
    });
  });

  group('7.01 Whisper ingest', () {
    const processor = CaptionPostProcessor();

    test('consumes official 7.01 words JSON with startMs/endMs/confidence', () {
      final ingest = processor.ingestWhisper({
        'ok': true,
        'model': 'tiny.en',
        'language': 'en',
        'durationMs': 2000,
        'elapsedMs': 800,
        'backend': 'faster-whisper',
        'words': [
          {'text': 'Hello', 'startMs': 0, 'endMs': 400, 'confidence': 0.9},
          {'text': ' world', 'startMs': 400, 'endMs': 900, 'confidence': 0.8},
        ],
      }, captionId: 'asr-primary');
      expect(ingest.isOk, isTrue);
      expect(ingest.model, 'tiny.en');
      expect(ingest.backend, 'faster-whisper');
      expect(ingest.language, 'en');
      expect(ingest.durationMs, 2000);
      expect(ingest.words.map((w) => w.text), ['Hello', ' world']);
      expect(ingest.words.first.startMs, 0);
      expect(ingest.words.first.endMs, 400);
      expect(ingest.words.last.endMs, 900);
      expect(ingest.caption, isNotNull);
      expect(ingest.caption!.id, 'asr-primary');
    });

    test('consumes faster-whisper segment/words in seconds', () {
      final ingest = processor.ingestWhisper({
        'language': 'en',
        'segments': [
          {
            'id': 0,
            'start': 0.0,
            'end': 1.5,
            'text': 'Hello world',
            'words': [
              {'word': 'Hello', 'start': 0.0, 'end': 0.4, 'probability': 0.91},
              {'word': ' world', 'start': 0.4, 'end': 0.9, 'probability': 0.88},
            ],
          },
        ],
      });
      expect(ingest.isOk, isTrue);
      expect(ingest.segments, hasLength(1));
      expect(ingest.words.map((w) => [w.text, w.startMs, w.endMs]), [
        ['Hello', 0, 400],
        [' world', 400, 900],
      ]);
    });

    test('also consumes TimedWord / WordTimedCaption directly', () {
      final words = [tw('Hi', 0, 200), tw(' there', 200, 500)];
      final fromWords = processor.ingestWhisper(words);
      expect(fromWords.words.map((w) => w.text), ['Hi', ' there']);
      final caption = cue(words: words, language: 'en');
      final fromCaption = processor.ingestWhisper(caption);
      expect(fromCaption.caption!.id, 'c1');
      expect(fromCaption.language, 'en');
    });

    test('ok=false and empty payloads never invent tokens', () {
      final failed = processor.ingestWhisper({
        'ok': false,
        'error': {'code': 'ASR_MODEL_MISSING', 'message': 'missing model'},
      });
      expect(failed.status, WhisperIngestStatus.failed);
      expect(failed.words, isEmpty);
      expect(failed.errorCode, 'ASR_MODEL_MISSING');
      expect(failed.isOk, isFalse);

      final empty = processor.ingestWhisper({
        'ok': true,
        'language': 'en',
        'words': <Object>[],
      });
      expect(empty.status, WhisperIngestStatus.empty);
      expect(empty.words, isEmpty);
      expect(empty.errorCode, CaptionPostProcessCodes.whisperEmpty);

      final processed = processor.processWhisper({
        'ok': true,
        'words': <Object>[],
      });
      expect(processed.captions, isEmpty);
      expect(processed.warnings, isNotEmpty);
      expect(
        processed.warnings.first.code,
        CaptionPostProcessWarningCode.emptyInput,
      );
    });

    test('invalid JSON string fails without fabricating words', () {
      final ingest = processor.ingestWhisper('{not json');
      expect(ingest.status, WhisperIngestStatus.failed);
      expect(ingest.words, isEmpty);
      expect(ingest.errorCode, CaptionPostProcessCodes.whisperInvalid);
    });

    test('processWhisper layouts official 7.01 tokens', () {
      final result = processor.processWhisper({
        'ok': true,
        'language': 'en',
        'words': [
          {'text': 'Hello', 'startMs': 0, 'endMs': 400},
          {'text': ' world.', 'startMs': 400, 'endMs': 900},
        ],
      });
      expect(result.ingest!.isOk, isTrue);
      expect(result.captions, isNotEmpty);
      expect(result.words.map((w) => w.text).join(), 'Hello world.');
    });
  });

  group('intelligent line break and dual-line balance', () {
    test('splits on strong punctuation and pause threshold', () {
      const processor = CaptionPostProcessor(
        policy: CaptionLineBreakPolicy(pauseThresholdMs: 400),
      );
      final result = processor.processWords([
        tw('Hello.', 0, 400),
        tw(' Next', 400, 800),
        tw(' stop', 800, 1200),
        tw(' after', 1800, 2200), // 600 ms pause after "stop"
        tw(' that', 2200, 2600),
      ], language: 'en');
      expect(result.captions.length, greaterThanOrEqualTo(2));
      expect(result.captions.first.words.map((w) => w.text).join(), 'Hello.');
      expect(
        result.captions.any(
          (c) => c.words.map((w) => w.text).join().contains('after'),
        ),
        isTrue,
      );
      expect(
        result.captions
            .where((c) => c.words.map((w) => w.text).join().contains('after'))
            .first
            .startMs,
        1800,
      );
    });

    test('CJK / Latin mixed width wrap prefers punctuation and word edges', () {
      const processor = CaptionPostProcessor(
        policy: CaptionLineBreakPolicy(maxLineWidth: 12, maxCps: 100),
      );
      // "Hello, " = 7, "world" = 5, "你好" = 4; first line prefers after comma.
      final result = processor.processWords([
        tw('Hello,', 0, 300),
        tw(' world', 300, 700),
        tw('你好', 700, 1100),
      ], language: 'zh');
      expect(result.cues, isNotEmpty);
      final lines = result.cues.first.lines;
      expect(lines, isNotEmpty);
      for (final line in lines) {
        expect(line.width, lessThanOrEqualTo(12 + 1e-9));
      }
      // Latin words are never sliced mid-token.
      final texts = [
        for (final c in result.cues)
          for (final l in c.lines) l.text,
      ];
      expect(texts.join(), contains('Hello,'));
      expect(
        texts.any((t) => t.contains('Hel') && !t.contains('Hello')),
        isFalse,
      );
    });

    test('dual-line packing balances equivalent widths around punctuation', () {
      const processor = CaptionPostProcessor(
        policy: CaptionLineBreakPolicy(
          maxLineWidth: 16,
          maxCps: 80,
          maxLines: 2,
        ),
      );
      final result = processor.processWords([
        tw('Good ', 0, 200),
        tw('morning, ', 200, 500),
        tw('everyone', 500, 900),
        tw(' today', 900, 1300),
      ], language: 'en');
      expect(result.cues, isNotEmpty);
      final cue0 = result.cues.first;
      if (cue0.lines.length == 2) {
        final diff = (cue0.lines[0].width - cue0.lines[1].width).abs();
        // A mid-word split would be worse; the comma should be preferred.
        expect(cue0.lines.first.text.contains('morning,'), isTrue);
        expect(diff, lessThan(12));
      }
      for (final line in cue0.lines) {
        expect(line.width, lessThanOrEqualTo(16 + 1e-9));
      }
    });
  });

  group('CPS overflow', () {
    test('emits a structured CPS warning when a short cue is too dense', () {
      const processor = CaptionPostProcessor(
        policy: CaptionLineBreakPolicy(maxCps: 8, maxLineWidth: 80),
      );
      // 16 Latin units in 1000 ms = 16 CPS > 8.
      final result = processor.processWords([
        tw('abcdefghijklmnop', 0, 1000),
      ], language: 'en');
      expect(result.warnings, isNotEmpty);
      final cps = result.warnings.where(
        (w) => w.code == CaptionPostProcessWarningCode.cpsExceeded,
      );
      expect(cps, isNotEmpty);
      expect(cps.first.stableCode, CaptionPostProcessCodes.cpsExceeded);
      expect(cps.first.maxCps, 8);
      expect(cps.first.cps, greaterThan(8));
      expect(cps.first.startMs, 0);
      expect(cps.first.endMs, 1000);
      expect(result.cues.first.cpsExceeded, isTrue);
    });

    test('stays silent when reading speed is within the cap', () {
      const processor = CaptionPostProcessor(
        policy: CaptionLineBreakPolicy(maxCps: 20, maxLineWidth: 80),
      );
      final result = processor.processWords([
        tw('Hello', 0, 1000),
      ], language: 'en');
      expect(
        result.warnings.any(
          (w) => w.code == CaptionPostProcessWarningCode.cpsExceeded,
        ),
        isFalse,
      );
      expect(result.cues.first.cps, closeTo(5, 1e-9));
    });
  });

  group('glossary replacement', () {
    test('case-insensitive whole-word Latin match keeps timestamps', () {
      final processor = CaptionPostProcessor(
        glossary: [GlossaryRule(from: 'openai', to: 'OpenAI')],
      );
      final result = processor.applyGlossary([
        tw('The', 0, 200),
        tw(' OpenAI', 200, 600),
        tw(' model', 600, 900),
      ]);
      expect(result.replacements, hasLength(1));
      expect(result.replacements.first.startMs, 200);
      expect(result.replacements.first.endMs, 600);
      expect(result.words[1].text.trim(), 'OpenAI');
      expect(result.words[1].startMs, 200);
      expect(result.words[1].endMs, 600);
    });

    test('case-sensitive rule does not fire on a case mismatch', () {
      final processor = CaptionPostProcessor(
        glossary: [GlossaryRule(from: 'Apple', to: '苹果', caseSensitive: true)],
      );
      final result = processor.applyGlossary([
        tw('apple', 0, 300),
        tw(' pie', 300, 600),
      ]);
      expect(result.replacements, isEmpty);
      expect(result.words.first.text, 'apple');
    });

    test(
      'whole-word Latin does not replace a substring inside a longer word',
      () {
        final processor = CaptionPostProcessor(
          glossary: [GlossaryRule(from: 'cat', to: '🐱', wholeWord: true)],
        );
        final result = processor.applyGlossary([
          tw('category', 0, 400),
          tw(' cat', 400, 700),
        ]);
        expect(result.replacements, hasLength(1));
        expect(result.words.first.text, 'category');
        expect(result.words.last.text.trim(), '🐱');
        expect(result.words.last.startMs, 400);
        expect(result.words.last.endMs, 700);
      },
    );

    test('non-whole-word still replaces a Latin substring', () {
      final processor = CaptionPostProcessor(
        glossary: [GlossaryRule(from: 'cat', to: 'X', wholeWord: false)],
      );
      final result = processor.applyGlossary([tw('category', 10, 40)]);
      expect(result.replacements, hasLength(1));
      expect(result.words.single.text, 'Xegory');
      expect(result.words.single.startMs, 10);
      expect(result.words.single.endMs, 40);
    });

    test('multi-word phrase merges first startMs with last endMs', () {
      final processor = CaptionPostProcessor(
        glossary: [GlossaryRule(from: 'New York', to: 'NYC')],
      );
      final result = processor.applyGlossary([
        tw('Visit', 0, 200),
        tw(' New', 200, 400),
        tw(' York', 400, 800),
        tw(' today', 800, 1100),
      ]);
      expect(result.replacements, hasLength(1));
      expect(result.replacements.single.startMs, 200);
      expect(result.replacements.single.endMs, 800);
      expect(result.replacements.single.originalText.contains('New'), isTrue);
      expect(result.words.map((w) => w.text.trim()).toList(), [
        'Visit',
        'NYC',
        'today',
      ]);
      expect(result.words[1].startMs, 200);
      expect(result.words[1].endMs, 800);
    });

    test(
      'CJK phrase matches across character tokens and keeps span timing',
      () {
        final processor = CaptionPostProcessor(
          glossary: [GlossaryRule(from: '北京大学', to: 'Peking University')],
        );
        final result = processor.applyGlossary([
          tw('去', 0, 100),
          tw('北', 100, 200),
          tw('京', 200, 300),
          tw('大', 300, 400),
          tw('学', 400, 500),
          tw('上课', 500, 800),
        ]);
        expect(result.replacements, hasLength(1));
        expect(result.replacements.single.startMs, 100);
        expect(result.replacements.single.endMs, 500);
        expect(result.words[1].text, 'Peking University');
        expect(result.words[1].startMs, 100);
        expect(result.words[1].endMs, 500);
      },
    );
  });

  group('bilingual timeline alignment', () {
    const processor = CaptionPostProcessor();

    test(
      'reports 1:1 start/end offsets and a deterministic snap suggestion',
      () {
        final result = processor.alignBilingual(
          primary: [alignCue(id: 'p1', startMs: 0, endMs: 1000, text: '你好')],
          secondary: [
            alignCue(id: 's1', startMs: 80, endMs: 1100, text: 'Hello'),
          ],
        );
        expect(result.pairings, hasLength(1));
        expect(result.pairings.single.kind, BilingualPairingKind.oneToOne);
        expect(result.pairings.single.startOffsetMs, 80);
        expect(result.pairings.single.endOffsetMs, 100);
        expect(
          result.issues.any(
            (i) => i.kind == BilingualAlignmentIssueKind.startOffset,
          ),
          isTrue,
        );
        expect(
          result.issues.any(
            (i) => i.kind == BilingualAlignmentIssueKind.endOffset,
          ),
          isTrue,
        );
        expect(result.suggestions, hasLength(1));
        expect(
          result.suggestions.single.kind,
          BilingualAlignmentSuggestionKind.snapSecondaryToPrimary,
        );
        expect(result.suggestions.single.suggestedStartMs, 0);
        expect(result.suggestions.single.suggestedEndMs, 1000);
        expect(result.suggestions.single.applied, isFalse);
      },
    );

    test(
      'diagnoses 1:N overlap and suggests merging into the primary window',
      () {
        final result = processor.alignBilingual(
          primary: [alignCue(id: 'p1', startMs: 0, endMs: 2000, text: '整句')],
          secondary: [
            alignCue(id: 's1', startMs: 0, endMs: 900, text: 'Part one'),
            alignCue(id: 's2', startMs: 1000, endMs: 2000, text: 'Part two'),
          ],
        );
        expect(result.pairings.single.kind, BilingualPairingKind.oneToMany);
        expect(
          result.issues.any(
            (i) => i.kind == BilingualAlignmentIssueKind.overlapMismatch,
          ),
          isTrue,
        );
        expect(
          result.suggestions.single.kind,
          BilingualAlignmentSuggestionKind.mergeSecondariesToPrimaryWindow,
        );
        expect(result.suggestions.single.secondaryIds, ['s1', 's2']);
        expect(result.suggestions.single.suggestedStartMs, 0);
        expect(result.suggestions.single.suggestedEndMs, 2000);
      },
    );

    test('pairs a near-miss gap within offsetToleranceMs', () {
      final result = processor.alignBilingual(
        primary: [alignCue(id: 'p1', startMs: 0, endMs: 800, text: '上句')],
        secondary: [
          alignCue(id: 's1', startMs: 850, endMs: 1600, text: 'Next'),
        ],
        offsetToleranceMs: 200,
      );
      expect(result.pairings.single.kind, BilingualPairingKind.oneToOne);
      expect(
        result.issues.any(
          (i) => i.kind == BilingualAlignmentIssueKind.coverageGap,
        ),
        isTrue,
      );
      expect(result.suggestions.single.suggestedStartMs, 0);
    });

    test('reports unpaired cues when nothing is nearby', () {
      final result = processor.alignBilingual(
        primary: [alignCue(id: 'p1', startMs: 0, endMs: 400, text: 'A')],
        secondary: [alignCue(id: 's1', startMs: 5000, endMs: 5400, text: 'Z')],
        offsetToleranceMs: 200,
      );
      expect(
        result.issues.any(
          (i) => i.kind == BilingualAlignmentIssueKind.unpairedPrimary,
        ),
        isTrue,
      );
      expect(
        result.issues.any(
          (i) => i.kind == BilingualAlignmentIssueKind.unpairedSecondary,
        ),
        isTrue,
      );
    });
  });

  group('hand-edited caption protection', () {
    test('skips glossary and reflow when manualFields contains text', () {
      final processor = CaptionPostProcessor(
        glossary: [GlossaryRule(from: 'Hello', to: 'Hi')],
      );
      final original = cue(
        id: 'hand-1',
        words: [tw('Hello', 0, 400), tw(' world', 400, 900)],
      );
      final snapshotText = original.text;
      final snapshotStart = original.startMs;
      final snapshotEnd = original.endMs;
      final result = processor.processCaption(original, manualFields: {'text'});
      expect(result.protectedSkipped, hasLength(1));
      expect(result.protectedSkipped.single.id, 'hand-1');
      expect(result.protectedSkipped.single.reason, contains('manualFields'));
      expect(result.glossaryReplacements, isEmpty);
      expect(result.captions, hasLength(1));
      expect(identical(result.captions.single, original), isTrue);
      expect(result.captions.single.text, snapshotText);
      expect(result.captions.single.startMs, snapshotStart);
      expect(result.captions.single.endMs, snapshotEnd);
      expect(result.captions.single.words.map((w) => w.text), [
        'Hello',
        ' world',
      ]);
    });

    test('editedByUser / handEdited / locked flags also freeze the cue', () {
      const processor = CaptionPostProcessor();
      final a = cue(
        id: 'a',
        words: [tw('One.', 0, 400), tw(' Two', 900, 1300)],
      );
      final b = cue(id: 'b', words: [tw('Keep', 0, 300)]);
      final c = cue(id: 'c', words: [tw('Also', 0, 300)]);
      final result = processor.processCues([
        CaptionPostProcessInput(caption: a, editedByUser: true),
        CaptionPostProcessInput(caption: b, handEdited: true),
        CaptionPostProcessInput(caption: c, locked: true),
      ]);
      expect(result.protectedSkipped.map((s) => s.id), ['a', 'b', 'c']);
      expect(result.captions[0].text, a.text);
      expect(result.captions[0].startMs, a.startMs);
      expect(result.captions[0].endMs, a.endMs);
      expect(result.captions[1].text, b.text);
      expect(result.captions[2].text, c.text);
      // Unprotected text would have been split on the pause; a stays whole.
      expect(result.captions[0].words.length, a.words.length);
    });

    test('alignment never rewrites a protected secondary timeline or text', () {
      const processor = CaptionPostProcessor();
      final originalText = 'Hand-edited translation';
      final result = processor.alignBilingual(
        primary: [alignCue(id: 'p1', startMs: 0, endMs: 1000, text: '原文')],
        secondary: [
          alignCue(
            id: 's1',
            startMs: 120,
            endMs: 1300,
            text: originalText,
            editedByUser: true,
          ),
        ],
      );
      final skipped = result.protectedSkipped.single;
      expect(skipped.id, 's1');
      expect(skipped.text, originalText);
      expect(skipped.startMs, 120);
      expect(skipped.endMs, 1300);
      expect(skipped.reason, 'editedByUser');
      expect(result.suggestions.single.applied, isFalse);
      expect(result.suggestions.single.message, contains('protected'));
      // The input cue itself is unchanged.
      expect(result.pairings.single.secondaries.single.text, originalText);
      expect(result.pairings.single.secondaries.single.startMs, 120);
      expect(result.pairings.single.secondaries.single.endMs, 1300);
    });

    test('fromDocumentMap honors I-010 manualFields text/timing', () {
      final cueMap = CaptionAlignmentCue.fromDocumentMap({
        'id': 'cap-1',
        'text': 'already fixed',
        'language': 'zh',
        'startMs': 10,
        'endMs': 410,
        'manualFields': ['text', 'timing'],
      });
      expect(cueMap.isProtected, isTrue);
      expect(cueMap.protectionReason, contains('text'));
      expect(cueMap.text, 'already fixed');
      expect(cueMap.startMs, 10);
      expect(cueMap.endMs, 410);
    });
  });

  group('empty and boundary inputs', () {
    const processor = CaptionPostProcessor();

    test('empty word list and empty cue list degrade without throwing', () {
      final emptyWords = processor.processWords(const []);
      expect(emptyWords.captions, isEmpty);
      expect(
        emptyWords.warnings.single.code,
        CaptionPostProcessWarningCode.emptyInput,
      );
      final emptyCues = processor.processCues(const []);
      expect(emptyCues.captions, isEmpty);
      expect(emptyCues.warnings, isNotEmpty);
    });

    test('empty bilingual tracks return no pairings or suggestions', () {
      final result = processor.alignBilingual(
        primary: const [],
        secondary: const [],
      );
      expect(result.pairings, isEmpty);
      expect(result.issues, isEmpty);
      expect(result.suggestions, isEmpty);
      expect(result.protectedSkipped, isEmpty);
    });

    test('instant words still produce a valid WordTimedCaption', () {
      final result = processor.processWords([tw('x', 50, 50)]);
      expect(result.captions, hasLength(1));
      expect(
        result.captions.single.endMs,
        greaterThan(result.captions.single.startMs),
      );
      expect(result.captions.single.words.single.text, 'x');
    });
  });
}
