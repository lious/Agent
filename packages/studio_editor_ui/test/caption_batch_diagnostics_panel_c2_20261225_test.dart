import 'dart:convert';
import 'dart:io';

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

doc.ProjectDocument _loadBaseDocument({
  bool lockCaptionTrack = false,
  bool withMotion = false,
  bool nonIntegerFps = true,
}) {
  final raw =
      jsonDecode(_resolveFixture().readAsStringSync()) as Map<String, dynamic>;

  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  if (nonIntegerFps) {
    seq['frameRate'] = {'n': 30000, 'd': 1001};
    // 90 frames at 30000/1001 fps = 3003/1000 s (exact frame grid)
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
  }

  final tracks = seq['tracks'] as List;
  tracks.add({
    'id': 't-cap-1',
    'sequenceId': seq['id'],
    'name': 'Captions',
    'kind': 'caption',
    'order': tracks.length,
    'locked': lockCaptionTrack,
    'muted': false,
    'solo': false,
    'syncLock': true,
    'targeted': true,
    'busId': null,
    'items': <Object>[],
  });

  raw['captions'] = [
    doc.CaptionCue(
      'cap-1',
      doc.TimeRange(
        doc.Q.of(0),
        doc.Q.of(1),
      ),
      '第一句 🎬\n第二行',
    ).toProjectJson('t-cap-1'),
    doc.CaptionCue(
      'cap-2',
      doc.TimeRange(
        doc.Q(BigInt.from(3), BigInt.from(2)),
        doc.Q.of(1),
      ),
      'مرحبا بالعالم',
      manualFields: const {'timing'},
    ).toProjectJson('t-cap-1'),
  ];

  if (withMotion) {
    final ext = Map<String, dynamic>.from(
      (raw['extensions'] as Map<String, dynamic>?) ?? const {},
    );
    ext[doc.kCaptionMotionExtensionKey] = {
      'version': 1,
      'byCaptionId': {
        'cap-1': doc.CaptionMotionSpec(
          enter: doc.CaptionMotionEnter(
            preset: 'fadeIn',
            durationMs: 300,
            easing: 'easeOut',
          ),
        ).toJson(),
      },
    };
    raw['extensions'] = ext;
  }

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
}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: SingleChildScrollView(
        child: CaptionBatchDiagnosticsPanel(
          controller: controller,
          assFontPolicy: assFontPolicy,
          diagnosticCuesOverride: diagnosticCuesOverride,
        ),
      ),
    ),
  );
}

void main() {
  group('Slice C2: CaptionBatchDiagnosticsPanel', () {
    testWidgets(
      'T1: batch manual edit preserves Emoji/RTL/newlines, keeps other cues intact, supports 1-step Undo/Redo, and blocks ASR overwrite with MANUAL_FIELD_LOCKED',
      (tester) async {
        final controller = _controllerWith(_loadBaseDocument());

        await tester.pumpWidget(_wrapPanel(controller));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('caption-batch-row-cap-1')));
        await tester.pumpAndSettle();

        const editedText = '开场字幕 🎬✨\nمرحبا بالعالم';
        await tester.enterText(
          find.byKey(const Key('caption-batch-text-field')),
          editedText,
        );
        await tester.tap(find.byKey(const Key('caption-batch-save-manual')));
        await tester.pumpAndSettle();

        List<doc.CaptionCue> readCues() =>
            (controller.nleDocument.toJson()['captions'] as List)
                .map(
                  (e) => doc.CaptionCue.fromProjectJson(
                    e as Map<String, dynamic>,
                  ),
                )
                .toList();

        final afterEdit = readCues();
        expect(afterEdit[0].text, editedText);
        expect(afterEdit[0].manualFields, contains('text'));
        // Verify cap-2 text & manualFields were NOT lost (啾啾 R1 check).
        expect(afterEdit[1].text, 'مرحبا بالعالم');
        expect(afterEdit[1].manualFields, contains('timing'));

        // Attempt ASR auto rerun -> must refuse with MANUAL_FIELD_LOCKED and keep manual text.
        await tester.tap(find.byKey(const Key('caption-batch-asr-rerun')));
        await tester.pumpAndSettle();
        expect(find.textContaining('MANUAL_FIELD_LOCKED'), findsOneWidget);
        expect(readCues()[0].text, editedText);

        // 1-step Undo restores original cap-1 text; 1-step Redo re-applies editedText.
        await tester.tap(find.byKey(const Key('caption-batch-undo')));
        await tester.pumpAndSettle();
        expect(readCues()[0].text, '第一句 🎬\n第二行');

        await tester.tap(find.byKey(const Key('caption-batch-redo')));
        await tester.pumpAndSettle();
        expect(readCues()[0].text, editedText);
      },
    );

    testWidgets(
      'T2: locked caption track refuses manual save inline with FIELD_LOCKED and zero mutation',
      (tester) async {
        final controller = _controllerWith(
          _loadBaseDocument(lockCaptionTrack: true),
        );

        await tester.pumpWidget(_wrapPanel(controller));
        await tester.pumpAndSettle();

        final beforeJson = jsonEncode(controller.nleDocument.toJson());
        await tester.enterText(
          find.byKey(const Key('caption-batch-text-field')),
          '不应写入的修改',
        );
        await tester.tap(find.byKey(const Key('caption-batch-save-manual')));
        await tester.pumpAndSettle();

        expect(find.textContaining('FIELD_LOCKED'), findsOneWidget);
        expect(jsonEncode(controller.nleDocument.toJson()), beforeJson);
      },
    );

    testWidgets(
      'T3: I-010 diagnostics show non-integer fps Q, zero burn-in guard, and non-destructive overlap check',
      (tester) async {
        final controller = _controllerWith(_loadBaseDocument());

        await tester.pumpWidget(_wrapPanel(controller));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('caption-diag-overlap')), findsOneWidget);
        expect(find.textContaining('无时间重叠'), findsOneWidget);
        expect(find.byKey(const Key('caption-diag-fps')), findsOneWidget);
        expect(find.textContaining('30000/1001'), findsOneWidget);
        expect(find.byKey(const Key('caption-diag-burnin')), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('caption-diag-burnin')),
            matching: find.textContaining('零烧录'),
          ),
          findsOneWidget,
        );

        // Verify direct overlap diagnostic helper remains exact on overlapping cues.
        final overlaps = doc.diagnoseCaptionOverlaps([
          doc.CaptionCue(
            'ov-1',
            doc.TimeRange(doc.Q.of(1), doc.Q.of(2)),
            'A',
          ),
          doc.CaptionCue(
            'ov-2',
            doc.TimeRange(
              doc.Q(BigInt.from(5), BigInt.from(2)),
              doc.Q.of(1),
            ),
            'B',
          ),
        ]);
        expect(overlaps, hasLength(1));
        expect(
          overlaps.first.overlapDuration,
          doc.Q(BigInt.from(1), BigInt.from(2)),
        );

        // Verify overlap badge renders in UI when overlapping cues are passed for non-destructive diagnostics.
        await tester.pumpWidget(
          _wrapPanel(
            controller,
            diagnosticCuesOverride: [
              doc.CaptionCue(
                'ov-1',
                doc.TimeRange(doc.Q.of(1), doc.Q.of(2)),
                'A',
              ),
              doc.CaptionCue(
                'ov-2',
                doc.TimeRange(
                  doc.Q(BigInt.from(5), BigInt.from(2)),
                  doc.Q.of(1),
                ),
                'B',
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(const Key('caption-diag-overlap')),
            matching: find.textContaining('发现 1 处重叠'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T4: SRT/VTT/ASS sidecar export preview surfaces format warnings and ASS_EXPORT_FONT_POLICY_REQUIRED inline',
      (tester) async {
        final controller = _controllerWith(_loadBaseDocument(withMotion: true));

        // Case A: without fontPolicy -> ASS refuses with ASS_EXPORT_FONT_POLICY_REQUIRED inline.
        await tester.pumpWidget(_wrapPanel(controller));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('caption-batch-export-preview')),
          findsOneWidget,
        );
        expect(
          find.textContaining('CAPTION_MOTION_DROPPED_FOR_FORMAT:srt:cap-1'),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('caption-export-chip-vtt')));
        await tester.pumpAndSettle();
        expect(find.textContaining('WEBVTT'), findsOneWidget);
        expect(
          find.textContaining('CAPTION_MOTION_DROPPED_FOR_FORMAT:vtt:cap-1'),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const Key('caption-export-chip-ass-static')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('caption-batch-export-error')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('caption-batch-export-error')),
            matching: find.textContaining('ASS_EXPORT_FONT_POLICY_REQUIRED'),
          ),
          findsOneWidget,
        );

        // Case B: with explicit AssFontLayoutPolicy -> ASS animated exports cleanly + fallback warning.
        final policy = doc.AssFontLayoutPolicy(
          requestedFontFamily: 'MissingBrandFont',
          availableFontFamilies: {'DejaVu Sans'},
          fallbackFontFamilies: ['DejaVu Sans'],
        );
        await tester.pumpWidget(_wrapPanel(controller, assFontPolicy: policy));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('caption-export-chip-ass-animated')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('caption-batch-export-error')),
          findsNothing,
        );
        expect(find.textContaining('[Script Info]'), findsOneWidget);
        expect(find.textContaining('ASS_FONT_SUBSTITUTED:MissingBrandFont->DejaVu Sans'), findsOneWidget);
      },
    );

    testWidgets(
      'T5: responsive zero overflow and >=48x48dp touch targets on 1280x800, 390x844, 844x390',
      (tester) async {
        final controller = _controllerWith(_loadBaseDocument());

        for (final size in const [
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(_wrapPanel(controller));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          for (final key in const [
            Key('caption-batch-row-cap-1'),
            Key('caption-batch-save-manual'),
            Key('caption-batch-asr-rerun'),
            Key('caption-batch-undo'),
            Key('caption-batch-redo'),
            Key('caption-export-chip-srt'),
            Key('caption-export-chip-vtt'),
            Key('caption-export-chip-ass-static'),
            Key('caption-export-chip-ass-animated'),
          ]) {
            final rect = tester.getRect(find.byKey(key));
            expect(
              rect.width >= EditingBayTokens.minTouch &&
                  rect.height >= EditingBayTokens.minTouch,
              isTrue,
              reason: '$key on $size was ${rect.width}x${rect.height}',
            );
          }
        }
      },
    );

    test('T6: static Web-safe & design-token redline guard', () {
      final src = File('lib/caption_batch_diagnostics_panel.dart')
          .readAsStringSync();
      for (final forbidden in const [
        'package:flutter/material.dart',
        'dart:io',
        'studio_sdk.dart',
        'showDialog',
        'AlertDialog',
        'Color(0x',
        'DateTime.now',
        'Timer.',
      ]) {
        expect(
          src.contains(forbidden),
          isFalse,
          reason: 'Forbidden token found: $forbidden',
        );
      }
    });

    testWidgets(
      'T7: unsaved draft survives playhead step/seek notifications, and undo restores text field to undone saved text',
      (tester) async {
        final controller = _controllerWith(_loadBaseDocument());
        final session = controller.session;

        await tester.pumpWidget(_wrapPanel(controller));
        await tester.pumpAndSettle();

        const draftText = '正在输入一半的未保存草稿 🎬';
        await tester.enterText(
          find.byKey(const Key('caption-batch-text-field')),
          draftText,
        );
        await tester.pump();

        // Trigger playhead step notifications on session (must NOT clobber unsaved draft).
        session.stepForwardFrame();
        await tester.pump();
        session.stepBackwardFrame();
        await tester.pump();

        final fieldAfterStep = tester.widget<TextField>(
          find.byKey(const Key('caption-batch-text-field')),
        );
        expect(fieldAfterStep.controller?.text, draftText);

        // Save manual edit, then Undo -> text field must update to undone saved text.
        await tester.tap(find.byKey(const Key('caption-batch-save-manual')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('caption-batch-undo')));
        await tester.pumpAndSettle();

        final fieldAfterUndo = tester.widget<TextField>(
          find.byKey(const Key('caption-batch-text-field')),
        );
        expect(fieldAfterUndo.controller?.text, '第一句 🎬\n第二行');
      },
    );
  });
}
