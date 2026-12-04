import 'dart:convert';

import 'package:json_canonicalizer/json_canonicalizer.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

Matcher throwsCode(String code) => throwsA(
  isA<ChapterSuggestException>().having((error) => error.code, 'code', code),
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
  expect(restored, equals(original));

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

void expectPublishCompliant(ChapterSuggestPlan plan) {
  expect(plan.ok, isTrue, reason: plan.errorCode ?? plan.canonicalJson);
  expect(plan.errorCode, isNull);
  expect(plan.markers, isNotEmpty);
  expect(plan.markers.first.startMs, 0);
  expect(plan.markers.length, greaterThanOrEqualTo(publishMinChapterCount));
  expect(
    plan.markers.length,
    greaterThanOrEqualTo(chapterSuggestMinChapterCount),
  );
  expect(chapterSuggestMinDurationMs, publishMinChapterDurationMs);
  expect(chapterSuggestMinDurationMs, 10000);
  expect(chapterSuggestMinChapterCount, publishMinChapterCount);
  expect(chapterSuggestMinChapterCount, 3);

  for (var i = 1; i < plan.markers.length; i++) {
    expect(
      plan.markers[i].startMs,
      greaterThan(plan.markers[i - 1].startMs),
      reason: 'markers must be strictly increasing',
    );
    expect(
      plan.markers[i].startMs - plan.markers[i - 1].startMs,
      greaterThanOrEqualTo(publishMinChapterDurationMs),
    );
  }
  expect(
    plan.programDurationMs - plan.markers.last.startMs,
    greaterThanOrEqualTo(publishMinChapterDurationMs),
  );

  final built = const ChapterTimestampBuilder().build(
    markers: plan.markers,
    totalDurationMs: plan.programDurationMs,
  );
  expect(
    built.isValid,
    isTrue,
    reason:
        'ChapterTimestampBuilder issues: ${[for (final issue in built.issues) '${issue.ruleCode}: ${issue.message}'].join('; ')}',
  );
}

ChapterSuggestRequest youtubeRequest({
  int durationMs = 60000,
  String presetId = ChapterSuggestPresetIds.youtubeGeneric,
}) => ChapterSuggestRequest(
  programDurationMs: durationMs,
  presetId: presetId,
  captions: [
    ChapterSuggestCue(text: 'Cold Open', startMs: 0, endMs: 8000),
    ChapterSuggestCue(text: 'Studio Interview', startMs: 20000, endMs: 32000),
    ChapterSuggestCue(text: 'Q&A Highlights', startMs: 40000, endMs: 52000),
  ],
  pauses: [
    ChapterSuggestPause(startMs: 18000, endMs: 20000),
    ChapterSuggestPause(atMs: 38000, durationMs: 2000),
  ],
  highlights: [
    ChapterSuggestHighlight(
      startMs: 20000,
      endMs: 32000,
      title: 'Studio Interview',
    ),
    ChapterSuggestHighlight(
      startMs: 40000,
      endMs: 52000,
      title: 'Q&A Highlights',
    ),
  ],
);

ChapterSuggestRequest podcastRequest({
  int durationMs = 90000,
}) => ChapterSuggestRequest(
  programDurationMs: durationMs,
  presetId: ChapterSuggestPresetIds.podcastEpisode,
  pauses: [
    ChapterSuggestPause(startMs: 27000, endMs: 30000),
    ChapterSuggestPause(startMs: 57000, endMs: 60000),
  ],
  captions: [
    ChapterSuggestCue(text: 'Welcome to the show', startMs: 0, endMs: 8000),
    ChapterSuggestCue(text: 'Mailbag segment', startMs: 30000, endMs: 40000),
    ChapterSuggestCue(text: 'Listener voicemail', startMs: 60000, endMs: 70000),
  ],
);

ChapterSuggestRequest tutorialRequest({int durationMs = 80000}) =>
    ChapterSuggestRequest(
      programDurationMs: durationMs,
      presetId: ChapterSuggestPresetIds.tutorialSections,
      captions: [
        ChapterSuggestCue(
          text: '# Setup',
          startMs: 0,
          endMs: 6000,
          isHeading: true,
        ),
        ChapterSuggestCue(
          text: 'Install the tools',
          startMs: 6000,
          endMs: 14000,
        ),
        ChapterSuggestCue(
          text: '# Build the project',
          startMs: 25000,
          endMs: 33000,
          isHeading: true,
        ),
        ChapterSuggestCue(text: 'Run the tests', startMs: 33000, endMs: 40000),
        ChapterSuggestCue(
          text: '# Deploy',
          startMs: 50000,
          endMs: 58000,
          isHeading: true,
        ),
        ChapterSuggestCue(text: 'Ship the build', startMs: 58000, endMs: 66000),
      ],
    );

ChapterSuggestRequest highlightRequest({int durationMs = 60000}) =>
    ChapterSuggestRequest(
      programDurationMs: durationMs,
      presetId: ChapterSuggestPresetIds.highlightDerived,
      highlights: [
        ChapterSuggestHighlight(
          startMs: 20000,
          endMs: 28000,
          title: 'Hook One',
        ),
        ChapterSuggestHighlight(startMs: 40000, endMs: 48000, tag: 'Hook Two'),
      ],
    );

void main() {
  const planner = ChapterSuggestPlanner();
  const builder = ChapterTimestampBuilder();

  test('built-in presets are the four required identifiers', () {
    expect(ChapterSuggestPresetIds.all, [
      'youtube_generic',
      'podcast_episode',
      'tutorial_sections',
      'highlight_derived',
    ]);
    expect(ChapterSuggestPreset.builtIns.map((preset) => preset.id), [
      ...ChapterSuggestPresetIds.all,
    ]);
    expect(chapterSuggestMinDurationMs, publishMinChapterDurationMs);
    expect(chapterSuggestMinDurationMs, 10000);
    expect(chapterSuggestSchemaVersion, 'studio.chapterSuggest.v1');
  });

  group('sufficient cues produce publish-compliant chapters', () {
    test('youtube_generic', () {
      final plan = planner.plan(youtubeRequest());
      expectPublishCompliant(plan);
      expect(plan.presetId, ChapterSuggestPresetIds.youtubeGeneric);
      expect(plan.markers.map((marker) => marker.startMs), [0, 20000, 40000]);
      expect(plan.markers.map((marker) => marker.title), [
        'Cold Open',
        'Studio Interview',
        'Q&A Highlights',
      ]);
    });

    test('podcast_episode prefers long-pause cuts', () {
      final plan = planner.plan(podcastRequest());
      expectPublishCompliant(plan);
      expect(plan.presetId, ChapterSuggestPresetIds.podcastEpisode);
      expect(plan.markers.map((marker) => marker.startMs), [0, 30000, 60000]);
      expect(plan.markers[0].title, 'Welcome to the show');
      expect(plan.markers[1].title, 'Mailbag segment');
      expect(plan.markers[2].title, 'Listener voicemail');
    });

    test('tutorial_sections prefers caption headings and groups', () {
      final plan = planner.plan(tutorialRequest());
      expectPublishCompliant(plan);
      expect(plan.presetId, ChapterSuggestPresetIds.tutorialSections);
      expect(plan.markers.map((marker) => marker.startMs), [0, 25000, 50000]);
      expect(plan.markers.map((marker) => marker.title), [
        'Setup',
        'Build the project',
        'Deploy',
      ]);
    });

    test('highlight_derived uses highlight titles or tags', () {
      final plan = planner.plan(highlightRequest());
      expectPublishCompliant(plan);
      expect(plan.presetId, ChapterSuggestPresetIds.highlightDerived);
      expect(plan.markers.map((marker) => marker.startMs), [0, 20000, 40000]);
      expect(plan.markers[0].title, 'Chapter 1');
      expect(plan.markers[1].title, 'Hook One');
      expect(plan.markers[2].title, 'Hook Two');
    });
  });

  group('ChapterTimestampBuilder hand-off', () {
    test('markers from every preset pass the existing publisher rules', () {
      final requests = [
        youtubeRequest(),
        podcastRequest(),
        tutorialRequest(),
        highlightRequest(),
      ];
      for (final request in requests) {
        final plan = planner.plan(request);
        expectPublishCompliant(plan);
        final result = builder.build(
          markers: plan.markers,
          totalDurationMs: plan.programDurationMs,
        );
        expect(result.isValid, isTrue, reason: request.presetId);
        expect(result.chapters.first.startMs, 0);
      }
    });
  });

  group('insufficient cues return explicit error codes', () {
    test('no structure cues yields insufficientStructureCues', () {
      final plan = planner.plan(
        ChapterSuggestRequest(
          programDurationMs: 90000,
          presetId: ChapterSuggestPresetIds.youtubeGeneric,
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.errorCode, ChapterSuggestCodes.insufficientStructureCues);
      expect(plan.markers, isEmpty);
      expect(
        plan.diagnostics.map((item) => item.code),
        contains(ChapterSuggestCodes.insufficientStructureCues),
      );
      expect(plan.canonicalJson, isNot(contains('Introduction')));
      expect(plan.canonicalJson, isNot(contains('Chapter 1')));
    });

    test('too few spaced cues yields tooFewChapters without a marker list', () {
      final plan = planner.plan(
        ChapterSuggestRequest(
          programDurationMs: 90000,
          presetId: ChapterSuggestPresetIds.youtubeGeneric,
          pauses: [ChapterSuggestPause(startMs: 20000, endMs: 25000)],
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.errorCode, ChapterSuggestCodes.tooFewChapters);
      expect(plan.markers, isEmpty);
    });

    test('highlight_derived ignores pauses and captions', () {
      final plan = planner.plan(
        ChapterSuggestRequest(
          programDurationMs: 90000,
          presetId: ChapterSuggestPresetIds.highlightDerived,
          pauses: [
            ChapterSuggestPause(startMs: 20000, endMs: 25000),
            ChapterSuggestPause(startMs: 50000, endMs: 55000),
          ],
          captions: [
            ChapterSuggestCue(
              text: 'Should not invent',
              startMs: 0,
              endMs: 3000,
            ),
            ChapterSuggestCue(
              text: 'Also ignored',
              startMs: 20000,
              endMs: 23000,
            ),
            ChapterSuggestCue(
              text: 'Still ignored',
              startMs: 50000,
              endMs: 53000,
            ),
          ],
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.errorCode, ChapterSuggestCodes.insufficientStructureCues);
      expect(plan.markers, isEmpty);
    });

    test('highlight_derived with one hook cannot invent extra chapters', () {
      final plan = planner.plan(
        ChapterSuggestRequest(
          programDurationMs: 90000,
          presetId: ChapterSuggestPresetIds.highlightDerived,
          highlights: [
            ChapterSuggestHighlight(
              startMs: 30000,
              endMs: 40000,
              title: 'Only Hook',
            ),
          ],
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.errorCode, ChapterSuggestCodes.tooFewChapters);
      expect(plan.markers, isEmpty);
    });
  });

  group('titles come only from clues or neutral placeholders', () {
    test('placeholder Chapter N is used when a cut has no clue text', () {
      final plan = planner.plan(
        ChapterSuggestRequest(
          programDurationMs: 60000,
          presetId: ChapterSuggestPresetIds.podcastEpisode,
          pauses: [
            ChapterSuggestPause(startMs: 18000, endMs: 20000),
            ChapterSuggestPause(startMs: 38000, endMs: 40000),
          ],
        ),
      );
      expectPublishCompliant(plan);
      expect(plan.markers.map((marker) => marker.title), [
        'Chapter 1',
        'Chapter 2',
        'Chapter 3',
      ]);
    });

    test('does not invent thematic titles such as Introduction', () {
      final plan = planner.plan(highlightRequest());
      expectPublishCompliant(plan);
      for (final marker in plan.markers) {
        expect(marker.title, isNot(equals('Introduction')));
        expect(marker.title, isNot(equals('Intro')));
        expect(marker.title, isNot(equals('Outro')));
        expect(marker.title, isNot(equals('Conclusion')));
      }
      expect(plan.markers.first.title, 'Chapter 1');
    });

    test('caption heading markers are normalized, not rewritten', () {
      final plan = planner.plan(tutorialRequest());
      expect(plan.markers.map((marker) => marker.title), [
        'Setup',
        'Build the project',
        'Deploy',
      ]);
    });
  });

  group('input validation', () {
    test('non-positive duration fails with invalidProgramDuration', () {
      final plan = planner.plan(
        ChapterSuggestRequest(
          programDurationMs: 0,
          presetId: ChapterSuggestPresetIds.youtubeGeneric,
          pauses: [ChapterSuggestPause(startMs: 0, endMs: 2000)],
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.errorCode, ChapterSuggestCodes.invalidProgramDuration);
      expect(plan.markers, isEmpty);
    });

    test('negative time range fails with invalidTimeRange', () {
      final plan = planner.plan(
        ChapterSuggestRequest(
          programDurationMs: 60000,
          presetId: ChapterSuggestPresetIds.youtubeGeneric,
          captions: [ChapterSuggestCue(text: 'Bad', startMs: -5, endMs: 1000)],
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.errorCode, ChapterSuggestCodes.invalidTimeRange);
      expect(plan.markers, isEmpty);
    });

    test('unordered cues fail with unorderedTimecodes', () {
      final plan = planner.plan(
        ChapterSuggestRequest(
          programDurationMs: 60000,
          presetId: ChapterSuggestPresetIds.youtubeGeneric,
          pauses: [
            ChapterSuggestPause(startMs: 30000, endMs: 32000),
            ChapterSuggestPause(startMs: 10000, endMs: 12000),
          ],
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.errorCode, ChapterSuggestCodes.unorderedTimecodes);
      expect(plan.markers, isEmpty);
    });

    test('unknown preset fails with unknownPreset', () {
      final plan = planner.plan(
        ChapterSuggestRequest(
          programDurationMs: 60000,
          presetId: 'not_a_preset',
          pauses: [ChapterSuggestPause(startMs: 10000, endMs: 12000)],
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.errorCode, ChapterSuggestCodes.unknownPreset);
      expect(plan.markers, isEmpty);
    });

    test('end before start is an invalid time range', () {
      final plan = planner.plan(
        ChapterSuggestRequest(
          programDurationMs: 60000,
          presetId: ChapterSuggestPresetIds.youtubeGeneric,
          highlights: [
            ChapterSuggestHighlight(
              startMs: 20000,
              endMs: 10000,
              title: 'Backwards',
            ),
          ],
        ),
      );
      expect(plan.ok, isFalse);
      expect(plan.errorCode, ChapterSuggestCodes.invalidTimeRange);
    });
  });

  group('canonical JSON and hash', () {
    test('request, cues, and plan round-trip with stable hashes', () {
      final request = youtubeRequest();
      expectCanonicalRoundtrip(
        request.captions.first,
        ChapterSuggestCue.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
      expectCanonicalRoundtrip(
        request.pauses.last,
        ChapterSuggestPause.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
      expectCanonicalRoundtrip(
        request.highlights.first,
        ChapterSuggestHighlight.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
      expectCanonicalRoundtrip(
        request,
        ChapterSuggestRequest.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );

      final plan = planner.plan(request);
      expectPublishCompliant(plan);
      expectCanonicalRoundtrip(
        plan,
        ChapterSuggestPlan.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
      expect(plan.toJson()['schemaVersion'], chapterSuggestSchemaVersion);

      final failed = planner.plan(
        ChapterSuggestRequest(
          programDurationMs: 90000,
          presetId: ChapterSuggestPresetIds.youtubeGeneric,
        ),
      );
      expectCanonicalRoundtrip(
        failed,
        ChapterSuggestPlan.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
    });

    test('pause atMs/durationMs canonicalizes to startMs/endMs', () {
      final pause = ChapterSuggestPause(atMs: 38000, durationMs: 2000);
      expect(pause.startMs, 38000);
      expect(pause.endMs, 40000);
      expect(pause.toJson().keys, ['endMs', 'startMs']);
      final restored = ChapterSuggestPause.fromJson({
        'durationMs': 2000,
        'atMs': 38000,
      });
      expect(restored, equals(pause));
      expect(restored.canonicalHash, pause.canonicalHash);
    });

    test('identical plans have identical hashes; different titles differ', () {
      final a = planner.plan(youtubeRequest());
      final b = planner.plan(youtubeRequest());
      expect(a.canonicalHash, b.canonicalHash);
      expect(a.canonicalJson, b.canonicalJson);

      final other = planner.plan(highlightRequest());
      expect(other.canonicalHash, isNot(equals(a.canonicalHash)));
    });
  });

  group('ffmetadata export', () {
    test('emits TIMEBASE 1/1000 chapters with planned start and end', () {
      final plan = planner.plan(youtubeRequest());
      expectPublishCompliant(plan);
      final meta = plan.toFfmetadata(title: 'Studio Demo');
      expect(meta, startsWith(';FFMETADATA1\n'));
      expect(meta, contains('title=Studio Demo\n'));
      expect(meta, contains('TIMEBASE=1/1000\n'));
      expect(meta, contains('START=0\n'));
      expect(meta, contains('END=20000\n'));
      expect(meta, contains('START=20000\n'));
      expect(meta, contains('END=40000\n'));
      expect(meta, contains('START=40000\n'));
      expect(meta, contains('END=60000\n'));
      expect(meta, contains('title=Cold Open\n'));
      expect(meta, contains('title=Studio Interview\n'));
      expect(meta, contains('title=Q&A Highlights\n'));
    });

    test('escapes ffmetadata special characters in titles', () {
      final plan = planner.plan(
        ChapterSuggestRequest(
          programDurationMs: 60000,
          presetId: ChapterSuggestPresetIds.highlightDerived,
          highlights: [
            ChapterSuggestHighlight(
              startMs: 20000,
              endMs: 30000,
              title: 'Q&A; Part=1 #cut',
            ),
            ChapterSuggestHighlight(
              startMs: 40000,
              endMs: 50000,
              title: r'Path\Title',
            ),
          ],
        ),
      );
      expectPublishCompliant(plan);
      final meta = plan.toFfmetadata();
      expect(meta, contains(r'title=Q&A\; Part\=1 \#cut'));
      expect(meta, contains(r'title=Path\\Title'));
    });
  });

  test('resource-limit overflow is rejected', () {
    expect(
      () => ChapterSuggestRequest(
        programDurationMs: 60000,
        presetId: ChapterSuggestPresetIds.youtubeGeneric,
        captions: [
          for (var i = 0; i < 10001; i++)
            ChapterSuggestCue(text: 'c$i', startMs: i, endMs: i + 1),
        ],
      ),
      throwsCode(ChapterSuggestCodes.resourceLimit),
    );
  });
}
