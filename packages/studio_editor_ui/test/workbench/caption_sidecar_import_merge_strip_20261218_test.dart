import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_sidecar_import_merge_strip.dart';

doc.ProjectDocument _projectWithManualAndUnlockedCaptions({
  bool lockedTrack = false,
}) {
  final raw =
      jsonDecode(
            jsonEncode(
              doc.ProjectDocument.empty(
                projectId: 'proj-caption-b8',
                namespace: Namespace('studio', 'local', 'test'),
                title: '字幕安全合并测试工程',
              ).toJson(),
            ),
          )
          as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  final tracks = (seq['tracks'] as List).cast<Map<String, dynamic>>();
  String? capTrackId;
  for (final t in tracks) {
    if (t['kind'] == 'caption') {
      t['locked'] = lockedTrack;
      capTrackId = t['id'] as String;
      break;
    }
  }
  if (capTrackId == null) {
    capTrackId = 'track-cap-b8';
    tracks.add(<String, dynamic>{
      'id': capTrackId,
      'sequenceId': seq['id'],
      'kind': 'caption',
      'name': 'Captions',
      'locked': lockedTrack,
      'syncLock': false,
      'targeted': false,
      'busId': null,
      'muted': false,
      'solo': false,
      'order': tracks.length,
      'items': <dynamic>[],
    });
  }
  seq['duration'] = doc.Q.of(5).toJson();
  raw['captions'] = <dynamic>[
    doc.CaptionCue(
      'cue-manual-1',
      doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
      '用户手改字幕',
      manualFields: const {'text'},
    ).toProjectJson(capTrackId),
    doc.CaptionCue(
      'cue-auto-1',
      doc.TimeRange(doc.Q.of(3), doc.Q.of(2)),
      '旧未锁定字幕',
    ).toProjectJson(capTrackId),
  ];
  return doc.ProjectDocument.fromJson(raw);
}

const _sampleSrtWithManualOverlapAndNewCue = '''1
00:00:00,500 --> 00:00:01,500
冲突导入条目

2
00:00:06,000 --> 00:00:08,000
新增无重叠字幕
''';

void main() {
  testWidgets(
    'T1: switches all three merge modes, renders four count chips, and enables apply with valid SetCaptions when merge is ready',
    (tester) async {
      doc.CaptionSidecarImportMergePlan? appliedPlan;
      final project = _projectWithManualAndUnlockedCaptions();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: CaptionSidecarImportMergeStrip(
                document: project,
                initialFormat: doc.CaptionFormat.srt,
                initialText: _sampleSrtWithManualOverlapAndNewCue,
                onApplyMergePlan: (plan) {
                  appliedPlan = plan;
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Default mode: replaceUnlocked -> preserves manual cue, drops unlocked cue, skips conflicting cue, imports non-overlapping cue.
      expect(find.text('可安全合并'), findsOneWidget);
      expect(find.byKey(const Key('caption-merge-count-imported')), findsOneWidget);
      expect(find.byKey(const Key('caption-merge-count-preserved')), findsOneWidget);
      expect(find.byKey(const Key('caption-merge-count-skipped')), findsOneWidget);
      expect(find.byKey(const Key('caption-merge-count-dropped')), findsOneWidget);
      expect(find.textContaining('新增 1'), findsOneWidget);
      expect(find.textContaining('保留手改 1'), findsOneWidget);
      expect(find.textContaining('跳过冲突 1'), findsOneWidget);
      expect(find.textContaining('替换未锁定 1'), findsOneWidget);

      // Tap apply and verify toSetCaptions() succeeds with automatic: true.
      final applyButton = find.byKey(const Key('caption-merge-apply-button'));
      expect(tester.widget<FilledButton>(applyButton).onPressed, isNotNull);
      await tester.ensureVisible(applyButton);
      await tester.tap(applyButton);
      await tester.pumpAndSettle();

      expect(appliedPlan, isNotNull);
      expect(appliedPlan!.ok, isTrue);
      final cmd = appliedPlan!.toSetCaptions();
      expect(cmd.automatic, isTrue);

      // Switch to appendNonOverlapping -> existing unlocked cue is kept (dropped = 0).
      await tester.tap(find.byKey(const Key('caption-merge-mode-appendNonOverlapping')));
      await tester.pumpAndSettle();
      expect(find.text('可安全合并'), findsOneWidget);
      expect(find.textContaining('替换未锁定 0'), findsOneWidget);

      // Switch to strictNonOverlapping -> fails closed because cue 1 overlaps manual cue.
      await tester.tap(find.byKey(const Key('caption-merge-mode-strictNonOverlapping')));
      await tester.pumpAndSettle();
      expect(find.text('已阻断 fail-closed'), findsOneWidget);
      expect(tester.widget<FilledButton>(applyButton).onPressed, isNull);
    },
  );

  testWidgets(
    'T2: locked caption track or internal overlap fails closed, lists blocking issues, and keeps apply disabled',
    (tester) async {
      doc.CaptionSidecarImportMergePlan? appliedPlan;
      final lockedProject = _projectWithManualAndUnlockedCaptions(
        lockedTrack: true,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: CaptionSidecarImportMergeStrip(
                document: lockedProject,
                initialFormat: doc.CaptionFormat.srt,
                initialText: '''1
00:00:06,000 --> 00:00:08,000
安全新字幕
''',
                onApplyMergePlan: (plan) {
                  appliedPlan = plan;
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('已阻断 fail-closed'), findsOneWidget);
      expect(find.byKey(const Key('caption-merge-blocking-list')), findsOneWidget);
      final applyButton = find.byKey(const Key('caption-merge-apply-button'));
      expect(tester.widget<FilledButton>(applyButton).onPressed, isNull);
      expect(appliedPlan, isNull);
    },
  );

  testWidgets(
    'T3: all interactive controls meet >=48x48dp touch target, render inline with zero dialogs, and keep no-burn-in notice visible',
    (tester) async {
      final project = _projectWithManualAndUnlockedCaptions();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: CaptionSidecarImportMergeStrip(
                document: project,
                initialFormat: doc.CaptionFormat.srt,
                initialText: _sampleSrtWithManualOverlapAndNewCue,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final keys = <Key>[
        const Key('caption-merge-format-srt'),
        const Key('caption-merge-format-vtt'),
        const Key('caption-merge-format-ass'),
        const Key('caption-merge-mode-replaceUnlocked'),
        const Key('caption-merge-mode-appendNonOverlapping'),
        const Key('caption-merge-mode-strictNonOverlapping'),
        const Key('caption-merge-run-button'),
        const Key('caption-merge-apply-button'),
      ];
      for (final key in keys) {
        final size = tester.getSize(find.byKey(key));
        expect(size.width, greaterThanOrEqualTo(48.0), reason: '$key width < 48dp');
        expect(size.height, greaterThanOrEqualTo(48.0), reason: '$key height < 48dp');
      }

      // Zero modals / dialogs.
      expect(find.byType(Dialog), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
      // Honest no-burn-in & no-host-callback notice.
      expect(find.textContaining('绝不烧录'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byKey(const Key('caption-merge-apply-button'))).onPressed,
        isNull,
      );
    },
  );
}
