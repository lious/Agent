import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/caption_asr_field_merge_planner.dart';
import 'package:studio_editor_ui/caption_asr_field_merge_strip.dart';

void main() {
  Widget wrap(Widget child) {
    return MaterialApp(
      home: Scaffold(
        backgroundColor: const Color(0xFF12151C),
        body: SingleChildScrollView(child: child),
      ),
    );
  }

  group('CaptionAsrFieldMergeStrip (Batch 15 TDD)', () {
    testWidgets(
      'T1: renders readiness badge, manual-protection counts, 4 honesty invariants, and per-cue decisions',
      (tester) async {
        final existing = <CaptionAsrFieldCueSnapshot>[
          const CaptionAsrFieldCueSnapshot(
            cueId: 'cue-1',
            startUs: 0,
            endUs: 2000000,
            text: '手改定稿文案',
            styleId: 'style-manual',
            speakerId: 'spk-1',
            manualFields: {'text', 'style'},
          ),
        ];
        final candidates = <CaptionAsrCandidateCue>[
          const CaptionAsrCandidateCue(
            cueId: 'cue-1',
            startUs: 0,
            endUs: 2100000,
            text: 'ASR 拟覆盖文案',
            styleId: 'style-asr',
            speakerId: 'spk-2',
          ),
          const CaptionAsrCandidateCue(
            cueId: 'cue-2',
            startUs: 2200000,
            endUs: 4000000,
            text: '新增 ASR 字幕句',
          ),
        ];

        CaptionAsrFieldMergePlan? latestPlan;
        await tester.pumpWidget(
          wrap(
            CaptionAsrFieldMergeStrip(
              existingCues: existing,
              asrCandidates: candidates,
              onPlanComputed: (p) => latestPlan = p,
            ),
          ),
        );

        expect(latestPlan, isNotNull);
        expect(latestPlan!.ready, isTrue);
        expect(latestPlan!.protectedManualFieldCount, 2);
        expect(latestPlan!.blockedOverrideCount, 2);
        expect(find.byKey(const Key('caption_asr_merge_status_badge')), findsOneWidget);
        expect(find.textContaining('就绪'), findsWidgets);
        expect(find.textContaining('ASR 绝不覆盖手改'), findsOneWidget);
        expect(find.textContaining('绝不烧录字幕'), findsOneWidget);
        expect(find.textContaining('不宣称任意 ASS 无损'), findsOneWidget);
        expect(find.textContaining('仅云端 Linux 验证'), findsOneWidget);
        expect(find.textContaining('cue-1'), findsWidgets);
        expect(find.textContaining('cue-2'), findsWidgets);
        expect(find.textContaining('受保护手改字段：2'), findsOneWidget);
        expect(find.textContaining('拦截覆盖：2'), findsOneWidget);
      },
    );

    testWidgets(
      'T2: inline >=48x48dp policy toggle switches allowRemoveMissingUnprotected while keeping manual delete blocked',
      (tester) async {
        final existing = <CaptionAsrFieldCueSnapshot>[
          const CaptionAsrFieldCueSnapshot(
            cueId: 'cue-manual',
            startUs: 0,
            endUs: 1500000,
            text: '手改保留句',
            manualFields: {'text'},
          ),
          const CaptionAsrFieldCueSnapshot(
            cueId: 'cue-unprotected',
            startUs: 2000000,
            endUs: 3500000,
            text: '旧未保护句',
          ),
        ];

        CaptionAsrFieldMergePlan? latestPlan;
        await tester.pumpWidget(
          wrap(
            CaptionAsrFieldMergeStrip(
              existingCues: existing,
              asrCandidates: const [],
              onPlanComputed: (p) => latestPlan = p,
            ),
          ),
        );

        final toggleFinder = find.byKey(
          const Key('caption_asr_toggle_remove_missing_unprotected'),
        );
        expect(toggleFinder, findsOneWidget);
        final toggleSize = tester.getSize(toggleFinder);
        expect(toggleSize.width, greaterThanOrEqualTo(48));
        expect(toggleSize.height, greaterThanOrEqualTo(48));

        // Default false: neither cue removed.
        expect(latestPlan!.blockedManualDeleteCueIds, isEmpty);

        await tester.tap(toggleFinder);
        await tester.pump();

        // When enabled: unprotected cue is removed, manual-protected cue is blocked from deletion.
        expect(latestPlan!.blockedManualDeleteCueIds, ['cue-manual']);
        expect(find.textContaining('cue-manual'), findsWidgets);
        expect(find.textContaining('拦截手改删除'), findsOneWidget);
        expect(find.textContaining('removeUnprotectedAsrCue'), findsOneWidget);
      },
    );

    testWidgets(
      'T3: invalid duplicate cueId fails closed with inline error card without uncaught exception',
      (tester) async {
        final invalidExisting = <CaptionAsrFieldCueSnapshot>[
          const CaptionAsrFieldCueSnapshot(
            cueId: 'dup-cue',
            startUs: 0,
            endUs: 1000000,
            text: 'A',
          ),
          const CaptionAsrFieldCueSnapshot(
            cueId: 'dup-cue',
            startUs: 1000000,
            endUs: 2000000,
            text: 'B',
          ),
        ];

        await tester.pumpWidget(
          wrap(
            CaptionAsrFieldMergeStrip(
              existingCues: invalidExisting,
              asrCandidates: const [],
            ),
          ),
        );

        expect(
          find.byKey(const Key('caption_asr_merge_error_card')),
          findsOneWidget,
        );
        expect(find.textContaining('输入校验失败'), findsOneWidget);
      },
    );
  });
}
