// Slice C9 (2026-12-25):
// CaptionDeliveryDiagnosticsDock deterministic JSON evidence summary inline
// preview & one-click clipboard copy tests (T1-T5).
// Cloud Linux local Flutter widget test scope only; sidecar-only zero burn-in;
// never claims arbitrary ASS lossless roundtrip or preview/export consistency.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_delivery_diagnostics_builder.dart';
import 'package:studio_editor_ui/caption_delivery_diagnostics_dock.dart';

doc.ProjectDocument _captionedDoc() {
  final base = doc.ProjectDocument.empty(
    namespace: Namespace('studio', 'test', 'caption-c9'),
    projectId: 'caption-c9-rich',
    title: 'Caption C9 Rich',
  );
  final raw = base.toJson();
  final sequences = raw['sequences'] as List;
  final seq0 = Map<String, Object?>.from(sequences.first as Map);
  seq0['duration'] = const <String, Object?>{'n': '2', 'd': 1};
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
  sequences[0] = seq0;
  raw['captions'] = <Map<String, Object?>>[
    <String, Object?>{
      'id': 'cue-1',
      'version': '0',
      'trackId': 'track-captions-1',
      'text': '你好 مرحبا 😀\n第二行字幕',
      'language': 'zh-Hans',
      'manualFields': const <String>['text'],
      'words': const <Object?>[],
      'styleEffectId': null,
      'speakerId': null,
      'timelineRange': const <String, Object?>{
        'start': <String, Object?>{'n': '0', 'd': 1},
        'duration': <String, Object?>{'n': '2', 'd': 1},
      },
      'anchor': const <String, Object?>{
        'kind': 'absolute',
        'clipId': null,
        'range': null,
      },
    },
  ];
  return doc.ProjectDocument.fromJson(raw);
}

CaptionDeliveryDiagnosticsData _buildSampleData() {
  return CaptionDeliveryDiagnosticsBuilder.fromProjectDocument(_captionedDoc());
}

Widget _wrapDock({
  required CaptionDeliveryDiagnosticsData? data,
  bool initiallyExpanded = true,
  ValueChanged<String>? onEvidenceJsonCopied,
}) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: CaptionDeliveryDiagnosticsDock(
          data: data,
          initiallyExpanded: initiallyExpanded,
          onEvidenceJsonCopied: onEvidenceJsonCopied,
        ),
      ),
    ),
  );
}

void main() {
  group('Slice C9: CaptionDeliveryDiagnosticsDock deterministic JSON evidence', () {
    test('T1: deterministic JSON & all 6 permanent caption honesty locks', () {
      final emptyJson1 =
          CaptionDeliveryDiagnosticsDock.buildDeterministicEvidenceJson(null);
      final emptyJson2 =
          CaptionDeliveryDiagnosticsDock.buildDeterministicEvidenceJson(
            const CaptionDeliveryDiagnosticsData(),
          );
      expect(emptyJson1, equals(emptyJson2));
      expect(
        const CaptionDeliveryDiagnosticsData().toDeterministicEvidenceJson(),
        equals(emptyJson1),
      );

      final emptyDecoded = jsonDecode(emptyJson1) as Map<String, Object?>;
      expect(
        emptyDecoded['schema'],
        equals('studio.caption.delivery.evidence.v1'),
      );
      expect(emptyDecoded['supportedStripCount'], equals(9));
      expect(emptyDecoded['activeStripCount'], equals(0));
      expect(emptyDecoded['hasAnyArtifact'], isFalse);

      final emptyStrips = emptyDecoded['activeStrips']! as Map<String, Object?>;
      expect(emptyStrips.length, equals(9));
      for (final entry in emptyStrips.entries) {
        expect(entry.value, isFalse, reason: '${entry.key} must be false');
      }

      final emptyCounts = emptyDecoded['counts']! as Map<String, Object?>;
      expect(emptyCounts['bilingualAuditCount'], equals(0));
      expect(emptyCounts['asrExistingCueCount'], equals(0));
      expect(emptyCounts['asrCandidateCount'], equals(0));
      expect(emptyCounts['hasPreassembledPackage'], isFalse);
      expect(emptyCounts['hasImportDiagnosticsText'], isFalse);
      expect(emptyCounts['hasReadinessGate'], isFalse);

      final sample = _buildSampleData();
      final jsonA = sample.toDeterministicEvidenceJson();
      final jsonB =
          CaptionDeliveryDiagnosticsDock.buildDeterministicEvidenceJson(sample);
      expect(jsonA, equals(jsonB));

      final decoded = jsonDecode(jsonA) as Map<String, Object?>;
      expect(decoded['schema'], equals('studio.caption.delivery.evidence.v1'));
      expect(decoded['supportedStripCount'], equals(9));
      expect(decoded['hasAnyArtifact'], isTrue);
      expect(decoded['activeStripCount']! as int, greaterThan(0));

      final activeStrips = decoded['activeStrips']! as Map<String, Object?>;
      final trueStripCount = activeStrips.values.where((v) => v == true).length;
      expect(decoded['activeStripCount'], equals(trueStripCount));

      final locks = decoded['captionHonestyLocks']! as Map<String, Object?>;
      expect(locks['sidecarOnlyZeroBurnIn'], isTrue);
      expect(locks['burnInToMp4OrPreview'], isFalse);
      expect(locks['asrOverwritesManualEdits'], isFalse);
      expect(locks['arbitraryAssLosslessRoundtrip'], isFalse);
      expect(locks['previewExportConsistent'], isFalse);
      expect(locks['verifiedOnCloudLinuxOnly'], isTrue);
    });

    testWidgets(
      'T2: inline preview toggle, one-click clipboard copy, and zero dialogs',
      (WidgetTester tester) async {
        String? clipboardText;
        String? callbackText;

        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (
              MethodCall call,
            ) async {
              if (call.method == 'Clipboard.setData') {
                final args = call.arguments as Map<Object?, Object?>?;
                clipboardText = args?['text'] as String?;
              }
              return null;
            });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        final sample = _buildSampleData();
        final expectedJson = sample.toDeterministicEvidenceJson();

        await tester.pumpWidget(
          _wrapDock(
            data: sample,
            onEvidenceJsonCopied: (text) => callbackText = text,
          ),
        );

        // JSON preview is collapsed by default.
        expect(
          find.byKey(CaptionDeliveryDiagnosticsDock.evidenceJsonPreviewKey),
          findsNothing,
        );
        expect(
          find.byKey(CaptionDeliveryDiagnosticsDock.copiedNoticeKey),
          findsNothing,
        );

        // Toggle inline JSON preview open.
        await tester.tap(
          find.byKey(CaptionDeliveryDiagnosticsDock.toggleEvidenceJsonKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(CaptionDeliveryDiagnosticsDock.evidenceJsonPreviewKey),
          findsOneWidget,
        );
        expect(find.textContaining('studio.caption.delivery.evidence.v1'), findsOneWidget);
        expect(find.textContaining('"sidecarOnlyZeroBurnIn": true'), findsOneWidget);

        // Copy JSON to clipboard inline with zero dialogs.
        await tester.tap(
          find.byKey(CaptionDeliveryDiagnosticsDock.copyEvidenceJsonKey),
        );
        await tester.pumpAndSettle();

        expect(clipboardText, equals(expectedJson));
        expect(callbackText, equals(expectedJson));
        expect(
          find.byKey(CaptionDeliveryDiagnosticsDock.copiedNoticeKey),
          findsOneWidget,
        );
        expect(find.byType(Dialog), findsNothing);
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.byType(BottomSheet), findsNothing);

        // Collapse preview back.
        await tester.tap(
          find.byKey(CaptionDeliveryDiagnosticsDock.toggleEvidenceJsonKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(CaptionDeliveryDiagnosticsDock.evidenceJsonPreviewKey),
          findsNothing,
        );
      },
    );

    testWidgets('T3: live data switch updates expanded JSON preview cleanly', (
      WidgetTester tester,
    ) async {
      final sample = _buildSampleData();

      await tester.pumpWidget(
        _wrapDock(data: const CaptionDeliveryDiagnosticsData()),
      );
      await tester.tap(
        find.byKey(CaptionDeliveryDiagnosticsDock.toggleEvidenceJsonKey),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('"hasAnyArtifact": false'), findsOneWidget);
      expect(find.textContaining('"activeStripCount": 0'), findsOneWidget);

      await tester.pumpWidget(_wrapDock(data: sample));
      await tester.pumpAndSettle();
      expect(find.textContaining('"hasAnyArtifact": true'), findsOneWidget);

      await tester.pumpWidget(_wrapDock(data: null));
      await tester.pumpAndSettle();
      expect(find.textContaining('"hasAnyArtifact": false'), findsOneWidget);
      expect(find.textContaining('"activeStripCount": 0'), findsOneWidget);
    });

    testWidgets(
      'T4: zero overflow & >=48x48dp touch targets across 1280x800, 390x844, 844x390',
      (WidgetTester tester) async {
        final sample = _buildSampleData();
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

          await tester.pumpWidget(_wrapDock(data: sample));
          await tester.tap(
            find.byKey(CaptionDeliveryDiagnosticsDock.toggleEvidenceJsonKey),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);

          for (final key in <Key>[
            CaptionDeliveryDiagnosticsDock.toggleHeaderKey,
            CaptionDeliveryDiagnosticsDock.toggleEvidenceJsonKey,
            CaptionDeliveryDiagnosticsDock.copyEvidenceJsonKey,
          ]) {
            final rect = tester.getRect(find.byKey(key));
            expect(
              rect.width,
              greaterThanOrEqualTo(48.0),
              reason: '$key width < 48 on $size',
            );
            expect(
              rect.height,
              greaterThanOrEqualTo(48.0),
              reason: '$key height < 48 on $size',
            );
          }

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
        }
      },
    );

    test('T5: static Web-safe & redline guard on caption_delivery_diagnostics_dock.dart', () {
      final source = File(
        'lib/caption_delivery_diagnostics_dock.dart',
      ).readAsStringSync();
      const forbidden = <String>[
        'package:flutter/material.dart',
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'package:studio_editor_ui/studio_editor_ui.dart',
        'package:studio_sdk/studio_sdk.dart',
        'Color(0x',
        'showDialog(',
        'AlertDialog(',
        'showModalBottomSheet(',
        'DateTime.now',
        'Timer.',
        'syncLock',
        'SetAudioTrackState',
      ];
      for (final token in forbidden) {
        expect(
          source.contains(token),
          isFalse,
          reason: 'Forbidden token found in caption_delivery_diagnostics_dock.dart: $token',
        );
      }
    });
  });
}
