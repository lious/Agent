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

  ButtonStyle _touchButtonStyle(EditingBayPalette palette, {bool primary = false}) {
    const minSize = Size(EditingBayTokens.minTouch, EditingBayTokens.minTouch);
    if (primary) {
      return OutlinedButton.styleFrom(
        minimumSize: minSize,
        backgroundColor: Color(palette.accent),
        foregroundColor: Color(palette.onAccent),
        side: BorderSide(color: Color(palette.accent)),
      );
    }
    return OutlinedButton.styleFrom(
      minimumSize: minSize,
      backgroundColor: Color(palette.surface),
      foregroundColor: Color(palette.textPrimary),
      side: BorderSide(color: Color(palette.hairline)),
    );
  }

  Widget _framedSection({
    required EditingBayPalette palette,
    required Widget child,
    int? borderColorToken,
    int? backgroundColorToken,
    EdgeInsetsGeometry padding = const EdgeInsets.all(10),
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Material(
        color: Color(backgroundColorToken ?? palette.surfaceRaised),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          side: BorderSide(color: Color(borderColorToken ?? palette.hairline)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: padding, child: child),
      ),
    );
  }

  Widget _buildStatusBadge(EditingBayPalette palette, Preview3DLoadResult? load) {
    final String label;
    final int borderToken;
    final int textToken;
    if (load == null) {
      label = 'Idle · Wireframe';
      borderToken = palette.hairline;
      textToken = palette.textSecondary;
    } else if (load.admitted) {
      label = 'Admitted · ${load.triangleCount} tris';
      borderToken = palette.statusOk;
      textToken = palette.statusOk;
    } else {
      label = 'Refused';
      borderToken = palette.statusError;
      textToken = palette.statusError;
    }
    return Container(
      key: const Key('preview-3d-status-badge'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Color(palette.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: Color(borderToken)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: Color(textToken),
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final load = controller.lastLoad;
        final frame = controller.frame;
        final bool isAdmitted = load != null && load.admitted;
        final bool isRefused = load != null && !load.admitted;
        final int viewportBorderToken = isAdmitted
            ? palette.statusOk
            : isRefused
            ? palette.statusError
            : palette.hairline;

        return EditingBayTheme.wrap(
          panel: EditingBayPanelId.preview3d,
          child: ExpansionTile(
            leading: editingBayPanelLeading(EditingBayPanelId.preview3d),
            key: const Key('preview-3d-panel'),
            title: Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('glTF / 3D preview', style: TextStyle(color: Color(palette.textPrimary))),
                _buildStatusBadge(palette, load),
              ],
            ),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: EditingBayHonestyFrame(
                  child: const ListTile(
                    key: Key('i061-honesty-badge'),
                    title: Text('code-layer 3D preview / I-061 remains planned'),
                    subtitle: Text(
                      'Software wireframe only. No GPU PBR renderer, no external fetch, and V-026=gltf-preview is unmet.',
                    ),
                  ),
                ),
              ),
              _framedSection(
      palette: palette,
                borderColorToken: viewportBorderToken,
                backgroundColorToken: palette.surface,
                padding: const EdgeInsets.all(8),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 320),
                    child: AspectRatio(
                      aspectRatio: 4 / 3,
                      child: SizedBox(
                        key: const Key('preview-3d-viewport'),
                        child: CustomPaint(
                          painter: _WireframePainter(frame, palette),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (isAdmitted)
                _framedSection(
      palette: palette,
                  borderColorToken: palette.statusOk,
                  backgroundColorToken: palette.surface,
                  padding: EdgeInsets.zero,
                  child: ListTile(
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
                ),
              if (isRefused)
                _framedSection(
      palette: palette,
                  borderColorToken: palette.statusError,
                  backgroundColorToken: palette.surface,
                  padding: EdgeInsets.zero,
                  child: ListTile(
                    key: const Key('preview-3d-error'),
                    title: Text(load.refusalCode ?? 'GLTF_NOT_ADMITTED'),
                  ),
                ),
              _framedSection(
      palette: palette,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Fixtures & validation',
                        style: TextStyle(
                          color: Color(palette.textSecondary),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton(
                          key: const Key('preview-3d-load-cube'),
                          style: _touchButtonStyle(palette, primary: !isAdmitted),
                          onPressed: controller.loadUnitCube,
                          child: const Text('Load unit cube'),
                        ),
                        OutlinedButton(
                          key: const Key('preview-3d-load-extension'),
                          style: _touchButtonStyle(palette, ),
                          onPressed: controller.loadUnsupportedExtension,
                          child: const Text('Test required extension'),
                        ),
                        OutlinedButton(
                          key: const Key('preview-3d-load-external'),
                          style: _touchButtonStyle(palette, ),
                          onPressed: controller.loadExternalUri,
                          child: const Text('Test external URI'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              _framedSection(
      palette: palette,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Camera orbit & history',
                        style: TextStyle(
                          color: Color(palette.textSecondary),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton(
                          key: const Key('preview-3d-yaw-left'),
                          style: _touchButtonStyle(palette, ),
                          onPressed: controller.yawLeft,
                          child: const Text('Yaw −'),
                        ),
                        OutlinedButton(
                          key: const Key('preview-3d-yaw-right'),
                          style: _touchButtonStyle(palette, ),
                          onPressed: controller.yawRight,
                          child: const Text('Yaw +'),
                        ),
                        OutlinedButton(
                          key: const Key('preview-3d-pitch-up'),
                          style: _touchButtonStyle(palette, ),
                          onPressed: controller.pitchUp,
                          child: const Text('Pitch +'),
                        ),
                        OutlinedButton(
                          key: const Key('preview-3d-pitch-down'),
                          style: _touchButtonStyle(palette, ),
                          onPressed: controller.pitchDown,
                          child: const Text('Pitch −'),
                        ),
                        OutlinedButton(
                          key: const Key('preview-3d-zoom-in'),
                          style: _touchButtonStyle(palette, ),
                          onPressed: controller.zoomIn,
                          child: const Text('Zoom in'),
                        ),
                        OutlinedButton(
                          key: const Key('preview-3d-zoom-out'),
                          style: _touchButtonStyle(palette, ),
                          onPressed: controller.zoomOut,
                          child: const Text('Zoom out'),
                        ),
                        OutlinedButton(
                          key: const Key('preview-3d-reset'),
                          style: _touchButtonStyle(palette, ),
                          onPressed: controller.resetCamera,
                          child: const Text('Reset camera'),
                        ),
                        OutlinedButton(
                          key: const Key('preview-3d-undo'),
                          style: _touchButtonStyle(palette, ),
                          onPressed: controller.canUndo
                              ? controller.undoCamera
                              : null,
                          child: const Text('Undo camera'),
                        ),
                        OutlinedButton(
                          key: const Key('preview-3d-redo'),
                          style: _touchButtonStyle(palette, ),
                          onPressed: controller.canRedo
                              ? controller.redoCamera
                              : null,
                          child: const Text('Redo camera'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

final class _WireframePainter extends CustomPainter {
  const _WireframePainter(this.frame, this.palette);
  final WireframeFrame? frame;
  final EditingBayPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final background = Paint()..color = Color(palette.canvas);
    canvas.drawRect(Offset.zero & size, background);
    final current = frame;
    if (current == null) return;
    final sx = current.width == 0 ? 1.0 : size.width / current.width;
    final sy = current.height == 0 ? 1.0 : size.height / current.height;
    final boundsPaint = Paint()
      ..color = Color(palette.statusInfo)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final meshPaint = Paint()
      ..color = Color(palette.textPrimary)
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
      oldDelegate.frame != frame || oldDelegate.palette != palette;
}
