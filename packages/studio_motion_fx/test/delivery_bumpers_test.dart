import 'dart:convert';

import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

void main() {
  const planner = DeliveryBumperPlanner();

  DeliveryBumperRequest request({
    DeliveryBumperPreset preset = DeliveryBumperPreset.youtubeStandard,
    String title = 'Studio Daily',
    String version = 'v1.2',
    String date = '2026-12-04',
    String? scene,
    String? take,
    String? production,
    List<DeliveryBumperSpeaker>? speakers,
    DeliveryBumperBrandKit brandKit = DeliveryBumperBrandKit.defaults,
    int width = 320,
    int height = 240,
    int programDurationMs = 12000,
    DeliveryBumperSafeInsets safeInsets = DeliveryBumperSafeInsets.even10,
    double frameRate = 30.0,
    DeliveryBumperOutputIntent intent = DeliveryBumperOutputIntent.export,
    bool generatePreviewFrame = false,
    int previewFrameIndex = 0,
    bool includeSafeZoneGuide = true,
  }) {
    return DeliveryBumperRequest(
      preset: preset,
      title: title,
      version: version,
      date: date,
      scene: scene,
      take: take,
      production: production,
      speakers:
          speakers ??
          [
            DeliveryBumperSpeaker(
              speakerId: 'ada',
              speakerName: 'Ada Lovelace',
              speakerTitle: 'Mathematician',
              appearanceStartMs: 4000,
              appearanceEndMs: 8000,
            ),
          ],
      brandKit: brandKit,
      width: width,
      height: height,
      programDurationMs: programDurationMs,
      safeInsets: safeInsets,
      frameRate: frameRate,
      intent: intent,
      generatePreviewFrame: generatePreviewFrame,
      previewFrameIndex: previewFrameIndex,
      includeSafeZoneGuide: includeSafeZoneGuide,
    );
  }

  group('built-in presets', () {
    test('exposes four presets and byId lookups', () {
      expect(DeliveryBumperPreset.builtInPresets, hasLength(4));
      expect(
        DeliveryBumperPreset.builtInPresets.map((item) => item.id).toList(),
        [
          'youtube_standard',
          'tiktok_short',
          'podcast_video',
          'broadcast_slate',
        ],
      );
      expect(
        DeliveryBumperPreset.byId('youtube_standard'),
        DeliveryBumperPreset.youtubeStandard,
      );
      expect(
        DeliveryBumperPreset.byId(' tiktok_short '),
        DeliveryBumperPreset.tiktokShort,
      );
      expect(
        DeliveryBumperPreset.byId('podcast_video'),
        DeliveryBumperPreset.podcastVideo,
      );
      expect(
        DeliveryBumperPreset.byId('broadcast_slate'),
        DeliveryBumperPreset.broadcastSlate,
      );
    });

    test('youtube_standard uses a 3s open bumper and 4s end card', () {
      const preset = DeliveryBumperPreset.youtubeStandard;
      expect(preset.openDurationMs, 3000);
      expect(preset.endDurationMs, 4000);
      expect(preset.lowerThirdDurationMs, 4000);
      expect(preset.lowerThirdFollowsAppearance, isFalse);
      expect(preset.formalSlate, isFalse);
    });

    test('tiktok_short is shorter than youtube_standard', () {
      const youtube = DeliveryBumperPreset.youtubeStandard;
      const tiktok = DeliveryBumperPreset.tiktokShort;
      expect(tiktok.openDurationMs, lessThan(youtube.openDurationMs));
      expect(tiktok.endDurationMs, lessThan(youtube.endDurationMs));
      expect(
        tiktok.lowerThirdDurationMs,
        lessThan(youtube.lowerThirdDurationMs),
      );
      expect(tiktok.openDurationMs, 1500);
      expect(tiktok.endDurationMs, 2000);
    });

    test('podcast_video lower thirds follow the appearance window', () {
      const preset = DeliveryBumperPreset.podcastVideo;
      expect(preset.lowerThirdFollowsAppearance, isTrue);
      expect(preset.fadeMs, 200);
      expect(preset.formalSlate, isFalse);
    });

    test('broadcast_slate is a formal slate with longer timings', () {
      const preset = DeliveryBumperPreset.broadcastSlate;
      expect(preset.formalSlate, isTrue);
      expect(preset.openDurationMs, 5000);
      expect(preset.endDurationMs, 5000);
      expect(preset.lowerThirdDurationMs, 5000);
    });

    test('each built-in preset survives canonical JSON round-trip', () {
      for (final preset in DeliveryBumperPreset.builtInPresets) {
        final encoded = preset.toCanonicalJson();
        final restored = DeliveryBumperPreset.fromJson(_decodeObject(encoded));
        expect(restored, preset);
        expect(restored.toCanonicalJson(), encoded);
        expect(_topLevelKeys(encoded), _sorted(_topLevelKeys(encoded)));
      }
    });

    test('byId rejects an empty or unknown id', () {
      expect(
        () => DeliveryBumperPreset.byId(''),
        throwsA(
          isA<DeliveryBumperException>().having(
            (error) => error.code,
            'code',
            DeliveryBumperErrorCode.invalidField,
          ),
        ),
      );
      expect(
        () => DeliveryBumperPreset.byId('not_a_preset'),
        throwsA(
          isA<DeliveryBumperException>().having(
            (error) => error.code,
            'code',
            DeliveryBumperErrorCode.unknownPreset,
          ),
        ),
      );
    });
  });

  group('timing and layout', () {
    test('open bumper starts at 0 and end card is flush with the tail', () {
      final plan = planner.plan(request());
      expect(plan.openBumper.startMs, 0);
      expect(plan.openBumper.endMs, 3000);
      expect(plan.openBumper.visibleStartMs, 0);
      expect(plan.openBumper.visibleEndMs, 3000);
      expect(plan.endCard.endMs, 12000);
      expect(plan.endCard.startMs, 8000);
      expect(plan.endCard.visibleStartMs, 8000);
      expect(plan.endCard.visibleEndMs, 12000);
      expect(plan.endCard.durationMs, 4000);
    });

    test('tiktok_short and broadcast_slate use their own durations', () {
      final shortPlan = planner.plan(
        request(preset: DeliveryBumperPreset.tiktokShort),
      );
      expect(shortPlan.openBumper.endMs, 1500);
      expect(shortPlan.endCard.startMs, 10000);
      expect(shortPlan.endCard.durationMs, 2000);

      final slatePlan = planner.plan(
        request(
          preset: DeliveryBumperPreset.broadcastSlate,
          programDurationMs: 20000,
          speakers: [
            DeliveryBumperSpeaker(
              speakerId: 'ada',
              speakerName: 'Ada Lovelace',
              appearanceStartMs: 6000,
              appearanceEndMs: 14000,
            ),
          ],
        ),
      );
      expect(slatePlan.openBumper.endMs, 5000);
      expect(slatePlan.endCard.startMs, 15000);
      expect(slatePlan.endCard.durationMs, 5000);
    });

    test('podcast_video lower third body window matches appearance', () {
      final plan = planner.plan(
        request(preset: DeliveryBumperPreset.podcastVideo),
      );
      expect(plan.lowerThirds, hasLength(1));
      final lower = plan.lowerThirds.single;
      expect(lower.visibleStartMs, 4000);
      expect(lower.visibleEndMs, 8000);
      // 200 ms fade margin extends the enable window, clamped to [0, duration].
      expect(lower.startMs, 3800);
      expect(lower.endMs, 8200);
      expect(lower.durationMs, 4400);
      expect(plan.assDocument, contains(r'\fad(200,200)'));
    });

    test('youtube lower third is a fixed duration from appearance start', () {
      final plan = planner.plan(request());
      final lower = plan.lowerThirds.single;
      expect(lower.visibleStartMs, 4000);
      expect(lower.visibleEndMs, 8000);
      expect(lower.startMs, 4000);
      expect(lower.endMs, 8000);
    });

    test('every plate, accent bar and text box stays inside the safe zone', () {
      for (final preset in DeliveryBumperPreset.builtInPresets) {
        final plan = planner.plan(
          request(
            preset: preset,
            programDurationMs: 20000,
            width: 320,
            height: 568,
            speakers: [
              DeliveryBumperSpeaker(
                speakerId: 'ada',
                speakerName: 'Ada Lovelace',
                speakerTitle: 'Host',
                appearanceStartMs: 6000,
                appearanceEndMs: 12000,
              ),
              DeliveryBumperSpeaker(
                speakerId: 'grace',
                speakerName: 'Grace Hopper',
                appearanceStartMs: 8000,
                appearanceEndMs: 14000,
              ),
            ],
          ),
        );
        expect(plan.safeZone.x, greaterThanOrEqualTo(0));
        expect(plan.safeZone.right, lessThanOrEqualTo(plan.request.width));
        for (final segment in plan.segments) {
          expect(segment.plate.isInside(plan.safeZone), isTrue);
          if (segment.accentBar != null) {
            expect(segment.accentBar!.isInside(plan.safeZone), isTrue);
          }
          for (final line in segment.lines) {
            expect(line.box.isInside(plan.safeZone), isTrue);
          }
        }
      }
    });

    test('broadcast_slate renders formal scene, take and production rows', () {
      final plan = planner.plan(
        request(
          preset: DeliveryBumperPreset.broadcastSlate,
          programDurationMs: 20000,
          scene: 'A12',
          take: '03',
          production: 'Studio House',
          speakers: const [],
        ),
      );
      final roles = plan.openBumper.lines.map((line) => line.role).toList();
      final texts = plan.openBumper.lines.map((line) => line.text).toList();
      expect(roles, containsAll(['label', 'title', 'version', 'date', 'scene', 'take', 'production']));
      expect(texts, contains('SLATE'));
      expect(texts, contains('VERSION: v1.2'));
      expect(texts, contains('DATE: 2026-12-04'));
      expect(texts, contains('SCENE: A12'));
      expect(texts, contains('TAKE: 03'));
      expect(texts, contains('PRODUCTION: Studio House'));
      expect(plan.endCard.lines.map((line) => line.text), contains('END OF PROGRAM'));
    });
  });

  group('FFmpeg graph and ASS', () {
    test('export graph contains expected filters and is deterministic', () {
      final input = request();
      final plan = planner.plan(input);
      expect(plan.exportFilterGraph, contains('drawbox='));
      expect(plan.exportFilterGraph, contains('drawtext='));
      expect(plan.exportFilterGraph, contains("font='DejaVu Sans'"));
      expect(plan.exportFilterGraph, contains("text='Studio Daily'"));
      expect(plan.exportFilterGraph, contains('t=fill'));
      expect(plan.exportFilterGraph, contains("enable='gte(t,0.000)*lt(t,3.000)'"));
      expect(plan.exportFilterGraph, contains("enable='gte(t,8.000)*lt(t,12.000)'"));
      expect(plan.exportFilterGraph, contains("enable='gte(t,4.000)*lt(t,8.000)'"));
      expect(plan.exportFilterGraph, contains('format=yuv420p[vout]'));
      expect(plan.exportFilterGraph, contains(DeliveryBumperRgb.defaultBackground.ffmpegColor));
      expect(plan.exportFilterGraph, contains(DeliveryBumperRgb.defaultPrimary.ffmpegColor));
      expect(plan.filterGraph, plan.exportFilterGraph);
      expect(plan.outputPixelFormat, 'yuv420p');
      expect(planner.plan(input).exportFilterGraph, plan.exportFilterGraph);
      expect(planner.plan(input).exportFilterGraph, plan.exportFilterGraph);
    });

    test('preview graph uses rgb24 and an optional safe-zone guide', () {
      final plan = planner.plan(
        request(
          intent: DeliveryBumperOutputIntent.preview,
          generatePreviewFrame: true,
          previewFrameIndex: 30,
        ),
      );
      expect(plan.filterGraph, plan.previewFilterGraph);
      expect(plan.outputPixelFormat, 'rgb24');
      expect(plan.previewFilterGraph, contains('format=rgb24[vout]'.replaceAll('[vout]', '')));
      expect(plan.previewFilterGraph, contains('format=rgb24'));
      expect(plan.previewFilterGraph, contains('drawbox='));
      expect(plan.previewFilterGraph, contains(':t=2'));
      expect(plan.previewFilterGraph, contains("select='eq(n\\,30)'"));
      expect(plan.previewFilterGraph, endsWith('[vout]'));
    });

    test('ASS document contains Dialogue events and is deterministic', () {
      final input = request();
      final plan = planner.plan(input);
      expect(plan.assDocument, contains('[Script Info]'));
      expect(plan.assDocument, contains('PlayResX: 320'));
      expect(plan.assDocument, contains('PlayResY: 240'));
      expect(plan.assDocument, contains('DejaVu Sans'));
      expect(plan.assDocument, contains('Dialogue: 0,0:00:00.00,0:00:03.00,'));
      expect(plan.assDocument, contains('Dialogue: 0,0:00:04.00,0:00:08.00,'));
      expect(plan.assDocument, contains('Dialogue: 0,0:00:08.00,0:00:12.00,'));
      expect(plan.assDocument, contains('Studio Daily'));
      expect(plan.assDocument, contains('Ada Lovelace'));
      expect(planner.plan(input).assDocument, plan.assDocument);
    });
  });

  group('stable ordering and JSON / Markdown', () {
    test('shuffled speakers still yield byte-identical plan JSON and Markdown', () {
      final ada = DeliveryBumperSpeaker(
        speakerId: 'ada',
        speakerName: 'Ada Lovelace',
        appearanceStartMs: 4000,
        appearanceEndMs: 7000,
      );
      final grace = DeliveryBumperSpeaker(
        speakerId: 'grace',
        speakerName: 'Grace Hopper',
        appearanceStartMs: 5000,
        appearanceEndMs: 9000,
      );
      final first = planner.plan(request(speakers: [grace, ada]));
      final second = planner.plan(request(speakers: [ada, grace]));
      expect(
        first.request.speakers.map((item) => item.speakerId).toList(),
        ['ada', 'grace'],
      );
      expect(first.toCanonicalJson(), second.toCanonicalJson());
      expect(first.toMarkdown(), second.toMarkdown());
      expect(first.exportFilterGraph, second.exportFilterGraph);
      expect(first.assDocument, second.assDocument);
      expect(
        first.lowerThirds.map((item) => item.speakerId).toList(),
        ['ada', 'grace'],
      );
    });

    test('plan JSON key order is canonical and round-trips', () {
      final plan = planner.plan(
        request(
          preset: DeliveryBumperPreset.broadcastSlate,
          programDurationMs: 20000,
          scene: 'A12',
          take: '03',
          speakers: [
            DeliveryBumperSpeaker(
              speakerId: 'ada',
              speakerName: 'Ada Lovelace',
              appearanceStartMs: 6000,
              appearanceEndMs: 12000,
            ),
          ],
        ),
      );
      final encoded = plan.toCanonicalJson();
      final restored = DeliveryBumperPlan.fromJson(_decodeObject(encoded));
      expect(restored.toCanonicalJson(), encoded);
      expect(restored, plan);
      expect(_topLevelKeys(encoded), _sorted(_topLevelKeys(encoded)));
      expect(_topLevelKeys(plan.request.toCanonicalJson()), _sorted(_topLevelKeys(plan.request.toCanonicalJson())));
      expect(restored.toMarkdown(), plan.toMarkdown());
      expect(plan.toMarkdown().endsWith('\n'), isTrue);
      expect(planner.plan(plan.request).toMarkdown(), plan.toMarkdown());
    });

    test('negative zero insets fold to 0.0 in canonical JSON', () {
      final insets = DeliveryBumperSafeInsets(
        left: -0.0,
        right: 0.10,
        top: -0.0,
        bottom: 0.10,
      );
      expect(insets.left, 0.0);
      expect(insets.top, 0.0);
      expect(insets.toJson()['left'], 0.0);
      expect(insets.toCanonicalJson(), isNot(contains('-0')));
    });
  });

  group('guard rails', () {
    test('rejects an empty title, version or date', () {
      expect(
        () => request(title: '  '),
        throwsA(_invalidField()),
      );
      expect(
        () => request(version: ''),
        throwsA(_invalidField()),
      );
      expect(
        () => request(date: '\n'),
        throwsA(_invalidField()),
      );
    });

    test('rejects a negative or too-short program duration', () {
      expect(
        () => request(programDurationMs: -1),
        throwsA(_invalidField()),
      );
      expect(
        () => request(programDurationMs: 0),
        throwsA(_invalidField()),
      );
      // youtube_standard needs 3s + 4s = 7s minimum.
      expect(
        () => request(programDurationMs: 6999),
        throwsA(_invalidField()),
      );
    });

    test('rejects out-of-range or non-finite safe insets', () {
      expect(
        () => DeliveryBumperSafeInsets(
          left: 0.6,
          right: 0.6,
          top: 0.1,
          bottom: 0.1,
        ),
        throwsA(_invalidField()),
      );
      expect(
        () => DeliveryBumperSafeInsets(
          left: double.nan,
          right: 0.1,
          top: 0.1,
          bottom: 0.1,
        ),
        throwsA(_invalidField()),
      );
      expect(
        () => DeliveryBumperSafeInsets(
          left: 0.1,
          right: 0.1,
          top: double.infinity,
          bottom: 0.1,
        ),
        throwsA(_invalidField()),
      );
      expect(
        () => DeliveryBumperSafeInsets(
          left: -0.01,
          right: 0.1,
          top: 0.1,
          bottom: 0.1,
        ),
        throwsA(_invalidField()),
      );
    });

    test('rejects an appearance window that overflows the program', () {
      expect(
        () => request(
          speakers: [
            DeliveryBumperSpeaker(
              speakerId: 'ada',
              speakerName: 'Ada',
              appearanceStartMs: 4000,
              appearanceEndMs: 13000,
            ),
          ],
        ),
        throwsA(_invalidField()),
      );
      expect(
        () => DeliveryBumperSpeaker(
          speakerId: 'ada',
          speakerName: 'Ada',
          appearanceStartMs: 5000,
          appearanceEndMs: 4000,
        ),
        throwsA(_invalidField()),
      );
    });

    test('rejects NaN frame rate, odd dimensions and empty font family', () {
      expect(
        () => request(frameRate: double.nan),
        throwsA(_invalidField()),
      );
      expect(
        () => request(width: 321),
        throwsA(_invalidField()),
      );
      expect(
        () => DeliveryBumperBrandKit(
          primary: DeliveryBumperRgb.defaultPrimary,
          accent: DeliveryBumperRgb.defaultAccent,
          background: DeliveryBumperRgb.defaultBackground,
          text: DeliveryBumperRgb.defaultText,
          fontFamily: '  ',
        ),
        throwsA(_invalidField()),
      );
    });

    test('rejects a duplicate speaker id', () {
      expect(
        () => request(
          speakers: [
            DeliveryBumperSpeaker(
              speakerId: 'ada',
              speakerName: 'Ada',
              appearanceStartMs: 4000,
              appearanceEndMs: 6000,
            ),
            DeliveryBumperSpeaker(
              speakerId: 'ada',
              speakerName: 'Other Ada',
              appearanceStartMs: 6000,
              appearanceEndMs: 8000,
            ),
          ],
        ),
        throwsA(_invalidField()),
      );
    });
  });
}

Matcher _invalidField() => isA<DeliveryBumperException>().having(
  (error) => error.code,
  'code',
  DeliveryBumperErrorCode.invalidField,
);

Map<String, dynamic> _decodeObject(String encoded) {
  return jsonDecode(encoded) as Map<String, dynamic>;
}

List<String> _topLevelKeys(String encoded) {
  return _decodeObject(encoded).keys.toList();
}

List<String> _sorted(List<String> keys) {
  return List<String>.from(keys)..sort();
}
