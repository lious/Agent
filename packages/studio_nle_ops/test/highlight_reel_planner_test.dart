import 'dart:convert';

import 'package:studio_nle_ops/studio_nle_ops.dart';
import 'package:test/test.dart';

void expectKeyOrder(String encoded, List<String> keys) {
  var previous = -1;
  for (final key in keys) {
    final token = '"$key"';
    final index = encoded.indexOf(token);
    expect(index, greaterThan(-1), reason: 'missing key $key in $encoded');
    expect(index, greaterThan(previous), reason: 'key order broke at $key');
    previous = index;
  }
}

Map<String, Object?> decodeMap(String encoded) {
  return jsonDecode(encoded) as Map<String, Object?>;
}

void expectCanonicalRoundTrip<T>(
  T value,
  String encoded,
  List<String> keys,
  T Function(Map<String, Object?> json) fromJson,
  String Function(T value) toCanonical,
) {
  expectKeyOrder(encoded, keys);
  final restored = fromJson(decodeMap(encoded));
  expect(restored, value);
  expect(toCanonical(restored), encoded);
  expect(toCanonical(value), encoded);
}

HighlightCandidateSegment candidate({
  required String id,
  required int start,
  required int end,
  double audio = 0.5,
  double visual = 0.5,
  double keyword = 0.0,
  double? star,
  bool? isStarred,
  HighlightNarrativeRole? role,
  String? label,
  List<String>? keywords,
}) {
  return HighlightCandidateSegment(
    id: id,
    sourceStartMs: start,
    sourceEndMs: end,
    audioEnergy: audio,
    visualMotion: visual,
    subtitleKeywordScore: keyword,
    manualStarScore: star,
    isStarred: isStarred,
    preferredRole: role,
    label: label,
    keywords: keywords,
  );
}

HighlightReelConfig compactConfig({
  int targetDurationMs = 8000,
  bool pinGoldenHookFirst = true,
  int goldenHookMaxDurationMs = 3000,
  int minSegmentDurationMs = 1500,
  int maxSegmentDurationMs = 5000,
  int transitionOverlapMs = 200,
  int mergeGapMs = 300,
  HighlightSignalWeights? weights,
}) {
  return HighlightReelConfig(
    id: 'test_compact',
    kind: HighlightReelPresetKind.tiktok30sHook,
    nameEn: 'Test Compact Reel',
    nameZh: '测试紧凑高光',
    targetDurationMs: targetDurationMs,
    pinGoldenHookFirst: pinGoldenHookFirst,
    goldenHookMaxDurationMs: goldenHookMaxDurationMs,
    minSegmentDurationMs: minSegmentDurationMs,
    maxSegmentDurationMs: maxSegmentDurationMs,
    weights: weights,
    transitionOverlapMs: transitionOverlapMs,
    mergeGapMs: mergeGapMs,
  );
}

void main() {
  const planner = HighlightReelPlanner();

  group('HighlightReelPresetKind', () {
    test('exposes three snake_case catalog entries with bilingual names', () {
      expect(HighlightReelPresetKind.catalog, hasLength(3));
      expect(HighlightReelPresetKind.tiktok30sHook.id, 'tiktok_30s_hook');
      expect(HighlightReelPresetKind.tiktok30sHook.nameEn, 'TikTok 30s Hook');
      expect(HighlightReelPresetKind.tiktok30sHook.nameZh, '抖音快节奏 30 秒高光');
      expect(HighlightReelPresetKind.youtubeShorts60s.id, 'youtube_shorts_60s');
      expect(
        HighlightReelPresetKind.youtubeShorts60s.nameEn,
        'YouTube Shorts 60s',
      );
      expect(HighlightReelPresetKind.youtubeShorts60s.nameZh, '60 秒竖屏高光');
      expect(HighlightReelPresetKind.trailer90sArc.id, 'trailer_90s_arc');
      expect(HighlightReelPresetKind.trailer90sArc.nameEn, 'Trailer 90s Arc');
      expect(HighlightReelPresetKind.trailer90sArc.nameZh, '90 秒完整叙事预告片');
      expect(
        HighlightReelPresetKind.fromId('youtube_shorts_60s'),
        HighlightReelPresetKind.youtubeShorts60s,
      );
      expect(
        () => HighlightReelPresetKind.fromId('unknown_preset'),
        throwsArgumentError,
      );
    });
  });

  group('HighlightReelConfig', () {
    test('three built-in presets publish the required duration budgets', () {
      final presets = HighlightReelConfig.builtInPresets;
      expect(presets, hasLength(3));

      final tiktok = HighlightReelConfig.tiktok30sHook();
      final shorts = HighlightReelConfig.youtubeShorts60s();
      final trailer = HighlightReelConfig.trailer90sArc();

      expect(
        tiktok,
        HighlightReelConfig.forKind(HighlightReelPresetKind.tiktok30sHook),
      );
      expect(tiktok, HighlightReelConfig.byId('tiktok_30s_hook'));
      expect(tiktok.id, 'tiktok_30s_hook');
      expect(tiktok.kind, HighlightReelPresetKind.tiktok30sHook);
      expect(tiktok.nameEn, 'TikTok 30s Hook');
      expect(tiktok.nameZh, '抖音快节奏 30 秒高光');
      expect(tiktok.targetDurationMs, 30000);
      expect(tiktok.pinGoldenHookFirst, isTrue);
      expect(tiktok.goldenHookMaxDurationMs, 3000);
      expect(tiktok.minSegmentDurationMs, 1500);
      expect(tiktok.maxSegmentDurationMs, 5000);
      expect(tiktok.transitionOverlapMs, 200);
      expect(tiktok.mergeGapMs, 300);

      expect(shorts.id, 'youtube_shorts_60s');
      expect(shorts.targetDurationMs, 60000);
      expect(shorts.pinGoldenHookFirst, isTrue);
      expect(shorts.goldenHookMaxDurationMs, 3000);
      expect(shorts.minSegmentDurationMs, 2000);
      expect(shorts.maxSegmentDurationMs, 8000);
      expect(shorts.transitionOverlapMs, 250);

      expect(trailer.id, 'trailer_90s_arc');
      expect(trailer.targetDurationMs, 90000);
      expect(trailer.pinGoldenHookFirst, isTrue);
      expect(trailer.goldenHookMaxDurationMs, 3000);
      expect(trailer.minSegmentDurationMs, 2500);
      expect(trailer.maxSegmentDurationMs, 12000);
      expect(trailer.transitionOverlapMs, 300);

      expect(tiktok.targetDurationMs, lessThan(shorts.targetDurationMs));
      expect(shorts.targetDurationMs, lessThan(trailer.targetDurationMs));
      expect(
        tiktok.minSegmentDurationMs,
        lessThan(shorts.minSegmentDurationMs),
      );
      expect(
        shorts.minSegmentDurationMs,
        lessThan(trailer.minSegmentDurationMs),
      );
    });

    test(
      'weights are finite, non-negative, and expose a unit normalization',
      () {
        final weights = HighlightSignalWeights();
        expect(weights.audioEnergyWeight, 0.35);
        expect(weights.visualMotionWeight, 0.30);
        expect(weights.subtitleKeywordWeight, 0.20);
        expect(weights.manualStarWeight, 0.15);
        expect(weights.totalWeight, 1);
        final normalized = weights.normalized;
        expect(
          normalized.audioEnergyWeight +
              normalized.visualMotionWeight +
              normalized.subtitleKeywordWeight +
              normalized.manualStarWeight,
          closeTo(1, 1e-12),
        );

        final custom = HighlightSignalWeights(
          audioEnergyWeight: 2,
          visualMotionWeight: 1,
          subtitleKeywordWeight: 1,
          manualStarWeight: 0,
        );
        expect(custom.normalizedAudioEnergyWeight, 0.5);
        expect(custom.normalizedVisualMotionWeight, 0.25);
        expect(custom.normalizedSubtitleKeywordWeight, 0.25);
        expect(custom.normalizedManualStarWeight, 0);
        expect(
          custom.compositeScore(
            audioEnergy: 1,
            visualMotion: 0,
            subtitleKeywordScore: 0,
            manualStarScore: 1,
          ),
          0.5,
        );
      },
    );

    test('rejects illegal parameters and non-finite weights', () {
      expect(
        () => HighlightReelConfig.tiktok30sHook().copyWith(targetDurationMs: 0),
        throwsArgumentError,
      );
      expect(
        () => compactConfig(
          minSegmentDurationMs: 5000,
          maxSegmentDurationMs: 1500,
        ),
        throwsArgumentError,
      );
      expect(
        () => compactConfig(transitionOverlapMs: 1500),
        throwsArgumentError,
      );
      expect(() => compactConfig(transitionOverlapMs: -1), throwsArgumentError);
      expect(
        () => compactConfig(
          goldenHookMaxDurationMs: 9000,
          targetDurationMs: 8000,
        ),
        throwsArgumentError,
      );
      expect(
        () => compactConfig(goldenHookMaxDurationMs: 1000),
        throwsArgumentError,
      );
      expect(() => compactConfig(mergeGapMs: -1), throwsArgumentError);
      expect(
        () => HighlightSignalWeights(audioEnergyWeight: double.nan),
        throwsArgumentError,
      );
      expect(
        () => HighlightSignalWeights(visualMotionWeight: double.infinity),
        throwsArgumentError,
      );
      expect(
        () => HighlightSignalWeights(subtitleKeywordWeight: -0.1),
        throwsArgumentError,
      );
      expect(
        () => HighlightSignalWeights(
          audioEnergyWeight: 0,
          visualMotionWeight: 0,
          subtitleKeywordWeight: 0,
          manualStarWeight: 0,
        ),
        throwsArgumentError,
      );
      expect(() => HighlightReelConfig.byId('nope'), throwsArgumentError);
      expect(
        () => HighlightReelConfig(
          id: '',
          kind: HighlightReelPresetKind.tiktok30sHook,
          nameEn: 'X',
          nameZh: 'Y',
          targetDurationMs: 30000,
          minSegmentDurationMs: 1500,
          maxSegmentDurationMs: 5000,
          transitionOverlapMs: 200,
        ),
        throwsArgumentError,
      );
    });

    test(
      'toJson / fromJson / toCanonicalJson are lexicographic and stable',
      () {
        for (final config in HighlightReelConfig.builtInPresets) {
          final encoded = config.toCanonicalJson();
          expectCanonicalRoundTrip(
            config,
            encoded,
            HighlightReelConfig.jsonKeys,
            HighlightReelConfig.fromJson,
            (value) => value.toCanonicalJson(),
          );
          expect(encoded, contains('"kind":"${config.kind.id}"'));
        }
        final custom = compactConfig(
          weights: HighlightSignalWeights(
            audioEnergyWeight: 0.4,
            visualMotionWeight: 0.3,
            subtitleKeywordWeight: 0.2,
            manualStarWeight: 0.1,
          ),
        ).copyWith(pinGoldenHookFirst: false);
        final encoded = custom.toCanonicalJson();
        expectCanonicalRoundTrip(
          custom,
          encoded,
          HighlightReelConfig.jsonKeys,
          HighlightReelConfig.fromJson,
          (value) => value.toCanonicalJson(),
        );
        expect(
          encoded.indexOf('"goldenHookMaxDurationMs"'),
          lessThan(encoded.indexOf('"id"')),
        );
        expect(
          custom.toCanonicalJson(),
          HighlightReelConfig.fromJson(decodeMap(encoded)).toCanonicalJson(),
        );
      },
    );
  });

  group('HighlightCandidateSegment', () {
    test('accepts isStarred convenience and rejects illegal ranges', () {
      final starred = candidate(
        id: 'starred',
        start: 0,
        end: 2000,
        isStarred: true,
      );
      expect(starred.manualStarScore, 1);
      expect(starred.isStarred, isTrue);
      expect(starred.sourceDurationMs, 2000);

      final explicit = candidate(
        id: 'explicit',
        start: 0,
        end: 2000,
        star: 0.6,
      );
      expect(explicit.isStarred, isTrue);

      expect(() => candidate(id: '', start: 0, end: 1000), throwsArgumentError);
      expect(
        () => candidate(id: 'bad', start: 1000, end: 1000),
        throwsArgumentError,
      );
      expect(
        () => candidate(id: 'neg', start: -1, end: 1000),
        throwsArgumentError,
      );
      expect(
        () => candidate(id: 'score', start: 0, end: 1000, audio: 1.1),
        throwsArgumentError,
      );
      expect(
        () => candidate(id: 'nan', start: 0, end: 1000, visual: double.nan),
        throwsArgumentError,
      );
      expect(
        () => HighlightCandidateSegment(
          id: 'conflict',
          sourceStartMs: 0,
          sourceEndMs: 1000,
          audioEnergy: 0,
          visualMotion: 0,
          subtitleKeywordScore: 0,
          manualStarScore: 0,
          isStarred: true,
        ),
        throwsArgumentError,
      );
    });
  });

  group('HighlightReelPlanner scoring and merge', () {
    test('ranks candidates with a deterministic four-dimensional score', () {
      final weights = HighlightSignalWeights(
        audioEnergyWeight: 0.5,
        visualMotionWeight: 0.5,
        subtitleKeywordWeight: 0,
        manualStarWeight: 0,
      );
      final config = compactConfig(
        targetDurationMs: 4000,
        pinGoldenHookFirst: false,
        weights: weights,
      );
      // Equal composite 0.5; star breaks the tie in favour of `b`, then
      // earlier start, then lexicographic id.
      final plan = planner.plan(
        config: config,
        sourceTotalDurationMs: 10000,
        candidates: [
          candidate(id: 'c', start: 6000, end: 8000, audio: 0.5, visual: 0.5),
          candidate(id: 'a', start: 0, end: 2000, audio: 0.5, visual: 0.5),
          candidate(
            id: 'b',
            start: 2500,
            end: 4500,
            audio: 0.5,
            visual: 0.5,
            star: 0.8,
          ),
        ],
      );
      expect(plan.segments, hasLength(2));
      // Star breaks the 0.5 composite tie, so `b` is climax; `a`
      // starts earlier and is placed as build before it. `c` is dropped.
      expect(
        [for (final segment in plan.segments) segment.segmentId],
        ['a', 'b'],
      );
      expect(plan.segments.first.role, HighlightNarrativeRole.build);
      expect(plan.segments.last.role, HighlightNarrativeRole.climax);
      expect(plan.segments.last.segmentId, 'b');
      expect(plan.segments.last.compositeScore, 0.5);
      expect(plan.segments.last.scores.manualStarScore, 0.8);
      expect(plan.droppedCandidateCount, 1);
    });

    test(
      'merges overlapping and near-neighbour candidates and clamps duration',
      () {
        final config = compactConfig(
          targetDurationMs: 8000,
          pinGoldenHookFirst: false,
          minSegmentDurationMs: 1500,
          maxSegmentDurationMs: 4000,
          mergeGapMs: 300,
        );
        final plan = planner.plan(
          config: config,
          sourceTotalDurationMs: 20000,
          candidates: [
            // Overlap 1000-2500 / 2000-3500 → union 1000-3500 (2500ms).
            candidate(
              id: 'left',
              start: 1000,
              end: 2500,
              audio: 0.9,
              visual: 0.8,
              label: 'left-core',
              keywords: const ['peak'],
            ),
            candidate(
              id: 'right',
              start: 2000,
              end: 3500,
              audio: 0.3,
              visual: 0.2,
              keywords: const ['peak', 'tag'],
            ),
            // Gap of exactly 300ms from a later neighbour, merged then
            // cropped to max 4000ms around the high-score nucleus.
            candidate(
              id: 'long-a',
              start: 8000,
              end: 11000,
              audio: 1,
              visual: 1,
            ),
            candidate(
              id: 'long-b',
              start: 11300,
              end: 14000,
              audio: 0.2,
              visual: 0.1,
            ),
          ],
        );

        final mergedEarly = plan.segments.singleWhere(
          (segment) => segment.mergedSourceIds.contains('left'),
        );
        expect(mergedEarly.segmentId, 'left');
        expect(mergedEarly.mergedSourceIds, ['left', 'right']);
        expect(mergedEarly.sourceStartMs, 1000);
        expect(mergedEarly.sourceEndMs, 3500);
        expect(mergedEarly.sourceDurationMs, 2500);
        expect(plan.mergedCandidateCount, greaterThanOrEqualTo(2));

        final cropped = plan.segments.singleWhere(
          (segment) => segment.mergedSourceIds.contains('long-a'),
        );
        expect(cropped.segmentId, 'long-a');
        expect(cropped.mergedSourceIds, ['long-a', 'long-b']);
        expect(cropped.sourceDurationMs, 4000);
        expect(cropped.sourceStartMs, greaterThanOrEqualTo(8000));
        expect(cropped.sourceEndMs, lessThanOrEqualTo(14000));
        // Nucleus mid-point of long-a (8000-11000) is 9500; a 4000ms
        // window around it is 7500-11500, clamped into the union
        // 8000-14000 → 8000-12000.
        expect(cropped.sourceStartMs, 8000);
        expect(cropped.sourceEndMs, 12000);
      },
    );

    test(
      'expands short candidates or drops them when the source is too tight',
      () {
        final config = compactConfig(
          targetDurationMs: 4000,
          pinGoldenHookFirst: false,
          minSegmentDurationMs: 1500,
          maxSegmentDurationMs: 4000,
        );
        final expanded = planner.plan(
          config: config,
          sourceTotalDurationMs: 10000,
          candidates: [
            candidate(id: 'short', start: 2000, end: 2800, audio: 1, visual: 1),
          ],
        );
        expect(expanded.segments, hasLength(1));
        expect(expanded.segments.single.sourceDurationMs, 1500);
        expect(expanded.segments.single.sourceStartMs, lessThanOrEqualTo(2000));
        expect(
          expanded.segments.single.sourceEndMs,
          greaterThanOrEqualTo(2800),
        );

        final dropped = planner.plan(
          config: config,
          sourceTotalDurationMs: 1200,
          candidates: [
            candidate(id: 'tiny', start: 0, end: 800, audio: 1, visual: 1),
          ],
        );
        expect(dropped.segments, isEmpty);
        expect(dropped.droppedCandidateCount, 1);
        expect(dropped.totalReelDurationMs, 0);
      },
    );
  });

  group('golden hook pinning', () {
    test('pins the highest hook and crops it to at most 3000ms', () {
      final plan = planner.plan(
        config: compactConfig(targetDurationMs: 8000, pinGoldenHookFirst: true),
        sourceTotalDurationMs: 20000,
        candidates: [
          candidate(
            id: 'late-peak',
            start: 15000,
            end: 19000,
            audio: 1,
            visual: 1,
          ),
          candidate(
            id: 'hook-long',
            start: 1000,
            end: 6000,
            audio: 0.7,
            visual: 0.7,
            role: HighlightNarrativeRole.hook,
          ),
          candidate(
            id: 'hook-weak',
            start: 7000,
            end: 9000,
            audio: 0.2,
            visual: 0.2,
            role: HighlightNarrativeRole.hook,
          ),
        ],
      );
      expect(plan.hasPinnedHook, isTrue);
      expect(plan.segments.first.role, HighlightNarrativeRole.hook);
      expect(plan.segments.first.segmentId, 'hook-long');
      expect(plan.segments.first.sourceDurationMs, 3000);
      expect(plan.segments.first.sourceDurationMs, lessThanOrEqualTo(3000));
      expect(plan.segments.first.reelStartMs, 0);
    });

    test('falls back to the global top score when no explicit hook exists', () {
      final plan = planner.plan(
        config: compactConfig(targetDurationMs: 6000),
        sourceTotalDurationMs: 20000,
        candidates: [
          candidate(
            id: 'mid',
            start: 8000,
            end: 10000,
            audio: 0.6,
            visual: 0.6,
          ),
          candidate(
            id: 'best',
            start: 4000,
            end: 7000,
            audio: 0.95,
            visual: 0.9,
          ),
        ],
      );
      expect(plan.hasPinnedHook, isTrue);
      expect(plan.segments.first.segmentId, 'best');
      expect(plan.segments.first.role, HighlightNarrativeRole.hook);
      expect(plan.segments.first.sourceDurationMs, 3000);
    });

    test('keeps regular narrative-arc order when pinning is disabled', () {
      final plan = planner.plan(
        config: compactConfig(
          targetDurationMs: 12000,
          pinGoldenHookFirst: false,
        ),
        sourceTotalDurationMs: 20000,
        candidates: [
          candidate(
            id: 'hook',
            start: 1000,
            end: 3000,
            audio: 0.4,
            visual: 0.4,
            role: HighlightNarrativeRole.hook,
          ),
          candidate(
            id: 'build',
            start: 4000,
            end: 6000,
            audio: 0.5,
            visual: 0.5,
            role: HighlightNarrativeRole.build,
          ),
          candidate(
            id: 'climax',
            start: 8000,
            end: 11000,
            audio: 1,
            visual: 1,
            role: HighlightNarrativeRole.climax,
          ),
          candidate(
            id: 'cta',
            start: 16000,
            end: 18500,
            audio: 0.7,
            visual: 0.7,
            role: HighlightNarrativeRole.cta,
          ),
        ],
      );
      expect(plan.hasPinnedHook, isFalse);
      expect(plan.segments.first.role, HighlightNarrativeRole.hook);
      expect(plan.segments.first.segmentId, 'hook');
      // The 3000ms hook cap applies only when pinning is on; the 2000ms
      // explicit hook is kept intact.
      expect(plan.segments.first.sourceDurationMs, 2000);
      expect(
        [for (final segment in plan.segments) segment.role],
        [
          HighlightNarrativeRole.hook,
          HighlightNarrativeRole.build,
          HighlightNarrativeRole.climax,
          HighlightNarrativeRole.cta,
        ],
      );
      expect(plan.segments.last.segmentId, 'cta');
    });
  });

  group('narrative arc and duration budget', () {
    test('orders Hook → Build → Climax → CTA and stays within budget', () {
      final plan = planner.plan(
        config: compactConfig(targetDurationMs: 8000),
        sourceTotalDurationMs: 20000,
        candidates: [
          candidate(
            id: 'hook',
            start: 500,
            end: 2000,
            audio: 0.8,
            visual: 0.7,
            role: HighlightNarrativeRole.hook,
          ),
          candidate(
            id: 'build-b',
            start: 6000,
            end: 7500,
            audio: 0.55,
            visual: 0.5,
          ),
          candidate(
            id: 'build-a',
            start: 4000,
            end: 5500,
            audio: 0.5,
            visual: 0.5,
          ),
          candidate(
            id: 'climax',
            start: 10000,
            end: 11500,
            audio: 0.98,
            visual: 0.95,
          ),
          candidate(
            id: 'cta',
            start: 17000,
            end: 18500,
            audio: 0.7,
            visual: 0.6,
            role: HighlightNarrativeRole.cta,
          ),
        ],
      );
      // Hook is pinned (1500ms). The remaining four 1500ms candidates
      // exactly fill the leftover 6500ms budget? Hook is 1500, leftover
      // 6500, four * 1500 = 6000, total 7500. Builds stay in source
      // order between hook and climax.
      expect(
        [for (final segment in plan.segments) segment.role],
        [
          HighlightNarrativeRole.hook,
          HighlightNarrativeRole.build,
          HighlightNarrativeRole.build,
          HighlightNarrativeRole.climax,
          HighlightNarrativeRole.cta,
        ],
      );
      expect(
        [for (final segment in plan.segments) segment.segmentId],
        ['hook', 'build-a', 'build-b', 'climax', 'cta'],
      );
      expect(plan.totalReelDurationMs, lessThanOrEqualTo(8000));
      expect(plan.totalReelDurationMs, 7500);
      expect(plan.budgetUtilizationRatio, 7500 / 8000);
      expect(plan.sourceCoverageRatio, 7500 / 20000);
    });

    test(
      'crops the last fitting segment so the reel hits the budget exactly',
      () {
        final plan = planner.plan(
          config: compactConfig(
            targetDurationMs: 5000,
            pinGoldenHookFirst: true,
          ),
          sourceTotalDurationMs: 20000,
          candidates: [
            candidate(
              id: 'hook',
              start: 0,
              end: 2000,
              audio: 0.9,
              visual: 0.9,
              role: HighlightNarrativeRole.hook,
            ),
            candidate(
              id: 'climax',
              start: 8000,
              end: 13000,
              audio: 1,
              visual: 1,
            ),
          ],
        );
        expect(plan.totalReelDurationMs, 5000);
        expect(plan.segments, hasLength(2));
        expect(plan.segments.first.segmentId, 'hook');
        expect(plan.segments.last.segmentId, 'climax');
        expect(plan.segments.last.sourceDurationMs, 3000);
        expect(plan.segments.last.role, HighlightNarrativeRole.climax);
      },
    );

    test('returns a safe empty plan for an empty candidate list', () {
      final plan = planner.plan(
        config: compactConfig(),
        sourceTotalDurationMs: 0,
        candidates: const [],
      );
      expect(plan.segments, isEmpty);
      expect(plan.timeMappings, isEmpty);
      expect(plan.ffmpegFilterGraph, isEmpty);
      expect(plan.totalReelDurationMs, 0);
      expect(plan.sourceCoverageRatio, 0);
      expect(plan.budgetUtilizationRatio, 0);
      expect(plan.hasPinnedHook, isFalse);
      expect(plan.droppedCandidateCount, 0);
      expect(plan.mergedCandidateCount, 0);
      expect(plan.mapSourceToReelMs(0), isNull);
      expect(plan.mapReelToSourceMs(0), isNull);
    });

    test('rejects duplicate candidate ids and out-of-range intervals', () {
      final config = compactConfig();
      expect(
        () => planner.plan(
          config: config,
          sourceTotalDurationMs: 5000,
          candidates: [
            candidate(id: 'dup', start: 0, end: 2000),
            candidate(id: 'dup', start: 2000, end: 4000),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => planner.plan(
          config: config,
          sourceTotalDurationMs: 3000,
          candidates: [candidate(id: 'overflow', start: 0, end: 4000)],
        ),
        throwsArgumentError,
      );
    });
  });

  group('source ↔ reel mapping and FFmpeg graph', () {
    test('maps source and reel timestamps bidirectionally', () {
      final plan = planner.plan(
        config: compactConfig(targetDurationMs: 6000, pinGoldenHookFirst: true),
        sourceTotalDurationMs: 12000,
        candidates: [
          candidate(
            id: 'hook',
            start: 2000,
            end: 3500,
            audio: 0.95,
            visual: 0.9,
            role: HighlightNarrativeRole.hook,
          ),
          candidate(
            id: 'build',
            start: 6000,
            end: 7500,
            audio: 0.6,
            visual: 0.5,
            role: HighlightNarrativeRole.build,
          ),
          candidate(
            id: 'climax',
            start: 8000,
            end: 9500,
            audio: 0.85,
            visual: 0.8,
          ),
          candidate(
            id: 'cta',
            start: 10500,
            end: 12000,
            audio: 0.7,
            visual: 0.7,
            role: HighlightNarrativeRole.cta,
          ),
        ],
      );
      // Hook 1500 + build 1500 + climax 1500 + cta 1500 = 6000.
      expect(plan.totalReelDurationMs, 6000);
      expect(plan.segments, hasLength(4));
      expect(
        [for (final segment in plan.segments) segment.segmentId],
        ['hook', 'build', 'climax', 'cta'],
      );
      expect(plan.mapSourceToReelMs(2000), 0);
      expect(plan.mapSourceToReelMs(3000), 1000);
      expect(plan.mapSourceToReelMs(3500), 1500);
      expect(plan.mapReelToSourceMs(0), 2000);
      expect(plan.mapReelToSourceMs(1000), 3000);
      // Reel 1500 is the start of the build segment (half-open ranges),
      // not the inclusive hook end.
      expect(plan.mapReelToSourceMs(1500), 6000);
      expect(plan.mapSourceToReelMs(6000), 1500);
      expect(plan.mapSourceToReelMs(6500), 2000);
      expect(plan.mapReelToSourceMs(2000), 6500);
      expect(plan.mapSourceToReelMs(12000), 6000);
      expect(plan.mapReelToSourceMs(6000), 12000);
      expect(plan.mapSourceToReelMs(5000), isNull);
      expect(plan.mapReelToSourceMs(6001), isNull);
    });

    test('compiles a deterministic trim/atrim/concat filter graph', () {
      final plan = planner.plan(
        config: compactConfig(targetDurationMs: 4000, pinGoldenHookFirst: true),
        sourceTotalDurationMs: 12000,
        candidates: [
          candidate(
            id: 'hook',
            start: 1000,
            end: 3500,
            audio: 1,
            visual: 0.9,
            role: HighlightNarrativeRole.hook,
          ),
          candidate(
            id: 'cta',
            start: 9000,
            end: 10500,
            audio: 0.8,
            visual: 0.7,
            role: HighlightNarrativeRole.cta,
          ),
        ],
      );
      expect(plan.segments, hasLength(2));
      expect(plan.segments.first.sourceStartMs, 1000);
      expect(plan.segments.first.sourceEndMs, 3500);
      expect(plan.segments.last.sourceStartMs, 9000);
      expect(plan.segments.last.sourceEndMs, 10500);
      const expected =
          '[0:v]trim=start=1.000:end=3.500,setpts=PTS-STARTPTS[v0];'
          '[0:a]atrim=start=1.000:end=3.500,asetpts=PTS-STARTPTS[a0];'
          '[0:v]trim=start=9.000:end=10.500,setpts=PTS-STARTPTS[v1];'
          '[0:a]atrim=start=9.000:end=10.500,asetpts=PTS-STARTPTS[a1];'
          '[v0][a0][v1][a1]concat=n=2:v=1:a=1[outv][outa]';
      expect(plan.ffmpegFilterGraph, expected);
      expect(plan.ffmpegFilterGraph, contains('trim=start=1.000:end=3.500'));
      expect(plan.ffmpegFilterGraph, contains('atrim=start=1.000:end=3.500'));
      expect(plan.ffmpegFilterGraph, contains('setpts=PTS-STARTPTS'));
      expect(plan.ffmpegFilterGraph, contains('asetpts=PTS-STARTPTS'));
      expect(
        plan.ffmpegFilterGraph,
        contains('concat=n=2:v=1:a=1[outv][outa]'),
      );
      expect(
        plan.ffmpegFilterGraph,
        HighlightReelPlan.compileFfmpegFilterGraph(plan.segments),
      );
    });
  });

  group('canonical JSON round-trip', () {
    test('HighlightReelPlan canonical JSON is byte-stable and key-sorted', () {
      final plan = planner.plan(
        config: HighlightReelConfig.tiktok30sHook(),
        sourceTotalDurationMs: 20000,
        candidates: [
          candidate(
            id: 'hook',
            start: 1000,
            end: 4000,
            audio: 0.9,
            visual: 0.85,
            keyword: 0.4,
            star: 0.2,
            role: HighlightNarrativeRole.hook,
            label: 'opener',
            keywords: const ['wow', 'intro'],
          ),
          candidate(
            id: 'build',
            start: 5000,
            end: 7000,
            audio: 0.6,
            visual: 0.55,
          ),
          candidate(
            id: 'climax',
            start: 9000,
            end: 13000,
            audio: 0.95,
            visual: 0.9,
          ),
          candidate(
            id: 'cta',
            start: 16000,
            end: 19000,
            audio: 0.7,
            visual: 0.65,
            role: HighlightNarrativeRole.cta,
          ),
        ],
      );
      final encoded = plan.toCanonicalJson();
      expectCanonicalRoundTrip(
        plan,
        encoded,
        HighlightReelPlan.jsonKeys,
        HighlightReelPlan.fromJson,
        (value) => value.toCanonicalJson(),
      );
      expect(
        encoded,
        HighlightReelPlan.fromJson(decodeMap(encoded)).toCanonicalJson(),
      );
      expect(
        encoded.indexOf('"budgetUtilizationRatio"'),
        lessThan(encoded.indexOf('"config"')),
      );
      expect(
        encoded.indexOf('"sourceCoverageRatio"'),
        lessThan(encoded.indexOf('"totalReelDurationMs"')),
      );
      for (final segment in plan.segments) {
        expectCanonicalRoundTrip(
          segment,
          segment.toCanonicalJson(),
          HighlightSelectedSegment.jsonKeys,
          HighlightSelectedSegment.fromJson,
          (value) => value.toCanonicalJson(),
        );
      }
      final configEncoded = plan.config.toCanonicalJson();
      expect(
        configEncoded,
        HighlightReelConfig.fromJson(decodeMap(configEncoded))
            .toCanonicalJson(),
      );
    });
  });
}
