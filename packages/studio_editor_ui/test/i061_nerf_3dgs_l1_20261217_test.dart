// I-061 L1 (2026-12-17): 3D preview tool surface widget tests.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/art_reachability_surfaces.dart';
import 'package:studio_editor_ui/nerf_3dgs_l1_inspection_panel.dart';
import 'package:studio_editor_ui/studio_workbench_models.dart';

const _splat3dgs = '''ply
format binary_little_endian 1.0
element vertex 1234
property float x
property float y
property float z
property float f_dc_0
property float f_dc_1
property float f_dc_2
property float opacity
property float scale_0
property float scale_1
property float scale_2
property float rot_0
property float rot_1
property float rot_2
property float rot_3
end_header
''';

const _plainMesh = '''ply
format ascii 1.0
element vertex 2
property float x
property float y
property float z
end_header
0 0 0
1 1 1
''';

Future<void> _pump(
  WidgetTester tester, {
  Nerf3dgsHeaderTextPicker? picker,
}) async {
  tester.view.physicalSize = const Size(900, 3200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(splashFactory: NoSplash.splashFactory),
      home: Preview3dToolPage(onBack: () {}, nerf3dgsHeaderTextPicker: picker),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pasteAndInspect(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(const Key('nerf3dgs-l1-paste')), text);
  await tester.ensureVisible(find.byKey(const Key('nerf3dgs-l1-inspect')));
  await tester.tap(find.byKey(const Key('nerf3dgs-l1-inspect')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('L0 wireframe stays labelled separately from L1 inspection', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.byKey(const Key('shell-preview3d-surface')), findsOneWidget);
    expect(find.byKey(const Key('preview-3d-panel')), findsOneWidget);
    expect(find.byKey(const Key('preview3d-l0-layer-label')), findsOneWidget);
    expect(find.text('L0 · 3D 线框 / 受限 glTF 预览（不是 NeRF/3DGS）'), findsOneWidget);
    expect(
      find.text('受限 glTF / 线框工具面 · NeRF/3DGS 另拆立项 · I-061 仍为 planned'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('nerf3dgs-l1-panel')), findsOneWidget);
    expect(find.byKey(const Key('nerf3dgs-l1-refusal-banner')), findsOneWidget);
    expect(
      find.textContaining('NERF_3DGS_RUNTIME_NOT_AVAILABLE'),
      findsWidgets,
    );
    expect(find.textContaining('nerfOr3dgsOpened = false'), findsOneWidget);
    expect(find.byKey(const Key('nerf3dgs-l1-no-picker-hint')), findsOneWidget);
    expect(find.byKey(const Key('nerf3dgs-l1-pick')), findsNothing);
    expect(StudioWorkbenchController().nerfOr3dgsOpened, isFalse);
  });

  testWidgets('existing L0 panel still expands with its honesty badge', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.byKey(const Key('preview-3d-panel')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('i061-honesty-badge')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('preview-3d-load-cube')));
    await tester.tap(find.byKey(const Key('preview-3d-load-cube')));
    await tester.pumpAndSettle();
    expect(find.text('Nodes 1, vertices 8, triangles 12'), findsOneWidget);
  });

  testWidgets('pasted 3DGS PLY shows metadata; neural preview is refused', (
    tester,
  ) async {
    await _pump(tester);
    await _pasteAndInspect(tester, _splat3dgs);
    expect(find.byKey(const Key('nerf3dgs-l1-report')), findsOneWidget);
    expect(find.textContaining('gaussianSplatPly'), findsWidgets);
    expect(find.text('顶点数 vertexCount：1234'), findsOneWidget);
    expect(find.text('PLY 格式：binary_little_endian'), findsOneWidget);
    expect(
      find.textContaining('检出高斯属性：f_dc_0, f_dc_1, f_dc_2, opacity'),
      findsOneWidget,
    );
    expect(find.text('运行时可用 runtimeAvailable：false'), findsOneWidget);
    expect(find.text('nerfOr3dgsOpened：false'), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const Key('nerf3dgs-l1-preview-neural')),
    );
    await tester.tap(find.byKey(const Key('nerf3dgs-l1-preview-neural')));
    await tester.pumpAndSettle();
    var status = tester.widget<Text>(
      find.byKey(const Key('nerf3dgs-l1-status')),
    );
    expect(status.data, contains('NERF_3DGS_RUNTIME_NOT_AVAILABLE'));
    expect(status.data, contains('工程未改动'));

    await tester.tap(find.byKey(const Key('nerf3dgs-l1-export-neural')));
    await tester.pumpAndSettle();
    status = tester.widget<Text>(find.byKey(const Key('nerf3dgs-l1-status')));
    expect(status.data, contains('导出烧录神经画面'));
    expect(status.data, contains('NERF_3DGS_RUNTIME_NOT_AVAILABLE'));
  });

  testWidgets('plain mesh PLY and truncated header are reported honestly', (
    tester,
  ) async {
    await _pump(tester);
    await _pasteAndInspect(tester, _plainMesh);
    expect(find.textContaining('plainMeshPly'), findsWidgets);
    expect(find.textContaining('gaussianSplatPly'), findsNothing);
    expect(find.text('顶点数 vertexCount：2'), findsOneWidget);

    await _pasteAndInspect(
      tester,
      'ply\nformat ascii 1.0\nelement vertex 9\nproperty float x\n',
    );
    expect(find.text('检视拒绝码：NERF_3DGS_PLY_HEADER_TRUNCATED'), findsOneWidget);

    await _pasteAndInspect(tester, '');
    expect(find.byKey(const Key('nerf3dgs-l1-report')), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const Key('nerf3dgs-l1-status'))).data,
      contains('NERF_3DGS_EMPTY_INPUT'),
    );
  });

  testWidgets('NeRF manifest is inspected as metadata only', (tester) async {
    await _pump(tester);
    await _pasteAndInspect(
      tester,
      '{"camera_angle_x": 0.5, "frames": [{}, {}, {}]}',
    );
    expect(find.textContaining('unsupportedNeRF'), findsWidgets);
    expect(find.textContaining('相机环：3 帧'), findsOneWidget);
  });

  testWidgets('host picker path fills and inspects; buttons >= 48dp', (
    tester,
  ) async {
    var calls = 0;
    await _pump(
      tester,
      picker: () async {
        calls++;
        return _splat3dgs;
      },
    );
    expect(find.byKey(const Key('nerf3dgs-l1-no-picker-hint')), findsNothing);
    await tester.ensureVisible(find.byKey(const Key('nerf3dgs-l1-pick')));
    await tester.tap(find.byKey(const Key('nerf3dgs-l1-pick')));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(find.text('顶点数 vertexCount：1234'), findsOneWidget);
    expect(find.textContaining('宿主选择器'), findsWidgets);

    for (final key in [
      'nerf3dgs-l1-inspect',
      'nerf3dgs-l1-pick',
      'nerf3dgs-l1-clear',
      'nerf3dgs-l1-preview-neural',
      'nerf3dgs-l1-export-neural',
    ]) {
      final size = tester.getSize(find.byKey(Key(key)));
      expect(size.height, greaterThanOrEqualTo(48), reason: key);
      expect(size.width, greaterThanOrEqualTo(48), reason: key);
    }
  });
}
