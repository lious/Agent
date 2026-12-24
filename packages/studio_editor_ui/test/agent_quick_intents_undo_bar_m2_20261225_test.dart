import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/agent_approval_diff_card.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

void main() {
  group('Slice M2: Agent Quick Intents, Playhead Alignment & Applied Undo Bar', () {
    testWidgets(
      '1. playhead at 2.5s -> quick intent chip places caption at exact Q(5, 2) via StudioDesktopRoute.agent',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        DesktopWorkbenchSession? boundSession;
        await tester.pumpWidget(
          StudioDesktopShellApp(
            onWorkbenchSessionBound: (s) => boundSession = s,
          ),
        );
        await tester.pumpAndSettle();
        expect(boundSession, isNotNull);

        // Move playhead to 2.5s (2,500,000 us) before entering Agent page.
        boundSession!.playheadUs = 2500000;

        await tester.tap(find.byKey(const Key('creation-hub-agent')));
        await tester.pumpAndSettle();

        // Tap quick-intent chip: 播放头加字幕 (must only dryRun, never auto-apply).
        final chip = find.byKey(const Key('agent-quick-intent-caption'));
        expect(chip, findsOneWidget);
        await tester.ensureVisible(chip);
        await tester.tap(chip);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('agent-diff-card')), findsOneWidget);
        expect(find.textContaining('加一条字幕：开场字幕'), findsWidgets);
        // Zero mutation before explicit user approval.
        expect(
          (boundSession!.professional.nleDocument.toJson()['captions'] as List),
          isEmpty,
        );

        // Approve & apply.
        final confirm = find.byKey(const Key('agent-diff-confirm'));
        await tester.ensureVisible(confirm);
        await tester.tap(confirm);
        await tester.pumpAndSettle();

        final captions =
            (boundSession!.professional.nleDocument.toJson()['captions'] as List)
                .cast<Map>();
        expect(captions, hasLength(1));
        final first = captions.first;
        final range = (first['range'] ?? first['timelineRange']) as Map;
        final start = Q.fromJson(Map<String, dynamic>.from(range['start'] as Map));
        final dur = Q.fromJson(Map<String, dynamic>.from(range['duration'] as Map));
        expect(start, Q.of(5, 2));
        expect(dur, Q.of(3));
      },
    );

    testWidgets(
      '2. two approved quick intents appear in applied history strip and 1-step undo reverts latest cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        DesktopWorkbenchSession? boundSession;
        await tester.pumpWidget(
          StudioDesktopShellApp(
            onWorkbenchSessionBound: (s) => boundSession = s,
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('creation-hub-agent')));
        await tester.pumpAndSettle();

        // Step 1: apply caption quick intent.
        await tester.ensureVisible(find.byKey(const Key('agent-quick-intent-caption')));
        await tester.tap(find.byKey(const Key('agent-quick-intent-caption')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const Key('agent-diff-confirm')));
        await tester.tap(find.byKey(const Key('agent-diff-confirm')));
        await tester.pumpAndSettle();

        final afterFirstDoc = boundSession!.professional.nleDocument;

        // Step 2: apply rename quick intent.
        await tester.ensureVisible(find.byKey(const Key('agent-quick-intent-rename')));
        await tester.tap(find.byKey(const Key('agent-quick-intent-rename')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const Key('agent-diff-confirm')));
        await tester.tap(find.byKey(const Key('agent-diff-confirm')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('agent-applied-history-strip')), findsOneWidget);
        expect(find.byKey(const Key('agent-applied-history-item-0')), findsOneWidget);
        expect(find.byKey(const Key('agent-applied-history-item-1')), findsOneWidget);
        expect(
          boundSession!.professional.nleDocument.toJson()['title'],
          '剪辑成片',
        );

        // One-click undo from the applied history strip.
        final stripUndo = find.byKey(const Key('agent-applied-strip-undo'));
        expect(stripUndo, findsOneWidget);
        await tester.ensureVisible(stripUndo);
        await tester.tap(stripUndo);
        await tester.pumpAndSettle();

        final afterUndoJson =
            boundSession!.professional.nleDocument.toJson()..['revision'] = '0';
        final expectedJson = afterFirstDoc.toJson()..['revision'] = '0';
        expect(
          ProjectDocument.fromJson(afterUndoJson).canonicalJson,
          ProjectDocument.fromJson(expectedJson).canonicalJson,
        );
        expect(find.textContaining('已撤销'), findsWidgets);
      },
    );

    test(
      '3. WorkbenchTimelineEditPort refuses undo/redo with PANEL_SESSION_ACTIVE and preserves revision',
      () async {
        final session = DesktopWorkbenchSession();
        final port = WorkbenchTimelineEditPort(session);
        final initialRev = port.revision;

        // Commit one real edit so undo stack is non-empty.
        await port.commit(
          const RenameProject('M2 标题'),
          expectedRevision: initialRev,
        );
        final afterCommitRev = port.revision;
        expect(afterCommitRev, initialRev + BigInt.one);

        // Open a panel session: undo/redo must refuse PANEL_SESSION_ACTIVE without bumping revision.
        session.beginPanelSession(label: '调色');
        expect(session.hasActivePanelSession, isTrue);

        await expectLater(
          () => port.undo(expectedRevision: afterCommitRev),
          throwsA(
            isA<StudioException>().having((e) => e.code, 'code', 'PANEL_SESSION_ACTIVE'),
          ),
        );
        expect(port.revision, afterCommitRev);

        await expectLater(
          () => port.redo(expectedRevision: afterCommitRev),
          throwsA(
            isA<StudioException>().having((e) => e.code, 'code', 'PANEL_SESSION_ACTIVE'),
          ),
        );
        expect(port.revision, afterCommitRev);

        session.cancelPanelSession();
      },
    );

    test(
      '4. WorkbenchTimelineEditPort refuses empty undo/redo stacks with NOTHING_TO_UNDO / NOTHING_TO_REDO without bumping revision',
      () async {
        final session = DesktopWorkbenchSession();
        final port = WorkbenchTimelineEditPort(session);
        final initialRev = port.revision;

        await expectLater(
          () => port.undo(expectedRevision: initialRev),
          throwsA(
            isA<StudioException>().having((e) => e.code, 'code', 'NOTHING_TO_UNDO'),
          ),
        );
        expect(port.revision, initialRev);

        await expectLater(
          () => port.redo(expectedRevision: initialRev),
          throwsA(
            isA<StudioException>().having((e) => e.code, 'code', 'NOTHING_TO_REDO'),
          ),
        );
        expect(port.revision, initialRev);
      },
    );

    testWidgets(
      '5. responsive zero overflow & >=48dp touch targets across 1280x800, 390x844, 844x390',
      (tester) async {
        final sizes = <Size>[
          const Size(1280, 800),
          const Size(390, 844),
          const Size(844, 390),
        ];
        for (final size in sizes) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(StudioDesktopShellApp(key: ValueKey(size)));
          await tester.pumpAndSettle();

          final hubAgent = find.byKey(const Key('creation-hub-agent'));
          await tester.ensureVisible(hubAgent);
          await tester.tap(hubAgent);
          await tester.pumpAndSettle();

          for (final keyName in const [
            'agent-quick-intent-caption',
            'agent-quick-intent-marker',
            'agent-quick-intent-split',
            'agent-quick-intent-gain',
            'agent-quick-intent-rename',
          ]) {
            final finder = find.byKey(Key(keyName));
            expect(finder, findsOneWidget);
            final rect = tester.getSize(finder);
            expect(rect.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
            expect(rect.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
          }
          expect(tester.takeException(), isNull);
        }
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      },
    );

    test('6. static UI redline & Web-safe guard on M2 files', () {
      for (final rel in const [
        'lib/agent_approval_diff_card.dart',
        'lib/art_reachability_surfaces.dart',
      ]) {
        final src = File(rel).readAsStringSync();
        expect(src.contains('package:flutter/material.dart'), isFalse, reason: rel);
        expect(src.contains('showDialog('), isFalse, reason: rel);
        expect(src.contains('AlertDialog('), isFalse, reason: rel);
        expect(src.contains('showModalBottomSheet('), isFalse, reason: rel);
        if (rel == 'lib/agent_approval_diff_card.dart') {
          expect(src.contains('Color(0x'), isFalse, reason: rel);
        }
        expect(src.contains("import 'dart:io'"), isFalse, reason: rel);
        expect(src.contains('dart:ffi'), isFalse, reason: rel);
        expect(src.contains('dart:isolate'), isFalse, reason: rel);
        expect(src.contains('dart:html'), isFalse, reason: rel);
        if (rel == 'lib/agent_approval_diff_card.dart') {
          expect(src.contains('DateTime.now'), isFalse, reason: rel);
          expect(src.contains('Timer.'), isFalse, reason: rel);
        }
      }
      // Honest audio chip copy check (adopted from @音频 review).
      final surfaces = File('lib/art_reachability_surfaces.dart').readAsStringSync();
      expect(surfaces.contains('压低音频增益'), isTrue);
      expect(surfaces.contains('音频降噪压低'), isFalse);
    });
  });
}
