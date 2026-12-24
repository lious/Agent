// Caption Batch 21 (2026-12-24):
// Real-document CaptionDeliveryDiagnosticsBuilder remaining 4 strips wiring
// (Strip 8 importMergeDocument, Strip 6 bilingualTrack/bilingualAudits,
// Strip 7 importPreviewSidecarText, Strip 9 asrCandidates with manualFields
// protection).
// Cloud Linux local Dart/Flutter widget test scope only; never burns captions
// into MP4 or preview frames; never claims arbitrary ASS lossless roundtrip.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_delivery_diagnostics_builder.dart';
import 'package:studio_editor_ui/caption_delivery_diagnostics_dock.dart';

doc.ProjectDocument _emptyDoc() => doc.ProjectDocument.empty(
  namespace: Namespace('studio', 'test', 'caption-batch21'),
  projectId: 'caption-batch21-empty',
  title: 'Empty Captions B21',
);

Map<String, Object?> _captionJson({
  required String id,
  required int startN,
  required int startD,
  required int durN,
  required int durD,
  required String text,
  String language = 'zh-Hans',
  List<String> manualFields = const <String>[],
}) => <String, Object?>{
  'id': id,
  'version': '0',
  'trackId': 'track-captions-1',
  'text': text,
  'language': language,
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
    namespace: Namespace('studio', 'test', 'caption-batch21'),
    projectId: 'caption-batch21-rich',
    title: 'Rich Captions B21',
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
      manualFields: const <String>[],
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
        doc.BilingualSubtitleCue(
          id: 'bi-2',
          startMs: 2100,
          endMs: 4200,
          primaryText: '外挂字幕零烧录',
          secondaryText: 'Sidecar captions never burn in',
          primaryLanguage: 'zh-Hans',
          secondaryLanguage: 'en',
        ),
      ],
    );

List<doc.CaptionAsrCandidateCue> _sampleAsrCandidates() =>
    const <doc.CaptionAsrCandidateCue>[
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
  group('Caption Batch 21: remaining 4 dock strips wiring', () {
    test(
      'T1: empty doc keeps honest empty state; captioned doc binds Strip 8 without faking Strips 6/7/9',
      () {
        final emptyData = CaptionDeliveryDiagnosticsBuilder.fromProjectDocument(
          _emptyDoc(),
        );
        expect(emptyData.hasAnyArtifact, isFalse);
        expect(emptyData.importMergeDocument, isNull);

        final captioned = _captionedDoc();
        final beforeJson = jsonEncode(captioned.toJson());
        final data = CaptionDeliveryDiagnosticsBuilder.fromProjectDocument(
          captioned,
        );

        expect(data.hasAnyArtifact, isTrue);
        expect(data.importMergeDocument, same(captioned));
        expect(data.bilingualTrack, isNull);
        expect(data.bilingualAudits, isEmpty);
        expect(data.importDiagnosticsInitialText, isNull);
        expect(data.importDiagnosticsTargetDocument, isNull);
        expect(data.asrExistingCues, isNull);
        expect(data.asrCandidates, isNull);
        expect(data.asrMergePlan, isNull);
        expect(jsonEncode(captioned.toJson()), equals(beforeJson));
      },
    );

    test(
      'T2: optional bilingualTrack derives real bilingualAudits across formats and feeds deliveryManifest',
      () {
        final captioned = _captionedDoc();
        final beforeJson = jsonEncode(captioned.toJson());
        final track = _sampleBilingualTrack();
        const formats = <doc.CaptionFormat>[
          doc.CaptionFormat.srt,
          doc.CaptionFormat.vtt,
          doc.CaptionFormat.ass,
        ];

        final data = CaptionDeliveryDiagnosticsBuilder.fromProjectDocument(
          captioned,
          formats: formats,
          bilingualTrack: track,
        );

        expect(data.bilingualTrack, same(track));
        expect(data.bilingualAudits, hasLength(formats.length));
        expect(
          data.bilingualAudits.map((r) => r.format).toList(),
          equals(formats),
        );
        expect(data.deliveryManifest, isNotNull);
        final expectedManifest = doc.buildCaptionSidecarDeliveryManifest(
          deliveryLabel: data.deliveryManifestLabel!,
          readinessGate: data.readinessGate!,
          bilingualAudits: data.bilingualAudits,
        );
        expect(
          data.deliveryManifest!.manifestSha256,
          equals(expectedManifest.manifestSha256),
        );
        expect(data.deliveryManifest!.entries, hasLength(formats.length));
        expect(jsonEncode(captioned.toJson()), equals(beforeJson));
      },
    );

    test(
      'T3: optional asrCandidates preserves live CaptionCue.manualFields so ASR never overwrites manual edits',
      () {
        final captioned = _captionedDoc();
        final beforeJson = jsonEncode(captioned.toJson());
        final candidates = _sampleAsrCandidates();

        final data = CaptionDeliveryDiagnosticsBuilder.fromProjectDocument(
          captioned,
          asrCandidates: candidates,
        );

        expect(data.asrExistingCues, isNotNull);
        expect(data.asrExistingCues, hasLength(2));
        final manualSnapshot = data.asrExistingCues!.firstWhere(
          (c) => c.cueId == 'cue-manual-1',
        );
        expect(manualSnapshot.manualFields, contains('text'));
        expect(data.asrCandidates, equals(candidates));
        expect(data.asrMergePlan, isNotNull);

        final manualDecision = data.asrMergePlan!.decisions.firstWhere(
          (d) => d.cueId == 'cue-manual-1',
        );
        expect(manualDecision.blockedAsrOverrideFields, contains('text'));
        expect(manualDecision.preservedManualFields, contains('text'));
        expect(manualDecision.mergedText, equals('手改保留台词 🎬'));

        final unprotectedDecision = data.asrMergePlan!.decisions.firstWhere(
          (d) => d.cueId == 'cue-asr-2',
        );
        expect(unprotectedDecision.mergedText, equals('ASR 修正后的未手改文本'));
        expect(data.deliveryManifest, isNotNull);
        final expectedManifest = doc.buildCaptionSidecarDeliveryManifest(
          deliveryLabel: data.deliveryManifestLabel!,
          readinessGate: data.readinessGate!,
          asrMergePlan: data.asrMergePlan,
        );
        expect(
          data.deliveryManifest!.manifestSha256,
          equals(expectedManifest.manifestSha256),
        );
        expect(jsonEncode(captioned.toJson()), equals(beforeJson));
      },
    );

    test(
      'T4: optional importPreviewSidecarText ignores blank strings and binds real text with targetDocument',
      () {
        final captioned = _captionedDoc();

        final blankData = CaptionDeliveryDiagnosticsBuilder.fromProjectDocument(
          captioned,
          importPreviewSidecarText: '   \n\t  ',
        );
        expect(blankData.importDiagnosticsInitialText, isNull);
        expect(blankData.importDiagnosticsTargetDocument, isNull);

        final realData = CaptionDeliveryDiagnosticsBuilder.fromProjectDocument(
          captioned,
          importPreviewSidecarText: _sampleSrtImportText,
        );
        expect(
          realData.importDiagnosticsInitialText,
          equals(_sampleSrtImportText),
        );
        expect(realData.importDiagnosticsTargetDocument, same(captioned));
      },
    );

    testWidgets(
      'T5: all 9 real strips render inside CaptionDeliveryDiagnosticsDock at 1280x800 and all 4 newly wired strips + dock header render at 390x844 with zero overflow',
      (WidgetTester tester) async {
        final captioned = _captionedDoc();
        final data = CaptionDeliveryDiagnosticsBuilder.fromProjectDocument(
          captioned,
          bilingualTrack: _sampleBilingualTrack(),
          importPreviewSidecarText: _sampleSrtImportText,
          asrCandidates: _sampleAsrCandidates(),
        );

        expect(data.importMergeDocument, same(captioned));
        expect(data.bilingualTrack, isNotNull);
        expect(data.importDiagnosticsInitialText, isNotNull);
        expect(data.asrMergePlan, isNotNull);

        // 1280x800 desktop: full 9-strip dock expanded with zero overflow.
        tester.view.physicalSize = const Size(1280, 800);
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

        // 390x844 compact: dock header + all 4 newly wired strips (6/7/8/9)
        // render with zero RenderFlex overflow.
        final newlyWiredOnly = CaptionDeliveryDiagnosticsData(
          bilingualTrack: data.bilingualTrack,
          bilingualAudits: data.bilingualAudits,
          importDiagnosticsInitialText: data.importDiagnosticsInitialText,
          importDiagnosticsTargetDocument: data.importDiagnosticsTargetDocument,
          importMergeDocument: data.importMergeDocument,
          asrExistingCues: data.asrExistingCues,
          asrCandidates: data.asrCandidates,
          asrMergePlan: data.asrMergePlan,
        );
        tester.view.physicalSize = const Size(390, 844);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: CaptionDeliveryDiagnosticsDock(
                  data: newlyWiredOnly,
                  initiallyExpanded: true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(CaptionDeliveryDiagnosticsDock), findsOneWidget);
      },
    );
  });
}
