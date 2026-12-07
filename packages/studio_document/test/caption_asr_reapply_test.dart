import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

import 'edit_algebra_test.dart' as algebra;
import 'multi_move_test.dart' as move;
import 'persistent_audio_test.dart' show avFixture;

Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

CaptionCue locked(String id, TimeRange range, String text) => CaptionCue(
  id,
  range,
  text,
  manualFields: const {'text', 'timing'},
);

CaptionCue auto(String id, TimeRange range, String text) =>
    CaptionCue(id, range, text);

void main() {
  test('appendNonOverlapping writes into a gap beside a hand-edited cue', () {
    final existing = CaptionStore([
      locked('hand', TimeRange(Q.of(0), Q.of(1)), 'Hand edited'),
      auto('old-auto', TimeRange(Q.of(3), Q.of(1)), 'old'),
    ]);
    final plan = CaptionAsrReapplyPlanner.planGraphs(
      existing: existing,
      proposed: [auto('asr-gap', TimeRange(Q.of(1), Q.of(1)), 'ASR gap')],
      mode: CaptionAsrReapplyMode.appendNonOverlapping,
    );
    expect(plan.ok, isTrue);
    expect(plan.merged!.cues.map((c) => c.id), [
      'hand',
      'asr-gap',
      'old-auto',
    ]);
    expect(plan.merged!.cues.singleWhere((c) => c.id == 'hand').text, 'Hand edited');
    expect(plan.coverageNotes, contains('preservedLocked'));
    expect(plan.coverageNotes, contains('appendedProposed'));
    expect(plan.appendedCueIds, ['asr-gap']);
  });

  test('replaceUnlocked drops unlocked cues, keeps hand-edits, takes non-overlapping proposed', () {
    final existing = CaptionStore([
      locked('hand', TimeRange(Q.of(0), Q.of(1)), 'Hand edited'),
      auto('old-auto', TimeRange(Q.of(2), Q.of(1)), 'stale ASR'),
    ]);
    final plan = CaptionAsrReapplyPlanner.plan(
      CaptionAsrReapplyRequest(
        existing: existing,
        proposed: [
          auto('new-auto', TimeRange(Q.of(2), Q.of(1)), 'fresh ASR'),
          auto('crush', TimeRange(Q.of(0), Q.of(1, 2)), 'nope'),
        ],
      ),
    );
    expect(plan.ok, isTrue);
    expect(plan.merged!.cues.map((c) => c.id), ['hand', 'new-auto']);
    expect(plan.merged!.cues.singleWhere((c) => c.id == 'hand').text, 'Hand edited');
    expect(plan.merged!.cues.singleWhere((c) => c.id == 'new-auto').text, 'fresh ASR');
    expect(plan.droppedUnlockedCueIds, ['old-auto']);
    expect(plan.skippedProposedCueIds, ['crush']);
    expect(plan.coverageNotes, containsAll(['preservedLocked', 'droppedUnlocked', 'skippedOverlappingLocked', 'replacedUnlocked']));
  });

  test('proposed overlapping only the hand-edit is skipped; store stays ok', () {
    final existing = CaptionStore([
      locked('hand', TimeRange(Q.of(0), Q.of(2)), 'Hand edited'),
    ]);
    final plan = CaptionAsrReapplyPlanner.planGraphs(
      existing: existing,
      proposed: [auto('asr', TimeRange(Q.of(1), Q.of(1)), 'clobber')],
      mode: CaptionAsrReapplyMode.appendNonOverlapping,
    );
    expect(plan.ok, isTrue);
    expect(plan.merged!.cues.single.id, 'hand');
    expect(plan.merged!.cues.single.text, 'Hand edited');
    expect(plan.appendedCueIds, isEmpty);
    expect(plan.skippedProposedCueIds, ['asr']);
    expect(plan.coverageNotes, contains('skippedOverlappingExisting'));
  });

  test('toSetCaptions(automatic) applies on a project without MANUAL_FIELD_LOCKED', () {
    var p = avFixture();
    final a = algebra.firstId(p);
    expect(a, isNotEmpty);
    p = move.change(
      p,
      SetCaptions(
        CaptionStore([
          locked('hand', TimeRange(Q.of(0), Q.of(1)), 'Hand edited'),
          auto('old', TimeRange(Q.of(2), Q.of(1)), 'old'),
        ]),
      ),
    );
    final existing = CaptionStore([
      for (final raw in p.toJson()['captions'] as List)
        CaptionCue.fromProjectJson(Map<String, dynamic>.from(raw as Map)),
    ]);
    final plan = CaptionAsrReapplyPlanner.planGraphs(
      existing: existing,
      proposed: [auto('fresh', TimeRange(Q.of(2), Q.of(1)), 'fresh')],
    );
    expect(plan.ok, isTrue);
    final next = move.change(p, plan.toSetCaptions());
    final texts = {
      for (final raw in next.toJson()['captions'] as List)
        raw['id'] as String: raw['text'] as String,
    };
    expect(texts['hand'], 'Hand edited');
    expect(texts['fresh'], 'fresh');
    expect(texts.containsKey('old'), isFalse);
    final handFields = Set<String>.from(
      (next.toJson()['captions'] as List)
          .cast<Map>()
          .singleWhere((c) => c['id'] == 'hand')['manualFields'] as List,
    );
    expect(handFields, containsAll(['text', 'timing']));
  });

  test('proposed self-overlap fails closed with null merged', () {
    final existing = CaptionStore([
      locked('hand', TimeRange(Q.of(0), Q.of(1)), 'Hand edited'),
    ]);
    final plan = CaptionAsrReapplyPlanner.planGraphs(
      existing: existing,
      proposed: [
        auto('a', TimeRange(Q.of(2), Q.of(2)), 'left'),
        auto('b', TimeRange(Q.of(3), Q.of(2)), 'right'),
      ],
    );
    expect(plan.ok, isFalse);
    expect(plan.merged, isNull);
    expect(plan.issues, contains('proposedSelfOverlap'));
    expect(() => plan.toSetCaptions(), code('CAPTION_ASR_REAPPLY_FAILED'));
  });

  test('proposed with manualFields is rejected and JSON schema keys stay stable', () {
    final existing = CaptionStore([
      locked('hand', TimeRange(Q.of(0), Q.of(1)), 'Hand edited'),
    ]);
    final plan = CaptionAsrReapplyPlanner.planGraphs(
      existing: existing,
      proposed: [
        CaptionCue(
          'bad',
          TimeRange(Q.of(2), Q.of(1)),
          'should not lock via proposal',
          manualFields: const {'text'},
        ),
        auto('ok', TimeRange(Q.of(3), Q.of(1)), 'ok'),
      ],
    );
    expect(plan.ok, isTrue);
    expect(plan.merged!.cues.map((c) => c.id), ['hand', 'ok']);
    expect(plan.skippedProposedCueIds, contains('bad'));
    expect(plan.coverageNotes, contains('rejectedProposedManualFields'));
    final json = plan.toJson();
    expect(json['schema'], 'studio.captionAsrReapply.v1');
    expect(json['ok'], isTrue);
    expect(json.keys.toList(), [
      'schema',
      'ok',
      'mode',
      'issues',
      'coverageNotes',
      'preservedLockedCueIds',
      'appendedCueIds',
      'skippedProposedCueIds',
      'droppedUnlockedCueIds',
      'mergedCueIds',
    ]);
  });

  test('appendNonOverlapping skips proposed ids that already exist', () {
    final existing = CaptionStore([
      auto('keep', TimeRange(Q.of(0), Q.of(1)), 'auto'),
    ]);
    final plan = CaptionAsrReapplyPlanner.planGraphs(
      existing: existing,
      proposed: [auto('keep', TimeRange(Q.of(2), Q.of(1)), 'dup id')],
      mode: CaptionAsrReapplyMode.appendNonOverlapping,
    );
    expect(plan.ok, isTrue);
    expect(plan.appendedCueIds, isEmpty);
    expect(plan.skippedProposedCueIds, ['keep']);
    expect(plan.coverageNotes, contains('skippedExistingId'));
    expect(plan.merged!.cues.single.text, 'auto');
  });
}
