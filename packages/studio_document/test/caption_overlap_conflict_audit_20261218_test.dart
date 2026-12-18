import 'dart:convert';

import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

void main() {
  group('Batch 10: caption overlap conflict & ASR manual collision audit', () {
    test(
      'T1: clean CJK/RTL/Emoji/multiline/29.97fps abutting cues are admissible with deterministic toJson()',
      () {
        // 29.97fps frame = 1001 / 30000 s = 33366.666... us -> 30 frames = 1001000 us
        final c1 = CaptionCue(
          'cue_1',
          TimeRange(Q.of(0, 1), Q.of(30030, 30000)),
          '你好世界 🎬\nمرحبا بالعالم',
        );
        final c2 = CaptionCue(
          'cue_2',
          TimeRange(Q.of(30030, 30000), Q.of(60060, 30000)),
          '第二句字幕\nSecond line',
        );
        final manual = CaptionCue(
          'man_1',
          TimeRange(Q.of(90090, 30000), Q.of(120120, 30000)),
          '手改字幕保护',
          manualFields: {'text', 'timing'},
        );

        final report = auditCaptionOverlapConflicts(
          incomingCues: [
            CaptionOverlapCueInput.fromCaptionCue(c1),
            CaptionOverlapCueInput.fromCaptionCue(c2),
          ],
          existingManualCues: [
            CaptionOverlapCueInput.fromCaptionCue(manual),
          ],
        );

        expect(report.schema, 'studio.captionOverlapConflictAudit.v1');
        expect(report.admissibleToCaptionStore, isTrue);
        expect(report.conflicts, isEmpty);
        expect(report.sameTrackOverlapCount, 0);
        expect(report.manualCollisionCount, 0);
        expect(report.invalidTimingCount, 0);
        expect(report.neverWeakensCaptionStoreAdmission, isTrue);
        expect(report.asrNeverOverwritesManual, isTrue);
        expect(report.neverBurnsInCaptions, isTrue);
        expect(report.verifiedOnLinuxOnly, isTrue);

        final json1 = jsonEncode(report.toJson());
        final json2 = jsonEncode(report.toJson());
        expect(json1, json2);
      },
    );

    test(
      'T2: classifies small vs large same-track overlaps and ASR/import collisions with manual cues',
      () {
        final incoming = [
          // Small 20ms overlap with cue_b (<= 50ms default threshold -> trimIncomingEnd)
          const CaptionOverlapCueInput(
            cueId: 'cue_a',
            startUs: 0,
            endUs: 1020000,
            text: '第一句',
          ),
          // Large 400ms overlap with cue_c (> 50ms -> splitToSecondaryTrack)
          const CaptionOverlapCueInput(
            cueId: 'cue_b',
            startUs: 1000000,
            endUs: 2400000,
            text: '第二句',
          ),
          const CaptionOverlapCueInput(
            cueId: 'cue_c',
            startUs: 2000000,
            endUs: 3000000,
            text: '第三句',
          ),
          // Collides with protected manual cue (ASR must never overwrite manual -> skipIncomingProtected)
          const CaptionOverlapCueInput(
            cueId: 'asr_d',
            startUs: 4100000,
            endUs: 4900000,
            text: 'ASR 识别文本',
          ),
        ];
        final manual = [
          const CaptionOverlapCueInput(
            cueId: 'manual_1',
            startUs: 4000000,
            endUs: 5000000,
            text: '用户手改字幕',
            isManualProtected: true,
          ),
        ];

        final report = auditCaptionOverlapConflicts(
          incomingCues: incoming,
          existingManualCues: manual,
          maxAutoTrimOverlapUs: 50000,
        );

        expect(report.admissibleToCaptionStore, isFalse);
        expect(report.sameTrackOverlapCount, 2);
        expect(report.manualCollisionCount, 1);
        expect(report.invalidTimingCount, 0);
        expect(report.conflicts.length, 3);

        final small = report.conflicts.firstWhere(
          (c) => c.incomingCueId == 'cue_a' && c.conflictingCueId == 'cue_b',
        );
        expect(small.kind, CaptionOverlapConflictKind.sameTrackOverlap);
        expect(small.overlapUs, 20000);
        expect(
          small.suggestedAction,
          CaptionOverlapRemediationAction.trimIncomingEnd,
        );

        final large = report.conflicts.firstWhere(
          (c) => c.incomingCueId == 'cue_b' && c.conflictingCueId == 'cue_c',
        );
        expect(large.kind, CaptionOverlapConflictKind.sameTrackOverlap);
        expect(large.overlapUs, 400000);
        expect(
          large.suggestedAction,
          CaptionOverlapRemediationAction.splitToSecondaryTrack,
        );

        final manualHit = report.conflicts.firstWhere(
          (c) => c.incomingCueId == 'asr_d' && c.conflictingCueId == 'manual_1',
        );
        expect(
          manualHit.kind,
          CaptionOverlapConflictKind.manualProtectedCollision,
        );
        expect(manualHit.overlapUs, 800000);
        expect(
          manualHit.suggestedAction,
          CaptionOverlapRemediationAction.skipIncomingProtected,
        );

        // Input lists must remain unmutated
        expect(incoming.length, 4);
        expect(incoming.first.endUs, 1020000);
      },
    );

    test(
      'T3: fail-closed negative matrix (invalid timing, negative threshold, duplicate cueId)',
      () {
        final badTimingReport = auditCaptionOverlapConflicts(
          incomingCues: const [
            CaptionOverlapCueInput(
              cueId: 'neg_start',
              startUs: -100,
              endUs: 500000,
              text: 'bad start',
            ),
            CaptionOverlapCueInput(
              cueId: 'zero_dur',
              startUs: 1000000,
              endUs: 1000000,
              text: 'zero duration',
            ),
          ],
        );

        expect(badTimingReport.admissibleToCaptionStore, isFalse);
        expect(badTimingReport.invalidTimingCount, 2);
        expect(
          badTimingReport.conflicts.every(
            (c) =>
                c.kind == CaptionOverlapConflictKind.invalidTiming &&
                c.suggestedAction ==
                    CaptionOverlapRemediationAction.rejectInvalidTiming,
          ),
          isTrue,
        );

        expect(
          () => auditCaptionOverlapConflicts(
            incomingCues: const [],
            maxAutoTrimOverlapUs: -1,
          ),
          throwsArgumentError,
        );

        expect(
          () => auditCaptionOverlapConflicts(
            incomingCues: const [
              CaptionOverlapCueInput(
                cueId: 'dup',
                startUs: 0,
                endUs: 1000,
                text: 'a',
              ),
              CaptionOverlapCueInput(
                cueId: 'dup',
                startUs: 2000,
                endUs: 3000,
                text: 'b',
              ),
            ],
          ),
          throwsArgumentError,
        );
      },
    );
  });
}
