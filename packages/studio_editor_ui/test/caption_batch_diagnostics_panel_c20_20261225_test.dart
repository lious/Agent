import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_batch_diagnostics_panel.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

File _resolveFixture() {
  for (final p in const [
    'fixtures/project/local-video.json',
    '../../fixtures/project/local-video.json',
  ]) {
    final f = File(p);
    if (f.existsSync()) return f;
  }
  throw StateError('local-video.json fixture not found');
}

doc.ProjectDocument _loadDocument({bool emptyCaptions = false}) {
  final raw =
      jsonDecode(_resolveFixture().readAsStringSync()) as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  seq['frameRate'] = {'n': 30000, 'd': 1001};
  seq['duration'] = {'n': '3003', 'd': 1000};
  final vTrack = (seq['tracks'] as List).first as Map<String, dynamic>;
  final vItem = (vTrack['items'] as List).first as Map<String, dynamic>;
  (vItem['timelineRange'] as Map<String, dynamic>)['duration'] = {
    'n': '3003',
    'd': 1000,
  };
  (vItem['sourceRange'] as Map<String, dynamic>)['duration'] = {
    'n': '3003',
    'd': 1000,
  };
  final asset = (raw['assets'] as List).first as Map<String, dynamic>;
  final stream = (asset['streams'] as List).first as Map<String, dynamic>;
  stream['duration'] = {'n': '3003', 'd': 1000};

  final tracks = seq['tracks'] as List;
  tracks.add({
    'id': 't-cap-1',
    'sequenceId': seq['id'],
    'name': 'Captions',
    'kind': 'caption',
    'order': tracks.length,
    'locked': false,
    'muted': false,
    'solo': false,
    'syncLock': true,
    'targeted': true,
    'busId': null,
    'items': <Object>[],
  });

  raw['captions'] = emptyCaptions
      ? <Object>[]
      : [
          doc.CaptionCue(
            'cap-1',
            doc.TimeRange(doc.Q.of(0), doc.Q.of(1)),
            '第一句 🎬\n第二行',
          ).toProjectJson('t-cap-1'),
          doc.CaptionCue(
            'cap-2',
            doc.TimeRange(doc.Q(BigInt.from(3), BigInt.from(2)), doc.Q.of(1)),
            'مرحبا بالعالم',
            manualFields: const {'timing'},
          ).toProjectJson('t-cap-1'),
        ];

  return doc.ProjectDocument.fromJson(raw);
}

ProfessionalWorkbenchController _controllerWith(doc.ProjectDocument document) {
  final session = DesktopWorkbenchSession();
  session.professional.bindNleDocument(document);
  return session.professional;
}

Widget _wrapPanel(
  ProfessionalWorkbenchController controller, {
  doc.AssFontLayoutPolicy? assFontPolicy,
  List<doc.CaptionCue>? diagnosticCuesOverride,
  double? width,
}) {
  final child = SingleChildScrollView(
    child: CaptionBatchDiagnosticsPanel(
      controller: controller,
      assFontPolicy: assFontPolicy,
      diagnosticCuesOverride: diagnosticCuesOverride,
    ),
  );
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: width == null
          ? child
          : Align(
              alignment: Alignment.topLeft,
              child: SizedBox(width: width, child: child),
            ),
    ),
  );
}

List<doc.CaptionCue> _overlappingOverride() {
  return [
    doc.CaptionCue('cap-1', doc.TimeRange(doc.Q.of(0), doc.Q.of(2)), 'A'),
    doc.CaptionCue('cap-2', doc.TimeRange(doc.Q.of(1), doc.Q.of(2)), 'B'),
  ];
}

void main() {
  group('CaptionBatchDiagnosticsPanel (Slice C20 TDD)', () {
    testWidgets(
      'T1: preserves legacy Keys, 3-state status badge, empty dark card & Semantics(selected)',
      (tester) async {
        final emptyCtrl = _controllerWith(_loadDocument(emptyCaptions: true));
        await tester.pumpWidget(_wrapPanel(emptyCtrl));
        await tester.pumpAndSettle();

        expect(
          find.byKey(CaptionBatchDiagnosticsPanel.statusBadgeKey),
          findsOneWidget,
        );
        expect(find.text('状态：无字幕'), findsOneWidget);
        expect(
          find.byKey(CaptionBatchDiagnosticsPanel.emptyCardKey),
          findsOneWidget,
        );
        expect(find.text('当前工程暂无字幕条目。'), findsOneWidget);

        final readyCtrl = _controllerWith(_loadDocument());
        await tester.pumpWidget(_wrapPanel(readyCtrl));
        await tester.pumpAndSettle();

        expect(find.text('状态：就绪'), findsOneWidget);
        expect(find.byKey(const Key('caption-diag-overlap')), findsOneWidget);
        expect(find.byKey(const Key('caption-diag-fps')), findsOneWidget);
        expect(find.byKey(const Key('caption-diag-style')), findsOneWidget);
        expect(find.byKey(const Key('caption-diag-burnin')), findsOneWidget);

        final srtSemantics = tester.widget<Semantics>(
          find
              .ancestor(
                of: find.byKey(const Key('caption-export-chip-srt')),
                matching: find.byType(Semantics),
              )
              .first,
        );
        expect(srtSemantics.properties.button, isTrue);
        expect(srtSemantics.properties.selected, isTrue);

        final row1Semantics = tester.widget<Semantics>(
          find
              .ancestor(
                of: find.byKey(const Key('caption-batch-row-cap-1')),
                matching: find.byType(Semantics),
              )
              .first,
        );
        expect(row1Semantics.properties.button, isTrue);
        expect(row1Semantics.properties.selected, isTrue);

        await tester.pumpWidget(
          _wrapPanel(readyCtrl, diagnosticCuesOverride: _overlappingOverride()),
        );
        await tester.pumpAndSettle();
        expect(find.text('状态：发现重叠'), findsOneWidget);
      },
    );

    testWidgets(
      'T2: 4-state CapCut cue filter with live counts & inline filterEmptyKey card',
      (tester) async {
        final ctrl = _controllerWith(_loadDocument());
        await tester.pumpWidget(_wrapPanel(ctrl));
        await tester.pumpAndSettle();

        expect(find.text('全部 (2)'), findsOneWidget);
        expect(find.text('已手改 (1)'), findsOneWidget);
        expect(find.text('未手改 (1)'), findsOneWidget);
        expect(find.text('重叠 (0)'), findsOneWidget);

        await tester.tap(
          find.byKey(CaptionBatchDiagnosticsPanel.filterManualKey),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('caption-batch-row-cap-1')), findsNothing);
        expect(
          find.byKey(const Key('caption-batch-row-cap-2')),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(CaptionBatchDiagnosticsPanel.filterUnlockedKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('caption-batch-row-cap-1')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('caption-batch-row-cap-2')), findsNothing);

        await tester.tap(
          find.byKey(CaptionBatchDiagnosticsPanel.filterOverlapsKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(CaptionBatchDiagnosticsPanel.filterEmptyKey),
          findsOneWidget,
        );
        expect(
          find.byKey(CaptionBatchDiagnosticsPanel.filterAllKey),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(CaptionBatchDiagnosticsPanel.filterAllKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(CaptionBatchDiagnosticsPanel.filterEmptyKey),
          findsNothing,
        );
        expect(
          find.byKey(const Key('caption-batch-row-cap-1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('caption-batch-row-cap-2')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T3: deterministic zero-clock summary, one-tap copy, multi-route auto-reset & Fail-Closed hide',
      (tester) async {
        final s1 = CaptionBatchDiagnosticsPanel.buildDeterministicPreviewSummaryText(
          mode: CaptionSidecarPreviewMode.srt,
          cueCount: 2,
          overlapCount: 0,
          fpsNum: 30000,
          fpsDen: 1001,
          warningLines: const <String>[],
          previewText: '1\n00:00:00,000 --> 00:00:01,000\nHello',
        );
        final s2 = CaptionBatchDiagnosticsPanel.buildDeterministicPreviewSummaryText(
          mode: CaptionSidecarPreviewMode.srt,
          cueCount: 2,
          overlapCount: 0,
          fpsNum: 30000,
          fpsDen: 1001,
          warningLines: const <String>[],
          previewText: '1\n00:00:00,000 --> 00:00:01,000\nHello',
        );
        expect(s1, equals(s2));
        expect(CaptionBatchDiagnosticsPanel.permanentHonestyLocks.length, 6);
        for (final lock in CaptionBatchDiagnosticsPanel.permanentHonestyLocks) {
          expect(s1, contains(lock));
        }

        String? clipboardText;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
              if (call.method == 'Clipboard.setData') {
                final args = call.arguments as Map<dynamic, dynamic>;
                clipboardText = args['text'] as String?;
              }
              return null;
            });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        final ctrl = _controllerWith(_loadDocument());
        await tester.pumpWidget(_wrapPanel(ctrl));
        await tester.pumpAndSettle();

        expect(
          find.byKey(CaptionBatchDiagnosticsPanel.copyPreviewButtonKey),
          findsOneWidget,
        );
        expect(
          find.byKey(CaptionBatchDiagnosticsPanel.copiedBadgeKey),
          findsNothing,
        );

        await tester.ensureVisible(
          find.byKey(CaptionBatchDiagnosticsPanel.copyPreviewButtonKey),
        );
        await tester.tap(
          find.byKey(CaptionBatchDiagnosticsPanel.copyPreviewButtonKey),
        );
        await tester.pumpAndSettle();

        expect(clipboardText, isNotNull);
        expect(clipboardText, contains('sidecarOnlyNoBurnIn=true'));
        expect(clipboardText, contains('第一句 🎬'));
        expect(
          find.byKey(CaptionBatchDiagnosticsPanel.copiedBadgeKey),
          findsOneWidget,
        );

        // Switching filter resets copied badge without Timer.
        await tester.ensureVisible(
          find.byKey(CaptionBatchDiagnosticsPanel.filterManualKey),
        );
        await tester.tap(
          find.byKey(CaptionBatchDiagnosticsPanel.filterManualKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(CaptionBatchDiagnosticsPanel.copiedBadgeKey),
          findsNothing,
        );

        // Copy again, then switch to ASS without assFontPolicy -> Fail-Closed hides copy button & badge.
        await tester.ensureVisible(
          find.byKey(CaptionBatchDiagnosticsPanel.copyPreviewButtonKey),
        );
        await tester.tap(
          find.byKey(CaptionBatchDiagnosticsPanel.copyPreviewButtonKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(CaptionBatchDiagnosticsPanel.copiedBadgeKey),
          findsOneWidget,
        );

        await tester.ensureVisible(
          find.byKey(const Key('caption-export-chip-ass-static')),
        );
        await tester.tap(
          find.byKey(const Key('caption-export-chip-ass-static')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('caption-batch-export-error')), findsOneWidget);
        expect(
          find.byKey(CaptionBatchDiagnosticsPanel.copyPreviewButtonKey),
          findsNothing,
        );
        expect(
          find.byKey(CaptionBatchDiagnosticsPanel.copiedBadgeKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow at 240dp, 1280x800, 390x844, 844x390 & >=48x48dp on all controls',
      (tester) async {
        final ctrl = _controllerWith(_loadDocument());
        final errors = <FlutterErrorDetails>[];
        final prevOnError = FlutterError.onError;
        FlutterError.onError = (d) => errors.add(d);
        addTearDown(() => FlutterError.onError = prevOnError);

        for (final viewport in const [
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;
          await tester.pumpWidget(_wrapPanel(ctrl));
          await tester.pumpAndSettle();
          expect(errors, isEmpty, reason: 'Overflow on $viewport');
        }

        // 240dp narrow bay
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        await tester.pumpWidget(_wrapPanel(ctrl, width: 240));
        await tester.pumpAndSettle();
        expect(errors, isEmpty, reason: 'Overflow on 240dp narrow bay');

        // >=48x48dp touch targets on 1280x800
        tester.view.physicalSize = const Size(1280, 800);
        await tester.pumpWidget(_wrapPanel(ctrl));
        await tester.pumpAndSettle();
        for (final key in const [
          CaptionBatchDiagnosticsPanel.filterAllKey,
          CaptionBatchDiagnosticsPanel.filterManualKey,
          CaptionBatchDiagnosticsPanel.filterUnlockedKey,
          CaptionBatchDiagnosticsPanel.filterOverlapsKey,
          Key('caption-batch-row-cap-1'),
          Key('caption-batch-save-manual'),
          Key('caption-batch-asr-rerun'),
          Key('caption-batch-undo'),
          Key('caption-batch-redo'),
          Key('caption-export-chip-srt'),
          Key('caption-export-chip-vtt'),
          Key('caption-export-chip-ass-static'),
          Key('caption-export-chip-ass-animated'),
          CaptionBatchDiagnosticsPanel.copyPreviewButtonKey,
        ]) {
          final size = tester.getSize(find.byKey(key));
          expect(
            size.width >= EditingBayTokens.minTouch &&
                size.height >= EditingBayTokens.minTouch,
            isTrue,
            reason: 'Control $key size=$size < 48x48dp',
          );
        }
        addTearDown(tester.view.reset);
      },
    );

    test(
      'T5: static Web-safe & UI redline guard on lib/caption_batch_diagnostics_panel.dart',
      () {
        final file = File('lib/caption_batch_diagnostics_panel.dart');
        expect(file.existsSync(), isTrue);
        final codeLines = file
            .readAsLinesSync()
            .where((l) => !l.trimLeft().startsWith('//'))
            .join('\n');
        final forbidden = RegExp(
          r'dart:(io|ffi|isolate|html)|package:flutter/material\.dart|'
          r'studio_editor_ui\.dart|studio_sdk\.dart|Color\(0x|'
          r'showDialog|AlertDialog|SimpleDialog|showModalBottomSheet|'
          r'DateTime\.now|Timer\.',
        );
        expect(forbidden.hasMatch(codeLines), isFalse);
      },
    );
  });
}
