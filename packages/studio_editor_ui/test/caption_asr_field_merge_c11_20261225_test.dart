import 'dart:io';

import 'package:flutter/services.dart';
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

  List<CaptionAsrFieldCueSnapshot> sampleExisting() => const [
    CaptionAsrFieldCueSnapshot(
      cueId: 'cue-1',
      startUs: 0,
      endUs: 2000000,
      text: '手改定稿文案',
      styleId: 'style-manual',
      speakerId: 'spk-1',
      manualFields: {'text', 'style'},
    ),
  ];

  List<CaptionAsrCandidateCue> sampleCandidates() => const [
    CaptionAsrCandidateCue(
      cueId: 'cue-1',
      startUs: 0,
      endUs: 2100000,
      text: 'ASR 拟覆盖文案',
      styleId: 'style-asr',
      speakerId: 'spk-2',
    ),
    CaptionAsrCandidateCue(
      cueId: 'cue-2',
      startUs: 2200000,
      endUs: 4000000,
      text: '新增 ASR 字幕句',
    ),
  ];

  group('Slice C11: CaptionAsrFieldMergeStrip filter, jump callback & copy', () {
    testWidgets(
      'T1: filter chips toggle all / protected / applied decisions and render empty-state inline',
      (tester) async {
        await tester.pumpWidget(
          wrap(
            CaptionAsrFieldMergeStrip(
              existingCues: sampleExisting(),
              asrCandidates: sampleCandidates(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('caption_asr_filter_all')), findsOneWidget);
        expect(
          find.byKey(const Key('caption_asr_filter_protected')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('caption_asr_filter_applied')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('caption_asr_decision_cue-1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('caption_asr_decision_cue-2')),
          findsOneWidget,
        );

        await tester.ensureVisible(
          find.byKey(const Key('caption_asr_filter_protected')),
        );
        await tester.tap(find.byKey(const Key('caption_asr_filter_protected')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('caption_asr_decision_cue-1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('caption_asr_decision_cue-2')),
          findsNothing,
        );

        await tester.ensureVisible(
          find.byKey(const Key('caption_asr_filter_applied')),
        );
        await tester.tap(find.byKey(const Key('caption_asr_filter_applied')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('caption_asr_decision_cue-1')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('caption_asr_decision_cue-2')),
          findsOneWidget,
        );

        // Empty filter state when all cues are protected-only (no pure applied-only cue).
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          wrap(
            CaptionAsrFieldMergeStrip(
              existingCues: sampleExisting(),
              asrCandidates: const [
                CaptionAsrCandidateCue(
                  cueId: 'cue-1',
                  startUs: 0,
                  endUs: 2000000,
                  text: 'ASR 拟覆盖文案',
                  styleId: 'style-asr',
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('caption_asr_filter_applied')),
        );
        await tester.tap(find.byKey(const Key('caption_asr_filter_applied')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('caption_asr_filter_empty')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T2: per-cue tap invokes onSelectCueId with exact cueId and stays backwards-compatible when omitted',
      (tester) async {
        final selected = <String>[];
        await tester.pumpWidget(
          wrap(
            CaptionAsrFieldMergeStrip(
              existingCues: sampleExisting(),
              asrCandidates: sampleCandidates(),
              onSelectCueId: selected.add,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('caption_asr_decision_cue-2')),
        );
        await tester.tap(find.byKey(const Key('caption_asr_decision_cue-2')));
        await tester.pumpAndSettle();
        expect(selected, ['cue-2']);

        await tester.ensureVisible(
          find.byKey(const Key('caption_asr_decision_cue-1')),
        );
        await tester.tap(find.byKey(const Key('caption_asr_decision_cue-1')));
        await tester.pumpAndSettle();
        expect(selected, ['cue-2', 'cue-1']);

        // Backwards-compatible when onSelectCueId is null.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          wrap(
            CaptionAsrFieldMergeStrip(
              existingCues: sampleExisting(),
              asrCandidates: sampleCandidates(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('caption_asr_decision_cue-1')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T3: deterministic summary copy writes Clipboard, shows inline badge, preserves 4 honesty invariants, zero dialogs',
      (tester) async {
        String? copiedText;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
              if (call.method == 'Clipboard.setData') {
                final args = call.arguments as Map<dynamic, dynamic>;
                copiedText = args['text'] as String?;
              }
              return null;
            });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        CaptionAsrFieldMergePlan? computedPlan;
        await tester.pumpWidget(
          wrap(
            CaptionAsrFieldMergeStrip(
              existingCues: sampleExisting(),
              asrCandidates: sampleCandidates(),
              onPlanComputed: (p) => computedPlan = p,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(computedPlan, isNotNull);
        final summary1 = CaptionAsrFieldMergeStrip.buildDeterministicSummaryText(
          computedPlan!,
        );
        final summary2 = CaptionAsrFieldMergeStrip.buildDeterministicSummaryText(
          computedPlan!,
        );
        expect(summary1, summary2);
        expect(summary1, contains('asrNeverOverwritesManual: true'));
        expect(summary1, contains('neverBurnsInCaptions: true'));
        expect(summary1, contains('arbitraryAssLosslessClaimed: false'));
        expect(summary1, contains('verifiedOnLinuxOnly: true'));

        expect(find.byKey(const Key('caption_asr_copied_badge')), findsNothing);
        await tester.ensureVisible(
          find.byKey(const Key('caption_asr_copy_summary_button')),
        );
        await tester.tap(
          find.byKey(const Key('caption_asr_copy_summary_button')),
        );
        await tester.pumpAndSettle();

        expect(copiedText, summary1);
        expect(
          find.byKey(const Key('caption_asr_copied_badge')),
          findsOneWidget,
        );
        expect(find.byType(Dialog), findsNothing);
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.textContaining('ASR 绝不覆盖手改 (true)'), findsOneWidget);
        expect(find.textContaining('绝不烧录字幕 (true)'), findsOneWidget);
        expect(find.textContaining('不宣称任意 ASS 无损 (false)'), findsOneWidget);
        expect(find.textContaining('仅云端 Linux 验证 (true)'), findsOneWidget);
      },
    );

    testWidgets(
      'T4: three viewports (1280x800, 390x844, 844x390) zero overflow, zero dialogs, >=48x48dp touch targets',
      (tester) async {
        final viewports = <Size>[
          const Size(1280, 800),
          const Size(390, 844),
          const Size(844, 390),
        ];

        for (final size in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          final errors = <FlutterErrorDetails>[];
          final prevOnError = FlutterError.onError;
          FlutterError.onError = errors.add;
          try {
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pumpWidget(
              wrap(
                CaptionAsrFieldMergeStrip(
                  existingCues: sampleExisting(),
                  asrCandidates: sampleCandidates(),
                  onSelectCueId: (_) {},
                ),
              ),
            );
            await tester.pumpAndSettle();

            final keys = <Key>[
              const Key('caption_asr_toggle_remove_missing_unprotected'),
              const Key('caption_asr_filter_all'),
              const Key('caption_asr_filter_protected'),
              const Key('caption_asr_filter_applied'),
              const Key('caption_asr_copy_summary_button'),
              const Key('caption_asr_decision_cue-1'),
            ];
            for (final key in keys) {
              final rect = tester.getRect(find.byKey(key));
              expect(
                rect.width,
                greaterThanOrEqualTo(48.0),
                reason: '$key width on $size',
              );
              expect(
                rect.height,
                greaterThanOrEqualTo(48.0),
                reason: '$key height on $size',
              );
            }
            expect(find.byType(Dialog), findsNothing);
            expect(find.byType(AlertDialog), findsNothing);
            expect(
              errors.where(
                (e) => e.exceptionAsString().contains('RenderFlex overflowed'),
              ),
              isEmpty,
            );
          } finally {
            FlutterError.onError = prevOnError;
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          }
        }
      },
    );

    test(
      'T5: static Web-safe and caption redline guard on caption_asr_field_merge_strip.dart',
      () {
        final raw = File(
          'lib/caption_asr_field_merge_strip.dart',
        ).readAsStringSync();
        final codeOnly = raw
            .split('\n')
            .where((line) => !line.trimLeft().startsWith('//'))
            .join('\n');

        for (final forbidden in const [
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'Color(0x',
          'showDialog(',
          'showModalBottomSheet(',
          'AlertDialog(',
          'Timer.',
          'DateTime.now(',
          'CaptionStore',
        ]) {
          expect(
            codeOnly.contains(forbidden),
            isFalse,
            reason: 'Forbidden token found in code: $forbidden',
          );
        }
      },
    );
  });
}
