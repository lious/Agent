import 'dart:convert';

import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

void main() {
  group('CaptionAsrFieldMergePlanner (Batch 13 TDD)', () {
    test(
      'T1: preserves manualFields while applying untouched ASR fields with deterministic JSON and honesty flags',
      () {
        final plan = planCaptionAsrFieldMerge(
          existingCues: const [
            CaptionAsrFieldCueSnapshot(
              cueId: 'c1',
              startUs: 1000000,
              endUs: 2000000,
              text: '手改正文',
              styleId: 'title-gold',
              speakerId: 'spk_old',
              manualFields: {'text', 'style'},
            ),
            CaptionAsrFieldCueSnapshot(
              cueId: 'c2',
              startUs: 2500000,
              endUs: 3500000,
              text: '旧自动识别',
              styleId: 'default',
              speakerId: 'spk_1',
              manualFields: {},
            ),
          ],
          asrCandidates: const [
            CaptionAsrCandidateCue(
              cueId: 'c1',
              startUs: 1050000,
              endUs: 2050000,
              text: 'ASR 覆盖正文',
              styleId: 'asr-plain',
              speakerId: 'spk_new',
            ),
            CaptionAsrCandidateCue(
              cueId: 'c2',
              startUs: 2600000,
              endUs: 3600000,
              text: '新自动识别',
              styleId: 'default',
              speakerId: 'spk_2',
            ),
            CaptionAsrCandidateCue(
              cueId: 'c3',
              startUs: 4000000,
              endUs: 5000000,
              text: '新增 ASR 条',
              styleId: 'default',
              speakerId: 'spk_2',
            ),
          ],
        );

        expect(plan.schema, 'studio.captionAsrFieldMergePlan.v1');
        expect(plan.asrNeverOverwritesManual, isTrue);
        expect(plan.neverBurnsInCaptions, isTrue);
        expect(plan.arbitraryAssLosslessClaimed, isFalse);
        expect(plan.verifiedOnLinuxOnly, isTrue);
        expect(plan.ready, isTrue);
        expect(plan.blockedManualDeleteCueIds, isEmpty);
        expect(plan.overlapConflictPairs, isEmpty);

        final d1 = plan.decisions.firstWhere((d) => d.cueId == 'c1');
        expect(d1.action, CaptionAsrCueMergeAction.partialFieldUpdate);
        expect(d1.mergedText, '手改正文');
        expect(d1.mergedStyleId, 'title-gold');
        expect(d1.mergedStartUs, 1050000);
        expect(d1.mergedEndUs, 2050000);
        expect(d1.mergedSpeakerId, 'spk_new');
        expect(d1.preservedManualFields, ['style', 'text']);
        expect(d1.appliedAsrFields, ['speaker', 'timing']);
        expect(d1.blockedAsrOverrideFields, ['style', 'text']);

        final d2 = plan.decisions.firstWhere((d) => d.cueId == 'c2');
        expect(d2.action, CaptionAsrCueMergeAction.fullAsrUpdate);
        expect(d2.mergedText, '新自动识别');
        expect(d2.mergedSpeakerId, 'spk_2');

        final d3 = plan.decisions.firstWhere((d) => d.cueId == 'c3');
        expect(d3.action, CaptionAsrCueMergeAction.appendNewAsrCue);
        expect(d3.mergedText, '新增 ASR 条');

        final jsonA = jsonEncode(plan.toJson());
        final jsonB = jsonEncode(plan.toJson());
        expect(jsonA, jsonB);
      },
    );

    test(
      'T2: blocks silent deletion of manual-protected cues and rejects ASR timing collisions against manual cues',
      () {
        final plan = planCaptionAsrFieldMerge(
          existingCues: const [
            CaptionAsrFieldCueSnapshot(
              cueId: 'manual_anchor',
              startUs: 1000000,
              endUs: 2000000,
              text: '重要手改字幕',
              styleId: 'default',
              speakerId: 'spk_a',
              manualFields: {'text', 'timing'},
            ),
            CaptionAsrFieldCueSnapshot(
              cueId: 'auto_neighbor',
              startUs: 2200000,
              endUs: 3000000,
              text: '相邻自动字幕',
              styleId: 'default',
              speakerId: 'spk_b',
              manualFields: {},
            ),
            CaptionAsrFieldCueSnapshot(
              cueId: 'stale_auto',
              startUs: 5000000,
              endUs: 6000000,
              text: '可移除旧自动字幕',
              styleId: 'default',
              speakerId: 'spk_c',
              manualFields: {},
            ),
          ],
          asrCandidates: const [
            // manual_anchor omitted by ASR -> must NOT be deleted!
            CaptionAsrCandidateCue(
              cueId: 'auto_neighbor',
              // ASR tries to shift startUs into manual_anchor [1000000, 2000000]
              startUs: 1800000,
              endUs: 3000000,
              text: '相邻自动字幕改写',
              styleId: 'default',
              speakerId: 'spk_b',
            ),
            CaptionAsrCandidateCue(
              cueId: 'new_colliding',
              startUs: 1500000,
              endUs: 2500000,
              text: '撞车新字幕',
              styleId: 'default',
              speakerId: 'spk_d',
            ),
          ],
          allowRemoveMissingUnprotected: true,
        );

        expect(plan.ready, isFalse);
        expect(plan.blockedManualDeleteCueIds, ['manual_anchor']);
        expect(
          plan.blockingIssues,
          contains('CAPTION_ASR_MANUAL_DELETE_BLOCKED:manual_anchor'),
        );
        expect(
          plan.overlapConflictPairs,
          containsAll([
            'auto_neighbor->manual_anchor',
            'new_colliding->manual_anchor',
          ]),
        );
        expect(
          plan.blockingIssues,
          contains('CAPTION_ASR_TIMING_COLLIDES_MANUAL:auto_neighbor->manual_anchor'),
        );
        expect(
          plan.blockingIssues,
          contains('CAPTION_ASR_TIMING_COLLIDES_MANUAL:new_colliding->manual_anchor'),
        );

        final anchor = plan.decisions.firstWhere(
          (d) => d.cueId == 'manual_anchor',
        );
        expect(anchor.action, CaptionAsrCueMergeAction.keepManualDeleteBlocked);
        expect(anchor.mergedText, '重要手改字幕');

        final neighbor = plan.decisions.firstWhere(
          (d) => d.cueId == 'auto_neighbor',
        );
        // Timing update rejected so original non-overlapping timing is kept.
        expect(neighbor.mergedStartUs, 2200000);
        expect(neighbor.mergedEndUs, 3000000);

        final stale = plan.decisions.firstWhere((d) => d.cueId == 'stale_auto');
        expect(stale.action, CaptionAsrCueMergeAction.removeUnprotectedAsrCue);
      },
    );

    test(
      'T3: fail-closed validation matrix rejects unknown manualFields, blank/duplicate cueIds, and bad time ranges',
      () {
        expect(
          () => planCaptionAsrFieldMerge(
            existingCues: const [
              CaptionAsrFieldCueSnapshot(
                cueId: 'c1',
                startUs: 0,
                endUs: 1000,
                text: 'hi',
                manualFields: {'unknown_field'},
              ),
            ],
            asrCandidates: const [],
          ),
          throwsArgumentError,
        );
        expect(
          () => planCaptionAsrFieldMerge(
            existingCues: const [
              CaptionAsrFieldCueSnapshot(
                cueId: '   ',
                startUs: 0,
                endUs: 1000,
                text: 'hi',
              ),
            ],
            asrCandidates: const [],
          ),
          throwsArgumentError,
        );
        expect(
          () => planCaptionAsrFieldMerge(
            existingCues: const [
              CaptionAsrFieldCueSnapshot(
                cueId: 'dup',
                startUs: 0,
                endUs: 1000,
                text: 'a',
              ),
              CaptionAsrFieldCueSnapshot(
                cueId: 'dup',
                startUs: 2000,
                endUs: 3000,
                text: 'b',
              ),
            ],
            asrCandidates: const [],
          ),
          throwsArgumentError,
        );
        expect(
          () => planCaptionAsrFieldMerge(
            existingCues: const [],
            asrCandidates: const [
              CaptionAsrCandidateCue(
                cueId: 'bad',
                startUs: -1,
                endUs: 1000,
                text: 'a',
              ),
            ],
          ),
          throwsArgumentError,
        );
        expect(
          () => planCaptionAsrFieldMerge(
            existingCues: const [],
            asrCandidates: const [
              CaptionAsrCandidateCue(
                cueId: 'bad2',
                startUs: 1000,
                endUs: 1000,
                text: 'a',
              ),
            ],
          ),
          throwsArgumentError,
        );
      },
    );
  });
}
