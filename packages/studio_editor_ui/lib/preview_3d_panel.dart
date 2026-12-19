/// Increment 4.86 glTF / 3D preview panel.
/// This library does not import dart:io and can be used by Linux and Web.
/// This is a code-layer software wireframe preview. It is not an I-061
/// or V-026 qualification and is not a GPU PBR renderer.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_preview_3d/studio_preview_3d.dart';
import 'package:studio_editor_ui/workbench_editing_bay_components.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

final class EditorPreview3DController extends ChangeNotifier {
  EditorPreview3DController({Preview3DAdapter? adapter})
    : adapter = adapter ?? Preview3DAdapter();

  final Preview3DAdapter adapter;

  bool get i061Claimed => adapter.i061Claimed;
  bool get v026Claimed => adapter.v026Claimed;
  bool get gpuPbrRendererQualified => adapter.gpuPbrRendererQualified;
  bool get externalFetchPerformed => adapter.externalFetchPerformed;
  int get networkRequestCount => adapter.networkRequestCount;
  Preview3DLoadResult? get lastLoad => adapter.lastLoad;
  WireframeFrame? get frame => adapter.frame;
  bool get canUndo => adapter.canUndo;
  bool get canRedo => adapter.canRedo;

  void loadUnitCube() {
    adapter.loadUnitCube();
    notifyListeners();
  }

  void loadUnsupportedExtension() {
    adapter.load(unsupportedRequiredExtensionGltf);
    notifyListeners();
  }

  void loadExternalUri() {
    adapter.load(externalHttpsGltf);
    notifyListeners();
  }

  void yawLeft() {
    adapter.orbit(yawDelta: -15);
    notifyListeners();
  }

  void yawRight() {
    adapter.orbit(yawDelta: 15);
    notifyListeners();
  }

  void pitchUp() {
    adapter.orbit(pitchDelta: 10);
    notifyListeners();
  }

  void pitchDown() {
    adapter.orbit(pitchDelta: -10);
    notifyListeners();
  }

  void zoomIn() {
    adapter.orbit(zoomDelta: 0.8);
    notifyListeners();
  }

  void zoomOut() {
    adapter.orbit(zoomDelta: 1.25);
    notifyListeners();
  }

  void resetCamera() {
    adapter.resetCamera();
    notifyListeners();
  }

  void undoCamera() {
    adapter.undoCamera();
    notifyListeners();
  }

  void redoCamera() {
    adapter.redoCamera();
    notifyListeners();
  }
}

class Preview3DPanel extends StatelessWidget {
  const Preview3DPanel({super.key, required this.controller});

  final EditorPreview3DController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final load = controller.lastLoad;
        final frame = controller.frame;
        return EditingBayTheme.wrap(
          panel: EditingBayPanelId.preview3d,
          child: ExpansionTile(
            leading: editingBayPanelLeading(EditingBayPanelId.preview3d),
            key: const Key('preview-3d-panel'),
            title: const Text('glTF / 3D preview'),
            children: [
              EditingBayHonestyFrame(
                child: ListTile(
                  key: Key('i061-honesty-badge'),
                  title: Text('code-layer 3D preview / I-061 remains planned'),
                  subtitle: Text(
                    'Software wireframe only. No GPU PBR renderer, no external fetch, and V-026=gltf-preview is unmet.',
                  ),
                ),
              ),
              SizedBox(
                key: const Key('preview-3d-viewport'),
                width: 320,
                height: 240,
                child: CustomPaint(
                  painter: _WireframePainter(frame),
                  child: const SizedBox.expand(),
                ),
              ),
              if (load != null && load.admitted)
                ListTile(
                  key: const Key('preview-3d-stats'),
                  title: Text(
                    'Nodes ${load.nodeCount}, vertices ${load.vertexCount}, triangles ${load.triangleCount}',
                  ),
                  subtitle: Text(
                    load.warnings.isEmpty
                        ? 'networkRequestCount ${load.networkRequestCount}'
                        : load.warnings.join(', '),
                  ),
                ),
              if (load != null && !load.admitted)
                ListTile(
                  key: const Key('preview-3d-error'),
                  title: Text(load.refusalCode ?? 'GLTF_NOT_ADMITTED'),
                ),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton(
                    key: const Key('preview-3d-load-cube'),
                    onPressed: controller.loadUnitCube,
                    child: const Text('Load unit cube'),
                  ),
                  OutlinedButton(
                    key: const Key('preview-3d-load-extension'),
                    onPressed: controller.loadUnsupportedExtension,
                    child: const Text('Test required extension'),
                  ),
                  OutlinedButton(
                    key: const Key('preview-3d-load-external'),
                    onPressed: controller.loadExternalUri,
                    child: const Text('Test external URI'),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton(
                    key: const Key('preview-3d-yaw-left'),
                    onPressed: controller.yawLeft,
                    child: const Text('Yaw −'),
                  ),
                  OutlinedButton(
                    key: const Key('preview-3d-yaw-right'),
                    onPressed: controller.yawRight,
                    child: const Text('Yaw +'),
                  ),
                  OutlinedButton(
                    key: const Key('preview-3d-pitch-up'),
                    onPressed: controller.pitchUp,
                    child: const Text('Pitch +'),
                  ),
                  OutlinedButton(
                    key: const Key('preview-3d-pitch-down'),
                    onPressed: controller.pitchDown,
                    child: const Text('Pitch −'),
                  ),
                  OutlinedButton(
                    key: const Key('preview-3d-zoom-in'),
                    onPressed: controller.zoomIn,
                    child: const Text('Zoom in'),
                  ),
                  OutlinedButton(
                    key: const Key('preview-3d-zoom-out'),
                    onPressed: controller.zoomOut,
                    child: const Text('Zoom out'),
                  ),
                  OutlinedButton(
                    key: const Key('preview-3d-reset'),
                    onPressed: controller.resetCamera,
                    child: const Text('Reset camera'),
                  ),
                  OutlinedButton(
                    key: const Key('preview-3d-undo'),
                    onPressed: controller.canUndo
                        ? controller.undoCamera
                        : null,
                    child: const Text('Undo camera'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

final class _WireframePainter extends CustomPainter {
  const _WireframePainter(this.frame);
  final WireframeFrame? frame;

  @override
  void paint(Canvas canvas, Size size) {
    final background = Paint()..color = const Color(EditingBayTokens.canvas);
    canvas.drawRect(Offset.zero & size, background);
    final current = frame;
    if (current == null) return;
    final sx = current.width == 0 ? 1.0 : size.width / current.width;
    final sy = current.height == 0 ? 1.0 : size.height / current.height;
    final boundsPaint = Paint()
      ..color = const Color(EditingBayTokens.statusInfo)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final meshPaint = Paint()
      ..color = const Color(EditingBayTokens.textPrimary)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    void draw(List<ProjectedLine> lines, Paint paint) {
      for (final line in lines) {
        canvas.drawLine(
          Offset(line.a.x * sx, line.a.y * sy),
          Offset(line.b.x * sx, line.b.y * sy),
          paint,
        );
      }
    }

    draw(current.bounds, boundsPaint);
    draw(current.lines, meshPaint);
  }

  @override
  bool shouldRepaint(covariant _WireframePainter oldDelegate) =>
      oldDelegate.frame != frame;
}
