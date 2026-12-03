import 'dart:convert';

import 'package:json_canonicalizer/json_canonicalizer.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

Matcher throwsCode(String code) => throwsA(
  isA<PublishMetadataException>().having((error) => error.code, 'code', code),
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

List<TimelineChapterMarker> validChapters({
  int lastStartMs = 40000,
  int? hourOffsetMs,
}) {
  final offset = hourOffsetMs ?? 0;
  return [
    TimelineChapterMarker(id: 'ch-intro', startMs: 0, title: 'Intro'),
    TimelineChapterMarker(
      id: 'ch-setup',
      startMs: 15000 + offset,
      title: 'Setup',
    ),
    TimelineChapterMarker(
      id: 'ch-main',
      startMs: lastStartMs + offset,
      title: 'Main Topic',
    ),
  ];
}

MusicTrackAttribution track({
  required String id,
  required String title,
  required String artist,
  required MusicLicenseType licenseType,
  required String licenseId,
  required int startMs,
  required int endMs,
  String? sourceUrl,
}) => MusicTrackAttribution(
  trackId: id,
  title: title,
  artist: artist,
  licenseType: licenseType,
  licenseId: licenseId,
  startMs: startMs,
  endMs: endMs,
  sourceUrl: sourceUrl,
);

void main() {
  group('ChapterTimestampBuilder', () {
    const builder = ChapterTimestampBuilder();

    test('emits a valid MM:SS block starting at 00:00 for sub-hour cuts', () {
      final result = builder.build(
        markers: validChapters(),
        totalDurationMs: 70000,
      );
      expect(result.isValid, isTrue);
      expect(result.issues, isEmpty);
      expect(result.timestampFormat, ChapterTimestampFormat.mmss);
      expect(result.chapterBlock, '00:00 Intro\n00:15 Setup\n00:40 Main Topic');
      expect(result.chapterBlock.split('\n').first, startsWith('00:00 '));
      expect(result.canonicalHash, startsWith('sha256:'));
    });

    test('rejects a first chapter that is not 00:00', () {
      final result = builder.build(
        markers: [
          TimelineChapterMarker(startMs: 1000, title: 'Late start'),
          TimelineChapterMarker(startMs: 20000, title: 'Middle'),
          TimelineChapterMarker(startMs: 40000, title: 'End'),
        ],
        totalDurationMs: 60000,
      );
      expect(result.isValid, isFalse);
      expect(
        result.errors.map((issue) => issue.ruleCode),
        contains(PublishMetadataCodes.chapterMustStartAtZero),
      );
      expect(
        result.errors
            .firstWhere(
              (issue) =>
                  issue.ruleCode == PublishMetadataCodes.chapterMustStartAtZero,
            )
            .index,
        0,
      );
    });

    test('rejects fewer than three chapters', () {
      final result = builder.build(
        markers: [
          TimelineChapterMarker(startMs: 0, title: 'Intro'),
          TimelineChapterMarker(startMs: 20000, title: 'Only two'),
        ],
        totalDurationMs: 40000,
      );
      expect(result.isValid, isFalse);
      expect(
        result.errors.map((issue) => issue.ruleCode),
        contains(PublishMetadataCodes.chapterCountBelowMin),
      );
    });

    test('rejects an empty marker list with start and count errors', () {
      final result = builder.build(markers: const []);
      expect(result.isValid, isFalse);
      expect(result.chapterBlock, isEmpty);
      expect(
        result.errors.map((issue) => issue.ruleCode),
        containsAll([
          PublishMetadataCodes.chapterMustStartAtZero,
          PublishMetadataCodes.chapterCountBelowMin,
        ]),
      );
    });

    test('rejects chapters shorter than 10 seconds, including the last', () {
      final mid = builder.build(
        markers: [
          TimelineChapterMarker(startMs: 0, title: 'Intro'),
          TimelineChapterMarker(startMs: 9000, title: 'Too short'),
          TimelineChapterMarker(startMs: 30000, title: 'Main'),
        ],
        totalDurationMs: 50000,
      );
      expect(mid.isValid, isFalse);
      final midIssue = mid.errors.firstWhere(
        (issue) =>
            issue.ruleCode == PublishMetadataCodes.chapterDurationBelowMin,
      );
      expect(midIssue.index, 0);

      final last = builder.build(
        markers: validChapters(lastStartMs: 40000),
        totalDurationMs: 45000,
      );
      expect(last.isValid, isFalse);
      final lastIssue = last.errors.firstWhere(
        (issue) =>
            issue.ruleCode == PublishMetadataCodes.chapterDurationBelowMin,
      );
      expect(lastIssue.index, 2);
      expect(lastIssue.message, contains('5000 ms'));
    });

    test('accepts a chapter that lasts exactly 10 seconds', () {
      final result = builder.build(
        markers: [
          TimelineChapterMarker(startMs: 0, title: 'A'),
          TimelineChapterMarker(startMs: 10000, title: 'B'),
          TimelineChapterMarker(startMs: 20000, title: 'C'),
        ],
        totalDurationMs: 30000,
      );
      expect(result.isValid, isTrue);
      expect(result.issues, isEmpty);
    });

    test('rejects out-of-order, duplicate and negative start times', () {
      final shuffled = builder.build(
        markers: [
          TimelineChapterMarker(startMs: 0, title: 'Intro'),
          TimelineChapterMarker(startMs: 40000, title: 'Later first'),
          TimelineChapterMarker(startMs: 20000, title: 'Out of order'),
        ],
        totalDurationMs: 60000,
      );
      expect(shuffled.isValid, isFalse);
      expect(
        shuffled.errors.map((issue) => issue.ruleCode),
        contains(PublishMetadataCodes.chapterNotMonotonic),
      );

      final duplicate = builder.build(
        markers: [
          TimelineChapterMarker(startMs: 0, title: 'Intro'),
          TimelineChapterMarker(startMs: 20000, title: 'A'),
          TimelineChapterMarker(startMs: 20000, title: 'Duplicate'),
        ],
        totalDurationMs: 40000,
      );
      expect(
        duplicate.errors.map((issue) => issue.ruleCode),
        contains(PublishMetadataCodes.chapterNotMonotonic),
      );

      final negative = builder.build(
        markers: [
          TimelineChapterMarker(startMs: -5, title: 'Negative'),
          TimelineChapterMarker(startMs: 20000, title: 'A'),
          TimelineChapterMarker(startMs: 40000, title: 'B'),
        ],
        totalDurationMs: 60000,
      );
      expect(
        negative.errors.map((issue) => issue.ruleCode),
        containsAll([
          PublishMetadataCodes.chapterNegativeStart,
          PublishMetadataCodes.chapterMustStartAtZero,
        ]),
      );
    });

    test('rejects a chapter that starts at or past the total duration', () {
      final result = builder.build(
        markers: [
          TimelineChapterMarker(startMs: 0, title: 'Intro'),
          TimelineChapterMarker(startMs: 20000, title: 'Middle'),
          TimelineChapterMarker(startMs: 60000, title: 'Past the end'),
        ],
        totalDurationMs: 60000,
      );
      expect(result.isValid, isFalse);
      final issue = result.errors.firstWhere(
        (issue) =>
            issue.ruleCode == PublishMetadataCodes.chapterExceedsDuration,
      );
      expect(issue.index, 2);
    });

    test('rejects a blank chapter title', () {
      final result = builder.build(
        markers: [
          TimelineChapterMarker(startMs: 0, title: 'Intro'),
          TimelineChapterMarker(startMs: 20000, title: '   '),
          TimelineChapterMarker(startMs: 40000, title: 'End'),
        ],
        totalDurationMs: 60000,
      );
      expect(result.isValid, isFalse);
      expect(
        result.errors.map((issue) => issue.ruleCode),
        contains(PublishMetadataCodes.chapterEmptyTitle),
      );
    });

    test('switches the whole block to HH:MM:SS at one hour', () {
      final byDuration = builder.build(
        markers: validChapters(),
        totalDurationMs: publishHourDurationMs,
      );
      expect(byDuration.isValid, isTrue);
      expect(byDuration.timestampFormat, ChapterTimestampFormat.hhmmss);
      expect(
        byDuration.chapterBlock,
        '00:00:00 Intro\n00:00:15 Setup\n00:00:40 Main Topic',
      );

      final byMarker = builder.build(
        markers: [
          TimelineChapterMarker(startMs: 0, title: 'Intro'),
          TimelineChapterMarker(startMs: 15000, title: 'Setup'),
          TimelineChapterMarker(
            startMs: publishHourDurationMs,
            title: 'Hour mark',
          ),
        ],
      );
      expect(byMarker.timestampFormat, ChapterTimestampFormat.hhmmss);
      expect(byMarker.chapterBlock.split('\n').last, '01:00:00 Hour mark');
      expect(byMarker.chapterBlock.split('\n').first, startsWith('00:00:00 '));

      final justUnder = builder.build(
        markers: [
          TimelineChapterMarker(startMs: 0, title: 'Intro'),
          TimelineChapterMarker(startMs: 15000, title: 'Setup'),
          TimelineChapterMarker(
            startMs: publishHourDurationMs - 1000,
            title: 'Almost',
          ),
        ],
        totalDurationMs: publishHourDurationMs - 1,
      );
      expect(justUnder.timestampFormat, ChapterTimestampFormat.mmss);
      expect(justUnder.chapterBlock.split('\n').last, '59:59 Almost');
    });

    test('round-trips a chapter build result through canonical JSON', () {
      final result = builder.build(
        markers: validChapters(),
        totalDurationMs: 70000,
      );
      expectCanonicalRoundtrip(
        result,
        ChapterTimestampBuildResult.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
    });
  });

  group('PlatformMetadataTemplate', () {
    const template = PlatformMetadataTemplate();

    test('exposes the four built-in platform specs', () {
      expect(
        template.builtInSpecs.map((spec) => spec.platformId).toList(),
        [
          PublishPlatformIds.youtubeLong,
          PublishPlatformIds.tiktokShort,
          PublishPlatformIds.instagramReels,
          PublishPlatformIds.bilibiliVideo,
        ],
      );
      expect(template.specById('youtube_long').maxTitleChars, 100);
      expect(template.specById('youtube_long').maxDescriptionChars, 5000);
      expect(template.specById('youtube_long').maxTagsTotalChars, 500);
      expect(template.specById('tiktok_short').maxTitleChars, 90);
      expect(template.specById('tiktok_short').maxDescriptionChars, 2200);
      expect(template.specById('instagram_reels').maxDescriptionChars, 2200);
      expect(template.specById('instagram_reels').maxTagCount, 30);
      expect(template.specById('bilibili_video').maxTitleChars, 80);
      expect(template.specById('bilibili_video').maxDescriptionChars, 2000);
      expect(template.specById('bilibili_video').maxTagCount, 10);
      expect(template.specById('bilibili_video').maxTagChars, 20);
      expect(
        () => template.specById('unknown_platform'),
        throwsCode(PublishMetadataCodes.unknownPlatform),
      );
    });

    test('accepts in-limit copy for every built-in platform', () {
      for (final spec in template.builtInSpecs) {
        final result = template.validate(
          PlatformMetadataDraft(
            platformId: spec.platformId,
            title: 'A tight title',
            description: 'A short synopsis with {{no}} leftover once rendered.',
            tags: const ['vlog', 'travel'],
          ),
        );
        // The raw description still contains a placeholder, so only the
        // unresolved-placeholder warning should fire — use rendered copy here.
        final rendered = template.renderAndValidate(
          platformId: spec.platformId,
          titleTemplate: 'A tight title',
          descriptionTemplate: 'A short synopsis for {{author}}.',
          tagTemplates: const ['vlog', 'travel'],
          variables: const {'author': 'Ada'},
        );
        expect(rendered.isValid, isTrue, reason: spec.platformId);
        expect(rendered.errors, isEmpty, reason: spec.platformId);
        expect(rendered.description, 'A short synopsis for Ada.');
        expect(rendered.unresolvedPlaceholders, isEmpty);
        expect(result.spec, spec);
      }
    });

    test('fails YouTube title, description and 500-character tag totals', () {
      final spec = template.specById('youtube_long');
      final title = 'Y' * (spec.maxTitleChars + 1);
      final description = 'D' * (spec.maxDescriptionChars + 1);
      // 6 tags of 90 chars plus commas exceed the 500-character budget
      // while staying under the 30-tag and 100-char-per-tag caps.
      final heavyTags = [for (var i = 0; i < 6; i++) 'T' * 90];
      final result = template.validate(
        PlatformMetadataDraft(
          platformId: 'youtube_long',
          title: title,
          description: description,
          tags: heavyTags,
        ),
      );
      expect(result.isValid, isFalse);
      expect(
        result.errors.map((issue) => issue.ruleCode),
        containsAll([
          PublishMetadataCodes.titleTooLong,
          PublishMetadataCodes.descriptionTooLong,
          PublishMetadataCodes.tagsTotalCharsExceeded,
        ]),
      );
      final titleFix = result.suggestions.firstWhere(
        (item) => item.action == 'truncateTitle',
      );
      expect(titleFix.payload['value'], 'Y' * spec.maxTitleChars);
      final tagFix = result.suggestions.firstWhere(
        (item) => item.action == 'trimTagsTotalChars',
      );
      final trimmed = (tagFix.payload['value'] as List).cast<String>();
      expect(spec.tagsTotalChars(trimmed), lessThanOrEqualTo(500));
    });

    test('fails TikTok title length and topic count', () {
      final spec = template.specById('tiktok_short');
      final result = template.validate(
        PlatformMetadataDraft(
          platformId: 'tiktok_short',
          title: 'T' * (spec.maxTitleChars + 1),
          description: 'ok',
          tags: [for (var i = 0; i < spec.maxTagCount + 1; i++) 'tag$i'],
        ),
      );
      expect(result.isValid, isFalse);
      expect(
        result.errors.map((issue) => issue.ruleCode),
        containsAll([
          PublishMetadataCodes.titleTooLong,
          PublishMetadataCodes.tagCountExceeded,
        ]),
      );
    });

    test('fails Instagram caption length and 30-topic cap', () {
      final spec = template.specById('instagram_reels');
      final result = template.validate(
        PlatformMetadataDraft(
          platformId: 'instagram_reels',
          title: 'Reel',
          description: 'C' * (spec.maxDescriptionChars + 1),
          tags: [for (var i = 0; i < 31; i++) 'topic$i'],
        ),
      );
      expect(result.isValid, isFalse);
      expect(
        result.errors.map((issue) => issue.ruleCode),
        containsAll([
          PublishMetadataCodes.descriptionTooLong,
          PublishMetadataCodes.tagCountExceeded,
        ]),
      );
    });

    test('fails Bilibili title, tag count and per-tag length', () {
      final result = template.validate(
        PlatformMetadataDraft(
          platformId: 'bilibili_video',
          title: 'B' * 81,
          description: '简介',
          tags: [
            for (var i = 0; i < 11; i++) '标签$i',
            'this-tag-is-way-too-long',
          ],
        ),
      );
      expect(result.isValid, isFalse);
      expect(
        result.errors.map((issue) => issue.ruleCode),
        containsAll([
          PublishMetadataCodes.titleTooLong,
          PublishMetadataCodes.tagCountExceeded,
          PublishMetadataCodes.tagTooLong,
        ]),
      );
    });

    test('rejects an empty title and suggests a fix', () {
      final result = template.validate(
        PlatformMetadataDraft(
          platformId: 'youtube_long',
          title: '   ',
          description: 'Body',
        ),
      );
      expect(result.isValid, isFalse);
      expect(
        result.errors.map((issue) => issue.ruleCode),
        contains(PublishMetadataCodes.titleEmpty),
      );
      expect(result.suggestions, isNotEmpty);
    });

    test('renders template variables and warns on leftovers', () {
      final result = template.renderAndValidate(
        platformId: 'youtube_long',
        titleTemplate: '{{title}} — {{author}}',
        descriptionTemplate:
            '{{chapters}}\n\n{{music_credits}}\nWatch more: {{site}}',
        tagTemplates: const ['{{topic}}', 'studio'],
        variables: const {
          'title': 'Cutdown',
          'author': 'Ada',
          'chapters': '00:00 Intro',
          'music_credits': 'Credits here',
          'topic': 'editing',
        },
      );
      expect(result.title, 'Cutdown — Ada');
      expect(result.description, contains('00:00 Intro'));
      expect(result.description, contains('Credits here'));
      expect(result.tags, ['editing', 'studio']);
      expect(result.isValid, isTrue);
      expect(result.unresolvedPlaceholders, ['site']);
      expect(
        result.warnings.map((issue) => issue.ruleCode),
        contains(PublishMetadataCodes.unresolvedPlaceholder),
      );
      expect(result.errors, isEmpty);
    });

    test('round-trips specs, drafts and validation results', () {
      final spec = template.specById('bilibili_video');
      expectCanonicalRoundtrip(
        spec,
        PlatformMetadataSpec.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
      final draft = PlatformMetadataDraft(
        platformId: 'bilibili_video',
        title: '成片发布',
        description: '简介 {{author}}',
        tags: const ['剪辑', '教程'],
      );
      expectCanonicalRoundtrip(
        draft,
        PlatformMetadataDraft.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
      final result = template.validate(draft);
      expectCanonicalRoundtrip(
        result,
        PlatformMetadataValidationResult.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
    });
  });

  group('MusicAttributionManifest', () {
    test('accepts all three license types and formats a credit block', () {
      final manifest = MusicAttributionManifest(
        id: 'music-main',
        totalDurationMs: 90000,
        tracks: [
          track(
            id: 'bgm-city',
            title: 'City Pulse',
            artist: 'Bob Records',
            licenseType: MusicLicenseType.royaltyFree,
            licenseId: 'RF-1001',
            startMs: 32000,
            endMs: 70000,
          ),
          track(
            id: 'theme',
            title: 'Theme',
            artist: 'Carol',
            licenseType: MusicLicenseType.commercialLicense,
            licenseId: 'CL-889',
            startMs: 70000,
            endMs: 85000,
            sourceUrl: 'https://example.test/theme',
          ),
          track(
            id: 'morning',
            title: 'Morning Light',
            artist: 'Alice Chen',
            licenseType: MusicLicenseType.ccBy,
            licenseId: 'CC-BY-4.0',
            startMs: 0,
            endMs: 32000,
          ),
        ],
      );
      expect(
        manifest.sortedTracks.map((item) => item.trackId).toList(),
        ['morning', 'bgm-city', 'theme'],
      );
      expect(
        manifest.creditBlock,
        '[00:00-00:32] "Morning Light" by Alice Chen. '
        'License: CC-BY (CC-BY-4.0). Attribution: Alice Chen.\n'
        '[00:32-01:10] "City Pulse" by Bob Records. '
        'License: Royalty-Free (RF-1001).\n'
        '[01:10-01:25] "Theme" by Carol. '
        'License: Commercial License (CL-889). '
        'Source: https://example.test/theme.',
      );
      expect(manifest.creditBlock, contains('Attribution: Alice Chen.'));
      expect(manifest.creditBlock, isNot(contains('Attribution: Bob Records')));
    });

    test('credit-block order is independent of input order', () {
      MusicAttributionManifest assemble(List<MusicTrackAttribution> tracks) =>
          MusicAttributionManifest(id: 'stable', tracks: tracks);
      final a = track(
        id: 'a',
        title: 'Alpha',
        artist: 'A',
        licenseType: MusicLicenseType.ccBy,
        licenseId: 'CC-1',
        startMs: 0,
        endMs: 10000,
      );
      final b = track(
        id: 'b',
        title: 'Beta',
        artist: 'B',
        licenseType: MusicLicenseType.royaltyFree,
        licenseId: 'RF-1',
        startMs: 10000,
        endMs: 20000,
      );
      expect(assemble([a, b]).creditBlock, assemble([b, a]).creditBlock);
    });

    test('switches credit timestamps to HH:MM:SS at one hour', () {
      final manifest = MusicAttributionManifest(
        id: 'long-form',
        totalDurationMs: publishHourDurationMs + 20000,
        tracks: [
          track(
            id: 'late',
            title: 'Finale',
            artist: 'Dana',
            licenseType: MusicLicenseType.royaltyFree,
            licenseId: 'RF-9',
            startMs: publishHourDurationMs,
            endMs: publishHourDurationMs + 15000,
          ),
        ],
      );
      expect(
        manifest.creditBlock,
        '[01:00:00-01:00:15] "Finale" by Dana. License: Royalty-Free (RF-9).',
      );
    });

    test('rejects invalid time ranges and overrun cues', () {
      expect(
        () => track(
          id: 'bad',
          title: 'Bad',
          artist: 'X',
          licenseType: MusicLicenseType.ccBy,
          licenseId: 'CC-1',
          startMs: 5000,
          endMs: 5000,
        ),
        throwsCode(PublishMetadataCodes.musicInvalidRange),
      );
      expect(
        () => track(
          id: 'neg',
          title: 'Bad',
          artist: 'X',
          licenseType: MusicLicenseType.ccBy,
          licenseId: 'CC-1',
          startMs: -1,
          endMs: 5000,
        ),
        throwsCode(PublishMetadataCodes.musicInvalidRange),
      );
      expect(
        () => MusicAttributionManifest(
          id: 'overrun',
          totalDurationMs: 10000,
          tracks: [
            track(
              id: 'late',
              title: 'Late',
              artist: 'X',
              licenseType: MusicLicenseType.royaltyFree,
              licenseId: 'RF-1',
              startMs: 0,
              endMs: 10001,
            ),
          ],
        ),
        throwsCode(PublishMetadataCodes.musicExceedsDuration),
      );
      expect(
        () => MusicAttributionManifest(
          id: 'blank-title',
          tracks: [
            track(
              id: 'blank',
              title: '   ',
              artist: 'X',
              licenseType: MusicLicenseType.ccBy,
              licenseId: 'CC-1',
              startMs: 0,
              endMs: 1000,
            ),
          ],
        ),
        throwsCode(PublishMetadataCodes.musicEmptyTitle),
      );
    });

    test('parses friendly license labels and round-trips JSON', () {
      final fromLabel = MusicTrackAttribution.fromJson({
        'trackId': 'friendly',
        'title': 'Named',
        'artist': 'Eve',
        'licenseType': 'CC-BY',
        'licenseId': 'CC-BY-4.0',
        'startMs': 0,
        'endMs': 1000,
      });
      expect(fromLabel.licenseType, MusicLicenseType.ccBy);

      final manifest = MusicAttributionManifest(
        id: 'music-roundtrip',
        totalDurationMs: 20000,
        tracks: [
          track(
            id: 'one',
            title: 'One',
            artist: 'Eve',
            licenseType: MusicLicenseType.ccBy,
            licenseId: 'CC-BY-4.0',
            startMs: 0,
            endMs: 8000,
          ),
          track(
            id: 'two',
            title: 'Two',
            artist: 'Frank',
            licenseType: MusicLicenseType.commercialLicense,
            licenseId: 'CL-2',
            startMs: 8000,
            endMs: 16000,
          ),
        ],
      );
      expectCanonicalRoundtrip(
        manifest,
        MusicAttributionManifest.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
    });
  });

  group('CreatorPublishBundle', () {
    test('exports a combined package with stable canonical JSON', () {
      const builder = ChapterTimestampBuilder();
      const template = PlatformMetadataTemplate();
      final chapters = builder.build(
        markers: validChapters(),
        totalDurationMs: 70000,
      );
      final music = MusicAttributionManifest(
        id: 'bundle-music',
        totalDurationMs: 70000,
        tracks: [
          track(
            id: 'morning',
            title: 'Morning Light',
            artist: 'Alice Chen',
            licenseType: MusicLicenseType.ccBy,
            licenseId: 'CC-BY-4.0',
            startMs: 0,
            endMs: 32000,
          ),
        ],
      );
      final platform = template.renderAndValidate(
        platformId: 'youtube_long',
        titleTemplate: '{{title}}',
        descriptionTemplate: '{{chapters}}\n\n{{music_credits}}',
        tagTemplates: const ['editing'],
        variables: {
          'title': 'Studio Cutdown',
          'chapters': chapters.chapterBlock,
          'music_credits': music.creditBlock,
        },
      );
      expect(platform.isValid, isTrue);

      final bundle = CreatorPublishBundle(
        id: 'bundle-main',
        title: 'Studio Cutdown',
        author: 'Ada',
        chapters: chapters,
        platformMetadata: platform,
        music: music,
      );
      expect(bundle.chapterBlock, chapters.chapterBlock);
      expect(bundle.creditBlock, music.creditBlock);
      expect(bundle.platformMetadata!.description, contains('00:00 Intro'));
      expect(bundle.platformMetadata!.description, contains('Attribution:'));
      expectCanonicalRoundtrip(
        bundle,
        CreatorPublishBundle.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );

      final reversedKeys = {
        for (final key in bundle.toJson().keys.toList().reversed)
          key: bundle.toJson()[key],
      };
      expect(
        CreatorPublishBundle.fromJson(reversedKeys).canonicalHash,
        bundle.canonicalHash,
      );
      expect(bundle.canonicalHash, isNot(equals(music.canonicalHash)));
      expect(bundle.canonicalHash, isNot(equals(chapters.canonicalHash)));
    });
  });
}
