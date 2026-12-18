import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_sidecar_bundle_export_strip.dart';

doc.ProjectDocument _sampleDocument({bool overlapping = false}) {
  final raw =
      jsonDecode(
            jsonEncode(
              doc.ProjectDocument.empty(
                projectId: 'proj-caption-b9',
                namespace: Namespace('studio', 'local', 'test'),
                title: '多格式字幕边车打包测试工程',
              ).toJson(),
            ),
          )
          as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  final tracks = (seq['tracks'] as List).cast<Map<String, dynamic>>();
  String? capTrackId;
  for (final t in tracks) {
    if (t['kind'] == 'caption') {
      capTrackId = t['id'] as String;
      break;
    }
  }
  if (capTrackId == null) {
    capTrackId = 'track-cap-b9';
    tracks.add(<String, dynamic>{
      'id': capTrackId,
      'sequenceId': seq['id'],
      'kind': 'caption',
      'name': 'Captions',
      'locked': false,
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
  final cues = overlapping
      ? <doc.CaptionCue>[
          doc.CaptionCue(
            'c1',
            doc.TimeRange(doc.Q.of(0), doc.Q.of(3)),
            'Hello 你好 مرحبا 😊',
          ),
          doc.CaptionCue(
            'c2',
            doc.TimeRange(doc.Q.of(2), doc.Q.of(3)),
            'Overlapping cue',
          ),
        ]
      : <doc.CaptionCue>[
          doc.CaptionCue(
            'c1',
            doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
            'Hello 你好 مرحبا 😊',
          ),
          doc.CaptionCue(
            'c2',
            doc.TimeRange(doc.Q.of(3), doc.Q.of(2)),
            'Second line',
          ),
        ];
  raw['captions'] = [for (final cue in cues) cue.toProjectJson(capTrackId)];
  return doc.ProjectDocument.fromJson(raw);
}

doc.AssFontLayoutPolicy _fallbackPolicy() {
  return doc.AssFontLayoutPolicy(
    requestedFontFamily: 'CustomBrandSans',
    availableFontFamilies: const <String>{'NotoSansMulti'},
    fallbackFontFamilies: const <String>['NotoSansMulti'],
    scriptCoverage: const <String, Set<String>>{
      'NotoSansMulti': <String>{'Latn', 'Han', 'Arab', 'Zsye'},
    },
  );
}

Widget _wrap(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: SizedBox(width: 960, child: child),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'T1: exports multi-format bundle and renders ASS font fallback audit with scripts, RTL, and Emoji badges',
    (WidgetTester tester) async {
      doc.CaptionSidecarBundleResult? exportedBundle;

      await tester.pumpWidget(
        _wrap(
          CaptionSidecarBundleExportStrip(
            document: _sampleDocument(),
            fontPolicy: _fallbackPolicy(),
            onExportBundle: (result) => exportedBundle = result,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('SRT'), findsWidgets);
      expect(find.textContaining('WebVTT'), findsWidgets);
      expect(find.textContaining('ASS'), findsWidgets);
      expect(find.textContaining('CustomBrandSans'), findsWidgets);
      expect(find.textContaining('NotoSansMulti'), findsWidgets);
      expect(find.textContaining('已触发回退'), findsOneWidget);
      expect(find.textContaining('RTL'), findsWidgets);
      expect(find.textContaining('Emoji'), findsWidgets);
      expect(find.textContaining('Han'), findsWidgets);
      expect(find.textContaining('Arab'), findsWidgets);

      final exportBtn = find.byKey(
        const ValueKey<String>('caption_bundle_export_button'),
      );
      expect(exportBtn, findsOneWidget);
      await tester.tap(exportBtn);
      await tester.pumpAndSettle();

      expect(exportedBundle, isNotNull);
      expect(exportedBundle!.allReady, isTrue);
      expect(exportedBundle!.entries[doc.CaptionFormat.srt]?.export, isNotNull);
      expect(exportedBundle!.entries[doc.CaptionFormat.vtt]?.export, isNotNull);
      expect(exportedBundle!.entries[doc.CaptionFormat.ass]?.export, isNotNull);
    },
  );

  testWidgets(
    'T2: isolates missing AssFontLayoutPolicy to ASS only, guards empty format selection inline, and blocks all on CAPTION_OVERLAP',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        _wrap(
          CaptionSidecarBundleExportStrip(
            document: _sampleDocument(),
            fontPolicy: null,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('ASS_EXPORT_FONT_POLICY_REQUIRED'),
        findsWidgets,
      );
      expect(find.textContaining('可导出'), findsNWidgets(2));
      expect(find.textContaining('已阻断'), findsWidgets);

      // Deselect all three formats -> inline hint, preview button disabled, no crash
      await tester.tap(
        find.byKey(const ValueKey<String>('caption_bundle_chip_srt')),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('caption_bundle_chip_vtt')),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('caption_bundle_chip_ass')),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('请至少选择一种边车格式'), findsOneWidget);
      final previewButton = tester.widget<ElevatedButton>(
        find.descendant(
          of: find.byKey(
            const ValueKey<String>('caption_bundle_preview_button'),
          ),
          matching: find.byType(ElevatedButton),
        ),
      );
      expect(previewButton.onPressed, isNull);

      // Overlapping cues -> CAPTION_OVERLAP blocks all selected formats
      await tester.pumpWidget(
        _wrap(
          CaptionSidecarBundleExportStrip(
            document: _sampleDocument(overlapping: true),
            fontPolicy: _fallbackPolicy(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Re-enable SRT so overlap blocking is evaluated on an active selection
      await tester.tap(
        find.byKey(const ValueKey<String>('caption_bundle_chip_srt')),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('CAPTION_OVERLAP'), findsWidgets);
      final exportBtnWidget = tester.widget<ElevatedButton>(
        find.descendant(
          of: find.byKey(
            const ValueKey<String>('caption_bundle_export_button'),
          ),
          matching: find.byType(ElevatedButton),
        ),
      );
      expect(exportBtnWidget.onPressed, isNull);
    },
  );

  testWidgets(
    'T3: enforces >=48x48dp touch targets, zero modal dialogs, and permanent never-burn-in notice',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        _wrap(
          CaptionSidecarBundleExportStrip(
            document: _sampleDocument(),
            fontPolicy: _fallbackPolicy(),
            onExportBundle: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      for (final keyName in const <String>[
        'caption_bundle_chip_srt',
        'caption_bundle_chip_vtt',
        'caption_bundle_chip_ass',
        'caption_bundle_preview_button',
        'caption_bundle_export_button',
      ]) {
        final size = tester.getSize(find.byKey(ValueKey<String>(keyName)));
        expect(size.width, greaterThanOrEqualTo(48.0), reason: '$keyName width');
        expect(size.height, greaterThanOrEqualTo(48.0), reason: '$keyName height');
      }

      expect(find.byType(Dialog), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.textContaining('绝不烧录字幕进 MP4 或预览帧'), findsOneWidget);
    },
  );
}
