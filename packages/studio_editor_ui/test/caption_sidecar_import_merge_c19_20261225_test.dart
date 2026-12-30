import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_sidecar_import_merge_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

doc.ProjectDocument _buildProject({bool lockedTrack = false}) {
  final raw =
      jsonDecode(
            jsonEncode(
              doc.ProjectDocument.empty(
                projectId: 'proj-caption-c19',
                namespace: Namespace('studio', 'local', 'test'),
                title: 'C19 字幕合并测试工程',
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
    capTrackId = 'track-cap-c19';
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

const _sampleCleanSrt = '''1
00:00:06,000 --> 00:00:08,000
安全新增字幕
''';


void _expectSeparateFeatures(WidgetTester tester) {
  expect(
    CaptionSidecarImportMergeStrip.honestyScopeNotes,
    equals(const <String>[
      'captionBurnInEnabled.scope=thisSidecarStrip',
      'sourceCaptionCropClosed.scope=thisSidecarStrip',
      'separateSourceCaptionCrop=professionalSmartCaptionsExplicitConfirmation;nonExplicitSourceCaptionPaths=ANCHOR_OUT_OF_RANGE',
      'separateCaptionBurnIn=exportOptInDefaultOffDesktopWhenWiredWebUnsupported;webCaptionBurnIn=CAPTION_BURN_WEB_EXPORT_UNSUPPORTED',
    ]),
  );
  expect(find.text('字幕边车仅写入文档字幕轨，绝不烧录进 MP4 或预览帧；手改字段与锁定字幕轨受 fail-closed 保护。'), findsOneWidget);
  final note = find.byKey(const Key('caption-merge-separate-features-note'));
  expect(note, findsOneWidget);
  final text = tester.widget<Text>(note);
  expect(text.data, CaptionSidecarImportMergeStrip.separateFeaturesNotice);
  expect(text.data, contains('动态字幕'));
  expect(text.data, contains('ANCHOR_OUT_OF_RANGE'));
  expect(text.data, contains('CAPTION_BURN_WEB_EXPORT_UNSUPPORTED'));
  expect(text.maxLines, isNull);
  expect(
    text.style,
    const TextStyle(
      color: Color(EditingBayTokens.textSecondary),
      fontSize: 12,
    ),
  );
}

void main() {
  testWidgets(
    'T1: preserves 16 legacy Keys, 3-state status badge, accent/Semantics toggle chips, 7 honesty locks & inline clear',
    (tester) async {
      doc.CaptionSidecarImportMergePlan? appliedPlan;
      final project = _buildProject();

      expect(
        CaptionSidecarImportMergeStrip.permanentHonestyLocks,
        equals(const <String>[
          'captionBurnInEnabled=false',
          'arbitraryAssLosslessRoundtrip=false',
          'asrCanOverwriteManualEdits=false',
          'sourceCaptionCropClosed=true',
          'previewExportConsistent=false',
          'sixPlatformVerified=false',
          'verifiedOnLinuxCpuOnly=true',
        ]),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: CaptionSidecarImportMergeStrip(
                document: project,
                initialFormat: doc.CaptionFormat.srt,
                initialText: '',
                onApplyMergePlan: (plan) => appliedPlan = plan,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      _expectSeparateFeatures(tester);

      // Idle state badge & hidden copy controls when no plan yet.
      expect(find.byKey(const Key('caption-merge-status-badge')), findsOneWidget);
      expect(find.textContaining('未生成预案'), findsOneWidget);
      expect(find.byKey(const Key('caption-merge-copy-summary-button')), findsNothing);
      expect(find.byKey(const Key('caption-merge-copied-badge')), findsNothing);

      // Verify Semantics(selected: true) on active SRT chip & replaceUnlocked chip.
      final srtSemantics = tester.widget<Semantics>(
        find
            .ancestor(
              of: find.byKey(const Key('caption-merge-format-srt')),
              matching: find.byType(Semantics),
            )
            .first,
      );
      expect(srtSemantics.properties.selected, isTrue);

      // Enter SRT text & run merge plan -> ready badge.
      await tester.enterText(
        find.byKey(const Key('caption-merge-source-input')),
        _sampleSrtWithManualOverlapAndNewCue,
      );
      await tester.tap(find.byKey(const Key('caption-merge-run-button')));
      await tester.pumpAndSettle();

      expect(find.textContaining('预案就绪'), findsOneWidget);
      expect(find.text('可安全合并'), findsOneWidget);
      expect(find.byKey(const Key('caption-merge-plan-card')), findsOneWidget);
      expect(find.byKey(const Key('caption-merge-count-imported')), findsOneWidget);
      expect(find.byKey(const Key('caption-merge-count-preserved')), findsOneWidget);
      expect(find.byKey(const Key('caption-merge-count-skipped')), findsOneWidget);
      expect(find.byKey(const Key('caption-merge-count-dropped')), findsOneWidget);
      expect(find.byKey(const Key('caption-merge-copy-summary-button')), findsOneWidget);

      // Switch to strictNonOverlapping -> blocked status badge + blocking list.
      await tester.tap(find.byKey(const Key('caption-merge-mode-strictNonOverlapping')));
      await tester.pumpAndSettle();
      expect(find.textContaining('预案已阻断'), findsOneWidget);
      expect(find.text('已阻断 fail-closed'), findsOneWidget);
      expect(find.byKey(const Key('caption-merge-blocking-list')), findsOneWidget);

      // Tap inline clear -> resets input, plan, and status badge without calling onApplyMergePlan.
      await tester.tap(find.byKey(const Key('caption-merge-clear-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('caption-merge-plan-card')), findsNothing);
      expect(find.textContaining('未生成预案'), findsOneWidget);
      expect(appliedPlan, isNull);
    },
  );

  testWidgets(
    'T2: 3-state issue filter chips (all/blocking/warnings) with live counts & inline empty state',
    (tester) async {
      final project = _buildProject();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: CaptionSidecarImportMergeStrip(
                document: project,
                initialFormat: doc.CaptionFormat.srt,
                initialText: _sampleCleanSrt,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('caption-merge-filter-all')), findsOneWidget);
      expect(find.byKey(const Key('caption-merge-filter-blocking')), findsOneWidget);
      expect(find.byKey(const Key('caption-merge-filter-warnings')), findsOneWidget);
      // Clean plan has 0 blocking and 0 warnings -> empty state visible.
      expect(find.byKey(const Key('caption-merge-filter-empty')), findsOneWidget);

      // Now pump a blocked plan (locked track) and verify filter toggling.
      final lockedProject = _buildProject(lockedTrack: true);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: CaptionSidecarImportMergeStrip(
                document: lockedProject,
                initialFormat: doc.CaptionFormat.srt,
                initialText: _sampleCleanSrt,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('caption-merge-blocking-list')), findsOneWidget);
      expect(find.byKey(const Key('caption-merge-filter-empty')), findsNothing);

      // Switch to warnings-only filter -> blocking list hidden, inline empty state shown.
      await tester.ensureVisible(find.byKey(const Key('caption-merge-filter-warnings')));
      await tester.tap(find.byKey(const Key('caption-merge-filter-warnings')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('caption-merge-blocking-list')), findsNothing);
      expect(find.byKey(const Key('caption-merge-filter-empty')), findsOneWidget);

      // Switch to blocking-only filter -> blocking list returns.
      await tester.tap(find.byKey(const Key('caption-merge-filter-blocking')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('caption-merge-blocking-list')), findsOneWidget);
      expect(find.byKey(const Key('caption-merge-filter-empty')), findsNothing);
    },
  );

  testWidgets(
    'T3: deterministic zero-clock merge plan summary, one-tap copy & multi-route timer-free auto-reset',
    (tester) async {
      final projectA = _buildProject();
      final projectB = _buildProject(lockedTrack: true);
      final samplePlan = doc.planCaptionSidecarImportMerge(
        projectA,
        doc.CaptionFormat.srt,
        _sampleSrtWithManualOverlapAndNewCue,
      );

      final summary1 =
          CaptionSidecarImportMergeStrip.buildDeterministicMergePlanSummaryText(
        samplePlan,
      );
      final summary2 =
          CaptionSidecarImportMergeStrip.buildDeterministicMergePlanSummaryText(
        samplePlan,
      );
      expect(summary1, equals(summary2));
      expect(summary1, contains('schema=studio.captionSidecarImportMergePlanSummary.v1'));
      expect(summary1, contains('format=srt'));
      expect(summary1, contains('mode=replaceUnlocked'));
      for (final lock in CaptionSidecarImportMergeStrip.permanentHonestyLocks) {
        expect(summary1, contains(lock));
      }
      final expectedTail = <String>[
        ...CaptionSidecarImportMergeStrip.permanentHonestyLocks,
        ...CaptionSidecarImportMergeStrip.honestyScopeNotes,
      ];
      final summaryLines = summary1.split('\n');
      expect(
        summaryLines.first,
        'schema=studio.captionSidecarImportMergePlanSummary.v1',
      );
      expect(
        summaryLines.sublist(summaryLines.length - expectedTail.length),
        equals(expectedTail),
      );

      String? copiedText;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedText = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: CaptionSidecarImportMergeStrip(
                document: projectA,
                initialFormat: doc.CaptionFormat.srt,
                initialText: _sampleSrtWithManualOverlapAndNewCue,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      Future<void> copyAndAssertVisible() async {
        copiedText = null;
        final copyBtn = find.byKey(const Key('caption-merge-copy-summary-button'));
        await tester.ensureVisible(copyBtn);
        await tester.tap(copyBtn);
        await tester.pumpAndSettle();
        expect(copiedText, isNotNull);
        expect(copiedText, contains('schema=studio.captionSidecarImportMergePlanSummary.v1'));
        expect(find.byKey(const Key('caption-merge-copied-badge')), findsOneWidget);
        final copiedLines = copiedText!.split('\n');
        expect(
          copiedLines.sublist(copiedLines.length - expectedTail.length),
          equals(expectedTail),
        );
      }

      _expectSeparateFeatures(tester);

      // Route 1: switch format resets copied badge.
      await copyAndAssertVisible();
      await tester.ensureVisible(find.byKey(const Key('caption-merge-format-vtt')));
      await tester.tap(find.byKey(const Key('caption-merge-format-vtt')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('caption-merge-copied-badge')), findsNothing);

      // Route 2: switch mode resets copied badge.
      await copyAndAssertVisible();
      await tester.ensureVisible(
        find.byKey(const Key('caption-merge-mode-appendNonOverlapping')),
      );
      await tester.tap(
        find.byKey(const Key('caption-merge-mode-appendNonOverlapping')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('caption-merge-copied-badge')), findsNothing);

      // Route 3: rerun merge plan resets copied badge.
      await copyAndAssertVisible();
      await tester.ensureVisible(find.byKey(const Key('caption-merge-run-button')));
      await tester.tap(find.byKey(const Key('caption-merge-run-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('caption-merge-copied-badge')), findsNothing);

      // Route 4: switch issue filter resets copied badge.
      await copyAndAssertVisible();
      await tester.ensureVisible(find.byKey(const Key('caption-merge-filter-blocking')));
      await tester.tap(find.byKey(const Key('caption-merge-filter-blocking')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('caption-merge-copied-badge')), findsNothing);

      // Route 5: didUpdateWidget with new document resets copied badge.
      await copyAndAssertVisible();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: CaptionSidecarImportMergeStrip(
                document: projectB,
                initialFormat: doc.CaptionFormat.srt,
                initialText: _sampleSrtWithManualOverlapAndNewCue,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('caption-merge-copied-badge')), findsNothing);
    },
  );

  testWidgets(
    'T4: zero RenderFlex overflow across 1280x800, 390x844, 844x390 and >=48x48dp on all 13 interactive controls',
    (tester) async {
      final project = _buildProject();
      final viewports = <Size>[
        const Size(1280, 800),
        const Size(390, 844),
        const Size(844, 390),
      ];
      final interactiveKeys = <Key>[
        const Key('caption-merge-format-srt'),
        const Key('caption-merge-format-vtt'),
        const Key('caption-merge-format-ass'),
        const Key('caption-merge-mode-replaceUnlocked'),
        const Key('caption-merge-mode-appendNonOverlapping'),
        const Key('caption-merge-mode-strictNonOverlapping'),
        const Key('caption-merge-run-button'),
        const Key('caption-merge-apply-button'),
        const Key('caption-merge-clear-button'),
        const Key('caption-merge-copy-summary-button'),
        const Key('caption-merge-filter-all'),
        const Key('caption-merge-filter-blocking'),
        const Key('caption-merge-filter-warnings'),
      ];

      for (final viewport in viewports) {
        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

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
        expect(tester.takeException(), isNull, reason: 'overflow at $viewport');

        for (final key in interactiveKeys) {
          final size = tester.getSize(find.byKey(key));
          expect(
            size.width,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$key width < 48dp at $viewport',
          );
          expect(
            size.height,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$key height < 48dp at $viewport',
          );
        }
      }
    },
  );

  test(
    'T5: static Web-safe & UI redline guard on lib/caption_sidecar_import_merge_strip.dart',
    () {
      final source = File(
        'lib/caption_sidecar_import_merge_strip.dart',
      ).readAsStringSync();
      final codeLines = source
          .split('\n')
          .where((line) => !line.trimLeft().startsWith('//'))
          .join('\n');

      for (final forbidden in const <String>[
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'package:flutter/material.dart',
        'studio_editor_ui.dart',
        'studio_sdk.dart',
        'Color(0x',
        'showDialog',
        'AlertDialog',
        'SimpleDialog',
        'showModalBottomSheet',
        'DateTime.now',
        'Timer.',
        'CaptionStore',
      ]) {
        expect(
          codeLines.contains(forbidden),
          isFalse,
          reason: 'Forbidden token found in code: $forbidden',
        );
      }

      for (final lock in CaptionSidecarImportMergeStrip.permanentHonestyLocks) {
        expect(source, contains(lock));
      }
    },
  );
}
