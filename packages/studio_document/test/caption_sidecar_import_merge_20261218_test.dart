import 'dart:convert';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

import 'caption_source_anchor_test.dart' as src;
import 'multi_move_test.dart' as move;

ProjectDocument _baseProject({
  List<CaptionCue> captions = const <CaptionCue>[],
  bool lockCaptionTrack = false,
}) {
  final raw =
      jsonDecode(jsonEncode(src.linked().$1.toJson())) as Map<String, dynamic>;
  final tracks =
      (((raw['sequences'] as List).first as Map<String, dynamic>)['tracks']
              as List)
          .cast<Map<String, dynamic>>();
  String? capTrackId;
  for (final t in tracks) {
    if (t['kind'] == 'caption') {
      t['locked'] = lockCaptionTrack;
      capTrackId = t['id'] as String;
      break;
    }
  }
  if (capTrackId == null) {
    capTrackId = 'cap-batch6-track';
    final template = Map<String, dynamic>.from(tracks.first);
    template['id'] = capTrackId;
    template['kind'] = 'caption';
    template['name'] = 'Captions';
    template['locked'] = lockCaptionTrack;
    template['muted'] = false;
    template['solo'] = false;
    template['order'] = tracks.length;
    template['items'] = <dynamic>[];
    tracks.add(template);
  }
  raw['captions'] = [for (final c in captions) c.toProjectJson(capTrackId)];
  return ProjectDocument.fromJson(raw);
}

void main() {
  group('Caption Batch 6: planCaptionSidecarImportMerge', () {
    test(
      'T1: replaceUnlocked preserves manualFields cues, drops unlocked cues, skips conflicting imports, and carries ASS warnings',
      () {
        final doc = _baseProject(
          captions: <CaptionCue>[
            CaptionCue(
              'cap_manual',
              TimeRange(Q.of(0), Q.of(8, 10)),
              '手工精修字幕',
              manualFields: const <String>{'text'},
            ),
            CaptionCue(
              'cap_auto_old',
              TimeRange(Q.of(1), Q.of(8, 10)),
              '旧自动字幕',
            ),
          ],
        );

        const assInput = '''
[Script Info]
ScriptType: v4.00+

[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Default,Noto Sans,36,&H00FFFFFF,&H000000FF,&H00000000,&H00000000,0,0,0,0,100,100,0,0,1,2,0,2,10,10,10,1

[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
Dialogue: 0,0:00:00.20,0:00:00.70,Default,,0,0,0,,{\\b1}冲突导入字幕
Dialogue: 0,0:00:01.10,0:00:01.90,Default,,0,0,0,,مرحبا 🎉\\N第二行
''';

        final plan = planCaptionSidecarImportMerge(
          doc,
          CaptionFormat.ass,
          assInput,
          mode: CaptionSidecarImportMergeMode.replaceUnlocked,
        );

        expect(plan.ok, isTrue);
        expect(plan.blockingIssues, isEmpty);
        expect(plan.preservedManualCueIds, equals(<String>['cap_manual']));
        expect(plan.droppedUnlockedCueIds, equals(<String>['cap_auto_old']));
        expect(plan.skippedCueIds, hasLength(1));
        expect(plan.importedCueIds, hasLength(1));
        expect(plan.merged, isNotNull);
        expect(
          plan.merged!.cues.map((c) => c.id),
          containsAll(<String>['cap_manual', plan.importedCueIds.single]),
        );
        expect(
          plan.merged!.cues.firstWhere((c) => c.id == 'cap_manual').text,
          equals('手工精修字幕'),
        );
        expect(
          plan.warnings,
          containsAll(<String>[
            'ASS_OVERRIDE_DROPPED',
            '${kCaptionImportConflictingCuesSkippedPrefix}1',
          ]),
        );
        expect(plan.warningDescriptions, isNotEmpty);

        // Apply via edit algebra (undoable SetCaptions).
        final cmd = plan.toSetCaptions();
        expect(cmd.automatic, isTrue);
        final applied = move.change(doc, cmd);
        final appliedCaptions =
            (applied.toJson()['captions'] as List<dynamic>)
                .map((e) => CaptionCue.fromProjectJson(e as Map<String, dynamic>))
                .toList();
        expect(appliedCaptions, hasLength(2));
        expect(
          appliedCaptions.firstWhere((c) => c.id == 'cap_manual').text,
          equals('手工精修字幕'),
        );

        // Deterministic toJson().
        final json1 = jsonEncode(plan.toJson());
        final json2 = jsonEncode(
          planCaptionSidecarImportMerge(
            doc,
            CaptionFormat.ass,
            assInput,
            mode: CaptionSidecarImportMergeMode.replaceUnlocked,
          ).toJson(),
        );
        expect(json1, equals(json2));
      },
    );

    test(
      'T2: appendNonOverlapping appends only non-overlapping cues while strictNonOverlapping fails closed on any conflict',
      () {
        final doc = _baseProject(
          captions: <CaptionCue>[
            CaptionCue(
              'cap_existing',
              TimeRange(Q.of(0), Q.of(8, 10)),
              '既有字幕',
            ),
          ],
        );

        const srtInput = '''
1
00:00:00,400 --> 00:00:01,000
与既有重叠的条目

2
00:00:01,200 --> 00:00:01,900
无重叠新增条目
''';

        final appendPlan = planCaptionSidecarImportMerge(
          doc,
          CaptionFormat.srt,
          srtInput,
          mode: CaptionSidecarImportMergeMode.appendNonOverlapping,
        );
        expect(appendPlan.ok, isTrue);
        expect(appendPlan.droppedUnlockedCueIds, isEmpty);
        expect(appendPlan.skippedCueIds, hasLength(1));
        expect(appendPlan.importedCueIds, hasLength(1));
        expect(appendPlan.merged!.cues, hasLength(2));

        final strictPlan = planCaptionSidecarImportMerge(
          doc,
          CaptionFormat.srt,
          srtInput,
          mode: CaptionSidecarImportMergeMode.strictNonOverlapping,
        );
        expect(strictPlan.ok, isFalse);
        expect(strictPlan.merged, isNull);
        expect(
          strictPlan.blockingIssues.map((i) => i.code),
          contains('CAPTION_OVERLAP'),
        );
        expect(
          () => strictPlan.toSetCaptions(),
          throwsA(
            isA<StudioException>().having(
              (e) => e.code,
              'code',
              'CAPTION_IMPORT_MERGE_REFUSED',
            ),
          ),
        );
      },
    );

    test(
      'T3: fail-closed on locked caption track and on internal overlap in imported sidecar',
      () {
        const cleanSrt = '''
1
00:00:00,000 --> 00:00:01,500
你好世界
''';
        final lockedDoc = _baseProject(lockCaptionTrack: true);
        final lockedPlan = planCaptionSidecarImportMerge(
          lockedDoc,
          CaptionFormat.srt,
          cleanSrt,
        );
        expect(lockedPlan.ok, isFalse);
        expect(lockedPlan.merged, isNull);
        expect(
          lockedPlan.blockingIssues.map((i) => i.code),
          contains('CAPTION_TRACK_LOCKED'),
        );
        expect(
          () => lockedPlan.toSetCaptions(),
          throwsA(
            isA<StudioException>().having(
              (e) => e.code,
              'code',
              'CAPTION_IMPORT_MERGE_REFUSED',
            ),
          ),
        );

        const overlappingSrt = '''
1
00:00:00,000 --> 00:00:03,000
第一条

2
00:00:02,000 --> 00:00:04,000
内部重叠第二条
''';
        final unlockedDoc = _baseProject();
        final overlapPlan = planCaptionSidecarImportMerge(
          unlockedDoc,
          CaptionFormat.srt,
          overlappingSrt,
        );
        expect(overlapPlan.ok, isFalse);
        expect(overlapPlan.merged, isNull);
        expect(overlapPlan.importReport.internalOverlaps, isNotEmpty);
        expect(
          overlapPlan.blockingIssues.map((i) => i.code),
          contains('CAPTION_OVERLAP'),
        );
        expect(
          () => overlapPlan.toSetCaptions(),
          throwsA(
            isA<StudioException>().having(
              (e) => e.code,
              'code',
              'CAPTION_IMPORT_MERGE_REFUSED',
            ),
          ),
        );
      },
    );
  });
}
