import 'dart:convert';

import 'package:studio_document/studio_document.dart';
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

SplitEditShotSpan shot({
  required String id,
  required int start,
  required int end,
  int? sourceIn,
  int? mediaDuration,
  bool locked = false,
  String? videoClipId,
  String? audioClipId,
}) {
  final duration = end - start;
  final srcIn = sourceIn ?? 1000;
  return SplitEditShotSpan(
    shotId: id,
    videoClipId: videoClipId ?? 'v_$id',
    audioClipId: audioClipId ?? 'a_$id',
    startMs: start,
    endMs: end,
    sourceInMs: srcIn,
    sourceOutMs: srcIn + duration,
    mediaDurationMs: mediaDuration ?? (srcIn + duration + 2000),
    locked: locked,
  );
}

/// Three shots covering 8.0 s: A 0–3s, B 3–6s, C 6–8s, each with 1 s
/// of pre-roll and 2 s of tail.
List<SplitEditShotSpan> threeShots({
  bool lockB = false,
  int? bEnd,
}) {
  final midEnd = bEnd ?? 6000;
  return [
    shot(id: 'shot_a', start: 0, end: 3000),
    shot(id: 'shot_b', start: 3000, end: midEnd, locked: lockB),
    shot(id: 'shot_c', start: midEnd, end: 8000),
  ];
}

SplitEditHandleOutcome planOf(
  List<SplitEditShotSpan> shots, {
  SplitEditHandleConfig? config,
  int sourceDurationMs = 8000,
  List<SplitEditHandleWordTimestamp>? words,
  bool requireWordTimestamps = false,
  int? maxAudioLeadMs,
  int? maxAudioLagMs,
  int? minPictureHandleMs,
}) {
  const planner = SplitEditHandlePlanner();
  return planner.plan(
    config: config ?? SplitEditHandleConfig.interviewNatural(),
    sourceDurationMs: sourceDurationMs,
    shots: shots,
    words: words,
    requireWordTimestamps: requireWordTimestamps,
    maxAudioLeadMs: maxAudioLeadMs,
    maxAudioLagMs: maxAudioLagMs,
    minPictureHandleMs: minPictureHandleMs,
  );
}

SplitEditHandlePlan mustPlan(
  List<SplitEditShotSpan> shots, {
  SplitEditHandleConfig? config,
  int sourceDurationMs = 8000,
  List<SplitEditHandleWordTimestamp>? words,
  bool requireWordTimestamps = false,
  int? maxAudioLeadMs,
  int? maxAudioLagMs,
  int? minPictureHandleMs,
}) {
  final outcome = planOf(
    shots,
    config: config,
    sourceDurationMs: sourceDurationMs,
    words: words,
    requireWordTimestamps: requireWordTimestamps,
    maxAudioLeadMs: maxAudioLeadMs,
    maxAudioLagMs: maxAudioLagMs,
    minPictureHandleMs: minPictureHandleMs,
  );
  expect(
    outcome.isOk,
    isTrue,
    reason: '${outcome.errorCode}: ${outcome.errorMessage}',
  );
  return outcome.plan!;
}

SplitEditHandleWordTimestamp word({
  required int i,
  required String text,
  required int start,
  required int end,
}) {
  return SplitEditHandleWordTimestamp(
    wordIndex: i,
    text: text,
    startMs: start,
    endMs: end,
  );
}

void main() {
  group('SplitEditHandleConfig presets', () {
    test('catalog ids and distinguishable frame defaults', () {
      expect(
        SplitEditHandlePreset.catalog.map((p) => p.id).toList(),
        [
          'interview_natural',
          'documentary_overlap',
          'podcast_tight_handles',
          'trailer_punch',
        ],
      );
      final interview = SplitEditHandleConfig.interviewNatural();
      final documentary = SplitEditHandleConfig.documentaryOverlap();
      final podcast = SplitEditHandleConfig.podcastTightHandles();
      final trailer = SplitEditHandleConfig.trailerPunch();

      expect(interview.jCutAudioLeadFrames, 10);
      expect(interview.lCutAudioLagFrames, 0);
      expect(interview.jCutAudioLeadMs, 333);
      expect(interview.minPictureHandleFrames, 12);

      expect(documentary.jCutAudioLeadFrames, 16);
      expect(documentary.lCutAudioLagFrames, 16);
      expect(documentary.jCutAudioLeadMs, 533);
      expect(documentary.lCutAudioLagMs, 533);
      expect(documentary.jCutAudioLeadMs, greaterThan(interview.jCutAudioLeadMs));

      expect(podcast.jCutAudioLeadFrames, 4);
      expect(podcast.lCutAudioLagFrames, 4);
      expect(podcast.jCutAudioLeadMs, 133);
      expect(podcast.jCutAudioLeadMs, lessThan(interview.jCutAudioLeadMs));

      expect(trailer.jCutAudioLeadFrames, 6);
      expect(trailer.lCutAudioLagFrames, 2);
      expect(trailer.jCutAudioLeadMs, 200);
      expect(trailer.lCutAudioLagMs, 67);
      expect(trailer.jCutAudioLeadFrames, isNot(trailer.lCutAudioLagFrames));
      expect(trailer.jCutAudioLeadMs, lessThan(documentary.jCutAudioLeadMs));
    });

    test('byId, forPreset and builtInPresets agree', () {
      expect(
        SplitEditHandleConfig.byId('trailer_punch'),
        SplitEditHandleConfig.forPreset(SplitEditHandlePreset.trailerPunch),
      );
      expect(SplitEditHandleConfig.builtInPresets, hasLength(4));
      expect(
        () => SplitEditHandleConfig.byId('not_a_preset'),
        throwsArgumentError,
      );
    });

    test('canonical JSON round-trips with sorted keys and folded -0.0', () {
      final config = SplitEditHandleConfig.interviewNatural();
      final encoded = config.toCanonicalJson();
      expectCanonicalRoundTrip(
        config,
        encoded,
        SplitEditHandleConfig.jsonKeys,
        SplitEditHandleConfig.fromJson,
        (value) => value.toCanonicalJson(),
      );
      expect(encoded.contains('-0'), isFalse);
      expect(
        SplitEditHandleConfig.fromJson(config.toJson()).fps,
        30.0,
      );
    });

    test('copyWith can clear the catalog preset', () {
      final custom = SplitEditHandleConfig.interviewNatural().copyWith(
        jCutAudioLeadFrames: 8,
        clearPreset: true,
      );
      expect(custom.preset, isNull);
      expect(custom.jCutAudioLeadFrames, 8);
      expect(custom.id, 'interview_natural');
    });

    test('rejects lead above max and unsupported fps', () {
      expect(
        () => SplitEditHandleConfig.interviewNatural().copyWith(
          jCutAudioLeadFrames: 32,
        ),
        throwsArgumentError,
      );
      expect(
        () => SplitEditHandleConfig.interviewNatural().copyWith(fps: 48),
        throwsArgumentError,
      );
    });
  });

  group('SplitEditHandlePlanner without word timestamps', () {
    test('interview_natural plans classic J-cuts at both joints', () {
      final plan = mustPlan(threeShots());
      expect(plan.handles, hasLength(2));
      expect(plan.handles[0].kind, SplitEditHandleKind.jCut);
      expect(plan.handles[0].atMs, 3000);
      expect(plan.handles[0].audioLeadMs, 333);
      expect(plan.handles[0].audioLagMs, 0);
      expect(plan.handles[0].audioSwitchMs, 2667);
      expect(plan.handles[0].fromDialogue, isFalse);
      expect(plan.handles[1].kind, SplitEditHandleKind.jCut);
      expect(plan.handles[1].atMs, 6000);
      expect(plan.handles[1].audioLeadMs, 333);
      expect(plan.handles[1].audioSwitchMs, 5667);
      expect(plan.shots.map((s) => s.endMs - s.startMs).toList(), [
        3000,
        3000,
        2000,
      ]);
    });

    test('documentary_overlap is longer than interview and mixes both sides', () {
      final interview = mustPlan(threeShots());
      final documentary = mustPlan(
        threeShots(),
        config: SplitEditHandleConfig.documentaryOverlap(),
      );
      expect(documentary.handles[0].kind, SplitEditHandleKind.overlap);
      expect(documentary.handles[0].audioLeadMs, 533);
      expect(documentary.handles[0].audioLagMs, 533);
      expect(documentary.handles[0].overlapMs, 1066);
      expect(
        documentary.handles[0].audioLeadMs,
        greaterThan(interview.handles[0].audioLeadMs),
      );
    });

    test('podcast_tight_handles is shorter than interview', () {
      final interview = mustPlan(threeShots());
      final podcast = mustPlan(
        threeShots(),
        config: SplitEditHandleConfig.podcastTightHandles(),
      );
      expect(podcast.handles[0].kind, SplitEditHandleKind.overlap);
      expect(podcast.handles[0].audioLeadMs, 133);
      expect(podcast.handles[0].audioLagMs, 133);
      expect(
        podcast.handles[0].audioLeadMs,
        lessThan(interview.handles[0].audioLeadMs),
      );
    });

    test('trailer_punch is short and asymmetric', () {
      final plan = mustPlan(
        threeShots(),
        config: SplitEditHandleConfig.trailerPunch(),
      );
      expect(plan.handles[0].kind, SplitEditHandleKind.overlap);
      expect(plan.handles[0].audioLeadMs, 200);
      expect(plan.handles[0].audioLagMs, 67);
      expect(plan.handles[0].audioLeadMs, isNot(plan.handles[0].audioLagMs));
    });

    test('payloads can be given to SplitEditJLCutOp via Q.fromJson', () {
      final plan = mustPlan(threeShots());
      final payloads = plan.handles[0].payloads;
      expect(payloads, hasLength(2));
      expect(payloads[0].edge, 'out');
      expect(payloads[0].deltaMs, -333);
      expect(payloads[1].edge, 'in');
      expect(payloads[1].deltaMs, -333);
      for (final payload in payloads) {
        final op = SplitEditJLCutOp(
          videoClipId: payload.videoClipId,
          audioClipId: payload.audioClipId,
          edge: payload.edge,
          target: payload.target,
          delta: Q.fromJson({
            'n': payload.delta['n'],
            'd': payload.delta['d'],
          }),
        );
        expect(op.edge, payload.edge);
        expect(op.target, 'audio');
        expect(op.delta, Q.of(payload.deltaMs, 1000));
      }
    });

    test('classic J-cut audio windows are gapless and picture cuts stay put', () {
      final plan = mustPlan(threeShots());
      expect(plan.shots[0].endMs, 3000);
      expect(plan.shots[1].startMs, 3000);
      expect(plan.audioWindows[0].timelineEndMs, 2667);
      expect(plan.audioWindows[1].timelineStartMs, 2667);
      expect(plan.audioWindows[1].timelineEndMs, 5667);
      expect(plan.audioWindows[2].timelineStartMs, 5667);
      expect(plan.audioWindows[2].timelineEndMs, 8000);
      expect(
        plan.ffmpegCompose.filterComplex.contains('acrossfade'),
        isFalse,
      );
      expect(plan.ffmpegCompose.filterComplex.contains('concat=n=2:v=0:a=1'), isTrue);
    });

    test('documentary overlap windows use acrossfade and never go negative', () {
      final plan = mustPlan(
        threeShots(),
        config: SplitEditHandleConfig.documentaryOverlap(),
      );
      expect(plan.audioWindows[0].timelineStartMs, 0);
      expect(plan.audioWindows[0].timelineEndMs, 3533);
      expect(plan.audioWindows[1].timelineStartMs, 2467);
      expect(plan.audioWindows[0].durationMs, greaterThan(0));
      expect(plan.audioWindows[1].durationMs, greaterThan(0));
      expect(plan.ffmpegCompose.filterComplex.contains('acrossfade=d=1.066'), isTrue);
    });
  });

  group('SplitEditHandlePlanner word timestamps', () {
    test('null or empty words with requireWordTimestamps return the missing code', () {
      final missing = planOf(threeShots(), requireWordTimestamps: true);
      expect(missing.isOk, isFalse);
      expect(missing.errorCode, SplitEditHandleCodes.missingWordTimestamps);
      expect(missing.errorMessage, contains('will not invent ASR'));

      final empty = planOf(
        threeShots(),
        words: const [],
        requireWordTimestamps: true,
      );
      expect(empty.errorCode, SplitEditHandleCodes.missingWordTimestamps);
    });

    test('null words without the require flag still use preset handles', () {
      final plan = mustPlan(threeShots());
      expect(plan.handles[0].fromDialogue, isFalse);
      expect(plan.handles[0].audioLeadMs, 333);
    });

    test('dialogue start before a cut plans a J-cut; lingering word plans an L-cut', () {
      final plan = mustPlan(
        threeShots(),
        words: [
          word(i: 0, text: 'hello', start: 2667, end: 2900),
          word(i: 1, text: 'there', start: 5200, end: 6333),
        ],
      );
      expect(plan.handles[0].kind, SplitEditHandleKind.jCut);
      expect(plan.handles[0].audioLeadMs, 333);
      expect(plan.handles[0].audioSwitchMs, 2667);
      expect(plan.handles[0].fromDialogue, isTrue);
      expect(plan.handles[1].kind, SplitEditHandleKind.lCut);
      expect(plan.handles[1].audioLagMs, 333);
      expect(plan.handles[1].audioSwitchMs, 6333);
      expect(plan.handles[1].fromDialogue, isTrue);
      expect(plan.audioWindows[0].timelineEndMs, 2667);
      expect(plan.audioWindows[1].timelineStartMs, 2667);
      expect(plan.audioWindows[1].timelineEndMs, 6333);
      expect(plan.audioWindows[2].timelineStartMs, 6333);
    });

    test('invalid or non-monotonic words return INVALID_WORD_TIMESTAMPS', () {
      expect(
        planOf(
          threeShots(),
          words: [
            word(i: 0, text: 'late', start: 7900, end: 8200),
          ],
        ).errorCode,
        SplitEditHandleCodes.invalidWordTimestamps,
      );
      expect(
        planOf(
          threeShots(),
          words: [
            word(i: 0, text: 'b', start: 2000, end: 2200),
            word(i: 1, text: 'a', start: 1000, end: 1200),
          ],
        ).errorCode,
        SplitEditHandleCodes.invalidWordTimestamps,
      );
    });

    test('duplicate word indexes return INVALID_WORD_INDEX', () {
      expect(
        planOf(
          threeShots(),
          words: [
            word(i: 0, text: 'a', start: 0, end: 200),
            word(i: 0, text: 'b', start: 200, end: 400),
          ],
        ).errorCode,
        SplitEditHandleCodes.invalidWordIndex,
      );
    });
  });

  group('SplitEditHandlePlanner suppression and clamps', () {
    test('locked shots are suppressed as straight cuts', () {
      final plan = mustPlan(threeShots(lockB: true));
      expect(plan.handles[0].kind, SplitEditHandleKind.straight);
      expect(plan.handles[1].kind, SplitEditHandleKind.straight);
      expect(
        plan.suppressedHandles.map((s) => s.reason).toSet(),
        {SplitEditHandleReasons.locked},
      );
      expect(plan.handles[0].payloads, isEmpty);
      expect(plan.audioWindows[0].timelineEndMs, 3000);
    });

    test('cuts closer than min picture handle are suppressed', () {
      final shots = [
        shot(id: 'shot_a', start: 0, end: 3000),
        shot(id: 'shot_b', start: 3000, end: 3200),
        shot(id: 'shot_c', start: 3200, end: 8000),
      ];
      final plan = mustPlan(shots);
      expect(
        plan.suppressedHandles.any(
          (s) =>
              s.reason == SplitEditHandleReasons.minPictureHandle ||
              s.reason == SplitEditHandleReasons.cutsTooClose,
        ),
        isTrue,
      );
      final close = plan.handles.firstWhere((h) => h.atMs == 3000);
      expect(close.kind, SplitEditHandleKind.straight);
    });

    test('insufficient pre-roll clamps the lead and records a warning', () {
      final shots = [
        shot(id: 'shot_a', start: 0, end: 3000, sourceIn: 1000),
        shot(id: 'shot_b', start: 3000, end: 6000, sourceIn: 100),
        shot(id: 'shot_c', start: 6000, end: 8000, sourceIn: 1000),
      ];
      final plan = mustPlan(shots);
      expect(plan.handles[0].kind, SplitEditHandleKind.jCut);
      expect(plan.handles[0].audioLeadMs, 100);
      expect(
        plan.handles[0].warnings,
        contains(SplitEditHandleReasons.insufficientDuration),
      );
      expect(
        plan.handles[0].warnings,
        contains(SplitEditHandleReasons.handleClamped),
      );
    });

    test('request maxAudioLeadMs clamps preset lead and warns', () {
      final plan = mustPlan(threeShots(), maxAudioLeadMs: 200);
      expect(plan.handles[0].audioLeadMs, lessThanOrEqualTo(200));
      expect(plan.handles[0].audioLeadMs, 200);
      expect(
        plan.handles[0].warnings,
        contains(SplitEditHandleReasons.handleExceedsMaxLead),
      );
    });

    test('invalid shots and duration return error codes, not negative ranges', () {
      expect(
        planOf(const [], sourceDurationMs: 8000).errorCode,
        SplitEditHandleCodes.invalidShots,
      );
      expect(
        planOf(threeShots(), sourceDurationMs: 0).errorCode,
        SplitEditHandleCodes.invalidSourceDuration,
      );
      expect(
        planOf([
          shot(id: 'shot_a', start: 0, end: 3000),
          shot(id: 'shot_a', start: 3000, end: 8000),
        ]).errorCode,
        SplitEditHandleCodes.duplicateShotId,
      );
    });
  });

  group('canonical JSON and FFmpeg compose', () {
    test('plan and payload JSON round-trip with sorted keys', () {
      final plan = mustPlan(threeShots());
      expectCanonicalRoundTrip(
        plan,
        plan.toCanonicalJson(),
        SplitEditHandlePlan.jsonKeys,
        SplitEditHandlePlan.fromJson,
        (value) => value.toCanonicalJson(),
      );
      final payload = plan.handles[0].payloads.first;
      expectCanonicalRoundTrip(
        payload,
        payload.toCanonicalJson(),
        SplitEditJlCutOpPayload.jsonKeys,
        SplitEditJlCutOpPayload.fromJson,
        (value) => value.toCanonicalJson(),
      );
      expect(payload.delta['n'], '-333');
      expect(payload.delta['d'], 1000);
    });

    test('200ms payload reduces to a canonical Q fraction', () {
      final payload = SplitEditJlCutOpPayload(
        videoClipId: 'v',
        audioClipId: 'a',
        edge: 'out',
        target: 'audio',
        deltaMs: 200,
      );
      expect(payload.delta['n'], '1');
      expect(payload.delta['d'], 5);
      expect(Q.fromJson({
        'n': payload.delta['n'],
        'd': payload.delta['d'],
      }), Q.of(1, 5));
    });

    test('compose args end with the output placeholder-compatible filename', () {
      final plan = mustPlan(threeShots());
      expect(plan.ffmpegCompose.args.first, '-hide_banner');
      expect(
        plan.ffmpegCompose.args.last,
        SplitEditHandleFfmpegCompose.defaultOutputFilename,
      );
      expect(plan.ffmpegCompose.inputs, hasLength(3));
      expect(
        plan.ffmpegCompose.inputs.map((i) => i.pathPlaceholder).toList(),
        ['SHOT_shot_a', 'SHOT_shot_b', 'SHOT_shot_c'],
      );
      expect(plan.ffmpegCompose.filterComplex.contains('[vout]'), isTrue);
      expect(plan.ffmpegCompose.filterComplex.contains('[aout]'), isTrue);
    });

    test('outcome JSON round-trips for both success and error', () {
      final ok = planOf(threeShots());
      expectCanonicalRoundTrip(
        ok,
        ok.toCanonicalJson(),
        SplitEditHandleOutcome.jsonKeys,
        SplitEditHandleOutcome.fromJson,
        (value) => value.toCanonicalJson(),
      );
      final err = planOf(threeShots(), requireWordTimestamps: true);
      expectCanonicalRoundTrip(
        err,
        err.toCanonicalJson(),
        SplitEditHandleOutcome.jsonKeys,
        SplitEditHandleOutcome.fromJson,
        (value) => value.toCanonicalJson(),
      );
    });
  });
}
