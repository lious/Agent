import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/caption_asr_field_merge_planner.dart';
import 'package:studio_editor_ui/caption_asr_field_merge_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

void main() {
  Widget host(Widget child) {
    return MaterialApp(
      home: Scaffold(
        backgroundColor: const Color(EditingBayTokens.canvas),
        body: SingleChildScrollView(child: child),
      ),
    );
  }

  const manualCue = CaptionAsrFieldCueSnapshot(
    cueId: 'cue-1',
    startUs: 0,
    endUs: 2000000,
    text: '手改定稿文案',
    styleId: 'style-manual',
    speakerId: 'spk-1',
    manualFields: {'text', 'style'},
  );

  const overridingCandidate = CaptionAsrCandidateCue(
    cueId: 'cue-1',
    startUs: 0,
    endUs: 2100000,
    text: 'ASR 拟覆盖文案',
    styleId: 'style-asr',
    speakerId: 'spk-2',
  );

  const cleanCandidate = CaptionAsrCandidateCue(
    cueId: 'cue-2',
    startUs: 2200000,
    endUs: 4000000,
    text: '新增 ASR 字幕句',
  );

  group('Slice C27: CaptionAsrFieldMergeStrip CapCut polish', () {
    testWidgets(
      'T1: preserves legacy Keys, renders 5-state liveRegion statusBadgeKey & Fail-Closed hides copySummaryKey',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          // Verify public static Key aliases match legacy Key strings exactly.
          expect(
            CaptionAsrFieldMergeStrip.statusBadgeKey,
            const Key('caption_asr_merge_status_badge'),
          );
          expect(
            CaptionAsrFieldMergeStrip.errorCardKey,
            const Key('caption_asr_merge_error_card'),
          );
          expect(
            CaptionAsrFieldMergeStrip.toggleRemoveMissingKey,
            const Key('caption_asr_toggle_remove_missing_unprotected'),
          );
          expect(
            CaptionAsrFieldMergeStrip.copySummaryKey,
            const Key('caption_asr_copy_summary_button'),
          );
          expect(
            CaptionAsrFieldMergeStrip.copiedBadgeKey,
            const Key('caption_asr_copied_badge'),
          );
          expect(
            CaptionAsrFieldMergeStrip.filterAllKey,
            const Key('caption_asr_filter_all'),
          );
          expect(
            CaptionAsrFieldMergeStrip.filterProtectedKey,
            const Key('caption_asr_filter_protected'),
          );
          expect(
            CaptionAsrFieldMergeStrip.filterAppliedKey,
            const Key('caption_asr_filter_applied'),
          );
          expect(
            CaptionAsrFieldMergeStrip.filterEmptyKey,
            const Key('caption_asr_filter_empty'),
          );

          // State 1: Input validation error (Fail-Closed) renders statusBadgeKey & hides copySummaryKey.
          await tester.pumpWidget(
            host(
              const CaptionAsrFieldMergeStrip(
                existingCues: [
                  CaptionAsrFieldCueSnapshot(
                    cueId: 'dup-cue',
                    startUs: 0,
                    endUs: 1000000,
                    text: 'A',
                  ),
                  CaptionAsrFieldCueSnapshot(
                    cueId: 'dup-cue',
                    startUs: 1000000,
                    endUs: 2000000,
                    text: 'B',
                  ),
                ],
                asrCandidates: [],
              ),
            ),
          );
          expect(
            find.byKey(CaptionAsrFieldMergeStrip.errorCardKey),
            findsOneWidget,
          );
          expect(
            find.byKey(CaptionAsrFieldMergeStrip.statusBadgeKey),
            findsOneWidget,
          );
          expect(find.text('校验失败（Fail-Closed）'), findsOneWidget);
          expect(
            find.byKey(CaptionAsrFieldMergeStrip.copySummaryKey),
            findsNothing,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(CaptionAsrFieldMergeStrip.statusBadgeKey),
                )
                .flagsCollection
                .isLiveRegion,
            isTrue,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(CaptionAsrFieldMergeStrip.errorCardKey),
                )
                .flagsCollection
                .isLiveRegion,
            isTrue,
          );

          // State 2: Blocking issues (!plan.ready) -> 存在阻断（未放行）
          await tester.pumpWidget(
            host(
              const CaptionAsrFieldMergeStrip(
                existingCues: [manualCue],
                asrCandidates: [],
                initialAllowRemoveMissingUnprotected: true,
              ),
            ),
          );
          expect(find.text('存在阻断（未放行）'), findsOneWidget);
          expect(
            tester
                .getSemantics(
                  find.byKey(CaptionAsrFieldMergeStrip.statusBadgeKey),
                )
                .flagsCollection
                .isLiveRegion,
            isTrue,
          );

          // State 3: Ready + blocked override -> 就绪（手改受保护 · 已拦截覆盖）
          await tester.pumpWidget(
            host(
              const CaptionAsrFieldMergeStrip(
                existingCues: [manualCue],
                asrCandidates: [overridingCandidate, cleanCandidate],
              ),
            ),
          );
          expect(find.text('就绪（手改受保护 · 已拦截覆盖）'), findsOneWidget);
          expect(
            tester
                .getSemantics(
                  find.byKey(CaptionAsrFieldMergeStrip.statusBadgeKey),
                )
                .flagsCollection
                .isLiveRegion,
            isTrue,
          );

          // State 4: Ready + decisions without blocked override -> 就绪（手改受保护）
          await tester.pumpWidget(
            host(
              const CaptionAsrFieldMergeStrip(
                existingCues: [],
                asrCandidates: [cleanCandidate],
              ),
            ),
          );
          expect(find.text('就绪（手改受保护）'), findsOneWidget);
          expect(
            tester
                .getSemantics(
                  find.byKey(CaptionAsrFieldMergeStrip.statusBadgeKey),
                )
                .flagsCollection
                .isLiveRegion,
            isTrue,
          );

          // State 5: Ready + empty decisions -> 就绪（空载无字幕）
          await tester.pumpWidget(
            host(
              const CaptionAsrFieldMergeStrip(
                existingCues: [],
                asrCandidates: [],
              ),
            ),
          );
          expect(find.text('就绪（空载无字幕）'), findsOneWidget);
          expect(
            tester
                .getSemantics(
                  find.byKey(CaptionAsrFieldMergeStrip.statusBadgeKey),
                )
                .flagsCollection
                .isLiveRegion,
            isTrue,
          );
        } finally {
          semantics.dispose();
        }
      },
    );

    testWidgets(
      'T2: exposes MergeSemantics + Semantics(button, selected) on all 5 buttons & clickable decision cards, plus liveRegion banners',
      (tester) async {
        final semantics = tester.ensureSemantics();
        String? clipboardPayload;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
              if (call.method == 'Clipboard.setData') {
                final args = call.arguments as Map<Object?, Object?>;
                clipboardPayload = args['text'] as String?;
              }
              return null;
            });

        try {
          String? tappedCue;
          await tester.pumpWidget(
            host(
              CaptionAsrFieldMergeStrip(
                existingCues: const [manualCue],
                asrCandidates: const [overridingCandidate, cleanCandidate],
                onSelectCueId: (id) => tappedCue = id,
              ),
            ),
          );

          void expectButtonSelected(Key key, bool expectedSelected) {
            final node = tester.getSemantics(find.byKey(key));
            expect(
              node.flagsCollection.isButton,
              isTrue,
              reason: '$key must expose Semantics button role',
            );
            expect(
              node.flagsCollection.isSelected,
              expectedSelected ? Tristate.isTrue : Tristate.isFalse,
              reason: '$key selected state mismatch',
            );
          }

          // Initial states.
          expectButtonSelected(
            CaptionAsrFieldMergeStrip.toggleRemoveMissingKey,
            false,
          );
          expectButtonSelected(CaptionAsrFieldMergeStrip.copySummaryKey, false);
          expectButtonSelected(CaptionAsrFieldMergeStrip.filterAllKey, true);
          expectButtonSelected(
            CaptionAsrFieldMergeStrip.filterProtectedKey,
            false,
          );
          expectButtonSelected(
            CaptionAsrFieldMergeStrip.filterAppliedKey,
            false,
          );
          expectButtonSelected(const Key('caption_asr_decision_cue-1'), false);

          // Tap policy toggle -> selected becomes true.
          await tester.tap(
            find.byKey(CaptionAsrFieldMergeStrip.toggleRemoveMissingKey),
          );
          await tester.pump();
          expectButtonSelected(
            CaptionAsrFieldMergeStrip.toggleRemoveMissingKey,
            true,
          );

          // Tap filterProtectedKey -> selected flips.
          await tester.tap(
            find.byKey(CaptionAsrFieldMergeStrip.filterProtectedKey),
          );
          await tester.pump();
          expectButtonSelected(CaptionAsrFieldMergeStrip.filterAllKey, false);
          expectButtonSelected(
            CaptionAsrFieldMergeStrip.filterProtectedKey,
            true,
          );

          // Tap filterAppliedKey -> selected flips.
          await tester.tap(
            find.byKey(CaptionAsrFieldMergeStrip.filterAppliedKey),
          );
          await tester.pump();
          expectButtonSelected(
            CaptionAsrFieldMergeStrip.filterProtectedKey,
            false,
          );
          expectButtonSelected(
            CaptionAsrFieldMergeStrip.filterAppliedKey,
            true,
          );

          // Tap decision card cue-2 -> selected becomes true and callback fires.
          await tester.tap(find.byKey(const Key('caption_asr_decision_cue-2')));
          await tester.pump();
          expect(tappedCue, 'cue-2');
          expectButtonSelected(const Key('caption_asr_decision_cue-2'), true);

          // Tap copySummaryKey -> selected becomes true & copiedBadgeKey is liveRegion.
          await tester.tap(
            find.byKey(CaptionAsrFieldMergeStrip.copySummaryKey),
          );
          await tester.pump();
          expect(clipboardPayload, isNotNull);
          expectButtonSelected(CaptionAsrFieldMergeStrip.copySummaryKey, true);
          expect(
            tester
                .getSemantics(
                  find.byKey(CaptionAsrFieldMergeStrip.copiedBadgeKey),
                )
                .flagsCollection
                .isLiveRegion,
            isTrue,
          );

          // Switch to a blocking case to verify blocked-delete banner, blocking banner, and filterEmptyKey liveRegion.
          await tester.pumpWidget(
            host(
              const CaptionAsrFieldMergeStrip(
                existingCues: [manualCue],
                asrCandidates: [],
                initialAllowRemoveMissingUnprotected: true,
              ),
            ),
          );
          expect(
            tester
                .getSemantics(find.textContaining('拦截手改删除：'))
                .flagsCollection
                .isLiveRegion,
            isTrue,
          );
          expect(
            tester
                .getSemantics(find.textContaining('阻断项：'))
                .flagsCollection
                .isLiveRegion,
            isTrue,
          );

          // Filter to applied-only -> empty banner is liveRegion.
          await tester.tap(
            find.byKey(CaptionAsrFieldMergeStrip.filterAppliedKey),
          );
          await tester.pump();
          expect(
            find.byKey(CaptionAsrFieldMergeStrip.filterEmptyKey),
            findsOneWidget,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(CaptionAsrFieldMergeStrip.filterEmptyKey),
                )
                .flagsCollection
                .isLiveRegion,
            isTrue,
          );
        } finally {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
          semantics.dispose();
        }
      },
    );

    testWidgets(
      'T3: zero-clock deterministic summary includes 6 permanentHonestyLocks, triggers onSummaryCopied & auto-resets via all 4 routes without Timer',
      (tester) async {
        String? clipboardPayload;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
              if (call.method == 'Clipboard.setData') {
                final args = call.arguments as Map<Object?, Object?>;
                clipboardPayload = args['text'] as String?;
              }
              return null;
            });

        try {
          final plan = planCaptionAsrFieldMerge(
            existingCues: const [manualCue],
            asrCandidates: const [overridingCandidate, cleanCandidate],
          );
          final s1 = CaptionAsrFieldMergeStrip.buildDeterministicSummaryText(
            plan,
          );
          final s2 = CaptionAsrFieldMergeStrip.buildDeterministicSummaryText(
            plan,
          );
          expect(s1, s2);
          expect(s1, contains('schema: studio.captionAsrFieldMergePlan.v1'));
          expect(s1, contains('asrNeverOverwritesManual: true'));
          expect(s1, contains('neverBurnsInCaptions: true'));
          expect(s1, contains('arbitraryAssLosslessClaimed: false'));
          expect(s1, contains('verifiedOnLinuxOnly: true'));
          for (final lock in CaptionAsrFieldMergeStrip.permanentHonestyLocks) {
            expect(s1, contains(lock));
          }

          final copiedSummaries = <String>[];
          await tester.pumpWidget(
            host(
              CaptionAsrFieldMergeStrip(
                existingCues: const [manualCue],
                asrCandidates: const [overridingCandidate, cleanCandidate],
                onSelectCueId: (_) {},
                onSummaryCopied: copiedSummaries.add,
              ),
            ),
          );

          Future<void> copyAndVerify() async {
            await tester.tap(
              find.byKey(CaptionAsrFieldMergeStrip.copySummaryKey),
            );
            await tester.pump();
            expect(
              find.byKey(CaptionAsrFieldMergeStrip.copiedBadgeKey),
              findsOneWidget,
            );
            expect(clipboardPayload, s1);
          }

          // Route 1: switching filter chip resets copied badge immediately.
          await copyAndVerify();
          expect(copiedSummaries.length, 1);
          expect(copiedSummaries.last, s1);
          await tester.tap(
            find.byKey(CaptionAsrFieldMergeStrip.filterProtectedKey),
          );
          await tester.pump();
          expect(
            find.byKey(CaptionAsrFieldMergeStrip.copiedBadgeKey),
            findsNothing,
          );

          // Route 2: tapping a decision card resets copied badge immediately.
          await copyAndVerify();
          await tester.tap(find.byKey(const Key('caption_asr_decision_cue-1')));
          await tester.pump();
          expect(
            find.byKey(CaptionAsrFieldMergeStrip.copiedBadgeKey),
            findsNothing,
          );

          // Route 3: toggling missing-unprotected removal policy resets copied badge immediately.
          await copyAndVerify();
          await tester.tap(
            find.byKey(CaptionAsrFieldMergeStrip.toggleRemoveMissingKey),
          );
          await tester.pump();
          expect(
            find.byKey(CaptionAsrFieldMergeStrip.copiedBadgeKey),
            findsNothing,
          );

          // Route 4: didUpdateWidget with new input resets copied badge immediately.
          await copyAndVerify();
          await tester.pumpWidget(
            host(
              CaptionAsrFieldMergeStrip(
                existingCues: const [manualCue],
                asrCandidates: const [cleanCandidate],
                onSelectCueId: (_) {},
                onSummaryCopied: copiedSummaries.add,
              ),
            ),
          );
          expect(
            find.byKey(CaptionAsrFieldMergeStrip.copiedBadgeKey),
            findsNothing,
          );
        } finally {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        }
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow & >=48x48dp touch targets across 1280x800, 390x844, 844x390',
      (tester) async {
        const viewports = <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ];

        for (final size in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            host(
              CaptionAsrFieldMergeStrip(
                existingCues: const [manualCue],
                asrCandidates: const [overridingCandidate, cleanCandidate],
                onSelectCueId: (_) {},
              ),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);

          for (final key in <Key>[
            CaptionAsrFieldMergeStrip.toggleRemoveMissingKey,
            CaptionAsrFieldMergeStrip.copySummaryKey,
            CaptionAsrFieldMergeStrip.filterAllKey,
            CaptionAsrFieldMergeStrip.filterProtectedKey,
            CaptionAsrFieldMergeStrip.filterAppliedKey,
            const Key('caption_asr_decision_cue-1'),
            const Key('caption_asr_decision_cue-2'),
          ]) {
            final box = tester.getSize(find.byKey(key));
            expect(
              box.width,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$key width < 48dp on $size',
            );
            expect(
              box.height,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$key height < 48dp on $size',
            );
          }
        }
      },
    );

    test(
      'T5: static Web-safe, redline & 6 permanentHonestyLocks guard on caption_asr_field_merge_strip.dart',
      () {
        expect(CaptionAsrFieldMergeStrip.permanentHonestyLocks, const <String>[
          'asrNeverOverwritesManual=true',
          'burnInToMp4OrPreview=false',
          'arbitraryAssLosslessClaimed=false',
          'verifiedOnCloudLinuxOnly=true',
          'sixPlatformVerified=false',
          'previewExportConsistent=false',
        ]);

        final file = File('lib/caption_asr_field_merge_strip.dart');
        expect(file.existsSync(), isTrue);
        final codeLines = file
            .readAsLinesSync()
            .where((line) => !line.trimLeft().startsWith('//'))
            .join('\n');

        const forbidden = <String>[
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'package:studio_sdk/studio_sdk.dart',
          'Color(0x',
          'showDialog',
          'AlertDialog',
          'SimpleDialog',
          'Dialog(',
          'showModalBottomSheet',
          'DateTime.now',
          'Timer.',
          'CaptionStore',
        ];
        for (final token in forbidden) {
          expect(
            codeLines,
            isNot(contains(token)),
            reason: 'Forbidden token found in lib/caption_asr_field_merge_strip.dart: $token',
          );
        }
      },
    );
  });
}
