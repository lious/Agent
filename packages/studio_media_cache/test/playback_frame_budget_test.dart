import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:test/test.dart';

void main() {
  group('AdaptivePreviewQuality', () {
    test('orders the four rungs, scale factors and wire keys', () {
      const ranks = [
        AdaptivePreviewQuality.full,
        AdaptivePreviewQuality.half,
        AdaptivePreviewQuality.quarter,
        AdaptivePreviewQuality.draft,
      ];
      const scales = [1.0, 0.5, 0.25, 0.125];
      const wires = ['full', 'half', 'quarter', 'draft'];
      for (var i = 0; i < ranks.length; i++) {
        expect(ranks[i].wireName, wires[i]);
        expect(ranks[i].scaleFactor, scales[i]);
        expect(ranks[i].pixelFactor, scales[i] * scales[i]);
        expect(ranks[i].memoryFactor, ranks[i].pixelFactor);
        expect(AdaptivePreviewQuality.fromWire(wires[i]), ranks[i]);
        for (var j = i + 1; j < ranks.length; j++) {
          expect(ranks[i].compareTo(ranks[j]), lessThan(0));
          expect(ranks[i].isHigherThan(ranks[j]), isTrue);
          expect(ranks[j].isLowerThan(ranks[i]), isTrue);
          expect(ranks[j].isHigherThan(ranks[i]), isFalse);
        }
      }
    });

    test('steps down and up, clamping at the floor and ceiling', () {
      expect(
        AdaptivePreviewQuality.full.stepDown(),
        AdaptivePreviewQuality.half,
      );
      expect(
        AdaptivePreviewQuality.half.stepDown(),
        AdaptivePreviewQuality.quarter,
      );
      expect(
        AdaptivePreviewQuality.quarter.stepDown(),
        AdaptivePreviewQuality.draft,
      );
      expect(
        AdaptivePreviewQuality.draft.stepDown(),
        AdaptivePreviewQuality.draft,
      );
      expect(
        AdaptivePreviewQuality.draft.stepUp(),
        AdaptivePreviewQuality.quarter,
      );
      expect(
        AdaptivePreviewQuality.quarter.stepUp(),
        AdaptivePreviewQuality.half,
      );
      expect(AdaptivePreviewQuality.half.stepUp(), AdaptivePreviewQuality.full);
      expect(AdaptivePreviewQuality.full.stepUp(), AdaptivePreviewQuality.full);
    });

    test('rejects unknown wire keys with a stable error code', () {
      expect(
        () => AdaptivePreviewQuality.fromWire('Full'),
        throwsA(
          isA<PlaybackBudgetException>().having(
            (error) => error.code,
            'code',
            PlaybackBudgetErrorCode.invalidField,
          ),
        ),
      );
      expect(
        () => AdaptivePreviewQuality.fromWire(''),
        throwsA(isA<PlaybackBudgetException>()),
      );
    });
  });

  group('PlaybackFrameBudgetEngine', () {
    PlaybackFrameBudgetPolicy policy({
      PlaybackTargetFps targetFps = PlaybackTargetFps.fps30,
      double ewmaAlpha = 0.3,
      double downgradeBudgetRatio = 0.90,
      int downgradeConsecutiveDrops = 3,
      int overlayPressureThreshold = 4,
      double overlayPressureBudgetScale = 0.85,
      double upgradeBudgetRatio = 0.60,
      int upgradeStableFrames = 15,
      int upgradeCooldownFrames = 20,
      double skipBudgetRatio = 1.25,
    }) {
      return PlaybackFrameBudgetPolicy(
        targetFps: targetFps,
        ewmaAlpha: ewmaAlpha,
        downgradeBudgetRatio: downgradeBudgetRatio,
        downgradeConsecutiveDrops: downgradeConsecutiveDrops,
        overlayPressureThreshold: overlayPressureThreshold,
        overlayPressureBudgetScale: overlayPressureBudgetScale,
        upgradeBudgetRatio: upgradeBudgetRatio,
        upgradeStableFrames: upgradeStableFrames,
        upgradeCooldownFrames: upgradeCooldownFrames,
        skipBudgetRatio: skipBudgetRatio,
      );
    }

    PlaybackFrameSample sample({
      int frameIndex = 0,
      required double frameTimeMs,
      bool? dropped,
      int activeOverlayTracks = 1,
      bool hasPrerenderCache = false,
      bool hasProxySource = false,
      double playbackRate = 1.0,
    }) {
      return PlaybackFrameSample(
        frameIndex: frameIndex,
        frameTimeMs: frameTimeMs,
        dropped: dropped,
        activeOverlayTracks: activeOverlayTracks,
        hasPrerenderCache: hasPrerenderCache,
        hasProxySource: hasProxySource,
        playbackRate: playbackRate,
      );
    }

    test('computes frame budgets for 24, 25, 30 and 60 FPS and switches', () {
      expect(PlaybackTargetFps.fps24.frameBudgetMs, 1000.0 / 24);
      expect(PlaybackTargetFps.fps25.frameBudgetMs, 1000.0 / 25);
      expect(
        PlaybackTargetFps.fps30.frameBudgetMs,
        closeTo(1000.0 / 30, 1e-12),
      );
      expect(
        PlaybackTargetFps.fps60.frameBudgetMs,
        closeTo(1000.0 / 60, 1e-12),
      );
      expect(PlaybackTargetFps.fromWire('24'), PlaybackTargetFps.fps24);
      expect(PlaybackTargetFps.fromWire('fps25'), PlaybackTargetFps.fps25);
      expect(PlaybackTargetFps.fromWire('30'), PlaybackTargetFps.fps30);
      expect(
        PlaybackTargetFps.fromFramesPerSecond(60),
        PlaybackTargetFps.fps60,
      );

      final engine = PlaybackFrameBudgetEngine(
        policy: policy(targetFps: PlaybackTargetFps.fps24),
      );
      expect(engine.frameBudgetMs, 1000.0 / 24);
      final first = engine.recordFrame(sample(frameIndex: 0, frameTimeMs: 20));
      expect(first.frameBudgetMs, 1000.0 / 24);
      expect(first.quality, AdaptivePreviewQuality.full);

      engine.setTargetFramesPerSecond(60);
      expect(engine.frameBudgetMs, 1000.0 / 60);
      final second = engine.recordFrame(sample(frameIndex: 1, frameTimeMs: 20));
      expect(second.frameBudgetMs, 1000.0 / 60);

      engine.setTargetFps(PlaybackTargetFps.fps25);
      expect(engine.frameBudgetMs, 1000.0 / 25);
      engine.setTargetFps(PlaybackTargetFps.fps30);
      expect(engine.frameBudgetMs, 1000.0 / 30);

      expect(
        () => PlaybackTargetFps.fromFramesPerSecond(29),
        throwsA(
          isA<PlaybackBudgetException>().having(
            (error) => error.code,
            'code',
            PlaybackBudgetErrorCode.invalidField,
          ),
        ),
      );
    });

    test('accumulates EWMA and steps full → half → quarter → draft', () {
      final engine = PlaybackFrameBudgetEngine(
        policy: policy(ewmaAlpha: 0.5, downgradeBudgetRatio: 0.90),
      );
      const budget = 1000.0 / 30;
      // Heavy frames well above budget so EWMA stays high and we drop
      // one rung per frame after the first seed.
      final times = <AdaptivePreviewQuality>[];
      final previous = <AdaptivePreviewQuality>[];
      for (var i = 0; i < 8; i++) {
        final decision = engine.recordFrame(
          sample(frameIndex: i, frameTimeMs: budget * 2),
        );
        times.add(decision.quality);
        previous.add(decision.previousQuality);
      }
      expect(previous.first, AdaptivePreviewQuality.full);
      expect(times.first, AdaptivePreviewQuality.half);
      expect(times.contains(AdaptivePreviewQuality.half), isTrue);
      expect(times.contains(AdaptivePreviewQuality.quarter), isTrue);
      expect(times.last, AdaptivePreviewQuality.draft);
      // Quality must be monotonically non-increasing here.
      for (var i = 1; i < times.length; i++) {
        expect(times[i].index, greaterThanOrEqualTo(times[i - 1].index));
      }
      final floor = engine.recordFrame(
        sample(frameIndex: 99, frameTimeMs: budget * 3),
      );
      expect(floor.quality, AdaptivePreviewQuality.draft);
      expect(floor.reasons, contains(PlaybackDecisionReason.atDraftFloor));
      expect(floor.reasons, contains(PlaybackDecisionReason.ewmaOverBudget));
    });

    test('consecutive drops trigger a downgrade and a skip suggestion', () {
      final engine = PlaybackFrameBudgetEngine(
        policy: policy(
          downgradeConsecutiveDrops: 3,
          // Keep EWMA from independently tripping the skip/downgrade path
          // on the first couple of slightly-late frames.
          ewmaAlpha: 0.1,
          downgradeBudgetRatio: 2.0,
          upgradeBudgetRatio: 0.5,
          skipBudgetRatio: 4.0,
        ),
      );
      const budget = 1000.0 / 30;
      PlaybackFrameDecision? last;
      for (var i = 0; i < 3; i++) {
        last = engine.recordFrame(
          sample(frameIndex: i, frameTimeMs: budget * 1.05, dropped: true),
        );
      }
      expect(last, isNotNull);
      expect(last!.consecutiveDroppedFrames, 3);
      expect(last.quality, AdaptivePreviewQuality.half);
      expect(last.previousQuality, AdaptivePreviewQuality.full);
      expect(last.shouldDropFrame, isTrue);
      expect(last.skipFrameCount, greaterThanOrEqualTo(1));
      expect(last.action, PlaybackFrameAction.skipFrame);
      expect(last.reasons, contains(PlaybackDecisionReason.consecutiveDrops));
      expect(last.reasons, contains(PlaybackDecisionReason.qualityDowngraded));
      expect(last.reasons, contains(PlaybackDecisionReason.skipToRecover));
      expect(last.reasonCodes, contains('CONSECUTIVE_DROPS'));
    });

    test(
      'overlay pressure tightens the budget and prefers cache then proxy',
      () {
        final engine = PlaybackFrameBudgetEngine(
          policy: policy(
            overlayPressureThreshold: 4,
            overlayPressureBudgetScale: 0.5,
            downgradeBudgetRatio: 0.90,
            ewmaAlpha: 1.0,
          ),
        );
        const budget = 1000.0 / 30;
        // 0.8 × budget is under the normal 0.90 threshold but over the
        // tightened 0.90 * 0.5 = 0.45 threshold.
        final underPressure = engine.recordFrame(
          sample(
            frameIndex: 0,
            frameTimeMs: budget * 0.80,
            activeOverlayTracks: 6,
            hasPrerenderCache: true,
            hasProxySource: true,
          ),
        );
        expect(underPressure.quality, AdaptivePreviewQuality.half);
        expect(
          underPressure.reasons,
          contains(PlaybackDecisionReason.overlayPressure),
        );
        expect(
          underPressure.sourcePreference,
          PlaybackFrameSourcePreference.prerenderCache,
        );
        expect(underPressure.action, PlaybackFrameAction.usePrerender);
        expect(
          underPressure.reasons,
          contains(PlaybackDecisionReason.preferPrerender),
        );

        engine.reset();
        final proxyOnly = engine.recordFrame(
          sample(
            frameIndex: 0,
            frameTimeMs: budget * 0.80,
            activeOverlayTracks: 6,
            hasPrerenderCache: false,
            hasProxySource: true,
          ),
        );
        expect(
          proxyOnly.sourcePreference,
          PlaybackFrameSourcePreference.proxyMedia,
        );
        expect(proxyOnly.action, PlaybackFrameAction.useProxy);
        expect(proxyOnly.reasons, contains(PlaybackDecisionReason.preferProxy));

        engine.reset();
        final healthyOriginal = engine.recordFrame(
          sample(
            frameIndex: 0,
            frameTimeMs: budget * 0.40,
            activeOverlayTracks: 1,
            hasPrerenderCache: false,
            hasProxySource: true,
          ),
        );
        expect(healthyOriginal.quality, AdaptivePreviewQuality.full);
        expect(
          healthyOriginal.sourcePreference,
          PlaybackFrameSourcePreference.originalMedia,
        );
        expect(healthyOriginal.action, PlaybackFrameAction.render);
      },
    );

    test('hysteresis and cooldown prevent jitter; upgrades one rung at a time', () {
      final engine = PlaybackFrameBudgetEngine(
        policy: policy(
          ewmaAlpha: 1.0,
          downgradeBudgetRatio: 0.90,
          upgradeBudgetRatio: 0.60,
          upgradeStableFrames: 15,
          upgradeCooldownFrames: 20,
        ),
      );
      const budget = 1000.0 / 30;

      final dropped = engine.recordFrame(
        sample(frameIndex: 0, frameTimeMs: budget * 1.5),
      );
      expect(dropped.quality, AdaptivePreviewQuality.half);
      expect(
        dropped.reasons,
        contains(PlaybackDecisionReason.qualityDowngraded),
      );

      // Mild recovery: between the upgrade (0.60) and downgrade (0.90)
      // ratios, so quality must stay put.
      for (var i = 1; i <= 25; i++) {
        final decision = engine.recordFrame(
          sample(frameIndex: i, frameTimeMs: budget * 0.75),
        );
        expect(decision.quality, AdaptivePreviewQuality.half);
        expect(
          decision.reasons,
          contains(PlaybackDecisionReason.hysteresisHold),
        );
        expect(
          decision.reasons,
          isNot(contains(PlaybackDecisionReason.qualityUpgraded)),
        );
      }

      // Fast frames but still inside the 20-frame cooldown after a
      // quality change: start a fresh engine so the cooldown is the only gate.
      final cooling = PlaybackFrameBudgetEngine(
        policy: policy(
          ewmaAlpha: 1.0,
          upgradeStableFrames: 5,
          upgradeCooldownFrames: 20,
        ),
      );
      expect(
        cooling
            .recordFrame(sample(frameIndex: 0, frameTimeMs: budget * 1.5))
            .quality,
        AdaptivePreviewQuality.half,
      );
      for (var i = 1; i <= 19; i++) {
        final decision = cooling.recordFrame(
          sample(frameIndex: i, frameTimeMs: budget * 0.30),
        );
        expect(decision.quality, AdaptivePreviewQuality.half);
        expect(decision.reasons, contains(PlaybackDecisionReason.cooldownHold));
        expect(
          decision.reasons,
          isNot(contains(PlaybackDecisionReason.qualityUpgraded)),
        );
      }

      // 20th stable fast frame after the change clears the cooldown
      // and the stable-frame gate, and may only climb one rung.
      final upgraded = cooling.recordFrame(
        sample(frameIndex: 20, frameTimeMs: budget * 0.30),
      );
      expect(upgraded.quality, AdaptivePreviewQuality.full);
      expect(upgraded.previousQuality, AdaptivePreviewQuality.half);
      expect(
        upgraded.reasons,
        contains(PlaybackDecisionReason.qualityUpgraded),
      );
      expect(
        upgraded.reasons,
        isNot(contains(PlaybackDecisionReason.qualityDowngraded)),
      );

      // From draft, a long healthy run must climb one rung per qualifying
      // window, never skipping a level or oscillating.
      final climbing = PlaybackFrameBudgetEngine(
        policy: policy(
          ewmaAlpha: 1.0,
          upgradeStableFrames: 3,
          upgradeCooldownFrames: 3,
        ),
        initialQuality: AdaptivePreviewQuality.draft,
      );
      final seen = <AdaptivePreviewQuality>[];
      for (var i = 0; i < 20; i++) {
        final decision = climbing.recordFrame(
          sample(frameIndex: i, frameTimeMs: budget * 0.20),
        );
        if (seen.isEmpty || seen.last != decision.quality) {
          seen.add(decision.quality);
        }
        if (decision.reasons.contains(PlaybackDecisionReason.qualityUpgraded)) {
          expect(decision.previousQuality.stepUp(), decision.quality);
        }
      }
      expect(seen, [
        AdaptivePreviewQuality.draft,
        AdaptivePreviewQuality.quarter,
        AdaptivePreviewQuality.half,
        AdaptivePreviewQuality.full,
      ]);
      expect(climbing.quality, AdaptivePreviewQuality.full);
    });

    test('snapshot and canonical JSON round-trip preserve later decisions', () {
      final engine = PlaybackFrameBudgetEngine(policy: policy(ewmaAlpha: 0.35));
      const budget = 1000.0 / 30;
      final inputs = <PlaybackFrameSample>[
        sample(frameIndex: 0, frameTimeMs: budget * 1.4, hasProxySource: true),
        sample(frameIndex: 1, frameTimeMs: budget * 1.1, hasProxySource: true),
        sample(
          frameIndex: 2,
          frameTimeMs: budget * 0.8,
          hasPrerenderCache: true,
        ),
        sample(
          frameIndex: 3,
          frameTimeMs: budget * 0.5,
          activeOverlayTracks: 2,
        ),
      ];
      final before = <PlaybackFrameDecision>[
        for (final item in inputs) engine.recordFrame(item),
      ];

      final snap = engine.snapshot();
      expect(snap.totalFramesRecorded, 4);
      expect(snap.lastDecision, before.last);

      final encoded = engine.toCanonicalJson();
      expect(encoded, snap.toCanonicalJson());
      final restored = PlaybackFrameBudgetEngine.fromCanonicalJson(encoded);
      expect(restored.toCanonicalJson(), encoded);
      expect(restored.snapshot(), snap);
      expect(
        PlaybackFrameBudgetPolicy.fromJson(snap.policy.toJson()),
        snap.policy,
      );
      expect(PlaybackFrameDecision.fromJson(before.last.toJson()), before.last);

      // Mutating the live engine must not change a previously taken snapshot
      // or a previously encoded document.
      engine.recordFrame(sample(frameIndex: 99, frameTimeMs: budget * 2));
      expect(engine.snapshot(), isNot(snap));
      expect(snap.toCanonicalJson(), encoded);

      final continuation = <PlaybackFrameSample>[
        sample(frameIndex: 4, frameTimeMs: budget * 0.4),
        sample(frameIndex: 5, frameTimeMs: budget * 1.6, dropped: true),
        sample(frameIndex: 6, frameTimeMs: budget * 0.3, hasProxySource: true),
      ];
      final fromRestored = [
        for (final item in continuation) restored.recordFrame(item),
      ];
      final clone = PlaybackFrameBudgetEngine.fromCanonicalJson(encoded);
      final fromClone = [
        for (final item in continuation) clone.recordFrame(item),
      ];
      expect(fromRestored, fromClone);
      expect(
        fromRestored.map((d) => d.toCanonicalJson()).toList(),
        fromClone.map((d) => d.toCanonicalJson()).toList(),
      );
    });

    test('rejects invalid policy, sample and JSON inputs', () {
      expect(
        () => PlaybackFrameBudgetPolicy(ewmaAlpha: 0),
        throwsA(isA<PlaybackBudgetException>()),
      );
      expect(
        () => PlaybackFrameBudgetPolicy(
          downgradeBudgetRatio: 0.5,
          upgradeBudgetRatio: 0.5,
        ),
        throwsA(isA<PlaybackBudgetException>()),
      );
      expect(
        () => PlaybackFrameBudgetPolicy(upgradeCooldownFrames: -1),
        throwsA(isA<PlaybackBudgetException>()),
      );
      expect(
        () => PlaybackFrameSample(
          frameIndex: 0,
          frameTimeMs: double.nan,
          activeOverlayTracks: 0,
          hasPrerenderCache: false,
          hasProxySource: false,
        ),
        throwsA(isA<PlaybackBudgetException>()),
      );
      expect(
        () => PlaybackFrameSample(
          frameIndex: 0,
          frameTimeMs: 10,
          activeOverlayTracks: -1,
          hasPrerenderCache: false,
          hasProxySource: false,
        ),
        throwsA(isA<PlaybackBudgetException>()),
      );
      expect(
        () => PlaybackFrameBudgetEngine.fromJson('nope'),
        throwsA(
          isA<PlaybackBudgetException>().having(
            (error) => error.code,
            'code',
            PlaybackBudgetErrorCode.invalidJson,
          ),
        ),
      );
      expect(
        () => PlaybackFrameBudgetEngine.fromJson({'quality': 'full'}),
        throwsA(
          isA<PlaybackBudgetException>().having(
            (error) => error.code,
            'code',
            PlaybackBudgetErrorCode.missingField,
          ),
        ),
      );
      expect(
        () => PlaybackFrameBudgetEngine.fromCanonicalJson('{'),
        throwsA(
          isA<PlaybackBudgetException>().having(
            (error) => error.code,
            'code',
            PlaybackBudgetErrorCode.invalidJson,
          ),
        ),
      );
    });

    test('reset clears EWMA and counters but can keep a chosen quality', () {
      final engine = PlaybackFrameBudgetEngine(policy: policy(ewmaAlpha: 1.0));
      const budget = 1000.0 / 30;
      engine.recordFrame(sample(frameIndex: 0, frameTimeMs: budget * 2));
      expect(engine.quality, AdaptivePreviewQuality.half);
      expect(engine.ewmaFrameTimeMs, isNotNull);

      engine.reset(quality: AdaptivePreviewQuality.quarter);
      final snap = engine.snapshot();
      expect(snap.quality, AdaptivePreviewQuality.quarter);
      expect(snap.ewmaFrameTimeMs, isNull);
      expect(snap.consecutiveDroppedFrames, 0);
      expect(snap.totalFramesRecorded, 0);
      expect(snap.lastDecision, isNull);

      final next = engine.recordFrame(
        sample(frameIndex: 0, frameTimeMs: budget * 0.2),
      );
      expect(next.ewmaFrameTimeMs, budget * 0.2);
      expect(next.quality, AdaptivePreviewQuality.quarter);
    });
  });

  group('MultiTrackFramePrefetcher', () {
    PrefetchTrackSpec track({
      required String id,
      PrefetchTrackKind kind = PrefetchTrackKind.video,
      int start = 0,
      int end = 1000,
      int bytes = 1000,
      AdaptivePreviewQuality quality = AdaptivePreviewQuality.full,
      bool hasPrerenderCache = false,
      bool hasProxySource = false,
      int? priorityWeight,
    }) {
      return PrefetchTrackSpec(
        trackId: id,
        kind: kind,
        startFrame: start,
        endFrame: end,
        bytesPerFullQualityFrame: bytes,
        quality: quality,
        hasPrerenderCache: hasPrerenderCache,
        hasProxySource: hasProxySource,
        priorityWeight: priorityWeight,
      );
    }

    final prefetcher = MultiTrackFramePrefetcher(
      policy: MultiTrackPrefetchPolicy(
        baseLookaheadFrames: 16,
        pauseRadiusFrames: 2,
      ),
    );

    test('builds deterministic forward windows for 1x, 2x, 4x and 8x', () {
      final tracks = [track(id: 'v1', bytes: 1)];
      const budget = 1 << 30;

      final one = prefetcher.plan(
        playheadFrame: 10,
        playbackRate: 1,
        tracks: tracks,
        memoryBudgetBytes: budget,
      );
      expect(one.direction, 1);
      expect(one.step, 1);
      expect(one.lookaheadSpan, 16);
      expect(one.entries.map((e) => e.frameIndex).toList(), [
        for (var i = 0; i <= 16; i++) 10 + i,
      ]);
      expect(one.reasons, contains(PrefetchPlanReason.forwardLookahead));

      final two = prefetcher.plan(
        playheadFrame: 10,
        playbackRate: 2,
        tracks: tracks,
        memoryBudgetBytes: budget,
      );
      expect(two.step, 2);
      expect(two.lookaheadSpan, 32);
      expect(two.entries.map((e) => e.frameIndex).toList(), [
        for (var i = 0; i <= 16; i++) 10 + i * 2,
      ]);

      final four = prefetcher.plan(
        playheadFrame: 10,
        playbackRate: 4,
        tracks: tracks,
        memoryBudgetBytes: budget,
      );
      expect(four.step, 4);
      expect(four.lookaheadSpan, 64);
      expect(four.entries.map((e) => e.frameIndex).toList(), [
        for (var i = 0; i <= 16; i++) 10 + i * 4,
      ]);

      final eight = prefetcher.plan(
        playheadFrame: 10,
        playbackRate: 8,
        tracks: tracks,
        memoryBudgetBytes: budget,
      );
      expect(eight.step, 8);
      expect(eight.lookaheadSpan, 128);
      expect(eight.entries.map((e) => e.frameIndex).toList(), [
        for (var i = 0; i <= 16; i++) 10 + i * 8,
      ]);
      // Every accepted frame is on or ahead of the playhead.
      for (final entry in [
        ...one.entries,
        ...two.entries,
        ...four.entries,
        ...eight.entries,
      ]) {
        expect(entry.frameIndex, greaterThanOrEqualTo(10));
      }
    });

    test('builds a small paused window and a reverse J-cut lookahead', () {
      final tracks = [track(id: 'v1', bytes: 1)];
      const budget = 1 << 30;

      final paused = prefetcher.plan(
        playheadFrame: 10,
        playbackRate: 0,
        tracks: tracks,
        memoryBudgetBytes: budget,
      );
      expect(paused.direction, 0);
      expect(paused.reasons, contains(PrefetchPlanReason.pausedWindow));
      expect(paused.entries.map((e) => e.frameIndex).toList(), [
        10,
        9,
        11,
        8,
        12,
      ]);
      expect(paused.entries.map((e) => e.frameIndex).toSet(), {
        8,
        9,
        10,
        11,
        12,
      });

      final minusOne = prefetcher.plan(
        playheadFrame: 20,
        playbackRate: -1,
        tracks: tracks,
        memoryBudgetBytes: budget,
      );
      expect(minusOne.direction, -1);
      expect(minusOne.step, 1);
      expect(minusOne.entries.map((e) => e.frameIndex).toList(), [
        for (var i = 0; i <= 16; i++) 20 - i,
      ]);
      expect(minusOne.reasons, contains(PrefetchPlanReason.reverseLookahead));

      final minusTwo = prefetcher.plan(
        playheadFrame: 20,
        playbackRate: -2,
        tracks: tracks,
        memoryBudgetBytes: budget,
      );
      expect(minusTwo.step, 2);
      expect(minusTwo.lookaheadSpan, 32);
      expect(minusTwo.entries.map((e) => e.frameIndex).toList(), [
        for (var i = 0; i <= 16; i++)
          if (20 - i * 2 >= 0) 20 - i * 2,
      ]);

      final minusFour = prefetcher.plan(
        playheadFrame: 20,
        playbackRate: -4,
        tracks: tracks,
        memoryBudgetBytes: budget,
      );
      expect(minusFour.entries.map((e) => e.frameIndex).toList(), [
        for (var i = 0; i <= 16; i++)
          if (20 - i * 4 >= 0) 20 - i * 4,
      ]);
      for (final entry in minusFour.entries) {
        expect(entry.frameIndex, lessThanOrEqualTo(20));
        expect(entry.frameIndex, greaterThanOrEqualTo(0));
      }
    });

    test(
      'sorts by distance, then track priority, then frame, then id, and dedups',
      () {
        final plan = prefetcher.plan(
          playheadFrame: 10,
          playbackRate: 1,
          tracks: [
            track(
              id: 'b-video',
              kind: PrefetchTrackKind.video,
              bytes: 1,
              end: 12,
            ),
            track(
              id: 'a-overlay',
              kind: PrefetchTrackKind.overlay,
              bytes: 1,
              end: 12,
            ),
            // Duplicate id+range must collapse to a single fingerprint.
            track(
              id: 'b-video',
              kind: PrefetchTrackKind.video,
              bytes: 1,
              end: 12,
            ),
          ],
          memoryBudgetBytes: 1 << 30,
        );

        final atHead = plan.entries.where((e) => e.frameIndex == 10).toList();
        expect(atHead.map((e) => e.trackId).toList(), ['b-video', 'a-overlay']);
        expect(atHead.first.priorityWeight, 40);
        expect(atHead.last.priorityWeight, 30);

        // Same distance + same priority falls back to frame then track id.
        final equal = MultiTrackFramePrefetcher().plan(
          playheadFrame: 0,
          playbackRate: 1,
          tracks: [
            track(id: 'track-b', priorityWeight: 5, bytes: 1, end: 1),
            track(id: 'track-a', priorityWeight: 5, bytes: 1, end: 1),
          ],
          memoryBudgetBytes: 1 << 30,
        );
        final firstFrame = equal.entries
            .where((e) => e.frameIndex == 0)
            .toList();
        expect(firstFrame.map((e) => e.trackId).toList(), [
          'track-a',
          'track-b',
        ]);

        final distances = plan.entries.map((e) => e.distanceFrames).toList();
        final copy = List<int>.from(distances)..sort();
        expect(distances, copy);

        final fingerprints = plan.entries.map((e) => e.fingerprint).toSet();
        expect(fingerprints.length, plan.entries.length);
      },
    );

    test('trims strictly to the memory budget and records cut statistics', () {
      final tracks = [track(id: 'heavy', bytes: 100, priorityWeight: 10)];
      final tight = prefetcher.plan(
        playheadFrame: 0,
        playbackRate: 1,
        tracks: tracks,
        memoryBudgetBytes: 250,
      );
      expect(tight.acceptedBytes, lessThanOrEqualTo(250));
      expect(tight.acceptedBytes, 200);
      expect(tight.entries.length, 2);
      expect(tight.trimmedCount, greaterThan(0));
      expect(tight.trimmedBytes, tight.trimmedCount * 100);
      expect(tight.reasons, contains(PrefetchPlanReason.memoryBudgetExceeded));
      expect(tight.reasonCodes, contains('MEMORY_BUDGET_EXCEEDED'));

      final draft = prefetcher.plan(
        playheadFrame: 0,
        playbackRate: 1,
        tracks: tracks,
        memoryBudgetBytes: 250,
        qualityOverride: AdaptivePreviewQuality.draft,
      );
      // draft memory factor is 0.125^2 = 0.015625 → 2 bytes per frame after ceil.
      expect(draft.entries.first.bytes, 2);
      expect(draft.entries.length, greaterThan(tight.entries.length));
      expect(draft.acceptedBytes, lessThanOrEqualTo(250));
      expect(draft.reasons, contains(PrefetchPlanReason.qualityScaled));

      final reserved = prefetcher.plan(
        playheadFrame: 0,
        playbackRate: 1,
        tracks: tracks,
        memoryBudgetBytes: 250,
        reservedBytes: 200,
      );
      expect(reserved.availableBudgetBytes, 50);
      expect(reserved.acceptedBytes, lessThanOrEqualTo(50));
      expect(reserved.entries, isEmpty);
    });

    test('canonical JSON round-trips and invalid inputs are rejected', () {
      final plan = prefetcher.plan(
        playheadFrame: 7,
        playbackRate: 2,
        tracks: [
          track(id: 'v1', bytes: 40, quality: AdaptivePreviewQuality.half),
          track(
            id: 'ov',
            kind: PrefetchTrackKind.overlay,
            bytes: 20,
            hasPrerenderCache: true,
          ),
        ],
        memoryBudgetBytes: 500,
        reservedBytes: 10,
        qualityOverride: AdaptivePreviewQuality.half,
      );
      final encoded = plan.toCanonicalJson();
      final restored = MultiTrackPrefetchPlan.fromCanonicalJson(encoded);
      expect(restored, plan);
      expect(restored.toCanonicalJson(), encoded);
      expect(
        PrefetchTrackSpec.fromJson(track(id: 'v1', bytes: 40).toJson()),
        track(id: 'v1', bytes: 40),
      );

      // Negative playhead is clamped; frames below 0 are dropped.
      final clamped = prefetcher.plan(
        playheadFrame: -5,
        playbackRate: -1,
        tracks: [track(id: 'v1', bytes: 1, start: 0, end: 10)],
        memoryBudgetBytes: 1 << 20,
      );
      expect(clamped.playheadFrame, 0);
      expect(clamped.requestedPlayheadFrame, -5);
      expect(clamped.reasons, contains(PrefetchPlanReason.playheadClamped));
      expect(clamped.entries.every((e) => e.frameIndex >= 0), isTrue);

      final empty = prefetcher.plan(
        playheadFrame: 0,
        playbackRate: 1,
        tracks: const [],
        memoryBudgetBytes: 100,
      );
      expect(empty.entries, isEmpty);
      expect(empty.reasons, contains(PrefetchPlanReason.emptyTracks));

      final zero = prefetcher.plan(
        playheadFrame: 0,
        playbackRate: 1,
        tracks: [track(id: 'v1', bytes: 10)],
        memoryBudgetBytes: 0,
      );
      expect(zero.entries, isEmpty);
      expect(zero.acceptedBytes, 0);
      expect(zero.reasons, contains(PrefetchPlanReason.zeroBudget));
      expect(zero.trimmedCount, greaterThan(0));

      expect(
        () => PrefetchTrackSpec(
          trackId: '',
          startFrame: 0,
          endFrame: 1,
          bytesPerFullQualityFrame: 1,
        ),
        throwsA(isA<PlaybackBudgetException>()),
      );
      expect(
        () => PrefetchTrackSpec(
          trackId: 'v',
          startFrame: 5,
          endFrame: 1,
          bytesPerFullQualityFrame: 1,
        ),
        throwsA(isA<PlaybackBudgetException>()),
      );
      expect(
        () => prefetcher.plan(
          playheadFrame: 0,
          playbackRate: double.infinity,
          tracks: const [],
          memoryBudgetBytes: 0,
        ),
        throwsA(isA<PlaybackBudgetException>()),
      );
      expect(
        () => prefetcher.plan(
          playheadFrame: 0,
          playbackRate: 1,
          direction: 2,
          tracks: const [],
          memoryBudgetBytes: 0,
        ),
        throwsA(isA<PlaybackBudgetException>()),
      );
      expect(
        () => prefetcher.plan(
          playheadFrame: 0,
          playbackRate: 1,
          tracks: const [],
          memoryBudgetBytes: -1,
        ),
        throwsA(isA<PlaybackBudgetException>()),
      );
      expect(
        () => MultiTrackPrefetchPlan.fromCanonicalJson('['),
        throwsA(
          isA<PlaybackBudgetException>().having(
            (error) => error.code,
            'code',
            PlaybackBudgetErrorCode.invalidJson,
          ),
        ),
      );
    });
  });
}
