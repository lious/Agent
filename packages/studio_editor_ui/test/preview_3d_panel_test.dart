import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_preview_3d/studio_preview_3d.dart';
import 'package:studio_editor_ui/preview_3d_panel.dart';

Widget _host(EditorPreview3DController controller) => MaterialApp(
  theme: ThemeData(splashFactory: NoSplash.splashFactory),
  home: Scaffold(
    body: SingleChildScrollView(
      child: Preview3DPanel(controller: controller),
    ),
  ),
);

Future<void> _pump(
  WidgetTester tester,
  EditorPreview3DController controller,
) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(_host(controller));
}

void main() {
  testWidgets('panel shows the planned 3D preview honesty badge', (
    tester,
  ) async {
    final controller = EditorPreview3DController();
    addTearDown(controller.dispose);
    await _pump(tester, controller);
    await tester.tap(find.byKey(const Key('preview-3d-panel')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('i061-honesty-badge')), findsOneWidget);
    expect(
      find.text('code-layer 3D preview / I-061 remains planned'),
      findsOneWidget,
    );
    expect(controller.i061Claimed, isFalse);
    expect(controller.gpuPbrRendererQualified, isFalse);
    expect(controller.externalFetchPerformed, isFalse);
  });

  testWidgets('the unit cube fixture fills the CustomPaint viewport', (
    tester,
  ) async {
    final controller = EditorPreview3DController();
    addTearDown(controller.dispose);
    await _pump(tester, controller);
    await tester.tap(find.byKey(const Key('preview-3d-panel')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('preview-3d-load-cube')));
    await tester.tap(find.byKey(const Key('preview-3d-load-cube')));
    await tester.pump();
    expect(find.byKey(const Key('preview-3d-viewport')), findsOneWidget);
    expect(find.byType(CustomPaint), findsWidgets);
    expect(
      find.text('Nodes 1, vertices 8, triangles 12'),
      findsOneWidget,
    );
    expect(controller.frame, isNotNull);
    expect(controller.frame!.lines, isNotEmpty);
    expect(controller.networkRequestCount, 0);
  });

  testWidgets('unsupported required extensions are reported, not dropped', (
    tester,
  ) async {
    final controller = EditorPreview3DController();
    addTearDown(controller.dispose);
    await _pump(tester, controller);
    await tester.tap(find.byKey(const Key('preview-3d-panel')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('preview-3d-load-extension')),
    );
    await tester.tap(find.byKey(const Key('preview-3d-load-extension')));
    await tester.pump();
    expect(find.byKey(const Key('preview-3d-error')), findsOneWidget);
    expect(find.text(gltfRequiredExtensionUnsupported), findsOneWidget);
    expect(controller.frame, isNull);
  });

  testWidgets('external URIs are refused without a network fetch', (
    tester,
  ) async {
    final controller = EditorPreview3DController();
    addTearDown(controller.dispose);
    await _pump(tester, controller);
    await tester.tap(find.byKey(const Key('preview-3d-panel')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('preview-3d-load-external')),
    );
    await tester.tap(find.byKey(const Key('preview-3d-load-external')));
    await tester.pump();
    expect(find.text(gltfExternalUriForbidden), findsOneWidget);
    expect(controller.externalFetchPerformed, isFalse);
    expect(controller.networkRequestCount, 0);
  });
}
