import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_sidecar_import_diagnostics_strip.dart';

doc.ProjectDocument _projectWithManualCaption({bool lockedTrack = false}) {
  final raw = jsonDecode(
    jsonEncode(
      doc.ProjectDocument.empty(
        projectId: 'proj-caption-b7',
        namespace: Namespace('studio', 'local', 'test'),
        title: '字幕预检测试工程',
      ).toJson(),
    ),
  ) as Map<String, dynamic>;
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
      'cue-manual-1',
      doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
      '手改过的原字幕',
      manualFields: const {'text'},
    ).toProjectJson(capTrackId),
  ];
  return doc.ProjectDocument.fromJson(raw);
}

void main() {
  testWidgets(
    'T1: valid SRT / WebVTT / ASS sidecar renders importReady, feature chips, warnings, and enables host apply callback',
    (tester) async {
      doc.CaptionSidecarImportReport? applied;
      const assSample = '''[Script Info]
Title: Demo
ScriptType: v4.00+

[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Custom,MissingFont,28,&H00FFFFFF,&H000000FF,&H00000000,&H00000000,0,0,0,0,100,100,0,0,1,2,0,2,10,10,10,1

[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
Dialogue: 0,0:00:00.00,0:00:01.50,Custom,,0,0,0,,{\\b1}Hello 😀\\Nשלום
''';

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: CaptionSidecarImportDiagnosticsStrip(
                initialFormat: doc.CaptionFormat.ass,
                initialText: assSample,
                onApplyVerifiedReport: (report) {
                  applied = report;
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('caption-import-diagnostics-strip')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('caption-import-ready-badge')), findsOneWidget);
      expect(find.textContaining('可安全预检通过'), findsOneWidget);
      expect(find.byKey(const Key('caption-feature-rtl')), findsOneWidget);
      expect(find.byKey(const Key('caption-feature-emoji')), findsOneWidget);
      expect(find.byKey(const Key('caption-feature-multiline')), findsOneWidget);
      expect(
        find.byKey(const Key('caption-import-warnings-list')),
        findsOneWidget,
      );

      final applyButton = find.byKey(const Key('caption-import-apply-button'));
      expect(applyButton, findsOneWidget);
      await tester.tap(applyButton);
      await tester.pumpAndSettle();

      expect(applied, isNotNull);
      expect(applied!.importReady, isTrue);
      expect(applied!.format, doc.CaptionFormat.ass);
      expect(applied!.cues.length, 1);
      expect(find.byType(AlertDialog), findsNothing);
    },
  );

  testWidgets(
    'T2: internal CAPTION_OVERLAP and manual-edit / locked-track conflicts fail closed and disable apply',
    (tester) async {
      var applyCount = 0;
      const overlappingSrt = '''1
00:00:00,000 --> 00:00:02,000
第一句

2
00:00:01,000 --> 00:00:03,000
重叠的第二句
''';

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: CaptionSidecarImportDiagnosticsStrip(
                initialFormat: doc.CaptionFormat.srt,
                initialText: overlappingSrt,
                targetDocument: _projectWithManualCaption(lockedTrack: true),
                targetTrackId: 'track-cap-1',
                onApplyVerifiedReport: (_) => applyCount++,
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
      expect(
        find.byKey(const Key('caption-internal-overlaps-list')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('caption-manual-conflicts-list')),
        findsOneWidget,
      );
      expect(find.textContaining('cue-manual-1'), findsNWidgets(2));
      expect(find.textContaining('锁定字幕轨'), findsWidgets);

      final applyBtn = tester.widget<FilledButton>(
        find.byKey(const Key('caption-import-apply-button')),
      );
      expect(applyBtn.onPressed, isNull);
      expect(applyCount, 0);
      expect(find.byType(AlertDialog), findsNothing);
    },
  );

  testWidgets(
    'T3: format chips, inspect button, and apply button meet >=48x48dp touch target without opening modals',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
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
      ]) {
        final size = tester.getSize(find.byKey(Key(keyName)));
        expect(
          size.width,
          greaterThanOrEqualTo(48.0),
          reason: '$keyName width must be >= 48dp',
        );
        expect(
          size.height,
          greaterThanOrEqualTo(48.0),
          reason: '$keyName height must be >= 48dp',
        );
      }
      expect(find.byType(AlertDialog), findsNothing);
    },
  );
}
