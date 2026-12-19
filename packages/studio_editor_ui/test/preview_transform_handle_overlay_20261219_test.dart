import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/preview_transform_handle_overlay.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

import 'professional/project_fixture.dart';

doc.ProjectDocument _buildSampleDocument({bool lockVideoTrack = false}) {
  final raw = jsonDecode(projectFixture) as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  final tracks = (seq['tracks'] as List).cast<Map<String, dynamic>>();
  final videoTrack = tracks.firstWhere((t) => t['kind'] == 'video');
  videoTrack['locked'] = lockVideoTrack;
  final videoTemplate =
      jsonDecode(jsonEncode((videoTrack['items'] as List).first))
          as Map<String, dynamic>;
  videoTemplate['id'] = 'clip-v1';
  videoTrack['items'] = [videoTemplate];
  return doc.ProjectDocument.fromJson(raw);
}

Map<String, double>? _readTransform2d(
  doc.ProjectDocument project,
  String clipId,
) {
  final json = project.toJson();
  final effects = (json['effects'] as List? ?? const []).cast<Map>();
  for (final e in effects) {
    final owner = e['owner'];
    if (e['type'] == 'transform2d' &&
        e['enabled'] == true &&
        owner is Map &&
        owner['kind'] == 'clip' &&
        owner['id'] == clipId) {
      final params = e['parameters'] as Map;
      return {
        for (final entry in params.entries)
          entry.key as String: (entry.value as num).toDouble(),
      };
    }
  }
  return null;
}

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: Center(
        child: SizedBox(width: 640, height: 360, child: child),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'T1: enabled: false renders zero handles; enabled: true renders selection box, 4 scale handles, rotate handle, HUD & reset with >=48x48dp targets',
    (tester) async {
      final session = DesktopWorkbenchSession();
      session.professional.bindNleDocument(_buildSampleDocument());
      session.selectClip('clip-v1');

      await tester.pumpWidget(
        _wrap(
          PreviewTransformHandleOverlay(
            controller: session.professional,
            enabled: false,
            child: const SizedBox.expand(key: Key('mock-monitor')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('mock-monitor')), findsOneWidget);
      expect(
        find.byKey(const Key('preview-transform-selection-box')),
        findsNothing,
      );
      expect(find.byKey(const Key('preview-transform-hud')), findsNothing);

      await tester.pumpWidget(
        _wrap(
          PreviewTransformHandleOverlay(
            controller: session.professional,
            enabled: true,
            child: const SizedBox.expand(key: Key('mock-monitor')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      const requiredKeys = [
        Key('preview-transform-selection-box'),
        Key('preview-transform-drag-body'),
        Key('preview-transform-scale-tl'),
        Key('preview-transform-scale-tr'),
        Key('preview-transform-scale-bl'),
        Key('preview-transform-scale-br'),
        Key('preview-transform-rotate-handle'),
        Key('preview-transform-hud'),
        Key('preview-transform-reset-btn'),
      ];
      for (final key in requiredKeys) {
        expect(find.byKey(key), findsOneWidget);
      }

      const touchTargetKeys = [
        Key('preview-transform-scale-tl'),
        Key('preview-transform-scale-tr'),
        Key('preview-transform-scale-bl'),
        Key('preview-transform-scale-br'),
        Key('preview-transform-rotate-handle'),
        Key('preview-transform-reset-btn'),
      ];
      for (final key in touchTargetKeys) {
        final size = tester.getSize(find.byKey(key));
        expect(size.width, greaterThanOrEqualTo(48.0));
        expect(size.height, greaterThanOrEqualTo(48.0));
      }
    },
  );

  testWidgets(
    'T2: dragging body, corner scale handle, and rotate handle dispatches reversible SetClipTransform on pan end with single-step undo',
    (tester) async {
      final session = DesktopWorkbenchSession();
      session.professional.bindNleDocument(_buildSampleDocument());
      session.selectClip('clip-v1');

      await tester.pumpWidget(
        _wrap(
          PreviewTransformHandleOverlay(
            controller: session.professional,
            enabled: true,
            child: const SizedBox.expand(key: Key('mock-monitor')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(_readTransform2d(session.professional.nleDocument, 'clip-v1'), isNull);

      // 1. Drag body to translate
      await tester.drag(
        find.byKey(const Key('preview-transform-drag-body')),
        const Offset(64, -36),
      );
      await tester.pumpAndSettle();

      final afterMove = _readTransform2d(
        session.professional.nleDocument,
        'clip-v1',
      );
      expect(afterMove, isNotNull);
      expect(afterMove!['translateX']!, greaterThan(0.05));
      expect(afterMove['translateY']!, lessThan(-0.05));

      // Single undo reverts translate
      session.undo();
      await tester.pumpAndSettle();
      expect(_readTransform2d(session.professional.nleDocument, 'clip-v1'), isNull);

      // 2. Drag bottom-right corner handle to scale up
      await tester.drag(
        find.byKey(const Key('preview-transform-scale-br')),
        const Offset(60, 40),
      );
      await tester.pumpAndSettle();

      final afterScale = _readTransform2d(
        session.professional.nleDocument,
        'clip-v1',
      );
      expect(afterScale, isNotNull);
      expect(afterScale!['scaleX']!, greaterThan(1.05));
      expect(afterScale['scaleY']!, closeTo(afterScale['scaleX']!, 1e-6));

      // Single undo reverts scale
      session.undo();
      await tester.pumpAndSettle();
      expect(_readTransform2d(session.professional.nleDocument, 'clip-v1'), isNull);

      // 3. Drag top rotate handle horizontally to rotate
      await tester.drag(
        find.byKey(const Key('preview-transform-rotate-handle')),
        const Offset(80, 0),
      );
      await tester.pumpAndSettle();

      final afterRotate = _readTransform2d(
        session.professional.nleDocument,
        'clip-v1',
      );
      expect(afterRotate, isNotNull);
      expect(afterRotate!['rotationDeg']!.abs(), greaterThan(5.0));

      // Single undo reverts rotate
      session.undo();
      await tester.pumpAndSettle();
      expect(_readTransform2d(session.professional.nleDocument, 'clip-v1'), isNull);
    },
  );

  testWidgets(
    'T3: reset button restores identity transform, empty selection hides safely, and locked track fails closed',
    (tester) async {
      final session = DesktopWorkbenchSession();
      session.professional.bindNleDocument(_buildSampleDocument());
      session.selectClip('clip-v1');

      await tester.pumpWidget(
        _wrap(
          PreviewTransformHandleOverlay(
            controller: session.professional,
            enabled: true,
            child: const SizedBox.expand(key: Key('mock-monitor')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Apply non-identity transform first
      final applied = session.professional.applyInspectorClipTransform(
        'clip-v1',
        translateX: 0.25,
        translateY: -0.15,
        scaleX: 1.5,
        scaleY: 1.5,
        rotationDeg: 30.0,
      );
      expect(applied.ok, isTrue);
      await tester.pumpAndSettle();

      // Tap reset button
      await tester.tap(find.byKey(const Key('preview-transform-reset-btn')));
      await tester.pumpAndSettle();

      final afterReset = _readTransform2d(
        session.professional.nleDocument,
        'clip-v1',
      );
      expect(afterReset, isNotNull);
      expect(afterReset!['translateX'], closeTo(0.0, 1e-6));
      expect(afterReset['translateY'], closeTo(0.0, 1e-6));
      expect(afterReset['scaleX'], closeTo(1.0, 1e-6));
      expect(afterReset['scaleY'], closeTo(1.0, 1e-6));
      expect(afterReset['rotationDeg'], closeTo(0.0, 1e-6));

      // Empty selection hides overlay without throwing
      session.clearSelection();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('preview-transform-selection-box')),
        findsNothing,
      );

      // Locked video track fails closed with inline error & zero document change
      final lockedSession = DesktopWorkbenchSession();
      lockedSession.professional.bindNleDocument(
        _buildSampleDocument(lockVideoTrack: true),
      );
      lockedSession.selectClip('clip-v1');

      await tester.pumpWidget(
        _wrap(
          PreviewTransformHandleOverlay(
            controller: lockedSession.professional,
            enabled: true,
            child: const SizedBox.expand(key: Key('mock-monitor')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.drag(
        find.byKey(const Key('preview-transform-drag-body')),
        const Offset(50, 20),
      );
      await tester.pumpAndSettle();

      expect(
        _readTransform2d(lockedSession.professional.nleDocument, 'clip-v1'),
        isNull,
      );
      expect(find.byKey(const Key('preview-transform-error')), findsOneWidget);
    },
  );

  testWidgets(
    'T4: StudioDesktopShellApp mounts >=48x48dp monitor-transform-handles-toggle default off and shows selection box when toggled on',
    (tester) async {
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final session = DesktopWorkbenchSession();
      session.professional.bindNleDocument(_buildSampleDocument());
      session.selectClip('clip-v1');

      await tester.pumpWidget(
        StudioDesktopShellApp(
          session: session,
          initialWidth: 1600,
          initialRoute: StudioDesktopRoute.workbench,
        ),
      );
      await tester.pumpAndSettle();

      final toggleFinder = find.byKey(
        const Key('monitor-transform-handles-toggle'),
      );
      expect(toggleFinder, findsOneWidget);
      final toggleSize = tester.getSize(toggleFinder);
      expect(toggleSize.width, greaterThanOrEqualTo(48.0));
      expect(toggleSize.height, greaterThanOrEqualTo(48.0));

      // Default off: no selection box
      expect(
        find.byKey(const Key('preview-transform-selection-box')),
        findsNothing,
      );

      // Toggle on: selection box appears
      await tester.tap(toggleFinder);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('preview-transform-selection-box')),
        findsOneWidget,
      );
    },
  );
}
