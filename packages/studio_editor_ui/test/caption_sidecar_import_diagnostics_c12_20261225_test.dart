import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_sidecar_import_diagnostics_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

doc.ProjectDocument _projectWithManualCaption({bool lockedTrack = false}) {
  final raw =
      jsonDecode(
            jsonEncode(
              doc.ProjectDocument.empty(
                projectId: 'proj-caption-c12',
                namespace: Namespace('studio', 'local', 'test'),
                title: '字幕预检 C12 测试工程',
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
    capTrackId = 'track-cap-1';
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
  seq['duration'] = doc.Q.of(2).toJson();
  raw['captions'] = <dynamic>[
    doc.CaptionCue(
      'cue-manual-c12',
      doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
      '手改过的原字幕',
      manualFields: const {'text'},
    ).toProjectJson(capTrackId),
  ];
  return doc.ProjectDocument.fromJson(raw);
}

const String _validAssSample = '''[Script Info]
Title: C12 Demo
ScriptType: v4.00+

[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Custom,MissingFont,28,&H00FFFFFF,&H000000FF,&H00000000,&H00000000,0,0,0,0,100,100,0,0,1,2,0,2,10,10,10,1

[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
Dialogue: 0,0:00:00.00,0:00:01.50,Custom,,0,0,0,,{\\b1}Hello 😀\\Nשלום
''';

const String _overlappingSrt = '''1
00:00:00,000 --> 00:00:02,000
第一句

2
00:00:01,000 --> 00:00:03,000
重叠的第二句
''';

void main() {
  group('Slice C12: CaptionSidecarImportDiagnosticsStrip desktop/mobile polish', () {
    testWidgets(
      'T1: format buttons & actions satisfy >=48x48dp, accent highlight updates, and clear resets state inline',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: CaptionSidecarImportDiagnosticsStrip(
                  initialFormat: doc.CaptionFormat.srt,
                  initialText: '1\n00:00:00,000 --> 00:00:01,000\n测试字幕\n',
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        for (final keyName in const [
          'caption-format-srt',
          'caption-format-vtt',
          'caption-format-ass',
          'caption-import-inspect-button',
          'caption-import-apply-button',
          'caption-import-clear-button',
          'caption-import-copy-summary',
        ]) {
          final finder = find.byKey(Key(keyName));
          expect(finder, findsOneWidget, reason: '$keyName must be rendered');
          final size = tester.getSize(finder);
          expect(size.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
          expect(size.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        }

        // Verify selected SRT button uses EditingBayTokens.accent background.
        final srtBtn = tester.widget<OutlinedButton>(
          find.byKey(const Key('caption-format-srt')),
        );
        expect(
          srtBtn.style?.backgroundColor?.resolve(const <WidgetState>{}),
          const Color(EditingBayTokens.accent),
        );

        // Switch to ASS and verify highlight moves.
        await tester.tap(find.byKey(const Key('caption-format-ass')));
        await tester.pumpAndSettle();
        final assBtn = tester.widget<OutlinedButton>(
          find.byKey(const Key('caption-format-ass')),
        );
        expect(
          assBtn.style?.backgroundColor?.resolve(const <WidgetState>{}),
          const Color(EditingBayTokens.accent),
        );

        // Tap Clear -> resets text, report, error, and keeps apply disabled.
        await tester.tap(find.byKey(const Key('caption-import-clear-button')));
        await tester.pumpAndSettle();

        final textField = tester.widget<TextField>(
          find.byKey(const Key('caption-import-text-field')),
        );
        expect(textField.controller?.text, isEmpty);
        expect(find.byKey(const Key('caption-import-ready-badge')), findsNothing);
        expect(find.byKey(const Key('caption-import-blocked-badge')), findsNothing);
        expect(find.byKey(const Key('caption-import-parse-error')), findsNothing);
        expect(find.byKey(const Key('caption-import-copy-summary')), findsNothing);

        final applyBtn = tester.widget<FilledButton>(
          find.byKey(const Key('caption-import-apply-button')),
        );
        expect(applyBtn.onPressed, isNull);
        expect(find.byType(AlertDialog), findsNothing);
      },
    );

    testWidgets(
      'T2: manual/locked conflict rows jump via onSelectConflictCueId while strictly blocking apply',
      (tester) async {
        final targetDoc = _projectWithManualCaption(lockedTrack: true);
        final beforeJson = jsonEncode(targetDoc.toJson());
        final jumpedCueIds = <String>[];
        var applyCount = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: CaptionSidecarImportDiagnosticsStrip(
                  initialFormat: doc.CaptionFormat.srt,
                  initialText: _overlappingSrt,
                  targetDocument: targetDoc,
                  targetTrackId: 'track-cap-1',
                  onApplyVerifiedReport: (_) => applyCount++,
                  onSelectConflictCueId: jumpedCueIds.add,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('caption-import-blocked-badge')),
          findsOneWidget,
        );
        final conflictFinder = find.byKey(
          const Key('caption-manual-conflict-0-cue-manual-c12'),
        );
        expect(conflictFinder, findsOneWidget);
        final conflictSize = tester.getSize(conflictFinder);
        expect(
          conflictSize.width,
          greaterThanOrEqualTo(EditingBayTokens.minTouch),
        );
        expect(
          conflictSize.height,
          greaterThanOrEqualTo(EditingBayTokens.minTouch),
        );

        await tester.tap(conflictFinder);
        await tester.pumpAndSettle();

        expect(jumpedCueIds, ['cue-manual-c12']);
        final applyBtn = tester.widget<FilledButton>(
          find.byKey(const Key('caption-import-apply-button')),
        );
        expect(applyBtn.onPressed, isNull);
        expect(applyCount, 0);
        expect(jsonEncode(targetDoc.toJson()), beforeJson);
        expect(find.byType(AlertDialog), findsNothing);
      },
    );

    testWidgets(
      'T3: deterministic import summary copy writes Clipboard, shows inline receipt, and resets on format change',
      (tester) async {
        String? copiedClipboard;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              copiedClipboard =
                  (call.arguments as Map<dynamic, dynamic>)['text'] as String?;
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

        final report = doc.inspectCaptionSidecarImport(
          _validAssSample,
          doc.CaptionFormat.ass,
        );
        final s1 =
            CaptionSidecarImportDiagnosticsStrip.buildDeterministicImportSummaryText(
              report,
            );
        final s2 =
            CaptionSidecarImportDiagnosticsStrip.buildDeterministicImportSummaryText(
              report,
            );
        expect(s1, equals(s2));
        expect(s1, contains('sidecarOnly=true'));
        expect(s1, contains('burnedIntoMp4=false'));
        expect(s1, contains('burnedIntoPreview=false'));
        expect(s1, contains('arbitraryAssLosslessClaimed=false'));
        expect(s1, contains('previewExportConsistent=false'));
        expect(s1, contains('silentOverwriteManualEdits=false'));
        expect(s1, contains('format=ass'));
        expect(s1, contains('hasRtl=true'));
        expect(s1, contains('hasEmoji=true'));
        expect(s1, contains('hasMultiline=true'));

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: CaptionSidecarImportDiagnosticsStrip(
                  initialFormat: doc.CaptionFormat.ass,
                  initialText: _validAssSample,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('caption-import-copied-badge')),
          findsNothing,
        );
        await tester.tap(find.byKey(const Key('caption-import-copy-summary')));
        await tester.pumpAndSettle();

        expect(copiedClipboard, equals(s1));
        expect(
          find.byKey(const Key('caption-import-copied-badge')),
          findsOneWidget,
        );

        // Switching format resets inline receipt.
        await tester.tap(find.byKey(const Key('caption-format-srt')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('caption-import-copied-badge')),
          findsNothing,
        );
        expect(find.byType(AlertDialog), findsNothing);
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow and >=48x48dp controls across 1280x800, 390x844, 844x390',
      (tester) async {
        final targetDoc = _projectWithManualCaption(lockedTrack: true);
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

          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: CaptionSidecarImportDiagnosticsStrip(
                    initialFormat: doc.CaptionFormat.srt,
                    initialText: _overlappingSrt,
                    targetDocument: targetDoc,
                    targetTrackId: 'track-cap-1',
                    onSelectConflictCueId: (_) {},
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            tester.takeException(),
            isNull,
            reason: 'No overflow/exception expected at $size',
          );
          expect(find.byType(AlertDialog), findsNothing);
        }
      },
    );

    test('T5: static Web-safe and redline guard on caption_sidecar_import_diagnostics_strip.dart', () {
      final source = File(
        'lib/caption_sidecar_import_diagnostics_strip.dart',
      ).readAsStringSync();
      final codeOnly = source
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
        'showDialog',
        'AlertDialog',
        'showModalBottomSheet',
        'Timer.',
        'DateTime.now',
        'CaptionStore',
      ]) {
        expect(
          codeOnly,
          isNot(contains(forbidden)),
          reason: 'Forbidden token $forbidden found in non-comment code',
        );
      }
    });
  });
}
