// Caption Batch 20 (2026-12-19):
// Real-document CaptionDeliveryDiagnosticsBuilder & studio_demo/studio_web
// passive diagnostics wiring tests.
// Cloud Linux local Dart/Flutter widget test scope only; never burns captions
// into MP4 or preview frames; never claims arbitrary ASS lossless roundtrip.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_delivery_diagnostics_builder.dart';
import 'package:studio_editor_ui/caption_delivery_diagnostics_dock.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/desktop_workbench_shell.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/workbench_session.dart';

doc.ProjectDocument _emptyDoc() => doc.ProjectDocument.empty(
  namespace: Namespace('studio', 'test', 'caption-batch20'),
  projectId: 'caption-batch20-empty',
  title: 'Empty Captions',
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
  'anchor': const <String, Object?>{'kind': 'absolute', 'clipId': null, 'range': null},
};

doc.ProjectDocument _captionedDoc() {
  final base = doc.ProjectDocument.empty(
    namespace: Namespace('studio', 'test', 'caption-batch20'),
    projectId: 'caption-batch20-rich',
    title: 'Rich Captions',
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
  sequences[0] = seq0;
  raw['captions'] = <Map<String, Object?>>[
    _captionJson(
      id: 'cue-1',
      startN: 0,
      startD: 1,
      durN: 2,
      durD: 1,
      text: '你好 مرحبا 😀\n第二行字幕',
      language: 'zh-Hans',
      manualFields: const <String>['text'],
    ),
    _captionJson(
      id: 'cue-2',
      startN: 2,
      startD: 1,
      durN: 2,
      durD: 1,
      text: 'Second non-overlapping cue',
      language: 'en',
    ),
  ];
  return doc.ProjectDocument.fromJson(raw);
}

void main() {
  test('T1: empty caption document yields honest empty diagnostics data', () {
    final document = _emptyDoc();
    final before = jsonEncode(document.toJson());

    final data = CaptionDeliveryDiagnosticsBuilder.fromProjectDocument(
      document,
    );

    expect(data.hasAnyArtifact, isFalse);
    expect(data.styleAudit, isNull);
    expect(data.fpsAudit, isNull);
    expect(data.overlapAudit, isNull);
    expect(data.readinessGate, isNull);
    expect(data.deliveryBundle, isNull);
    expect(data.deliveryManifest, isNull);
    expect(data.preassembledPackage, isNull);
    expect(data.bundleDocument, isNull);
    expect(data.roundtripDocument, isNull);
    expect(jsonEncode(document.toJson()), before);
  });

  test(
    'T2: captioned document derives real audits, readiness gate, bundle, manifest and package without mutating document',
    () {
      final document = _captionedDoc();
      final before = jsonEncode(document.toJson());

      final data = CaptionDeliveryDiagnosticsBuilder.fromProjectDocument(
        document,
        baseName: 'batch20_timeline',
      );

      expect(data.hasAnyArtifact, isTrue);
      expect(data.styleAudit, isNotNull);
      expect(data.styleAudit!.neverBurnsInCaptions, isTrue);
      expect(data.styleAudit!.arbitraryAssLosslessClaimed, isFalse);
      expect(data.fpsAudit, isNotNull);
      expect(data.fpsAudit!.frameRate.numerator, 30000);
      expect(data.fpsAudit!.frameRate.denominator, 1001);
      expect(data.fpsAudit!.frameRate.isNonInteger, isTrue);
      expect(data.overlapAudit, isNotNull);
      expect(data.overlapAudit!.conflicts, isEmpty);
      expect(data.readinessGate, isNotNull);
      expect(data.deliveryBundle, isNotNull);
      expect(data.deliveryManifest, isNotNull);
      expect(data.preassembledPackage, isNotNull);
      expect(data.deliveryPackageBaseName, 'batch20_timeline');
      expect(data.bundleDocument, same(document));
      expect(data.roundtripDocument, same(document));
      expect(jsonEncode(document.toJson()), before);
    },
  );

  test('T2b: overlapping cues stay fail-closed (manifest blocked, package null, no crash)', () {
    final base = _captionedDoc().toJson();
    final cues = base['captions'] as List;
    final cue2 = Map<String, Object?>.from(cues[1] as Map);
    cue2['timelineRange'] = <String, Object?>{
      'start': <String, Object?>{'n': '3', 'd': 2},
      'duration': <String, Object?>{'n': '5', 'd': 2},
    };
    cues[1] = cue2;
    final overlappingDoc = doc.ProjectDocument.fromJson(base);

    final data = CaptionDeliveryDiagnosticsBuilder.fromProjectDocument(
      overlappingDoc,
    );
    expect(data.hasAnyArtifact, isTrue);
    expect(data.overlapAudit!.conflicts, isNotEmpty);
    expect(data.deliveryManifest, isNotNull);
    expect(data.deliveryManifest!.manifestSha256, isNull);
    expect(data.preassembledPackage, isNull);
  });

  test('T3: derivation is deterministic across repeated calls', () {
    final document = _captionedDoc();
    final first = CaptionDeliveryDiagnosticsBuilder.fromProjectDocument(
      document,
    );
    final second = CaptionDeliveryDiagnosticsBuilder.fromProjectDocument(
      document,
    );

    expect(
      first.deliveryManifest!.manifestSha256,
      second.deliveryManifest!.manifestSha256,
    );
    expect(
      first.preassembledPackage!.packageSha256,
      second.preassembledPackage!.packageSha256,
    );
    expect(first.readinessGate!.readyFormats, second.readinessGate!.readyFormats);
  });

  testWidgets(
    'T4: ShellPanelControllers resolver priority, unbound fallback, and DesktopWorkbenchShell smartCaptions rail live diagnostics',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // Unbound session safely resolves to null without throwing.
      final unboundSession = DesktopWorkbenchSession();
      expect(
        CaptionDeliveryDiagnosticsBuilder.resolveForSession(unboundSession),
        isNull,
      );

      // Explicit data takes precedence over resolver.
      const explicitData = CaptionDeliveryDiagnosticsData(
        readinessLabel: 'explicit-priority',
      );
      final explicitControllers = ShellPanelControllers(
        captionDeliveryDiagnostics: explicitData,
        captionDeliveryDiagnosticsResolver:
            CaptionDeliveryDiagnosticsBuilder.resolveForSession,
      );
      addTearDown(explicitControllers.dispose);
      expect(
        explicitControllers.resolveCaptionDeliveryDiagnostics(unboundSession),
        same(explicitData),
      );

      // Bound session resolves live captioned document into DesktopWorkbenchShell
      // smartCaptions right rail without explicit captionDeliveryDiagnostics.
      final captioned = _captionedDoc();
      final boundSession = DesktopWorkbenchSession();
      boundSession.professional.workbenchProgramDocument = () => captioned;
      boundSession.rightRail = WorkbenchRightRailKind.smartCaptions;

      final resolverControllers = ShellPanelControllers(
        captionDeliveryDiagnosticsResolver:
            CaptionDeliveryDiagnosticsBuilder.resolveForSession,
      );
      addTearDown(resolverControllers.dispose);
      final drafts = CreationDraftsController();
      addTearDown(drafts.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DesktopWorkbenchShell(
              session: boundSession,
              drafts: drafts,
              profile: StudioPlatformUxProfile.forKind(
                StudioPlatformUxKind.linuxDesktop,
              ),
              controllers: resolverControllers,
              onBackToHub: () {},
              onOpenSettings: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('shell-smart-captions-rail')),
        findsOneWidget,
      );
      expect(
        find.byKey(CaptionDeliveryDiagnosticsDock.dockKey),
        findsOneWidget,
      );
      final railDock = tester.widget<CaptionDeliveryDiagnosticsDock>(
        find.byType(CaptionDeliveryDiagnosticsDock),
      );
      expect(railDock.data!.hasAnyArtifact, isTrue);
      expect(railDock.data!.readinessLabel, 'Rich Captions (2 cues)');
      expect(railDock.data!.preassembledPackage, isNotNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T5: DesktopWorkbenchShell main inspector 动态字幕 tab resolves live diagnostics from the same resolver',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final captioned = _captionedDoc();
      final boundSession = DesktopWorkbenchSession();
      boundSession.professional.workbenchProgramDocument = () => captioned;
      boundSession.rightRail = WorkbenchRightRailKind.tools;
      boundSession.professional.inspectorTab = '动态字幕';

      final resolverControllers = ShellPanelControllers(
        captionDeliveryDiagnosticsResolver:
            CaptionDeliveryDiagnosticsBuilder.resolveForSession,
      );
      addTearDown(resolverControllers.dispose);
      final drafts = CreationDraftsController();
      addTearDown(drafts.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DesktopWorkbenchShell(
              session: boundSession,
              drafts: drafts,
              profile: StudioPlatformUxProfile.forKind(
                StudioPlatformUxKind.linuxDesktop,
              ),
              controllers: resolverControllers,
              onBackToHub: () {},
              onOpenSettings: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(CaptionDeliveryDiagnosticsDock.dockKey),
        findsOneWidget,
      );
      final inspectorDock = tester.widget<CaptionDeliveryDiagnosticsDock>(
        find.byType(CaptionDeliveryDiagnosticsDock),
      );
      expect(inspectorDock.data!.hasAnyArtifact, isTrue);
      expect(inspectorDock.data!.readinessLabel, 'Rich Captions (2 cues)');
      expect(inspectorDock.data!.preassembledPackage, isNotNull);
      expect(tester.takeException(), isNull);
    },
  );
}
