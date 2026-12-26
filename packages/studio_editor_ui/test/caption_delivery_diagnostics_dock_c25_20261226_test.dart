// Slice C25 (2026-12-26):
// CaptionDeliveryDiagnosticsDock CapCut polish (4-state liveRegion status badge,
// partition filters + honest filterEmptyKey, MergeSemantics + Semantics(button, selected),
// 6 permanentHonestyLocks & timer-free multi-route copied-notice auto-reset).
// Cloud Linux local Flutter widget test scope only; sidecar-only zero burn-in.

import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/caption_asr_field_merge_planner.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_delivery_diagnostics_builder.dart';
import 'package:studio_editor_ui/caption_delivery_diagnostics_dock.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

doc.ProjectDocument _captionedDoc() {
  final base = doc.ProjectDocument.empty(
    namespace: Namespace('studio', 'test', 'caption-c25'),
    projectId: 'caption-c25-rich',
    title: 'Caption C25 Rich',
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

CaptionDeliveryDiagnosticsData _fullNineStripData() {
  final docSample = _captionedDoc();
  final built = CaptionDeliveryDiagnosticsBuilder.fromProjectDocument(
    docSample,
  );
  return CaptionDeliveryDiagnosticsData(
    readinessLabel: built.readinessLabel,
    styleAudit: built.styleAudit,
    fpsAudit: built.fpsAudit,
    overlapAudit: built.overlapAudit,
    bundleDocument: built.bundleDocument ?? docSample,
    deliveryManifestLabel: built.deliveryManifestLabel,
    readinessGate: built.readinessGate,
    bilingualAudits: built.bilingualAudits,
    asrMergePlan: built.asrMergePlan,
    deliveryPackageBaseName: built.deliveryPackageBaseName,
    deliveryManifest: built.deliveryManifest,
    deliveryBundle: built.deliveryBundle,
    preassembledPackage: built.preassembledPackage,
    roundtripDocument: built.roundtripDocument ?? docSample,
    bilingualTrack:
        built.bilingualTrack ??
        doc.BilingualSubtitleTrack(
          primaryLanguage: 'zh-Hans',
          secondaryLanguage: 'en',
          cues: const <doc.BilingualSubtitleCue>[],
        ),
    importDiagnosticsInitialText:
        built.importDiagnosticsInitialText ??
        '1\n00:00:00,000 --> 00:00:02,000\n你好\n',
    importDiagnosticsTargetDocument:
        built.importDiagnosticsTargetDocument ?? docSample,
    importMergeDocument: built.importMergeDocument ?? docSample,
    asrExistingCues:
        built.asrExistingCues ??
        const <CaptionAsrFieldCueSnapshot>[
          CaptionAsrFieldCueSnapshot(
            cueId: 'cue-1',
            startUs: 0,
            endUs: 2000000,
            text: '你好',
            manualFields: <String>{'text'},
          ),
        ],
    asrCandidates:
        built.asrCandidates ??
        const <CaptionAsrCandidateCue>[
          CaptionAsrCandidateCue(
            cueId: 'cue-1',
            startUs: 0,
            endUs: 2000000,
            text: 'ASR 覆盖尝试',
          ),
        ],
  );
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
  group('Slice C25: CaptionDeliveryDiagnosticsDock CapCut polish', () {
    testWidgets(
      'T1: preserves legacy 7 Keys & JSON schema, renders 4-state liveRegion statusBadgeKey',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          // 1. Empty -> 状态：暂无证据
          await tester.pumpWidget(_wrapDock(data: null));
          await tester.pumpAndSettle();

          expect(
            find.byKey(CaptionDeliveryDiagnosticsDock.dockKey),
            findsOneWidget,
          );
          expect(
            find.byKey(CaptionDeliveryDiagnosticsDock.toggleHeaderKey),
            findsOneWidget,
          );
          expect(
            find.byKey(CaptionDeliveryDiagnosticsDock.emptyStateKey),
            findsOneWidget,
          );
          expect(
            find.byKey(CaptionDeliveryDiagnosticsDock.toggleEvidenceJsonKey),
            findsOneWidget,
          );
          expect(
            find.byKey(CaptionDeliveryDiagnosticsDock.copyEvidenceJsonKey),
            findsOneWidget,
          );
          expect(
            find.byKey(CaptionDeliveryDiagnosticsDock.statusBadgeKey),
            findsOneWidget,
          );
          expect(find.text('状态：暂无证据'), findsOneWidget);

          final badgeNode = tester.getSemantics(
            find.byKey(CaptionDeliveryDiagnosticsDock.statusBadgeKey),
          );
          expect(badgeNode.flagsCollection.isLiveRegion, isTrue);

          final emptyMap = jsonDecode(
            CaptionDeliveryDiagnosticsDock.buildDeterministicEvidenceJson(null),
          ) as Map<String, dynamic>;
          expect(emptyMap['schema'], 'studio.caption.delivery.evidence.v1');

          // 2. Partial delivery only -> 状态：部分就绪（1/9）
          final docSample = _captionedDoc();
          await tester.pumpWidget(
            _wrapDock(
              data: CaptionDeliveryDiagnosticsData(bundleDocument: docSample),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('状态：部分就绪（1/9）'), findsOneWidget);

          // 3. Partial with import/ASR -> 状态：含导入/ASR（1/9）
          await tester.pumpWidget(
            _wrapDock(
              data: CaptionDeliveryDiagnosticsData(
                importMergeDocument: docSample,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('状态：含导入/ASR（1/9）'), findsOneWidget);

          // 4. Full 9/9 -> 状态：9/9 全就绪
          final fullData = _fullNineStripData();
          final fullMap =
              CaptionDeliveryDiagnosticsDock.buildDeterministicEvidenceMap(
                fullData,
              );
          expect(fullMap['activeStripCount'], 9);
          await tester.pumpWidget(_wrapDock(data: fullData));
          await tester.pumpAndSettle();
          expect(find.text('状态：9/9 全就绪'), findsOneWidget);
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T2: partition filter chips expose Semantics(button, selected) & render honest filterEmptyKey',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          final docSample = _captionedDoc();
          await tester.pumpWidget(
            _wrapDock(
              data: CaptionDeliveryDiagnosticsData(bundleDocument: docSample),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(CaptionDeliveryDiagnosticsDock.filterAllKey),
            findsOneWidget,
          );
          expect(
            find.byKey(CaptionDeliveryDiagnosticsDock.filterDeliveryKey),
            findsOneWidget,
          );
          expect(
            find.byKey(CaptionDeliveryDiagnosticsDock.filterAuditKey),
            findsOneWidget,
          );
          expect(
            find.byKey(CaptionDeliveryDiagnosticsDock.filterImportKey),
            findsOneWidget,
          );
          expect(
            find.byKey(CaptionDeliveryDiagnosticsDock.filterEmptyKey),
            findsNothing,
          );

          final allSem = tester.getSemantics(
            find.byKey(CaptionDeliveryDiagnosticsDock.filterAllKey),
          );
          expect(allSem.flagsCollection.isButton, isTrue);
          expect(allSem.flagsCollection.isSelected, Tristate.isTrue);

          // Switch to Audit partition (no audit artifacts injected -> honest filterEmptyKey).
          await tester.tap(
            find.byKey(CaptionDeliveryDiagnosticsDock.filterAuditKey),
          );
          await tester.pumpAndSettle();

          final auditSem = tester.getSemantics(
            find.byKey(CaptionDeliveryDiagnosticsDock.filterAuditKey),
          );
          expect(auditSem.flagsCollection.isButton, isTrue);
          expect(auditSem.flagsCollection.isSelected, Tristate.isTrue);
          expect(
            find.byKey(CaptionDeliveryDiagnosticsDock.filterEmptyKey),
            findsOneWidget,
          );

          // Switch to Delivery partition (bundleDocument is present -> filterEmptyKey gone).
          await tester.tap(
            find.byKey(CaptionDeliveryDiagnosticsDock.filterDeliveryKey),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(CaptionDeliveryDiagnosticsDock.filterEmptyKey),
            findsNothing,
          );
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T3: copiedNoticeKey liveRegion & timer-free multi-route auto-reset on filter/json/collapse/data change',
      (tester) async {
        String? clipboardText;
        String? callbackText;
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

        final handle = tester.ensureSemantics();
        try {
          final docSample = _captionedDoc();
          final data1 = CaptionDeliveryDiagnosticsData(
            bundleDocument: docSample,
          );
          await tester.pumpWidget(
            _wrapDock(
              data: data1,
              onEvidenceJsonCopied: (v) => callbackText = v,
            ),
          );
          await tester.pumpAndSettle();

          // Copy -> copiedNoticeKey visible with liveRegion.
          await tester.tap(
            find.byKey(CaptionDeliveryDiagnosticsDock.copyEvidenceJsonKey),
          );
          await tester.pumpAndSettle();
          expect(clipboardText, isNotNull);
          expect(callbackText, clipboardText);
          expect(
            find.byKey(CaptionDeliveryDiagnosticsDock.copiedNoticeKey),
            findsOneWidget,
          );
          final copiedSem = tester.getSemantics(
            find.byKey(CaptionDeliveryDiagnosticsDock.copiedNoticeKey),
          );
          expect(copiedSem.flagsCollection.isLiveRegion, isTrue);

          // Route 1: filter chip tap resets copiedNoticeKey.
          await tester.tap(
            find.byKey(CaptionDeliveryDiagnosticsDock.filterDeliveryKey),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(CaptionDeliveryDiagnosticsDock.copiedNoticeKey),
            findsNothing,
          );

          // Copy again -> Route 2: toggle JSON preview resets copiedNoticeKey.
          await tester.tap(
            find.byKey(CaptionDeliveryDiagnosticsDock.copyEvidenceJsonKey),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(CaptionDeliveryDiagnosticsDock.copiedNoticeKey),
            findsOneWidget,
          );
          await tester.tap(
            find.byKey(CaptionDeliveryDiagnosticsDock.toggleEvidenceJsonKey),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(CaptionDeliveryDiagnosticsDock.copiedNoticeKey),
            findsNothing,
          );
          expect(
            find.byKey(CaptionDeliveryDiagnosticsDock.evidenceJsonPreviewKey),
            findsOneWidget,
          );

          // Copy again -> Route 3: collapse + expand resets copiedNoticeKey.
          await tester.tap(
            find.byKey(CaptionDeliveryDiagnosticsDock.copyEvidenceJsonKey),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(CaptionDeliveryDiagnosticsDock.copiedNoticeKey),
            findsOneWidget,
          );
          await tester.tap(
            find.byKey(CaptionDeliveryDiagnosticsDock.toggleHeaderKey),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(CaptionDeliveryDiagnosticsDock.toggleHeaderKey),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(CaptionDeliveryDiagnosticsDock.copiedNoticeKey),
            findsNothing,
          );

          // Copy again -> Route 4: didUpdateWidget data change resets copiedNoticeKey.
          await tester.tap(
            find.byKey(CaptionDeliveryDiagnosticsDock.copyEvidenceJsonKey),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(CaptionDeliveryDiagnosticsDock.copiedNoticeKey),
            findsOneWidget,
          );
          await tester.pumpWidget(
            _wrapDock(
              data: CaptionDeliveryDiagnosticsData(
                importMergeDocument: docSample,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(CaptionDeliveryDiagnosticsDock.copiedNoticeKey),
            findsNothing,
          );
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow & >=48x48dp touch targets across 1280x800, 390x844, 844x390',
      (tester) async {
        final docSample = _captionedDoc();
        final data = CaptionDeliveryDiagnosticsData(bundleDocument: docSample);
        const viewports = <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ];

        for (final size in viewports) {
          await tester.binding.setSurfaceSize(size);
          await tester.pumpWidget(_wrapDock(data: data));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          for (final key in const <Key>[
            CaptionDeliveryDiagnosticsDock.toggleHeaderKey,
            CaptionDeliveryDiagnosticsDock.filterAllKey,
            CaptionDeliveryDiagnosticsDock.filterDeliveryKey,
            CaptionDeliveryDiagnosticsDock.filterAuditKey,
            CaptionDeliveryDiagnosticsDock.filterImportKey,
            CaptionDeliveryDiagnosticsDock.toggleEvidenceJsonKey,
            CaptionDeliveryDiagnosticsDock.copyEvidenceJsonKey,
          ]) {
            final box = tester.getSize(find.byKey(key));
            expect(
              box.width,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: 'width < 48dp on $size for $key',
            );
            expect(
              box.height,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: 'height < 48dp on $size for $key',
            );
          }
        }
        await tester.binding.setSurfaceSize(null);
      },
    );

    test('T5: static Web-safe, redline & 6 permanentHonestyLocks guard on lib/caption_delivery_diagnostics_dock.dart', () {
      expect(
        CaptionDeliveryDiagnosticsDock.permanentHonestyLocks,
        hasLength(6),
      );
      expect(
        CaptionDeliveryDiagnosticsDock.permanentHonestyLocks,
        containsAll(const <String>[
          'sidecarOnlyZeroBurnIn=true',
          'burnInToMp4OrPreview=false',
          'asrOverwritesManualEdits=false',
          'arbitraryAssLosslessRoundtrip=false',
          'previewExportConsistent=false',
          'verifiedOnCloudLinuxOnly=true',
        ]),
      );

      final src = File('lib/caption_delivery_diagnostics_dock.dart')
          .readAsStringSync();
      final code = src
          .split('\n')
          .where((l) => !l.trimLeft().startsWith('//'))
          .join('\n');
      for (final forbidden in const <String>[
        'dart:io',
        'dart:ffi',
        'dart:html',
        'package:http',
        'package:flutter/material.dart',
        'package:studio_sdk',
        'Color(0x',
        'showDialog',
        'showModalBottomSheet',
        'AlertDialog',
        'DateTime.now',
        'Timer.',
      ]) {
        expect(code.contains(forbidden), isFalse, reason: 'Found $forbidden');
      }
    });
  });
}
