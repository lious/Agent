import 'dart:convert';

import 'package:studio_nle_ops/studio_nle_ops.dart';
import 'package:test/test.dart';

void expectKeyOrder(String encoded, List<String> keys) {
  final map = jsonDecode(encoded) as Map;
  expect(map.keys.toList(), keys, reason: 'top-level key order of $encoded');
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

DialogueCue cue({
  required String id,
  required int startMs,
  required int endMs,
  List<String> keywords = const [],
  List<String> topicTags = const [],
  int priority = 0,
}) {
  return DialogueCue(
    cueId: id,
    startMs: startMs,
    endMs: endMs,
    keywords: keywords,
    topicTags: topicTags,
    priority: priority,
  );
}

BrollCandidate clip({
  required String id,
  required int durationMs,
  required List<String> tags,
  int priority = 0,
  String? sourceLabel,
}) {
  return BrollCandidate(
    clipId: id,
    durationMs: durationMs,
    tags: tags,
    priority: priority,
    sourceLabel: sourceLabel,
  );
}

void main() {
  group('BrollInsertConfig presets', () {
    test('exposes three bilingual density grades in coverage/gap order', () {
      expect(BrollInsertPreset.catalog, hasLength(3));
      expect(BrollInsertPreset.talkingHeadSparse.id, 'talking_head_sparse');
      expect(BrollInsertPreset.talkingHeadSparse.nameEn, 'Talking Head Sparse');
      expect(BrollInsertPreset.talkingHeadSparse.nameZh, '讲头稀疏插镜');
      expect(BrollInsertPreset.explainerDense.id, 'explainer_dense');
      expect(BrollInsertPreset.explainerDense.nameEn, 'Explainer Dense');
      expect(BrollInsertPreset.explainerDense.nameZh, '解说密集插镜');
      expect(BrollInsertPreset.documentaryNatural.id, 'documentary_natural');
      expect(
        BrollInsertPreset.documentaryNatural.nameEn,
        'Documentary Natural',
      );
      expect(BrollInsertPreset.documentaryNatural.nameZh, '纪录自然插镜');
    });

    test('built-in presets publish the required densities and names', () {
      final presets = BrollInsertConfig.builtInPresets;
      final sparse = BrollInsertConfig.talkingHeadSparse();
      final dense = BrollInsertConfig.explainerDense();
      final documentary = BrollInsertConfig.documentaryNatural();
      expect(presets, hasLength(3));
      expect(presets[0], sparse);
      expect(presets[1], dense);
      expect(presets[2], documentary);
      expect(BrollInsertConfig.byId('talking_head_sparse'), sparse);
      expect(
        BrollInsertConfig.forPreset(BrollInsertPreset.explainerDense),
        dense,
      );

      expect(sparse.maxCoverageRatio, 0.28);
      expect(sparse.minGapMs, 1800);
      expect(sparse.minClipDurationMs, 1200);
      expect(sparse.maxClipDurationMs, 3000);
      expect(sparse.hookProtectMs, 3000);
      expect(sparse.jCutLeadMs, 250);
      expect(sparse.lCutTrailMs, 250);
      expect(sparse.fps, 30);

      expect(dense.maxCoverageRatio, 0.55);
      expect(dense.minGapMs, 600);
      expect(dense.minClipDurationMs, 800);
      expect(dense.maxClipDurationMs, 2500);
      expect(dense.hookProtectMs, 1500);
      expect(dense.jCutLeadMs, 200);
      expect(dense.lCutTrailMs, 200);

      expect(documentary.maxCoverageRatio, 0.40);
      expect(documentary.minGapMs, 1200);
      expect(documentary.minClipDurationMs, 1500);
      expect(documentary.maxClipDurationMs, 4000);
      expect(documentary.hookProtectMs, 2500);
      expect(documentary.jCutLeadMs, 400);
      expect(documentary.lCutTrailMs, 400);

      expect(sparse.maxCoverageRatio, lessThan(documentary.maxCoverageRatio));
      expect(documentary.maxCoverageRatio, lessThan(dense.maxCoverageRatio));
      expect(sparse.minGapMs, greaterThan(documentary.minGapMs));
      expect(documentary.minGapMs, greaterThan(dense.minGapMs));
      expect(sparse.hookProtectMs, greaterThan(documentary.hookProtectMs));
      expect(documentary.hookProtectMs, greaterThan(dense.hookProtectMs));
    });

    test('rejects illegal parameters', () {
      expect(
        () => BrollInsertConfig.talkingHeadSparse().copyWith(
          maxCoverageRatio: 0,
        ),
        throwsArgumentError,
      );
      expect(
        () => BrollInsertConfig.talkingHeadSparse().copyWith(
          maxCoverageRatio: 1.01,
        ),
        throwsArgumentError,
      );
      expect(
        () => BrollInsertConfig.talkingHeadSparse().copyWith(
          maxCoverageRatio: double.nan,
        ),
        throwsArgumentError,
      );
      expect(
        () => BrollInsertConfig.talkingHeadSparse().copyWith(
          maxCoverageRatio: double.infinity,
        ),
        throwsArgumentError,
      );
      expect(
        () => BrollInsertConfig.talkingHeadSparse().copyWith(minGapMs: -1),
        throwsArgumentError,
      );
      expect(
        () => BrollInsertConfig.talkingHeadSparse().copyWith(
          minClipDurationMs: 4000,
        ),
        throwsArgumentError,
      );
      expect(
        () => BrollInsertConfig.talkingHeadSparse().copyWith(hookProtectMs: -1),
        throwsArgumentError,
      );
      expect(
        () => BrollInsertConfig.talkingHeadSparse().copyWith(jCutLeadMs: -1),
        throwsArgumentError,
      );
      expect(
        () => BrollInsertConfig.talkingHeadSparse().copyWith(lCutTrailMs: -1),
        throwsArgumentError,
      );
      expect(
        () => BrollInsertConfig.talkingHeadSparse().copyWith(fps: 12),
        throwsArgumentError,
      );
      expect(
        () => BrollInsertConfig.talkingHeadSparse().copyWith(id: ''),
        throwsArgumentError,
      );
      expect(() => BrollInsertConfig.byId('not_a_preset'), throwsArgumentError);
    });

    test('canonical JSON round-trips byte-for-byte and accepts NTSC fps', () {
      final config = BrollInsertConfig.documentaryNatural().copyWith(
        fps: 24000 / 1001,
      );
      expect(config.fps, 23.976);
      final encoded = config.toCanonicalJson();
      expectCanonicalRoundTrip(
        config,
        encoded,
        BrollInsertConfig.jsonKeys,
        BrollInsertConfig.fromJson,
        (value) => value.toCanonicalJson(),
      );
      expect(encoded, config.copyWith().toCanonicalJson());
    });
  });

  group('BrollInsertPlanner matching and placement', () {
    const planner = BrollInsertPlanner();

    test('matches cues to tagged clips and places non-overlapping windows', () {
      final config = BrollInsertConfig.explainerDense();
      final plan = planner.plan(
        config: config,
        sourceDurationMs: 8000,
        cues: [
          cue(
            id: 'cue_city',
            startMs: 3000,
            endMs: 5000,
            keywords: ['City', ' skyline '],
            topicTags: ['urban'],
          ),
          cue(
            id: 'cue_ocean',
            startMs: 5600,
            endMs: 7500,
            keywords: ['ocean'],
            topicTags: ['water'],
          ),
        ],
        candidates: [
          clip(
            id: 'broll_red',
            durationMs: 4000,
            tags: ['city', 'skyline'],
            priority: 8,
            sourceLabel: 'red plate',
          ),
          clip(
            id: 'broll_blue',
            durationMs: 4000,
            tags: ['ocean', 'water'],
            priority: 7,
          ),
          clip(
            id: 'broll_yellow',
            durationMs: 3000,
            tags: ['forest'],
            priority: 1,
          ),
        ],
      );

      expect(plan.inserts, hasLength(2));
      expect(plan.inserts[0].clipId, 'broll_red');
      expect(plan.inserts[0].cueId, 'cue_city');
      expect(plan.inserts[0].insertId, 'insert_001');
      expect(plan.inserts[0].insertIndex, 0);
      expect(plan.inserts[0].videoStartMs, 3000);
      expect(plan.inserts[0].videoEndMs, 5000);
      expect(plan.inserts[0].durationMs, 2000);
      expect(plan.inserts[0].sourceInMs, 0);
      expect(plan.inserts[0].sourceOutMs, 2000);
      expect(plan.inserts[0].matchedTags, ['city', 'skyline']);
      expect(plan.inserts[0].videoStartMs, greaterThanOrEqualTo(1500));

      expect(plan.inserts[1].clipId, 'broll_blue');
      expect(plan.inserts[1].cueId, 'cue_ocean');
      expect(plan.inserts[1].insertId, 'insert_002');
      expect(plan.inserts[1].videoStartMs, 5600);
      expect(plan.inserts[1].videoEndMs, 7500);
      expect(
        plan.inserts[1].videoStartMs - plan.inserts[0].videoEndMs,
        greaterThanOrEqualTo(config.minGapMs),
      );
      expect(plan.inserts[0].videoEndMs, lessThan(plan.inserts[1].videoStartMs));

      expect(plan.coverage.insertCount, 2);
      expect(plan.coverage.insertedDurationMs, 3900);
      expect(plan.coverage.cuesCovered, 2);
      expect(plan.coverage.cuesTotal, 2);
      expect(plan.coverage.uniqueClipsUsed, 2);
      expect(plan.coverage.hookProtectedMs, 1500);
      expect(
        plan.suppressed.any(
          (item) =>
              item.clipId == 'broll_yellow' &&
              item.reason == BrollSuppressedReason.noTagOverlap,
        ),
        isTrue,
      );
    });

    test('shifts a cue that starts in the hook window instead of starting early', () {
      final config = BrollInsertConfig.talkingHeadSparse();
      final plan = planner.plan(
        config: config,
        sourceDurationMs: 12000,
        cues: [
          cue(
            id: 'cue_hook_overlap',
            startMs: 2000,
            endMs: 5000,
            keywords: ['city'],
          ),
        ],
        candidates: [
          clip(id: 'broll_red', durationMs: 4000, tags: ['city'], priority: 5),
        ],
      );

      expect(plan.inserts, hasLength(1));
      expect(plan.inserts.single.videoStartMs, 3000);
      expect(plan.inserts.single.videoStartMs, greaterThanOrEqualTo(3000));
      expect(plan.inserts.single.videoEndMs, greaterThan(3000));
      expect(plan.inserts.single.videoEndMs, lessThanOrEqualTo(6000));
      expect(plan.inserts.single.videoStartMs, lessThan(5000));
    });
  });

  group('hook protection', () {
    const planner = BrollInsertPlanner();

    test('suppresses cues that cannot start after the hook window', () {
      final config = BrollInsertConfig.talkingHeadSparse();
      final plan = planner.plan(
        config: config,
        sourceDurationMs: 12000,
        cues: [
          cue(
            id: 'cue_early',
            startMs: 200,
            endMs: 2500,
            keywords: ['city'],
          ),
          cue(
            id: 'cue_late',
            startMs: 4000,
            endMs: 6000,
            keywords: ['ocean'],
          ),
        ],
        candidates: [
          clip(id: 'broll_red', durationMs: 4000, tags: ['city'], priority: 5),
          clip(id: 'broll_blue', durationMs: 4000, tags: ['ocean'], priority: 5),
        ],
      );

      expect(plan.inserts, hasLength(1));
      expect(plan.inserts.single.cueId, 'cue_late');
      expect(plan.inserts.single.videoStartMs, greaterThanOrEqualTo(3000));
      expect(
        plan.suppressed.where(
          (item) =>
              item.cueId == 'cue_early' &&
              item.reason == BrollSuppressedReason.hookProtect,
        ),
        isNotEmpty,
      );
    });
  });

  group('dedup, gaps, coverage and density', () {
    const planner = BrollInsertPlanner();

    test('uses each clipId only once and records duplicate_clip', () {
      final plan = planner.plan(
        config: BrollInsertConfig.explainerDense(),
        sourceDurationMs: 8000,
        cues: [
          cue(id: 'cue_a', startMs: 2000, endMs: 3500, keywords: ['city']),
          cue(id: 'cue_b', startMs: 4500, endMs: 6500, keywords: ['city']),
        ],
        candidates: [
          clip(id: 'broll_red', durationMs: 4000, tags: ['city'], priority: 9),
        ],
      );

      expect(plan.inserts, hasLength(1));
      expect(plan.coverage.uniqueClipsUsed, 1);
      expect(
        plan.suppressed.where(
          (item) => item.reason == BrollSuppressedReason.duplicateClip,
        ),
        isNotEmpty,
      );
    });

    test('suppresses placements that violate minGapMs', () {
      final plan = planner.plan(
        config: BrollInsertConfig.talkingHeadSparse(),
        sourceDurationMs: 8000,
        cues: [
          cue(id: 'cue_a', startMs: 3000, endMs: 4500, keywords: ['city']),
          cue(id: 'cue_b', startMs: 5000, endMs: 7000, keywords: ['ocean']),
        ],
        candidates: [
          clip(id: 'broll_red', durationMs: 4000, tags: ['city'], priority: 5),
          clip(id: 'broll_blue', durationMs: 4000, tags: ['ocean'], priority: 5),
        ],
      );

      expect(plan.inserts, hasLength(1));
      expect(
        plan.suppressed.where(
          (item) => item.reason == BrollSuppressedReason.minGap,
        ),
        isNotEmpty,
      );
    });

    test('suppresses placements that would exceed maxCoverageRatio', () {
      final config = BrollInsertConfig.talkingHeadSparse().copyWith(
        maxCoverageRatio: 0.20,
        minGapMs: 400,
      );
      final plan = planner.plan(
        config: config,
        sourceDurationMs: 8000,
        cues: [
          cue(id: 'cue_a', startMs: 3000, endMs: 4500, keywords: ['city']),
          cue(id: 'cue_b', startMs: 5200, endMs: 6700, keywords: ['ocean']),
        ],
        candidates: [
          clip(id: 'broll_red', durationMs: 4000, tags: ['city'], priority: 9),
          clip(id: 'broll_blue', durationMs: 4000, tags: ['ocean'], priority: 8),
        ],
      );

      // 1500 / 8000 = 0.1875 fits; a second 1500 ms insert would reach 0.375.
      expect(plan.inserts, hasLength(1));
      expect(plan.coverage.coverageRatio, lessThanOrEqualTo(0.20));
      expect(
        plan.suppressed.where(
          (item) => item.reason == BrollSuppressedReason.maxCoverage,
        ),
        isNotEmpty,
      );
    });

    test('explainer_dense places more inserts than talking_head_sparse', () {
      final cues = [
        for (var i = 0; i < 8; i++)
          cue(
            id: 'cue_$i',
            startMs: 2000 + i * 2000,
            endMs: 2000 + i * 2000 + 1500,
            keywords: ['tag$i'],
          ),
      ];
      final candidates = [
        for (var i = 0; i < 8; i++)
          clip(
            id: 'clip_$i',
            durationMs: 4000,
            tags: ['tag$i'],
            priority: 8 - i,
          ),
      ];

      final sparse = planner.plan(
        config: BrollInsertConfig.talkingHeadSparse(),
        sourceDurationMs: 20000,
        cues: cues,
        candidates: candidates,
      );
      final dense = planner.plan(
        config: BrollInsertConfig.explainerDense(),
        sourceDurationMs: 20000,
        cues: cues,
        candidates: candidates,
      );

      expect(dense.inserts.length, greaterThan(sparse.inserts.length));
      expect(
        dense.coverage.coverageRatio,
        greaterThan(sparse.coverage.coverageRatio),
      );
      if (dense.inserts.length >= 2) {
        final denseGap =
            dense.inserts[1].videoStartMs - dense.inserts[0].videoEndMs;
        expect(denseGap, greaterThanOrEqualTo(600));
      }
    });
  });

  group('J/L cut offsets', () {
    const planner = BrollInsertPlanner();

    test('audio window reflects jCut lead and lCut trail inside the timeline', () {
      final config = BrollInsertConfig.explainerDense();
      final plan = planner.plan(
        config: config,
        sourceDurationMs: 8000,
        cues: [
          cue(id: 'cue_mid', startMs: 3000, endMs: 5000, keywords: ['city']),
        ],
        candidates: [
          clip(id: 'broll_red', durationMs: 4000, tags: ['city'], priority: 5),
        ],
      );

      final insert = plan.inserts.single;
      expect(insert.videoStartMs, 3000);
      expect(insert.videoEndMs, 5000);
      expect(insert.audioStartMs, 2800);
      expect(insert.audioEndMs, 5200);
      expect(insert.jCutLeadMs, 200);
      expect(insert.lCutTrailMs, 200);
      expect(insert.audioLeadKind, AudioLeadKind.jCut);
      expect(insert.audioStartMs, greaterThanOrEqualTo(0));
      expect(insert.audioEndMs, lessThanOrEqualTo(8000));
    });

    test('clamps J/L cuts at the timeline edges and can become lCut only', () {
      final config = BrollInsertConfig.explainerDense().copyWith(
        hookProtectMs: 0,
        jCutLeadMs: 200,
        lCutTrailMs: 200,
        minClipDurationMs: 800,
      );
      final plan = planner.plan(
        config: config,
        sourceDurationMs: 4000,
        cues: [
          cue(id: 'cue_start', startMs: 0, endMs: 1000, keywords: ['city']),
        ],
        candidates: [
          clip(id: 'broll_red', durationMs: 4000, tags: ['city'], priority: 5),
        ],
      );

      final insert = plan.inserts.single;
      expect(insert.videoStartMs, 0);
      expect(insert.audioStartMs, 0);
      expect(insert.jCutLeadMs, 0);
      expect(insert.lCutTrailMs, 200);
      expect(insert.audioEndMs, insert.videoEndMs + 200);
      expect(insert.audioLeadKind, AudioLeadKind.lCut);
    });

    test('straightCut when both leads are zero', () {
      final config = BrollInsertConfig.explainerDense().copyWith(
        jCutLeadMs: 0,
        lCutTrailMs: 0,
      );
      final plan = planner.plan(
        config: config,
        sourceDurationMs: 8000,
        cues: [
          cue(id: 'cue_mid', startMs: 3000, endMs: 5000, keywords: ['city']),
        ],
        candidates: [
          clip(id: 'broll_red', durationMs: 4000, tags: ['city'], priority: 5),
        ],
      );

      final insert = plan.inserts.single;
      expect(insert.audioStartMs, insert.videoStartMs);
      expect(insert.audioEndMs, insert.videoEndMs);
      expect(insert.audioLeadKind, AudioLeadKind.straightCut);
      expect(plan.ffmpegOverlay.filterComplex, contains('[0:a]anull[aout]'));
      expect(plan.ffmpegOverlay.filterComplex, isNot(contains('amix')));
    });
  });

  group('FFmpeg overlay graph and JSON round-trips', () {
    const planner = BrollInsertPlanner();

    test('filter graph contains overlay, trim, and the planned windows', () {
      final plan = planner.plan(
        config: BrollInsertConfig.explainerDense(),
        sourceDurationMs: 8000,
        cues: [
          cue(id: 'cue_city', startMs: 3000, endMs: 5000, keywords: ['city']),
          cue(id: 'cue_ocean', startMs: 5600, endMs: 7500, keywords: ['ocean']),
        ],
        candidates: [
          clip(id: 'broll_red', durationMs: 4000, tags: ['city'], priority: 8),
          clip(id: 'broll_blue', durationMs: 4000, tags: ['ocean'], priority: 7),
        ],
      );

      final graph = plan.ffmpegOverlay.filterComplex;
      expect(graph, contains('overlay=enable=\'between(t,3.000,5.000)\''));
      expect(graph, contains('overlay=enable=\'between(t,5.600,7.500)\''));
      expect(graph, contains('trim=start=0.000:end=2.000'));
      expect(graph, contains('setpts=PTS-STARTPTS+3.000/TB'));
      expect(graph, contains('setpts=PTS-STARTPTS+5.600/TB'));
      expect(graph, contains('adelay=2800|2800'));
      expect(graph, contains('amix=inputs=3:duration=first'));
      expect(plan.ffmpegOverlay.outputFilename, 'broll_composed.mp4');
      expect(plan.ffmpegOverlay.args, contains('-filter_complex'));
      expect(plan.ffmpegOverlay.args, contains(graph));
      expect(plan.ffmpegOverlay.args.first, '-hide_banner');
      expect(plan.ffmpegOverlay.args.last, 'broll_composed.mp4');
      expect(plan.ffmpegOverlay.inputs, hasLength(3));
      expect(plan.ffmpegOverlay.inputs[0].pathPlaceholder, 'BASE');
      expect(
        plan.ffmpegOverlay.inputs.map((input) => input.pathPlaceholder),
        ['BASE', 'CLIP_broll_blue', 'CLIP_broll_red'],
      );

      expectCanonicalRoundTrip(
        plan,
        plan.toCanonicalJson(),
        BrollInsertPlan.jsonKeys,
        BrollInsertPlan.fromJson,
        (value) => value.toCanonicalJson(),
      );
      expectCanonicalRoundTrip(
        plan.inserts.first,
        plan.inserts.first.toCanonicalJson(),
        BrollInsertPlacement.jsonKeys,
        BrollInsertPlacement.fromJson,
        (value) => value.toCanonicalJson(),
      );
      expectCanonicalRoundTrip(
        plan.coverage,
        plan.coverage.toCanonicalJson(),
        BrollCoverageStats.jsonKeys,
        BrollCoverageStats.fromJson,
        (value) => value.toCanonicalJson(),
      );
      expectCanonicalRoundTrip(
        plan.ffmpegOverlay,
        plan.ffmpegOverlay.toCanonicalJson(),
        FfmpegOverlayFilterGraph.jsonKeys,
        FfmpegOverlayFilterGraph.fromJson,
        (value) => value.toCanonicalJson(),
      );
      expectCanonicalRoundTrip(
        plan.ffmpegOverlay.inputs.first,
        plan.ffmpegOverlay.inputs.first.toCanonicalJson(),
        FfmpegOverlayInput.jsonKeys,
        FfmpegOverlayInput.fromJson,
        (value) => value.toCanonicalJson(),
      );
    });

    test('empty insert list compiles a deterministic base passthrough', () {
      final plan = planner.plan(
        config: BrollInsertConfig.explainerDense(),
        sourceDurationMs: 8000,
        cues: [
          cue(id: 'cue_none', startMs: 3000, endMs: 5000, keywords: ['city']),
        ],
        candidates: [
          clip(id: 'broll_red', durationMs: 4000, tags: ['ocean'], priority: 1),
        ],
      );

      expect(plan.inserts, isEmpty);
      expect(plan.ffmpegOverlay.filterComplex, '[0:v]copy[vout];[0:a]anull[aout]');
      expect(plan.ffmpegOverlay.inputs, hasLength(1));
      expect(plan.ffmpegOverlay.args, contains('-t'));
      expect(plan.ffmpegOverlay.args, contains('8.000'));
    });

    test('cue and candidate JSON normalize tags and reject illegal windows', () {
      final dialogue = cue(
        id: 'cue_city',
        startMs: 3000,
        endMs: 5000,
        keywords: [' City ', 'CITY', ' skyline '],
        topicTags: ['Urban', 'urban'],
      );
      expect(dialogue.keywords, ['city', 'skyline']);
      expect(dialogue.topicTags, ['urban']);
      expectCanonicalRoundTrip(
        dialogue,
        dialogue.toCanonicalJson(),
        DialogueCue.jsonKeys,
        DialogueCue.fromJson,
        (value) => value.toCanonicalJson(),
      );

      expect(
        () => cue(id: 'bad', startMs: 5, endMs: 5, keywords: ['x']),
        throwsArgumentError,
      );
      expect(
        () => cue(id: '', startMs: 0, endMs: 10, keywords: ['x']),
        throwsArgumentError,
      );
      expect(
        () => clip(id: 'c', durationMs: 0, tags: ['x']),
        throwsArgumentError,
      );
      expect(
        () => planner.plan(
          config: BrollInsertConfig.explainerDense(),
          sourceDurationMs: 0,
          cues: const [],
          candidates: const [],
        ),
        throwsArgumentError,
      );
      expect(
        () => planner.plan(
          config: BrollInsertConfig.explainerDense(),
          sourceDurationMs: 8000,
          cues: [
            cue(id: 'dup', startMs: 1000, endMs: 2000, keywords: ['a']),
            cue(id: 'dup', startMs: 3000, endMs: 4000, keywords: ['b']),
          ],
          candidates: [
            clip(id: 'c', durationMs: 2000, tags: ['a']),
          ],
        ),
        throwsArgumentError,
      );
    });
  });
}
