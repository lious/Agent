// Caption Batch 22 (2026-12-24):
// Compact-viewport (390x844 & 320x568) RenderFlex zero-overflow fix for
// CaptionExportReadinessGateStrip and full 9-strip CaptionDeliveryDiagnosticsDock.
// Cloud Linux local Dart/Flutter widget test scope only; never burns captions
// into MP4 or preview frames; never claims arbitrary ASS lossless roundtrip.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_delivery_diagnostics_builder.dart';
import 'package:studio_editor_ui/caption_delivery_diagnostics_dock.dart';
import 'package:studio_editor_ui/caption_export_readiness_gate_strip.dart';

Map<String, Object?> _captionJson({
  required String id,
  required int startN,
  required int startD,
  required int durN,
  required int durD,
  required String text,
  List<String> manualFields = const <String>[],
}) => <String, Object?>{
  'id': id,
  'version': '0',
  'trackId': 'track-captions-1',
  'text': text,
  'language': 'zh-Hans',
  'manualFields': manualFields,
  'words': const <Object?>[],
  'styleEffectId': null,
  'speakerId': null,
  'timelineRange': <String, Object?>{
    'start': <String, Object?>{'n': '$startN', 'd': startD},
    'duration': <String, Object?>{'n': '$durN', 'd': durD},
  },
  'anchor': const <String, Object?>{
    'kind': 'absolute',
    'clipId': null,
    'range': null,
  },
};

doc.ProjectDocument _captionedDoc() {
  final base = doc.ProjectDocument.empty(
    namespace: Namespace('studio', 'test', 'caption-batch22'),
    projectId: 'caption-batch22-rich',
    title: 'Compact Captions B22',
  );
  final raw = base.toJson();
  final sequences = raw['sequences'] as List;
  final seq0 = Map<String, Object?>.from(sequences.first as Map);
  seq0['duration'] = const <String, Object?>{'n': '4', 'd': 1};
  seq0['tracks'] = <Map<String, Object?>>[
    <String, Object?>{
      'id': 'track-captions-1',
      'sequenceId': 'sequence-main',
      'kind': 'caption',
      'name': 'Captions',
      'order': 0,
      'locked': false,
      'targeted': false,
      'muted': false,
      'solo': false,
      'syncLock': false,
      'busId': null,
      'items': const <Object?>[],
    },
  ];
  raw['sequences'] = <Object?>[seq0];
  raw['captions'] = <Object?>[
    _captionJson(
      id: 'cue-manual-1',
      startN: 0,
      startD: 1,
      durN: 2,
      durD: 1,
      text: '手改保留台词 🎬',
      manualFields: const <String>['text'],
    ),
    _captionJson(
      id: 'cue-asr-2',
      startN: 2,
      startD: 1,
      durN: 2,
      durD: 1,
      text: '原始语音识别',
    ),
  ];
  return doc.ProjectDocument.fromJson(raw);
}

doc.BilingualSubtitleTrack _sampleBilingualTrack() =>
    doc.BilingualSubtitleTrack(
      primaryLanguage: 'zh-Hans',
      secondaryLanguage: 'en',
      cues: <doc.BilingualSubtitleCue>[
        doc.BilingualSubtitleCue(
          id: 'bi-1',
          startMs: 0,
          endMs: 2000,
          primaryText: '你好，世界',
          secondaryText: 'Hello, world',
          primaryLanguage: 'zh-Hans',
          secondaryLanguage: 'en',
        ),
      ],
    );

const List<doc.CaptionAsrCandidateCue> _sampleAsrCandidates =
    <doc.CaptionAsrCandidateCue>[
      doc.CaptionAsrCandidateCue(
        cueId: 'cue-manual-1',
        startUs: 0,
        endUs: 2000000,
        text: 'ASR 试图覆盖手改文本',
      ),
      doc.CaptionAsrCandidateCue(
        cueId: 'cue-asr-2',
        startUs: 2000000,
        endUs: 4000000,
        text: 'ASR 修正后的未手改文本',
      ),
    ];

const String _sampleSrtImportText = '''
1
00:00:00,000 --> 00:00:02,000
导入预检测试字幕
''';

void main() {
  group('Caption Batch 22: compact readiness strip & full 9-strip dock wrap', () {
    testWidgets(
      'T1: CaptionExportReadinessGateStrip renders at 390x844 and 320x568 with zero overflow, >=48dp toggle, and live toggle recompute',
      (WidgetTester tester) async {
        final data = CaptionDeliveryDiagnosticsBuilder.fromProjectDocument(
          _captionedDoc(),
        );

        for (final size in const <Size>[Size(390, 844), Size(320, 568)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: CaptionExportReadinessGateStrip(
                    key: ValueKey<Size>(size),
                    label: data.readinessLabel!,
                    styleAudit: data.styleAudit!,
                    fpsAudit: data.fpsAudit!,
                    overlapAudit: data.overlapAudit!,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          final toggleText = find.textContaining('blockOnOverlapConflicts');
          expect(toggleText, findsOneWidget);
          expect(find.textContaining('开启'), findsOneWidget);

          final toggleInkWell = find.ancestor(
            of: toggleText,
            matching: find.byType(InkWell),
          );
          final toggleSize = tester.getSize(toggleInkWell.first);
          expect(toggleSize.width, greaterThanOrEqualTo(48.0));
          expect(toggleSize.height, greaterThanOrEqualTo(48.0));

          await tester.tap(toggleInkWell.first);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.textContaining('关闭'), findsOneWidget);
        }
      },
    );

    testWidgets(
      'T2: full 9-strip CaptionDeliveryDiagnosticsDock(initiallyExpanded: true) renders at 390x844 and 1280x800 with zero overflow',
      (WidgetTester tester) async {
        final data = CaptionDeliveryDiagnosticsBuilder.fromProjectDocument(
          _captionedDoc(),
          bilingualTrack: _sampleBilingualTrack(),
          importPreviewSidecarText: _sampleSrtImportText,
          asrCandidates: _sampleAsrCandidates,
        );

        for (final size in const <Size>[Size(390, 844), Size(1280, 800)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: CaptionDeliveryDiagnosticsDock(
                    data: data,
                    initiallyExpanded: true,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(CaptionDeliveryDiagnosticsDock), findsOneWidget);
          expect(find.byType(CaptionExportReadinessGateStrip), findsOneWidget);
        }
      },
    );
  });
}
