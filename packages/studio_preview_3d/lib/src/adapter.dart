import 'package:studio_contracts/studio_contracts.dart';

import 'camera.dart';
import 'codes.dart';
import 'fixtures.dart';
import 'renderer.dart';
import 'scene.dart';
import 'validator.dart';

final class Preview3DLoadResult {
  const Preview3DLoadResult({
    required this.admitted,
    required this.warnings,
    required this.nodeCount,
    required this.vertexCount,
    required this.triangleCount,
    this.refusalCode,
    this.networkRequestCount = 0,
  });

  final bool admitted;
  final List<String> warnings;
  final int nodeCount;
  final int vertexCount;
  final int triangleCount;
  final String? refusalCode;
  final int networkRequestCount;
}

/// Software Preview3DPort adapter. This does not rewrite the official
/// Increment 3.83 Preview3DPort, does not invent a GPU runtime, and
/// does not claim I-061 or V-026.
final class Preview3DAdapter {
  Preview3DAdapter({
    GltfSceneValidator? validator,
    this.renderer = const SoftwareWireframeRenderer(),
    this.viewportWidth = 320,
    this.viewportHeight = 240,
  }) : validator = validator ?? GltfSceneValidator();

  final GltfSceneValidator validator;
  final SoftwareWireframeRenderer renderer;
  final double viewportWidth;
  final double viewportHeight;

  final CameraHistory _history = CameraHistory();
  Preview3DScene? _scene;
  WireframeFrame? _frame;
  Preview3DLoadResult? lastLoad;

  bool get i061Claimed => false;
  bool get v026Claimed => false;
  bool get gpuPbrRendererQualified => false;
  bool get externalFetchPerformed => false;
  bool get previewConsistencyClaimed => false;
  bool get runtimeInvented => false;
  int get networkRequestCount => 0;

  Preview3DScene? get scene => _scene;
  WireframeFrame? get frame => _frame;
  OrbitCamera get camera => _history.current;
  bool get canUndo => _history.canUndo;
  bool get canRedo => _history.canRedo;

  Preview3DLoadResult load(Object input) {
    final validation = validator.validate(input);
    lastLoad = Preview3DLoadResult(
      admitted: validation.admitted,
      warnings: validation.warnings,
      nodeCount: validation.nodeCount,
      vertexCount: validation.vertexCount,
      triangleCount: validation.triangleCount,
      refusalCode: validation.refusalCode,
    );
    if (!validation.admitted) {
      _scene = null;
      _frame = null;
      return lastLoad!;
    }
    final scene = Preview3DScene.fromValidation(validation);
    _scene = scene;
    final framed = camera.framed(scene.bounds);
    _history.commit(framed);
    _reproject();
    return lastLoad!;
  }

  Preview3DLoadResult loadUnitCube() => load(unitCubeGltf);

  void orbit({double? yawDelta, double? pitchDelta, double? zoomDelta}) {
    final next = camera.copyWith(
      yawDegrees: camera.yawDegrees + (yawDelta ?? 0),
      pitchDegrees: camera.pitchDegrees + (pitchDelta ?? 0),
      distance: camera.distance * (zoomDelta ?? 1),
    );
    _history.commit(next);
    _reproject();
  }

  void applyPreset(OrbitCamera preset) {
    final scene = _scene;
    final target = scene == null ? preset : preset.framed(scene.bounds);
    _history.commit(target);
    _reproject();
  }

  void resetCamera() {
    final scene = _scene;
    final reset = scene == null
        ? OrbitCamera.isometric
        : const OrbitCamera().framed(scene.bounds);
    _history.commit(reset);
    _reproject();
  }

  void undoCamera() {
    _history.undo();
    _reproject();
  }

  void redoCamera() {
    _history.redo();
    _reproject();
  }

  Never claimI061() =>
      throw const StudioException(i061NotQualified, 'i061');

  Never claimPreviewConsistency() =>
      throw const StudioException(v026GateUnmet, 'previewConsistency');

  Never openNerf() =>
      throw const StudioException(nerfUnsupported, 'nerf');

  Never openGaussianSplatting() =>
      throw const StudioException(gaussianSplattingUnsupported, '3dgs');

  void _reproject() {
    final scene = _scene;
    if (scene == null) {
      _frame = null;
      return;
    }
    _frame = renderer.project(
      scene: scene,
      camera: camera,
      width: viewportWidth,
      height: viewportHeight,
    );
  }
}
