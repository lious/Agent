import 'dart:convert';

import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

void expectCode(String code, void Function() body) {
  expect(
    body,
    throwsA(
      isA<CaptionBurninException>().having((error) => error.code, 'code', code),
    ),
  );
}

List<CaptionWordCue> sampleCueList() => [
  CaptionWordCue(text: 'HELLO', startMs: 0, endMs: 800, lineId: 'hook'),
  CaptionWordCue(text: 'WORLD', startMs: 800, endMs: 1600, lineId: 'hook'),
  CaptionWordCue(text: 'CREW', startMs: 1600, endMs: 2400, lineId: 'hook'),
];

CaptionBurninPlan planFor(
  String presetId, {
  List<CaptionWordCue>? words,
  CaptionFrameSize? frame,
  CaptionSafeInsets? safeInsets,
}) {
  return const CaptionBurninPlanner().plan(
    CaptionBurninRequest(
      frame: frame,
      presetId: presetId,
      safeInsets: safeInsets,
      words: words ?? sampleCueList(),
    ),
  );
}

void main() {
  group('built-in presets', () {
    test('exposes the four documented preset ids in order', () {
      expect(CaptionStylePreset.all.map((preset) => preset.id).toList(), [
        'tiktok_center',
        'reels_bottom',
        'youtube_open_caption',
        'podcast_audiogram_lower',
      ]);
      expect(
        CaptionStylePreset.byId('tiktok_center'),
        same(CaptionStylePreset.tiktokCenter),
      );
      expect(
        CaptionStylePreset.byId('reels_bottom'),
        same(CaptionStylePreset.reelsBottom),
      );
      expect(
        CaptionStylePreset.byId('youtube_open_caption'),
        same(CaptionStylePreset.youtubeOpenCaption),
      );
      expect(
        CaptionStylePreset.byId('podcast_audiogram_lower'),
        same(CaptionStylePreset.podcastAudiogramLower),
      );
    });

    test('tiktok_center recites PlatformSafeZoneSpec.tiktok insets', () {
      final preset = CaptionStylePreset.tiktokCenter;
      expect(
        preset.referenceFrame,
        CaptionFrameSize(width: 1080, height: 1920),
      );
      expect(preset.safeInsets.top, 0.14);
      expect(preset.safeInsets.bottom, 0.28);
      expect(preset.safeInsets.left, 0.04);
      expect(preset.safeInsets.right, 0.18);
      expect(preset.verticalAnchor, CaptionVerticalAnchor.center);
      expect(preset.insetSource, contains('PlatformSafeZoneSpec.tiktok'));
      expect(preset.highlightColor.toHex(), '#ffd400');
    });

    test('reels_bottom recites PlatformSafeZoneSpec.instagramReels insets', () {
      final preset = CaptionStylePreset.reelsBottom;
      expect(
        preset.referenceFrame,
        CaptionFrameSize(width: 1080, height: 1920),
      );
      expect(preset.safeInsets.top, 0.12);
      expect(preset.safeInsets.bottom, 0.26);
      expect(preset.safeInsets.left, 0.04);
      expect(preset.safeInsets.right, 0.16);
      expect(preset.verticalAnchor, CaptionVerticalAnchor.bottom);
      expect(preset.highlightColor.toHex(), '#ff4fa3');
    });

    test('youtube_open_caption uses a documented 16:9 title-safe reserve', () {
      final preset = CaptionStylePreset.youtubeOpenCaption;
      expect(
        preset.referenceFrame,
        CaptionFrameSize(width: 1920, height: 1080),
      );
      expect(preset.safeInsets.top, 0.08);
      expect(preset.safeInsets.bottom, 0.12);
      expect(preset.safeInsets.left, 0.067);
      expect(preset.safeInsets.right, 0.067);
      expect(preset.verticalAnchor, CaptionVerticalAnchor.bottom);
      expect(preset.highlightColor.toHex(), '#ffd166');
    });

    test('podcast_audiogram_lower uses 1:1 10% title-safe insets', () {
      final preset = CaptionStylePreset.podcastAudiogramLower;
      expect(
        preset.referenceFrame,
        CaptionFrameSize(width: 1080, height: 1080),
      );
      expect(preset.safeInsets.top, 0.10);
      expect(preset.safeInsets.bottom, 0.10);
      expect(preset.safeInsets.left, 0.10);
      expect(preset.safeInsets.right, 0.10);
      expect(preset.verticalAnchor, CaptionVerticalAnchor.bottom);
      expect(preset.highlightColor.toHex(), '#3dffef');
    });

    test('the four presets use distinct highlight colours', () {
      final colours = CaptionStylePreset.all
          .map((preset) => preset.highlightColor.toHex())
          .toSet();
      expect(colours, hasLength(4));
    });
  });

  group('planner layout and colour states', () {
    test('lays three hook words inside the tiktok_center safe rectangle', () {
      final plan = planFor('tiktok_center');
      expect(plan.presetId, 'tiktok_center');
      expect(plan.frame, CaptionFrameSize(width: 1080, height: 1920));
      final insets = CaptionStylePreset.tiktokCenter.safeInsets;
      expect(plan.safeRectPx, insets.pixelRect(plan.frame));
      expect(plan.words, hasLength(3));
      expect(plan.words.map((word) => word.text).toList(), [
        'HELLO',
        'WORLD',
        'CREW',
      ]);
      expect(plan.words.every((word) => word.lineIndex == 0), isTrue);
      for (final word in plan.words) {
        expect(
          plan.safeRectPx.contains(word.box),
          isTrue,
          reason:
              '${word.text} ${word.box.toJson()} escapes ${plan.safeRectPx.toJson()}',
        );
      }
      // Left-to-right reading order on a single line.
      expect(plan.words[0].box.x, lessThan(plan.words[1].box.x));
      expect(plan.words[1].box.x, lessThan(plan.words[2].box.x));
      // Centre-safe: the line sits near the vertical centre of the safe rect.
      final midY = plan.words[0].posY;
      expect(
        (midY - plan.safeRectPx.centerY).abs(),
        lessThan(plan.safeRectPx.height * 0.15),
      );
      expect(
        plan.issues.where(
          (issue) => issue.severity == CaptionIssueSeverity.warning,
        ),
        isEmpty,
      );
    });

    test(
      'reels_bottom and lower-third presets sit near the safe-rect floor',
      () {
        for (final id in [
          'reels_bottom',
          'youtube_open_caption',
          'podcast_audiogram_lower',
        ]) {
          final plan = planFor(id);
          final maxBottom = plan.words
              .map((word) => word.box.bottom)
              .reduce((a, b) => a > b ? a : b);
          final distance = plan.safeRectPx.bottom - maxBottom;
          expect(distance, greaterThanOrEqualTo(0), reason: id);
          expect(
            distance,
            lessThan(plan.typography.fontSizePx * 2),
            reason: id,
          );
          for (final word in plan.words) {
            expect(
              plan.safeRectPx.contains(word.box),
              isTrue,
              reason: '$id ${word.text}',
            );
          }
        }
      },
    );

    test(
      'current word is highlighted and neighbours use read/unread colours',
      () {
        final plan = planFor('tiktok_center');
        expect(plan.statesAt(400), [
          CaptionWordPaintState.highlight,
          CaptionWordPaintState.unread,
          CaptionWordPaintState.unread,
        ]);
        expect(plan.statesAt(1200), [
          CaptionWordPaintState.read,
          CaptionWordPaintState.highlight,
          CaptionWordPaintState.unread,
        ]);
        expect(plan.statesAt(2000), [
          CaptionWordPaintState.read,
          CaptionWordPaintState.read,
          CaptionWordPaintState.highlight,
        ]);
        expect(plan.statesAt(2400), [
          CaptionWordPaintState.read,
          CaptionWordPaintState.read,
          CaptionWordPaintState.read,
        ]);
        expect(plan.words[0].stateAt(-1), CaptionWordPaintState.unread);
        expect(plan.words[0].unreadColor.toHex(), '#8b93a1');
        expect(plan.words[0].highlightColor.toHex(), '#ffd400');
        expect(plan.words[0].readColor.toHex(), '#ffffff');
      },
    );

    test('ASS is deterministic and encodes three-state events plus positions', () {
      final a = planFor('tiktok_center');
      final b = planFor('tiktok_center');
      expect(a.ass, b.ass);
      expect(a.ass, contains('ScriptType: v4.00+'));
      expect(a.ass, contains('PlayResX: 1080'));
      expect(a.ass, contains('PlayResY: 1920'));
      expect(a.ass, contains('Style: Unread,'));
      expect(a.ass, contains('Style: Highlight,'));
      expect(a.ass, contains('Style: Read,'));
      expect(a.ass, contains('DejaVu Sans'));
      expect(
        a.ass,
        contains(CaptionStylePreset.tiktokCenter.highlightColor.toAssColour()),
      );
      expect(a.ass, contains('HELLO'));
      expect(a.ass, contains('WORLD'));
      expect(a.ass, contains('CREW'));
      expect(a.ffmpegFilter, 'ass=captions.ass');
      // One highlight event per word, plus unread/read on either side.
      final highlightEvents = a.ass
          .split('\n')
          .where(
            (line) =>
                line.startsWith('Dialogue:') && line.contains(',Highlight,'),
          )
          .toList();
      expect(highlightEvents, hasLength(3));
      expect(highlightEvents[0], contains('0:00:00.00,0:00:00.80,Highlight,'));
      expect(highlightEvents[1], contains('0:00:00.80,0:00:01.60,Highlight,'));
      expect(highlightEvents[2], contains('0:00:01.60,0:00:02.40,Highlight,'));
      for (final word in a.words) {
        expect(
          a.ass,
          contains(
            '\\pos(${word.posX == word.posX.roundToDouble() ? word.posX.toInt() : word.posX},${word.posY == word.posY.roundToDouble() ? word.posY.toInt() : word.posY})',
          ),
        );
      }
    });

    test('custom frame scales typography and keeps words in the safe rect', () {
      final plan = planFor(
        'tiktok_center',
        frame: CaptionFrameSize(width: 360, height: 640),
      );
      expect(plan.frame, CaptionFrameSize(width: 360, height: 640));
      expect(plan.typography.fontSizePx, 21); // 64 * 360/1080
      expect(plan.typography.outlinePx, 2); // 5 * 360/1080
      expect(
        plan.safeRectPx,
        CaptionStylePreset.tiktokCenter.safeInsets.pixelRect(plan.frame),
      );
      for (final word in plan.words) {
        expect(plan.safeRectPx.contains(word.box), isTrue);
      }
    });

    test('words that share no lineId still pack left-to-right on one line', () {
      final plan = planFor(
        'tiktok_center',
        words: [
          CaptionWordCue(text: 'ONE', startMs: 0, endMs: 400),
          CaptionWordCue(text: 'TWO', startMs: 400, endMs: 800),
        ],
      );
      expect(plan.words[0].lineIndex, 0);
      expect(plan.words[1].lineIndex, 0);
      expect(plan.words[0].box.x, lessThan(plan.words[1].box.x));
    });

    test('an oversized word emits a safe-zone overflow warning', () {
      final plan = planFor(
        'tiktok_center',
        frame: CaptionFrameSize(width: 160, height: 320),
        words: [
          CaptionWordCue(
            text: 'WWWWWWWWWWWWWWWWWWWWWWWWWW',
            startMs: 0,
            endMs: 1000,
          ),
        ],
      );
      expect(
        plan.issues.any(
          (issue) => issue.code == CaptionBurninCodes.safeZoneOverflow,
        ),
        isTrue,
      );
    });

    test('overlapping cues emit a word-overlap warning and still plan', () {
      final plan = planFor(
        'reels_bottom',
        words: [
          CaptionWordCue(text: 'ONE', startMs: 0, endMs: 1000),
          CaptionWordCue(text: 'TWO', startMs: 500, endMs: 1500),
        ],
      );
      expect(
        plan.issues.any(
          (issue) => issue.code == CaptionBurninCodes.wordOverlap,
        ),
        isTrue,
      );
      expect(plan.words, hasLength(2));
      expect(plan.ass, contains('ONE'));
      expect(plan.ass, contains('TWO'));
    });
  });

  group('validation', () {
    test('rejects an empty cue list', () {
      expectCode(
        CaptionBurninCodes.emptyCues,
        () => planFor('tiktok_center', words: const []),
      );
    });

    test('rejects empty word text', () {
      expectCode(
        CaptionBurninCodes.emptyText,
        () => planFor(
          'tiktok_center',
          words: [CaptionWordCue(text: '   ', startMs: 0, endMs: 400)],
        ),
      );
    });

    test('rejects negative timestamps', () {
      expectCode(
        CaptionBurninCodes.negativeTime,
        () => planFor(
          'tiktok_center',
          words: [CaptionWordCue(text: 'NO', startMs: -1, endMs: 400)],
        ),
      );
    });

    test('rejects startMs >= endMs', () {
      expectCode(
        CaptionBurninCodes.invalidTiming,
        () => planFor(
          'tiktok_center',
          words: [CaptionWordCue(text: 'NO', startMs: 400, endMs: 400)],
        ),
      );
    });

    test('rejects an unknown preset id', () {
      expectCode(
        CaptionBurninCodes.invalidPreset,
        () => planFor('not_a_preset'),
      );
    });

    test('rejects a frame that is too small', () {
      expect(
        () => CaptionFrameSize(width: 8, height: 1080),
        throwsA(
          isA<CaptionBurninException>().having(
            (error) => error.code,
            'code',
            CaptionBurninCodes.invalidFrame,
          ),
        ),
      );
    });
  });

  group('canonical JSON and hash', () {
    test(
      'plan JSON uses a fixed key order and round-trips byte-identically',
      () {
        for (final id in CaptionStylePreset.all.map((preset) => preset.id)) {
          final plan = planFor(id);
          final encoded = plan.canonicalJson;
          final decoded = jsonDecode(encoded);
          expect(decoded, isA<Map>());
          expect((decoded as Map).keys.toList(), [
            'ass',
            'ffmpegFilter',
            'frame',
            'issues',
            'presetId',
            'safeInsets',
            'safeRectPx',
            'schema',
            'typography',
            'version',
            'words',
            'canonicalHash',
          ]);
          expect(decoded['schema'], captionBurninSchemaVersion);
          expect(decoded['version'], 1);
          expect(decoded['canonicalHash'], plan.canonicalHash);
          final restored = CaptionBurninPlan.fromJson(decoded);
          expect(restored.canonicalJson, encoded);
          expect(restored.canonicalHash, plan.canonicalHash);
          expect(restored.ass, plan.ass);
          expect(restored.presetId, id);
          expect(restored.words.map((word) => word.text).toList(), [
            'HELLO',
            'WORLD',
            'CREW',
          ]);
        }
      },
    );

    test('canonicalHash is a sha256: hex digest and is self-consistent', () {
      final plan = planFor('tiktok_center');
      expect(plan.canonicalHash, matches(RegExp(r'^sha256:[0-9a-f]{64}$')));
      expect(
        captionCanonicalHash(plan.toJsonWithoutHash()),
        plan.canonicalHash,
      );
      final other = planFor('reels_bottom');
      expect(other.canonicalHash, isNot(equals(plan.canonicalHash)));
      // Re-planning the same request must keep the digest.
      expect(planFor('tiktok_center').canonicalHash, plan.canonicalHash);
    });

    test('request JSON also round-trips with a fixed key order', () {
      final request = CaptionBurninRequest(
        frame: CaptionFrameSize(width: 360, height: 640),
        presetId: 'tiktok_center',
        words: sampleCueList(),
      );
      final encoded = captionCanonicalEncode(request.toJson());
      final keys = (jsonDecode(encoded) as Map).keys.toList();
      expect(keys, ['frame', 'presetId', 'words']);
      final wordKeys =
          (((jsonDecode(encoded) as Map)['words'] as List).first as Map).keys
              .toList();
      expect(wordKeys, ['endMs', 'lineId', 'startMs', 'text']);
      final restored = CaptionBurninRequest.fromJson(jsonDecode(encoded));
      expect(captionCanonicalEncode(restored.toJson()), encoded);
    });

    test('fromJson rejects a tampered canonicalHash', () {
      final plan = planFor('podcast_audiogram_lower');
      final json = plan.toJson();
      json['canonicalHash'] = 'sha256:${'0' * 64}';
      expectCode(
        CaptionBurninCodes.invalidStructure,
        () => CaptionBurninPlan.fromJson(json),
      );
    });
  });
}
