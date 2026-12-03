import 'dart:convert';

import 'package:json_canonicalizer/json_canonicalizer.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

CaptionQaCue qaCue({
  required String id,
  required int startMs,
  required int endMs,
  required String text,
  String language = 'en',
  bool userEdited = false,
  bool protected = false,
  bool manuallyEdited = false,
  bool editedByUser = false,
  bool handEdited = false,
  bool locked = false,
  Set<String> manualFields = const {},
}) => CaptionQaCue(
  id: id,
  startMs: startMs,
  endMs: endMs,
  text: text,
  language: language,
  userEdited: userEdited,
  protected: protected,
  manuallyEdited: manuallyEdited,
  editedByUser: editedByUser,
  handEdited: handEdited,
  locked: locked,
  manualFields: manualFields,
);

List<CaptionQaViolation> ofCode(CaptionQaReport report, String code) => [
  for (final item in report.violations)
    if (item.code == code) item,
];

void main() {
  group('CaptionQaPreset', () {
    test('Netflix, YouTube, and short-video presets differ as specified', () {
      expect(CaptionQaPreset.netflix.id, 'netflix');
      expect(CaptionQaPreset.netflix.maxCps, 20.0);
      expect(CaptionQaPreset.netflix.minDwellMs, 833);
      expect(CaptionQaPreset.netflix.maxDwellMs, 7000);
      expect(CaptionQaPreset.netflix.minGapMs, 84);
      expect(CaptionQaPreset.netflix.maxLineWidth, 42.0);
      expect(CaptionQaPreset.netflix.maxLines, 2);
      expect(CaptionQaPreset.netflix.cjkWidth, 2.0);
      expect(CaptionQaPreset.netflix.latinWidth, 1.0);

      expect(CaptionQaPreset.youtube.id, 'youtube');
      expect(CaptionQaPreset.youtube.maxCps, 25.0);
      expect(CaptionQaPreset.youtube.minDwellMs, 700);
      expect(CaptionQaPreset.youtube.maxDwellMs, 7000);
      expect(CaptionQaPreset.youtube.minGapMs, 40);
      expect(CaptionQaPreset.youtube.maxLineWidth, 42.0);
      expect(CaptionQaPreset.youtube.maxLines, 2);

      expect(CaptionQaPreset.shortVideoVertical.id, 'shortVideoVertical');
      expect(CaptionQaPreset.shortVideoVertical.maxCps, 22.0);
      expect(CaptionQaPreset.shortVideoVertical.minDwellMs, 500);
      expect(CaptionQaPreset.shortVideoVertical.maxDwellMs, 4000);
      expect(CaptionQaPreset.shortVideoVertical.minGapMs, 40);
      expect(CaptionQaPreset.shortVideoVertical.maxLineWidth, 24.0);
      expect(CaptionQaPreset.shortVideoVertical.maxLines, 2);

      expect(CaptionQaPreset.netflix == CaptionQaPreset.youtube, isFalse);
      expect(
        CaptionQaPreset.youtube.maxLineWidth >
            CaptionQaPreset.shortVideoVertical.maxLineWidth,
        isTrue,
      );
    });

    test('custom constructor and canonical JSON round-trip', () {
      const custom = CaptionQaPreset(
        id: 'broadcast',
        maxCps: 15.0,
        minDwellMs: 1000,
        maxDwellMs: 5000,
        minGapMs: 80,
        maxLineWidth: 36.0,
        maxLines: 2,
      );
      final restored = CaptionQaPreset.fromJson(
        jsonDecode(custom.canonicalJson) as Map<String, dynamic>,
      );
      expect(restored, custom);
      expect(restored.canonicalJson, custom.canonicalJson);
      expect(restored.canonicalHash, custom.canonicalHash);
      expect(
        CaptionQaPreset.fromJson(CaptionQaPreset.netflix.toJson()),
        CaptionQaPreset.netflix,
      );
    });

    test('invalid presets are rejected', () {
      expect(
        () => const CaptionQaPreset(
          maxCps: 0,
          minDwellMs: 100,
          maxDwellMs: 1000,
          minGapMs: 0,
          maxLineWidth: 20,
          maxLines: 2,
        ).validate(),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            CaptionQaCodes.presetInvalid,
          ),
        ),
      );
    });
  });

  group('CaptionQaCue', () {
    test('builds from WordTimedCaption and preserves protection flags', () {
      final caption = WordTimedCaption(
        id: 'w1',
        startMs: 100,
        endMs: 1100,
        language: 'zh',
        text: '你好世界',
        words: [
          TimedWord(text: '你好', startMs: 100, endMs: 600),
          TimedWord(text: '世界', startMs: 600, endMs: 1100),
        ],
      );
      final cue = CaptionQaCue.fromWordTimedCaption(
        caption,
        userEdited: true,
        manualFields: const {'text'},
      );
      expect(cue.id, 'w1');
      expect(cue.startMs, 100);
      expect(cue.endMs, 1100);
      expect(cue.text, '你好世界');
      expect(cue.language, 'zh');
      expect(cue.userEdited, isTrue);
      expect(cue.isProtected, isTrue);
      expect(
        CaptionQaCue.fromJson(
          jsonDecode(cue.canonicalJson) as Map<String, dynamic>,
        ).canonicalHash,
        cue.canonicalHash,
      );
    });

    test('manuallyEdited and manualFields are treated as protected', () {
      expect(
        qaCue(
          id: 'a',
          startMs: 0,
          endMs: 1000,
          text: 'Hi',
          manuallyEdited: true,
        ).isProtected,
        isTrue,
      );
      expect(
        qaCue(
          id: 'b',
          startMs: 0,
          endMs: 1000,
          text: 'Hi',
          manualFields: const {'timing'},
        ).isProtected,
        isTrue,
      );
      expect(
        qaCue(id: 'c', startMs: 0, endMs: 1000, text: 'Hi').isProtected,
        isFalse,
      );
    });
  });

  group('CaptionQaEngine graded findings', () {
    const engineNetflix = CaptionQaEngine();
    const engineYoutube = CaptionQaEngine(preset: CaptionQaPreset.youtube);
    const engineShort = CaptionQaEngine(
      preset: CaptionQaPreset.shortVideoVertical,
    );

    test('empty input is a clean pass', () {
      final report = engineNetflix.inspect(const []);
      expect(report.passed, isTrue);
      expect(report.isClean, isTrue);
      expect(report.errorCount, 0);
      expect(report.warningCount, 0);
      expect(report.affectedCueIds, isEmpty);
      expect(report.cues, isEmpty);
    });

    test('time overlap, reverse, and zero duration are errors', () {
      final report = engineNetflix.inspect([
        qaCue(id: 'a', startMs: 0, endMs: 1000, text: 'First cue text here'),
        qaCue(id: 'b', startMs: 900, endMs: 1900, text: 'Second cue text here'),
        qaCue(id: 'rev', startMs: 3000, endMs: 2000, text: 'Backwards'),
        qaCue(id: 'zero', startMs: 4000, endMs: 4000, text: 'Instant'),
      ]);
      expect(ofCode(report, CaptionQaCodes.overlap), hasLength(1));
      expect(ofCode(report, CaptionQaCodes.overlap).single.cueIds, ['a', 'b']);
      expect(ofCode(report, CaptionQaCodes.overlap).single.adjacentCueId, 'b');
      expect(ofCode(report, CaptionQaCodes.overlap).single.value, 100);
      expect(ofCode(report, CaptionQaCodes.timeReversed).single.cueIds, [
        'rev',
      ]);
      expect(ofCode(report, CaptionQaCodes.zeroDuration).single.cueIds, [
        'zero',
      ]);
      expect(report.errorCount, greaterThanOrEqualTo(3));
      expect(report.passed, isFalse);
      expect(report.affectedCueIds, containsAll(['a', 'b', 'rev', 'zero']));
    });

    test('empty text is an error', () {
      final report = engineNetflix.inspect([
        qaCue(id: 'blank', startMs: 0, endMs: 1000, text: '   '),
      ]);
      expect(ofCode(report, CaptionQaCodes.emptyText), hasLength(1));
      expect(report.passed, isFalse);
    });

    test('CPS, dwell, and gap thresholds differ by preset', () {
      // 21 Latin cells in 1000 ms => 21 CPS: over Netflix 20, under YouTube 25.
      final fast = qaCue(
        id: 'fast',
        startMs: 0,
        endMs: 1000,
        text: '123456789012345678901',
      );
      final netflixFast = engineNetflix.inspect([fast]);
      final youtubeFast = engineYoutube.inspect([fast]);
      expect(ofCode(netflixFast, CaptionQaCodes.cpsExceeded), hasLength(1));
      expect(ofCode(youtubeFast, CaptionQaCodes.cpsExceeded), isEmpty);
      expect(
        ofCode(netflixFast, CaptionQaCodes.cpsExceeded).single.threshold,
        20.0,
      );

      // 600 ms dwell: below Netflix 833 and YouTube 700, ok for short-video 500.
      final shortDwell = qaCue(
        id: 'short',
        startMs: 0,
        endMs: 600,
        text: 'Hi there',
      );
      expect(
        ofCode(
          engineNetflix.inspect([shortDwell]),
          CaptionQaCodes.dwellTooShort,
        ),
        hasLength(1),
      );
      expect(
        ofCode(
          engineYoutube.inspect([shortDwell]),
          CaptionQaCodes.dwellTooShort,
        ),
        hasLength(1),
      );
      expect(
        ofCode(engineShort.inspect([shortDwell]), CaptionQaCodes.dwellTooShort),
        isEmpty,
      );

      final longDwell = qaCue(
        id: 'long',
        startMs: 0,
        endMs: 8000,
        text: 'A short line',
      );
      expect(
        ofCode(engineNetflix.inspect([longDwell]), CaptionQaCodes.dwellTooLong),
        hasLength(1),
      );
      expect(
        ofCode(engineShort.inspect([longDwell]), CaptionQaCodes.dwellTooLong),
        hasLength(1),
      );
      expect(
        ofCode(
          engineNetflix.inspect([
            qaCue(id: 'ok', startMs: 0, endMs: 7000, text: 'Fits Netflix max'),
          ]),
          CaptionQaCodes.dwellTooLong,
        ),
        isEmpty,
      );

      // 50 ms gap: too short for Netflix 84, legal for YouTube / short-video 40.
      final gapCues = [
        qaCue(id: 'g1', startMs: 0, endMs: 1000, text: 'First'),
        qaCue(id: 'g2', startMs: 1050, endMs: 2050, text: 'Second'),
      ];
      final netflixGap = engineNetflix.inspect(gapCues);
      final youtubeGap = engineYoutube.inspect(gapCues);
      expect(ofCode(netflixGap, CaptionQaCodes.gapTooShort), hasLength(1));
      expect(ofCode(netflixGap, CaptionQaCodes.gapTooShort).single.value, 50);
      expect(
        ofCode(netflixGap, CaptionQaCodes.gapTooShort).single.threshold,
        84,
      );
      expect(ofCode(youtubeGap, CaptionQaCodes.gapTooShort), isEmpty);
      expect(
        ofCode(engineShort.inspect(gapCues), CaptionQaCodes.gapTooShort),
        isEmpty,
      );
    });

    test('CJK and Latin over-width lines and max line count', () {
      // 15 fullwidth CJK cells = 30.0, over short-video 24, under Netflix 42.
      const cjk = '这是一行超过限制的中文字幕内容';
      expect(cjk.runes.length, 15);
      final cjkCue = qaCue(id: 'cjk', startMs: 0, endMs: 2000, text: cjk);
      final shortReport = engineShort.inspect([cjkCue]);
      final netflixReport = engineNetflix.inspect([cjkCue]);
      expect(
        ofCode(shortReport, CaptionQaCodes.lineWidthExceeded),
        hasLength(1),
      );
      expect(
        ofCode(shortReport, CaptionQaCodes.lineWidthExceeded).single.value,
        30.0,
      );
      expect(ofCode(netflixReport, CaptionQaCodes.lineWidthExceeded), isEmpty);

      // 43 Latin cells, over both 42-wide presets.
      final latin = qaCue(
        id: 'latin',
        startMs: 0,
        endMs: 3000,
        text: '1234567890123456789012345678901234567890123',
      );
      expect(
        ofCode(
          engineNetflix.inspect([latin]),
          CaptionQaCodes.lineWidthExceeded,
        ),
        hasLength(1),
      );

      final threeLines = qaCue(
        id: 'tri',
        startMs: 0,
        endMs: 2000,
        text: 'one\ntwo\nthree',
      );
      final lines = engineNetflix.inspect([threeLines]);
      expect(ofCode(lines, CaptionQaCodes.maxLinesExceeded), hasLength(1));
      expect(ofCode(lines, CaptionQaCodes.maxLinesExceeded).single.value, 3);
      expect(
        ofCode(lines, CaptionQaCodes.maxLinesExceeded).single.severity,
        CaptionQaSeverity.error,
      );
      expect(lines.passed, isFalse);
    });

    test('mixed batch lists errors and warnings with affected ids', () {
      final report = engineNetflix.inspect([
        qaCue(
          id: 'wide',
          startMs: 0,
          endMs: 1000,
          text: '1234567890123456789012345678901234567890123',
        ),
        qaCue(
          id: 'next',
          startMs: 1020,
          endMs: 2020,
          text: 'Follows too close',
        ),
      ]);
      expect(report.warningCount, greaterThanOrEqualTo(2));
      expect(
        report.violations.any((v) => v.severity == CaptionQaSeverity.warning),
        isTrue,
      );
      expect(report.affectedCueIds, containsAll(['wide', 'next']));
    });
  });

  group('CaptionAutoFixer', () {
    const fixer = CaptionAutoFixer();
    const engine = CaptionQaEngine();

    test('fixes overlap and short gaps without mutating inputs', () {
      final first = qaCue(
        id: 'a',
        startMs: 0,
        endMs: 1000,
        text: 'Hello there friends',
      );
      final second = qaCue(
        id: 'b',
        startMs: 900,
        endMs: 2000,
        text: 'Welcome aboard',
      );
      final input = [first, second];
      final result = fixer.fix(input);

      expect(identical(input[0], first), isTrue);
      expect(identical(input[1], second), isTrue);
      expect(input[0].endMs, 1000);
      expect(input[1].startMs, 900);
      expect(identical(result.cues[0], first), isFalse);

      expect(result.cues[0].endMs, 900 - CaptionQaPreset.netflix.minGapMs);
      expect(result.cues[0].endMs, 816);
      expect(result.cues[1].startMs, 900);
      expect(result.cues[1].endMs, 2000);
      expect(result.cues[0].startMs, 0);
      expect(ofCode(result.reportBefore, CaptionQaCodes.overlap), hasLength(1));
      expect(ofCode(result.reportAfter, CaptionQaCodes.overlap), isEmpty);
      expect(ofCode(result.reportAfter, CaptionQaCodes.gapTooShort), isEmpty);
      expect(result.changes, isNotEmpty);
      expect(result.changes.every((c) => c.cueId == 'a'), isTrue);

      final gappy = [
        qaCue(id: 'g1', startMs: 0, endMs: 1000, text: 'First line'),
        qaCue(id: 'g2', startMs: 1040, endMs: 2200, text: 'Second line'),
      ];
      final gapFix = fixer.fix(gappy);
      expect(gappy[0].endMs, 1000);
      expect(gapFix.cues[0].endMs, 1040 - 84);
      expect(
        ofCode(gapFix.reportBefore, CaptionQaCodes.gapTooShort),
        hasLength(1),
      );
      expect(ofCode(gapFix.reportAfter, CaptionQaCodes.gapTooShort), isEmpty);
      expect(
        engine
            .inspect(gapFix.cues)
            .violations
            .where(
              (v) =>
                  v.code == CaptionQaCodes.overlap ||
                  v.code == CaptionQaCodes.gapTooShort,
            ),
        isEmpty,
      );
    });

    test('wraps overlong CJK and Latin lines without breaking Latin words', () {
      const cjk = '这是一行超过限制的中文字幕内容';
      final cjkCue = qaCue(id: 'cjk', startMs: 0, endMs: 2500, text: cjk);
      final cjkFix = const CaptionAutoFixer(
        preset: CaptionQaPreset.shortVideoVertical,
      ).fix([cjkCue]);
      expect(cjkCue.text, cjk);
      expect(cjkFix.cues.single.text, isNot(cjk));
      expect(cjkFix.cues.single.text.contains('\n'), isTrue);
      final wrappedLines = cjkFix.cues.single.text.split('\n');
      expect(wrappedLines.length, lessThanOrEqualTo(2));
      for (final line in wrappedLines) {
        expect(
          CaptionPostProcessor.equivalentWidth(
            line,
            CaptionQaPreset.shortVideoVertical.lineBreakPolicy,
          ),
          lessThanOrEqualTo(24.0),
        );
      }
      expect(
        ofCode(cjkFix.reportAfter, CaptionQaCodes.lineWidthExceeded),
        isEmpty,
      );
      expect(wrappedLines.join(), cjk);

      const latin =
          'These extraordinary typography demonstrations overwhelm layout';
      // "extraordinary" (13) and "demonstrations" (14) must stay intact.
      final latinCue = qaCue(id: 'latin', startMs: 0, endMs: 4000, text: latin);
      final latinFix = const CaptionAutoFixer(
        preset: CaptionQaPreset.shortVideoVertical,
      ).fix([latinCue]);
      expect(latinCue.text.contains('\n'), isFalse);
      expect(latinFix.cues.single.text.contains('\n'), isTrue);
      expect(latinFix.cues.single.text.contains('extraordinary'), isTrue);
      expect(latinFix.cues.single.text.contains('demonstrations'), isTrue);
      expect(
        latinFix.cues.single.text
            .replaceAll('\n', ' ')
            .replaceAll(RegExp(r' +'), ' ')
            .trim(),
        latin,
      );
      expect(latinFix.cues.single.text.contains('extra\n'), isFalse);
      expect(latinFix.cues.single.text.contains('demonst\n'), isFalse);
      expect(latinFix.cues.single.text.split('\n').join(' '), latin);
    });

    test('userEdited cues are never changed, including adjacent overlaps', () {
      final edited = qaCue(
        id: 'locked',
        startMs: 0,
        endMs: 1000,
        text: '1234567890123456789012345678901234567890123',
        userEdited: true,
      );
      final neighbor = qaCue(
        id: 'open',
        startMs: 900,
        endMs: 2500,
        text: 'I can move',
      );
      final result = fixer.fix([edited, neighbor]);

      expect(result.cues[0].startMs, 0);
      expect(result.cues[0].endMs, 1000);
      expect(result.cues[0].text, edited.text);
      expect(result.cues[0].userEdited, isTrue);
      expect(result.skippedUserEditedCount, 1);
      expect(result.skippedUserEditedIds, ['locked']);
      expect(result.cues[1].startMs, greaterThanOrEqualTo(1000 + 84));
      expect(result.cues[1].endMs, 2500);
      expect(result.cues[1].text, 'I can move');
      expect(ofCode(result.reportAfter, CaptionQaCodes.overlap), isEmpty);
      expect(
        ofCode(result.reportAfter, CaptionQaCodes.lineWidthExceeded),
        hasLength(1),
      );
      expect(
        ofCode(
          result.reportAfter,
          CaptionQaCodes.lineWidthExceeded,
        ).single.cueIds,
        ['locked'],
      );
    });

    test('both userEdited overlapping cues stay untouched and are counted', () {
      final a = qaCue(
        id: 'edit-a',
        startMs: 0,
        endMs: 1000,
        text: 'Left hand edit',
        userEdited: true,
      );
      final b = qaCue(
        id: 'edit-b',
        startMs: 900,
        endMs: 2000,
        text: 'Right hand edit',
        userEdited: true,
      );
      final result = fixer.fix([a, b]);
      expect(result.cues[0].startMs, 0);
      expect(result.cues[0].endMs, 1000);
      expect(result.cues[0].text, a.text);
      expect(result.cues[1].startMs, 900);
      expect(result.cues[1].endMs, 2000);
      expect(result.cues[1].text, b.text);
      expect(result.changes, isEmpty);
      expect(result.skippedUserEditedCount, 2);
      expect(result.skippedUserEditedIds, ['edit-a', 'edit-b']);
      expect(ofCode(result.reportAfter, CaptionQaCodes.overlap), hasLength(1));
    });

    test('manuallyEdited compatibility flag is also skipped', () {
      final manual = qaCue(
        id: 'manual',
        startMs: 0,
        endMs: 1000,
        text: 'Keep my timing',
        manuallyEdited: true,
      );
      final other = qaCue(
        id: 'other',
        startMs: 920,
        endMs: 2000,
        text: 'Adjust me',
      );
      final result = fixer.fix([manual, other]);
      expect(result.cues[0].endMs, 1000);
      expect(result.skippedUserEditedIds, ['manual']);
      expect(result.cues[1].startMs, greaterThan(manual.endMs));
    });
  });

  group('canonical JSON round-trip and boundaries', () {
    test('CaptionQaReport and CaptionAutoFixResult round-trip', () {
      const engine = CaptionQaEngine();
      const fixer = CaptionAutoFixer();
      final cues = [
        qaCue(
          id: 'a',
          startMs: 0,
          endMs: 1000,
          text: '1234567890123456789012345678901234567890123',
        ),
        qaCue(id: 'b', startMs: 920, endMs: 2500, text: 'Next line of speech'),
      ];
      final report = engine.inspect(cues);
      final reportRestored = CaptionQaReport.fromJson(
        jsonDecode(report.canonicalJson) as Map<String, dynamic>,
      );
      expect(reportRestored.canonicalJson, report.canonicalJson);
      expect(reportRestored.canonicalHash, report.canonicalHash);
      expect(reportRestored.errorCount, report.errorCount);
      expect(reportRestored.warningCount, report.warningCount);
      expect(reportRestored.passed, report.passed);
      expect(canonicalize(report.toJson()), report.canonicalJson);

      final fix = fixer.fix(cues);
      final fixRestored = CaptionAutoFixResult.fromJson(
        jsonDecode(fix.canonicalJson) as Map<String, dynamic>,
      );
      expect(fixRestored.canonicalJson, fix.canonicalJson);
      expect(fixRestored.canonicalHash, fix.canonicalHash);
      expect(fixRestored.skippedUserEditedCount, 0);
      expect(fixRestored.cues.map((c) => c.toJson()).toList(), [
        for (final cue in fix.cues) cue.toJson(),
      ]);
      expect(canonicalize(fix.toJson()), fix.canonicalJson);
    });

    test('empty and single-cue boundaries', () {
      const fixer = CaptionAutoFixer();
      final empty = fixer.fix(const []);
      expect(empty.cues, isEmpty);
      expect(empty.changes, isEmpty);
      expect(empty.skippedUserEditedCount, 0);
      expect(empty.reportAfter.isClean, isTrue);
      expect(
        CaptionAutoFixResult.fromJson(
          jsonDecode(empty.canonicalJson) as Map<String, dynamic>,
        ).canonicalHash,
        empty.canonicalHash,
      );

      final single = fixer.fix([
        qaCue(id: 'only', startMs: 0, endMs: 1200, text: 'Just one cue'),
      ]);
      expect(single.cues, hasLength(1));
      expect(single.reportAfter.isClean, isTrue);
      expect(single.changes, isEmpty);
    });
  });
}
