import 'dart:convert';

import 'package:json_canonicalizer/json_canonicalizer.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

Matcher throwsCode(String code) => throwsA(
  isA<MultilocaleSubtitleException>().having(
    (error) => error.code,
    'code',
    code,
  ),
);

void expectCanonicalRoundtrip<T>(
  T original,
  T Function(Map<String, Object?> json) fromJson,
  String Function(T value) hashOf,
  Map<String, Object?> Function(T value) toJson,
) {
  final restored = fromJson(toJson(original));
  expect(hashOf(restored), hashOf(original));
  expect(canonicalize(toJson(restored)), canonicalize(toJson(original)));

  final decoded = Map<String, dynamic>.from(
    jsonDecode(canonicalize(toJson(original))) as Map<String, dynamic>,
  );
  final reordered = {
    for (final key in decoded.keys.toList().reversed) key: decoded[key],
  };
  expect(hashOf(fromJson(reordered)), hashOf(original));
  expect(hashOf(original), startsWith('sha256:'));
  expect(hashOf(original).length, 7 + 64);
}

LocalizedSubtitleCue cue({
  required String cueId,
  int startMs = 0,
  int endMs = 2000,
  String sourceText = 'Hello world',
  String? translatedText,
  SubtitleTranslationStatus status = SubtitleTranslationStatus.untranslated,
}) => LocalizedSubtitleCue(
  cueId: cueId,
  startMs: startMs,
  endMs: endMs,
  sourceText: sourceText,
  translatedText: translatedText,
  status: status,
);

SubtitleLocaleTrack track({
  String trackId = 'track-en',
  String locale = 'en-US',
  String? primaryLocale,
  String? secondaryLocale,
  bool? isRtl,
  List<LocalizedSubtitleCue>? cues,
}) => SubtitleLocaleTrack(
  trackId: trackId,
  locale: locale,
  primaryLocale: primaryLocale,
  secondaryLocale: secondaryLocale,
  isRtl: isRtl,
  cues: cues ?? [cue(cueId: 'c1')],
);

void main() {
  group('Bcp47Locale and script-family inference', () {
    test('normalizes en-US, zh-Hans, ja-JP, ar-SA, es-ES and infers RTL', () {
      final en = Bcp47Locale.parse('EN-us');
      expect(en.tag, 'en-US');
      expect(en.language, 'en');
      expect(en.region, 'US');
      expect(en.family, LocaleScriptFamily.latin);
      expect(en.defaultRtl, isFalse);

      final zh = Bcp47Locale.parse('zh-hans');
      expect(zh.tag, 'zh-Hans');
      expect(zh.script, 'Hans');
      expect(zh.family, LocaleScriptFamily.cjk);
      expect(zh.defaultRtl, isFalse);

      final ja = Bcp47Locale.parse('JA-jp');
      expect(ja.tag, 'ja-JP');
      expect(ja.family, LocaleScriptFamily.cjk);

      final ar = Bcp47Locale.parse('ar-sa');
      expect(ar.tag, 'ar-SA');
      expect(ar.family, LocaleScriptFamily.rtl);
      expect(ar.defaultRtl, isTrue);

      final es = Bcp47Locale.parse('es-es');
      expect(es.tag, 'es-ES');
      expect(es.family, LocaleScriptFamily.latin);

      expect(Bcp47Locale.parse('he-IL').defaultRtl, isTrue);
      expect(Bcp47Locale.parse('fa-IR').family, LocaleScriptFamily.rtl);
      expect(Bcp47Locale.parse('ur-PK').defaultRtl, isTrue);

      expect(
        () => Bcp47Locale.parse('not a locale'),
        throwsCode(MultilocaleSubtitleCodes.invalidLocale),
      );

      expectCanonicalRoundtrip(
        zh,
        (json) => Bcp47Locale.parse(json['tag'] as String),
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
    });
  });

  group('SubtitleLocaleTrack and LocalizedSubtitleCue', () {
    test(
      'binds primary/secondary locales and honors explicit RTL override',
      () {
        final english = track(
          trackId: 'track-en',
          locale: 'en-US',
          primaryLocale: 'en-us',
          secondaryLocale: 'ar-sa',
          cues: [cue(cueId: 'c1', sourceText: 'Hello')],
        );
        final arabic = track(
          trackId: 'track-ar',
          locale: 'AR-SA',
          primaryLocale: 'en-US',
          secondaryLocale: 'ar-SA',
          cues: [
            cue(cueId: 'c1', sourceText: 'Hello', translatedText: 'مرحبا'),
          ],
        );

        expect(english.locale, 'en-US');
        expect(english.primaryLocale, 'en-US');
        expect(english.secondaryLocale, 'ar-SA');
        expect(english.isBilingualBound, isTrue);
        expect(english.isPrimary, isTrue);
        expect(english.isRtl, isFalse);

        expect(arabic.locale, 'ar-SA');
        expect(arabic.isSecondary, isTrue);
        expect(arabic.isRtl, isTrue);
        expect(arabic.scriptFamily, LocaleScriptFamily.rtl);

        final forcedLtr = track(
          trackId: 'track-ar-ltr',
          locale: 'ar-SA',
          isRtl: false,
        );
        expect(forcedLtr.isRtl, isFalse);

        final forcedRtl = track(
          trackId: 'track-en-rtl',
          locale: 'en-US',
          isRtl: true,
        );
        expect(forcedRtl.isRtl, isTrue);
      },
    );

    test('covers all four translation statuses and locked protection', () {
      final statuses = [
        SubtitleTranslationStatus.untranslated,
        SubtitleTranslationStatus.machineDraft,
        SubtitleTranslationStatus.reviewed,
        SubtitleTranslationStatus.locked,
      ];
      expect(statuses.map((s) => s.toJson()).toList(), [
        'untranslated',
        'machineDraft',
        'reviewed',
        'locked',
      ]);
      expect(
        SubtitleTranslationStatus.fromJson('machine_draft'),
        SubtitleTranslationStatus.machineDraft,
      );

      final open = cue(
        cueId: 'c-open',
        sourceText: 'Hello',
        translatedText: 'Hola',
        status: SubtitleTranslationStatus.reviewed,
      );
      final updated = open.copyWith(translatedText: 'Buenos días');
      expect(updated.translatedText, 'Buenos días');
      expect(updated.displayText, 'Buenos días');

      final locked = open.copyWith(status: SubtitleTranslationStatus.locked);
      expect(locked.isLocked, isTrue);
      expect(
        () => locked.copyWith(translatedText: 'Adiós'),
        throwsCode(MultilocaleSubtitleCodes.cueLocked),
      );
      final unlocked = locked.unlock(to: SubtitleTranslationStatus.reviewed);
      expect(unlocked.status, SubtitleTranslationStatus.reviewed);
      expect(
        unlocked.copyWith(translatedText: 'Adiós').translatedText,
        'Adiós',
      );
    });

    test('canonical JSON round-trip and hash stay identical', () {
      final sample = track(
        trackId: 'track-zh',
        locale: 'zh-Hans',
        primaryLocale: 'en-US',
        secondaryLocale: 'zh-Hans',
        cues: [
          cue(
            cueId: 'c2',
            startMs: 2500,
            endMs: 4000,
            sourceText: 'Good morning',
            translatedText: '早上好',
            status: SubtitleTranslationStatus.reviewed,
          ),
          cue(
            cueId: 'c1',
            startMs: 0,
            endMs: 2000,
            sourceText: 'Hello',
            translatedText: '你好',
            status: SubtitleTranslationStatus.machineDraft,
          ),
        ],
      );
      expect(sample.cues.map((c) => c.cueId).toList(), ['c1', 'c2']);
      expectCanonicalRoundtrip(
        sample,
        SubtitleLocaleTrack.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
      expectCanonicalRoundtrip(
        sample.cues.first,
        LocalizedSubtitleCue.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
    });
  });

  group('TranslationGlossary', () {
    final glossary = TranslationGlossary(
      glossaryId: 'gloss-prod',
      entries: [
        TranslationGlossaryEntry(
          entryId: 'e-openai',
          sourceTerm: 'OpenAI',
          translations: const {'zh-Hans': '开放人工智能', 'es-ES': 'OpenAI'},
        ),
        TranslationGlossaryEntry(
          entryId: 'e-grok',
          sourceTerm: 'Grok',
          doNotTranslate: true,
        ),
        TranslationGlossaryEntry(
          entryId: 'e-art',
          sourceTerm: 'art',
          translations: const {'zh-Hans': '艺术'},
          caseSensitive: false,
          wholeWord: true,
        ),
        TranslationGlossaryEntry(
          entryId: 'e-beijing',
          sourceTerm: '北京',
          translations: const {'en-US': 'Beijing'},
          wholeWord: true,
        ),
        TranslationGlossaryEntry(
          entryId: 'e-exact',
          sourceTerm: 'Studio',
          translations: const {'zh-Hans': '工作室'},
          caseSensitive: true,
        ),
      ],
    );

    test('detects case-sensitive and case-insensitive term hits', () {
      final insensitive = track(
        trackId: 'track-zh',
        locale: 'zh-Hans',
        cues: [
          cue(
            cueId: 'c1',
            sourceText: 'Welcome to openai today',
            translatedText: '欢迎来到今天',
            status: SubtitleTranslationStatus.machineDraft,
          ),
        ],
      );
      final missing = glossary.detectViolations(insensitive);
      expect(missing.map((v) => v.entryId), contains('e-openai'));
      expect(
        missing.where((v) => v.entryId == 'e-openai').single.type,
        GlossaryViolationType.missingTargetTranslation,
      );
      expect(
        missing.where((v) => v.entryId == 'e-openai').single.expectedText,
        '开放人工智能',
      );

      final exact = track(
        trackId: 'track-zh',
        locale: 'zh-Hans',
        cues: [
          cue(
            cueId: 'c1',
            sourceText: 'studio is ready',
            translatedText: '一切就绪',
            status: SubtitleTranslationStatus.machineDraft,
          ),
        ],
      );
      expect(
        glossary.detectViolations(exact).map((v) => v.entryId),
        isNot(contains('e-exact')),
      );

      final exactHit = track(
        trackId: 'track-zh',
        locale: 'zh-Hans',
        cues: [
          cue(
            cueId: 'c1',
            sourceText: 'Studio is ready',
            translatedText: '一切就绪',
            status: SubtitleTranslationStatus.machineDraft,
          ),
        ],
      );
      expect(
        glossary
            .detectViolations(exactHit)
            .where((v) => v.entryId == 'e-exact')
            .single
            .expectedText,
        '工作室',
      );
    });

    test('whole-word Latin vs CJK substring and do-not-translate', () {
      final latin = track(
        trackId: 'track-zh',
        locale: 'zh-Hans',
        cues: [
          cue(
            cueId: 'c-art',
            sourceText: 'The artist arrived',
            translatedText: '艺术家到了',
            status: SubtitleTranslationStatus.reviewed,
          ),
        ],
      );
      expect(
        glossary.detectViolations(latin).map((v) => v.entryId),
        isNot(contains('e-art')),
      );

      final cjk = track(
        trackId: 'track-en',
        locale: 'en-US',
        cues: [
          cue(
            cueId: 'c-bj',
            sourceText: '去北京旅游',
            translatedText: 'A trip out of town',
            status: SubtitleTranslationStatus.machineDraft,
          ),
        ],
      );
      expect(
        glossary
            .detectViolations(cjk)
            .where((v) => v.entryId == 'e-beijing')
            .single
            .expectedText,
        'Beijing',
      );

      final leaked = track(
        trackId: 'track-zh',
        locale: 'zh-Hans',
        cues: [
          cue(
            cueId: 'c-brand',
            sourceText: 'Try Grok today',
            translatedText: '今天试试那个助手',
            status: SubtitleTranslationStatus.machineDraft,
          ),
        ],
      );
      final preservedFail = glossary
          .detectViolations(leaked)
          .where((v) => v.entryId == 'e-grok')
          .single;
      expect(
        preservedFail.type,
        GlossaryViolationType.doNotTranslateNotPreserved,
      );
      expect(preservedFail.expectedText, 'Grok');

      final preserved = track(
        trackId: 'track-zh',
        locale: 'zh-Hans',
        cues: [
          cue(
            cueId: 'c-brand',
            sourceText: 'Try Grok today',
            translatedText: '今天试试 Grok',
            status: SubtitleTranslationStatus.reviewed,
          ),
        ],
      );
      expect(
        glossary.detectViolations(preserved).map((v) => v.entryId),
        isNot(contains('e-grok')),
      );
    });

    test('auto-replace suggestions apply to unlocked cues and skip locked', () {
      final mixed = track(
        trackId: 'track-zh',
        locale: 'zh-Hans',
        cues: [
          cue(
            cueId: 'c-open',
            sourceText: 'OpenAI released Grok',
            translatedText: 'OpenAI 发布了助手',
            status: SubtitleTranslationStatus.machineDraft,
          ),
          cue(
            cueId: 'c-lock',
            sourceText: 'OpenAI released Grok',
            translatedText: 'OpenAI 发布了助手',
            status: SubtitleTranslationStatus.locked,
          ),
        ],
      );

      final preview = glossary.suggestReplacements(mixed);
      expect(preview.track, isNull);
      expect(preview.skippedLockedCueIds, ['c-lock']);
      expect(
        preview.suggestions.where((s) => s.cueId == 'c-lock'),
        everyElement(
          predicate<GlossarySuggestion>(
            (s) => s.skippedBecauseLocked && !s.applied,
          ),
        ),
      );

      final applied = glossary.suggestReplacements(mixed, apply: true);
      expect(applied.skippedLockedCueIds, ['c-lock']);
      expect(applied.track, isNotNull);
      final open = applied.track!.cueById('c-open')!;
      expect(open.translatedText, contains('开放人工智能'));
      expect(open.translatedText, contains('Grok'));
      expect(open.status, SubtitleTranslationStatus.machineDraft);
      final locked = applied.track!.cueById('c-lock')!;
      expect(locked.translatedText, 'OpenAI 发布了助手');
      expect(locked.status, SubtitleTranslationStatus.locked);
      expect(
        applied.suggestions
            .where((s) => s.cueId == 'c-open')
            .every((s) => s.applied),
        isTrue,
      );

      expectCanonicalRoundtrip(
        glossary,
        TranslationGlossary.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
      expectCanonicalRoundtrip(
        applied,
        GlossarySuggestionResult.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
    });
  });

  group('LocaleTimingComplianceAuditor', () {
    const auditor = LocaleTimingComplianceAuditor();

    test('applies Latin, CJK, and RTL differentiated CPS and line limits', () {
      expect(LocaleTimingRules.forLocale('en-US'), LocaleTimingRules.latin);
      expect(LocaleTimingRules.forLocale('es-ES'), LocaleTimingRules.latin);
      expect(LocaleTimingRules.forLocale('zh-Hans'), LocaleTimingRules.cjk);
      expect(LocaleTimingRules.forLocale('ja-JP'), LocaleTimingRules.cjk);
      expect(LocaleTimingRules.forLocale('ar-SA'), LocaleTimingRules.rtl);

      expect(LocaleTimingRules.latin.maxCps, 20);
      expect(LocaleTimingRules.latin.maxCharsPerLine, 42);
      expect(LocaleTimingRules.cjk.maxCps, 13);
      expect(LocaleTimingRules.cjk.maxCharsPerLine, 18);
      expect(LocaleTimingRules.rtl.maxCps, 17);
      expect(LocaleTimingRules.rtl.maxCharsPerLine, 38);
      expect(LocaleTimingRules.latin.maxLines, 2);
      expect(LocaleTimingRules.latin.minDwellMs, 700);
      expect(LocaleTimingRules.latin.maxDwellMs, 7000);

      final latinOk = track(
        locale: 'en-US',
        cues: [
          cue(
            cueId: 'ok',
            startMs: 0,
            endMs: 2000,
            sourceText: 'This is a twenty-char!!', // 23 chars in 2s < 20 CPS
          ),
        ],
      );
      expect(auditor.audit(latinOk).passed, isTrue);

      final latinCps = track(
        locale: 'en-US',
        cues: [
          cue(
            cueId: 'fast',
            startMs: 0,
            endMs: 1000,
            // 40 characters in 1s = 40 CPS, Latin cap is 20.
            sourceText: 'ABCDEFGHIJABCDEFGHIJABCDEFGHIJABCDEFGHIJ',
          ),
        ],
      );
      final latinCpsReport = auditor.audit(latinCps);
      expect(latinCpsReport.passed, isFalse);
      expect(
        latinCpsReport.issues.single.code,
        MultilocaleSubtitleCodes.cpsExceeded,
      );
      expect(
        latinCpsReport.issues.single.severity,
        LocaleComplianceSeverity.warning,
      );
      expect(latinCpsReport.issues.single.value, 40);

      final latinLine = track(
        locale: 'en-US',
        cues: [
          cue(cueId: 'wide', startMs: 0, endMs: 4000, sourceText: 'A' * 43),
        ],
      );
      expect(
        auditor.audit(latinLine).issues.map((i) => i.code),
        contains(MultilocaleSubtitleCodes.lineCharsExceeded),
      );

      final cjkCps = track(
        trackId: 'track-zh',
        locale: 'zh-Hans',
        cues: [
          cue(
            cueId: 'fast-zh',
            startMs: 0,
            endMs: 1000,
            sourceText: '一二三四五六七八九十再加四个字超', // 16 chars > 13 CPS
            translatedText: '一二三四五六七八九十再加四个字超',
            status: SubtitleTranslationStatus.reviewed,
          ),
        ],
      );
      final cjkReport = auditor.audit(cjkCps);
      expect(
        cjkReport.issues.map((i) => i.code),
        contains(MultilocaleSubtitleCodes.cpsExceeded),
      );
      expect(cjkReport.rules.family, LocaleScriptFamily.cjk);

      final cjkLine = track(
        trackId: 'track-ja',
        locale: 'ja-JP',
        cues: [
          cue(
            cueId: 'wide-ja',
            startMs: 0,
            endMs: 4000,
            sourceText: 'あ' * 19,
            translatedText: 'あ' * 19,
            status: SubtitleTranslationStatus.reviewed,
          ),
        ],
      );
      expect(
        auditor.audit(cjkLine).issues.map((i) => i.code),
        contains(MultilocaleSubtitleCodes.lineCharsExceeded),
      );

      final rtlCps = track(
        trackId: 'track-ar',
        locale: 'ar-SA',
        cues: [
          cue(
            cueId: 'fast-ar',
            startMs: 0,
            endMs: 1000,
            sourceText: 'ا' * 20,
            translatedText: 'ا' * 20,
            status: SubtitleTranslationStatus.reviewed,
          ),
        ],
      );
      expect(
        auditor.audit(rtlCps).issues.map((i) => i.code),
        contains(MultilocaleSubtitleCodes.cpsExceeded),
      );

      final rtlLine = track(
        trackId: 'track-ar',
        locale: 'ar-SA',
        cues: [
          cue(
            cueId: 'wide-ar',
            startMs: 0,
            endMs: 4000,
            sourceText: 'ب' * 39,
            translatedText: 'ب' * 39,
            status: SubtitleTranslationStatus.reviewed,
          ),
        ],
      );
      expect(
        auditor.audit(rtlLine).issues.map((i) => i.code),
        contains(MultilocaleSubtitleCodes.lineCharsExceeded),
      );

      final custom = auditor.audit(
        latinCps,
        rules: LocaleTimingRules.latin.copyWith(maxCps: 40),
      );
      expect(custom.passed, isTrue);
      expect(custom.rules.maxCps, 40);
    });

    test(
      'flags max lines, dwell bounds, overlap, reverse, and zero duration',
      () {
        final lines = track(
          cues: [
            cue(
              cueId: 'three-lines',
              startMs: 0,
              endMs: 3000,
              sourceText: 'one\ntwo\nthree',
            ),
          ],
        );
        expect(
          auditor.audit(lines).issues.single.code,
          MultilocaleSubtitleCodes.maxLinesExceeded,
        );
        expect(
          auditor.audit(lines).issues.single.severity,
          LocaleComplianceSeverity.error,
        );

        final shortDwell = track(
          cues: [cue(cueId: 'short', startMs: 0, endMs: 500, sourceText: 'Hi')],
        );
        expect(
          auditor.audit(shortDwell).issues.single.code,
          MultilocaleSubtitleCodes.dwellTooShort,
        );

        final longDwell = track(
          cues: [cue(cueId: 'long', startMs: 0, endMs: 8000, sourceText: 'Hi')],
        );
        expect(
          auditor.audit(longDwell).issues.single.code,
          MultilocaleSubtitleCodes.dwellTooLong,
        );

        final unbounded = auditor.audit(
          longDwell,
          rules: LocaleTimingRules.latin.copyWith(clearMaxDwellMs: true),
        );
        expect(unbounded.passed, isTrue);
        expect(unbounded.rules.maxDwellMs, isNull);

        final overlap = track(
          cues: [
            cue(cueId: 'a', startMs: 0, endMs: 1500, sourceText: 'First'),
            cue(cueId: 'b', startMs: 1000, endMs: 2500, sourceText: 'Second'),
          ],
        );
        final overlapReport = auditor.audit(overlap);
        expect(
          overlapReport.issues.single.code,
          MultilocaleSubtitleCodes.overlap,
        );
        expect(overlapReport.issues.single.cueIds, ['a', 'b']);
        expect(overlapReport.affectedCueIds, ['a', 'b']);

        final reversed = track(
          cues: [
            cue(cueId: 'rev', startMs: 2000, endMs: 1000, sourceText: 'Back'),
          ],
        );
        expect(
          auditor.audit(reversed).issues.single.code,
          MultilocaleSubtitleCodes.timeReversed,
        );

        final zero = track(
          cues: [
            cue(cueId: 'zero', startMs: 1000, endMs: 1000, sourceText: 'Still'),
          ],
        );
        expect(
          auditor.audit(zero).issues.single.code,
          MultilocaleSubtitleCodes.zeroDuration,
        );

        expectCanonicalRoundtrip(
          overlapReport,
          LocaleComplianceReport.fromJson,
          (value) => value.canonicalHash,
          (value) => value.toJson(),
        );
      },
    );
  });

  group('Multilingual SRT / WebVTT / ASS export', () {
    const auditor = LocaleTimingComplianceAuditor();

    final english = track(
      trackId: 'track-en',
      locale: 'en-US',
      primaryLocale: 'en-US',
      secondaryLocale: 'ar-SA',
      cues: [
        cue(
          cueId: 'c1',
          startMs: 1000,
          endMs: 3000,
          sourceText: 'Hello, world',
          status: SubtitleTranslationStatus.reviewed,
        ),
        cue(
          cueId: 'c2',
          startMs: 4000,
          endMs: 6500,
          sourceText: 'Goodbye',
          status: SubtitleTranslationStatus.reviewed,
        ),
      ],
    );
    final arabic = track(
      trackId: 'track-ar',
      locale: 'ar-SA',
      primaryLocale: 'en-US',
      secondaryLocale: 'ar-SA',
      cues: [
        cue(
          cueId: 'c1',
          startMs: 1000,
          endMs: 3000,
          sourceText: 'Hello, world',
          translatedText: 'مرحبا بالعالم',
          status: SubtitleTranslationStatus.reviewed,
        ),
        cue(
          cueId: 'c2',
          startMs: 4000,
          endMs: 6500,
          sourceText: 'Goodbye',
          translatedText: 'مع السلامة',
          status: SubtitleTranslationStatus.reviewed,
        ),
      ],
    );
    final chinese = track(
      trackId: 'track-zh',
      locale: 'zh-Hans',
      primaryLocale: 'en-US',
      secondaryLocale: 'zh-Hans',
      cues: [
        cue(
          cueId: 'c1',
          startMs: 1000,
          endMs: 3000,
          sourceText: 'Hello, world',
          translatedText: '你好，世界',
          status: SubtitleTranslationStatus.reviewed,
        ),
      ],
    );

    test('emits monolingual SRT, WebVTT, and ASS with valid timecodes', () {
      final srt = auditor.exportSrt(english);
      expect(srt, contains('1\n00:00:01,000 --> 00:00:03,000\n'));
      expect(srt, contains('2\n00:00:04,000 --> 00:00:06,500\n'));
      expect(srt, contains('Hello, world'));
      expect(srt, contains('Goodbye'));
      expect(srt, isNot(contains('00:00:01.000')));

      final vtt = auditor.exportVtt(english);
      expect(vtt, startsWith('WEBVTT\n'));
      expect(vtt, contains('NOTE studio-multilocale locale=en-US'));
      expect(vtt, contains('c1\n00:00:01.000 --> 00:00:03.000\n'));
      expect(vtt, contains('c2\n00:00:04.000 --> 00:00:06.500\n'));
      expect(vtt, isNot(contains('00:00:01,000')));

      final ass = auditor.exportAss(english);
      expect(ass, contains('[Script Info]'));
      expect(ass, contains('ScriptType: v4.00+'));
      expect(ass, contains('[V4+ Styles]'));
      expect(ass, contains('[Events]'));
      expect(
        ass,
        contains('Dialogue: 0,0:00:01.00,0:00:03.00,Default,,0,0,0,,'),
      );
      expect(
        ass,
        contains('Dialogue: 0,0:00:04.00,0:00:06.50,Default,,0,0,0,,'),
      );

      expect(formatSubtitleTimecode(0, srt: true), '00:00:00,000');
      expect(formatSubtitleTimecode(3661123, srt: false), '01:01:01.123');
      expect(formatAssTimecode(3661123), '1:01:01.12');
    });

    test('stacks bilingual lines and isolates RTL / LTR runs', () {
      final srt = auditor.exportBilingual(
        english,
        arabic,
        SubtitleExportFormat.srt,
      );
      expect(srt, contains('00:00:01,000 --> 00:00:03,000'));
      expect(srt, contains('Hello, world'));
      expect(srt, contains('مرحبا بالعالم'));
      expect(srt, contains('\u2066'));
      expect(srt, contains('\u2067'));
      expect(srt, contains('\u2069'));

      final ass = auditor.exportBilingual(
        english,
        arabic,
        SubtitleExportFormat.ass,
      );
      expect(ass, contains('[Script Info]'));
      expect(ass, contains('[V4+ Styles]'));
      expect(ass, contains('[Events]'));
      expect(ass, contains(r'\N'));
      expect(ass, contains('مرحبا بالعالم'));
      expect(ass, contains('0:00:01.00'));
      expect(ass, contains('0:00:03.00'));
    });

    test('batch-exports sorted locale keys and round-trips the manifest', () {
      final exported = auditor.exportBatch([english, arabic, chinese]);
      expect(exported.files.keys.toList(), [
        'ar-SA.ass',
        'ar-SA.srt',
        'ar-SA.vtt',
        'en-US+ar-SA.ass',
        'en-US+ar-SA.srt',
        'en-US+ar-SA.vtt',
        'en-US+zh-Hans.ass',
        'en-US+zh-Hans.srt',
        'en-US+zh-Hans.vtt',
        'en-US.ass',
        'en-US.srt',
        'en-US.vtt',
        'zh-Hans.ass',
        'zh-Hans.srt',
        'zh-Hans.vtt',
      ]);
      expect(exported.files['en-US.srt'], contains('Hello, world'));
      expect(exported.files['zh-Hans.srt'], contains('你好，世界'));
      expect(exported.files['ar-SA.vtt'], contains('مع السلامة'));
      expect(exported.files['en-US+ar-SA.srt'], contains('مرحبا بالعالم'));
      expect(exported.files['en-US+zh-Hans.ass'], contains(r'\N'));

      expectCanonicalRoundtrip(
        exported,
        MultilingualSubtitleExport.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
    });
  });
}
