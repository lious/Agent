/// I-061 L1 (2026-12-17): NeRF / 3DGS asset contract and metadata
/// inspection. Pure Dart, Web-safe: this library does not import dart:io,
/// never touches the network, never downloads model weights, and never
/// renders, plays back, or exports a neural / splat image.
///
/// Layering (approved plan i061-nerf-3dgs-plan-20261217):
/// * L0 = existing restricted glTF / software wireframe preview. Not NeRF/3DGS.
/// * L1 = this file: header / manifest metadata inspection + honest refusal.
/// * L2 = GPU Gaussian-splat rasterizer / neural field inference: deferred.
library;

import 'dart:convert';
import 'dart:typed_data';

/// Unified refusal code for any attempt to play, evaluate, render, or
/// export a NeRF / 3DGS neural image. Fixed string.
const String nerf3dgsRuntimeNotAvailable = 'NERF_3DGS_RUNTIME_NOT_AVAILABLE';

/// Inspection-level refusal codes (input could not be inspected honestly).
const String nerf3dgsEmptyInput = 'NERF_3DGS_EMPTY_INPUT';
const String nerf3dgsPlyHeaderTruncated = 'NERF_3DGS_PLY_HEADER_TRUNCATED';
const String nerf3dgsPlyHeaderMalformed = 'NERF_3DGS_PLY_HEADER_MALFORMED';
const String nerf3dgsManifestMalformed = 'NERF_3DGS_MANIFEST_MALFORMED';
const String nerf3dgsVertexCountExceeded = 'NERF_3DGS_VERTEX_COUNT_EXCEEDED';
const String nerf3dgsUnrecognizedAsset = 'NERF_3DGS_UNRECOGNIZED_ASSET';

/// Upper bound for an inspected PLY `element vertex` count. Larger counts
/// are refused at inspection (no allocation, no decoding).
const int nerf3dgsMaxInspectableVertexCount = 50000000;

/// Classification only. Nothing here loads weights or renders.
enum Nerf3dgsAssetKind {
  /// A NeRF-style manifest (e.g. transforms.json with camera frames).
  unsupportedNeRF,

  /// A PLY whose vertex element declares Gaussian splat attributes.
  gaussianSplatPly,

  /// A valid PLY without Gaussian splat attributes (plain point cloud / mesh).
  plainMeshPly,

  /// Not recognised, or header invalid / truncated.
  unknown,
}

enum Nerf3dgsPlyFormat { ascii, binaryLittleEndian, binaryBigEndian }

/// Axis-aligned bounding box (inspection metadata only).
final class Nerf3dgsBoundingBox {
  const Nerf3dgsBoundingBox({
    required this.minX,
    required this.minY,
    required this.minZ,
    required this.maxX,
    required this.maxY,
    required this.maxZ,
  });

  final double minX;
  final double minY;
  final double minZ;
  final double maxX;
  final double maxY;
  final double maxZ;

  @override
  String toString() =>
      'min(${_f(minX)}, ${_f(minY)}, ${_f(minZ)}) '
      'max(${_f(maxX)}, ${_f(maxY)}, ${_f(maxZ)})';

  static String _f(double v) => v.toStringAsFixed(3);
}

/// Camera ring / rig declared by a NeRF manifest (metadata only).
final class Nerf3dgsCameraRig {
  const Nerf3dgsCameraRig({required this.frameCount, this.cameraAngleX});

  final int frameCount;
  final double? cameraAngleX;
}

/// Result of an explicit render / playback / export attempt. Always refused.
final class Nerf3dgsRuntimeRefusal {
  const Nerf3dgsRuntimeRefusal._(this.action);

  final String action;

  String get refusalCode => nerf3dgsRuntimeNotAvailable;
  bool get performed => false;
  bool get projectChanged => false;

  String get message =>
      '「$action」已拒绝：$nerf3dgsRuntimeNotAvailable。'
      'NeRF/3DGS 运行时未开放：L2 GPU 高斯溅射光栅 / 神经场推理尚未在任何端接入；'
      'L0 glTF / 线框预览不是 NeRF/3DGS。工程未改动。';
}

/// Structured, read-only L1 inspection report.
final class Nerf3dgsInspectionReport {
  const Nerf3dgsInspectionReport({
    required this.kind,
    required this.inspected,
    required this.sourceLabel,
    this.plyFormat,
    this.vertexCount,
    this.vertexProperties = const <String>[],
    this.detectedSplatProperties = const <String>[],
    this.missingSplatProperties = const <String>[],
    this.sphericalHarmonicsRestCount = 0,
    this.boundingBox,
    this.boundingBoxVertexSampleCount = 0,
    this.cameraRig,
    this.warnings = const <String>[],
    this.inspectionRefusalCode,
  });

  final Nerf3dgsAssetKind kind;

  /// True when the header / manifest was parsed well enough to classify.
  final bool inspected;
  final String sourceLabel;
  final Nerf3dgsPlyFormat? plyFormat;
  final int? vertexCount;
  final List<String> vertexProperties;
  final List<String> detectedSplatProperties;
  final List<String> missingSplatProperties;
  final int sphericalHarmonicsRestCount;
  final Nerf3dgsBoundingBox? boundingBox;
  final int boundingBoxVertexSampleCount;
  final Nerf3dgsCameraRig? cameraRig;
  final List<String> warnings;

  /// Non-null when the input itself was refused for inspection.
  final String? inspectionRefusalCode;

  /// L1 never makes a runtime available.
  bool get runtimeAvailable => false;

  /// Mirrors StudioWorkbenchModels.nerfOr3dgsOpened: stays false in L1.
  bool get nerfOr3dgsOpened => false;

  /// Refusal for any render / playback / export entry point.
  Nerf3dgsRuntimeRefusal requestRuntime(String action) =>
      Nerf3dgsRuntimeRefusal._(action);

  String get kindLabel => switch (kind) {
    Nerf3dgsAssetKind.unsupportedNeRF => 'NeRF 清单（仅元数据，运行时未开放）',
    Nerf3dgsAssetKind.gaussianSplatPly => '3DGS 高斯溅射 PLY（仅元数据，运行时未开放）',
    Nerf3dgsAssetKind.plainMeshPly => '普通 PLY 点云/网格（非 3DGS）',
    Nerf3dgsAssetKind.unknown => '未识别 / 无效输入',
  };

  String? get plyFormatLabel => switch (plyFormat) {
    Nerf3dgsPlyFormat.ascii => 'ascii',
    Nerf3dgsPlyFormat.binaryLittleEndian => 'binary_little_endian',
    Nerf3dgsPlyFormat.binaryBigEndian => 'binary_big_endian',
    null => null,
  };
}

/// Pure-Dart L1 inspector. Reads header text / bytes only.
final class Nerf3dgsAssetInspector {
  const Nerf3dgsAssetInspector({
    this.maxVertexCount = nerf3dgsMaxInspectableVertexCount,
  });

  final int maxVertexCount;

  static const List<String> _requiredSplatProps = <String>[
    'f_dc_0',
    'f_dc_1',
    'f_dc_2',
    'opacity',
    'scale_0',
    'scale_1',
    'scale_2',
    'rot_0',
    'rot_1',
    'rot_2',
    'rot_3',
  ];

  Nerf3dgsInspectionReport inspectBytes(
    Uint8List bytes, {
    String? cameraRigJson,
    String sourceLabel = 'bytes',
  }) {
    // PLY headers and JSON manifests are ASCII / UTF-8; decode leniently so a
    // binary payload after end_header cannot break header inspection.
    final text = utf8.decode(bytes, allowMalformed: true);
    return inspectText(
      text,
      cameraRigJson: cameraRigJson,
      sourceLabel: sourceLabel,
    );
  }

  Nerf3dgsInspectionReport inspectText(
    String text, {
    String? cameraRigJson,
    String sourceLabel = 'text',
  }) {
    final trimmed = text.replaceFirst('\uFEFF', '').trimLeft();
    if (trimmed.trim().isEmpty) {
      return Nerf3dgsInspectionReport(
        kind: Nerf3dgsAssetKind.unknown,
        inspected: false,
        sourceLabel: sourceLabel,
        inspectionRefusalCode: nerf3dgsEmptyInput,
        warnings: const <String>['输入为空'],
      );
    }
    if (trimmed.startsWith('ply')) {
      return _inspectPly(trimmed, cameraRigJson, sourceLabel);
    }
    if (trimmed.startsWith('{')) {
      return _inspectNerfManifest(trimmed, sourceLabel);
    }
    return Nerf3dgsInspectionReport(
      kind: Nerf3dgsAssetKind.unknown,
      inspected: false,
      sourceLabel: sourceLabel,
      inspectionRefusalCode: nerf3dgsUnrecognizedAsset,
      warnings: const <String>['既不是 PLY（缺少 ply 魔数）也不是 JSON 清单'],
    );
  }

  Nerf3dgsInspectionReport _inspectPly(
    String text,
    String? cameraRigJson,
    String sourceLabel,
  ) {
    final warnings = <String>[];
    final lines = const LineSplitter().convert(text);
    if (lines.isEmpty || lines.first.trim() != 'ply') {
      return Nerf3dgsInspectionReport(
        kind: Nerf3dgsAssetKind.unknown,
        inspected: false,
        sourceLabel: sourceLabel,
        inspectionRefusalCode: nerf3dgsPlyHeaderMalformed,
        warnings: const <String>['PLY 首行必须为 ply'],
      );
    }
    var endIndex = -1;
    for (var i = 1; i < lines.length; i++) {
      if (lines[i].trim() == 'end_header') {
        endIndex = i;
        break;
      }
    }
    if (endIndex < 0) {
      return Nerf3dgsInspectionReport(
        kind: Nerf3dgsAssetKind.unknown,
        inspected: false,
        sourceLabel: sourceLabel,
        inspectionRefusalCode: nerf3dgsPlyHeaderTruncated,
        warnings: const <String>['PLY 头被截断：未找到 end_header'],
      );
    }

    Nerf3dgsPlyFormat? format;
    int? vertexCount;
    var currentElement = '';
    final vertexProps = <String>[];
    String? malformed;
    for (var i = 1; i < endIndex; i++) {
      final line = lines[i].trim();
      if (line.isEmpty) continue;
      final parts = line.split(RegExp(r'\s+'));
      switch (parts.first) {
        case 'comment':
        case 'obj_info':
          continue;
        case 'format':
          if (parts.length < 3) {
            malformed = 'format 行不完整';
            break;
          }
          format = switch (parts[1]) {
            'ascii' => Nerf3dgsPlyFormat.ascii,
            'binary_little_endian' => Nerf3dgsPlyFormat.binaryLittleEndian,
            'binary_big_endian' => Nerf3dgsPlyFormat.binaryBigEndian,
            _ => null,
          };
          if (format == null) malformed = '未知 PLY format：${parts[1]}';
        case 'element':
          if (parts.length < 3) {
            malformed = 'element 行不完整';
            break;
          }
          currentElement = parts[1];
          final count = int.tryParse(parts[2]);
          if (count == null || count < 0) {
            malformed = 'element ${parts[1]} 计数无效：${parts[2]}';
            break;
          }
          if (currentElement == 'vertex') {
            if (vertexCount != null) {
              malformed = '重复的 element vertex';
              break;
            }
            vertexCount = count;
          }
        case 'property':
          if (parts.length < 3) {
            malformed = 'property 行不完整';
            break;
          }
          if (currentElement.isEmpty) {
            malformed = 'property 出现在任何 element 之前';
            break;
          }
          if (currentElement == 'vertex') {
            vertexProps.add(parts.last);
          }
        default:
          malformed = '无法识别的头行：${parts.first}';
      }
      if (malformed != null) break;
    }

    if (malformed == null && format == null) malformed = '缺少 format 行';
    if (malformed == null && vertexCount == null) {
      malformed = '缺少 element vertex';
    }
    if (malformed != null) {
      return Nerf3dgsInspectionReport(
        kind: Nerf3dgsAssetKind.unknown,
        inspected: false,
        sourceLabel: sourceLabel,
        plyFormat: format,
        inspectionRefusalCode: nerf3dgsPlyHeaderMalformed,
        warnings: <String>['PLY 头格式错误：$malformed'],
      );
    }
    final count = vertexCount!;
    if (count > maxVertexCount) {
      return Nerf3dgsInspectionReport(
        kind: Nerf3dgsAssetKind.unknown,
        inspected: false,
        sourceLabel: sourceLabel,
        plyFormat: format,
        vertexCount: count,
        vertexProperties: List<String>.unmodifiable(vertexProps),
        inspectionRefusalCode: nerf3dgsVertexCountExceeded,
        warnings: <String>['vertexCount $count 超过检视上界 $maxVertexCount'],
      );
    }

    final propSet = vertexProps.toSet();
    final detected = <String>[
      for (final p in _requiredSplatProps)
        if (propSet.contains(p)) p,
    ];
    final missing = <String>[
      for (final p in _requiredSplatProps)
        if (!propSet.contains(p)) p,
    ];
    final rest = vertexProps
        .where((p) => RegExp(r'^f_rest_\d+$').hasMatch(p))
        .length;
    final hasXyz =
        propSet.contains('x') && propSet.contains('y') && propSet.contains('z');

    // Gaussian splat PLY: must carry colour DC, opacity, scales and rotations.
    final looksSplat =
        detected.contains('f_dc_0') &&
        detected.contains('opacity') &&
        detected.contains('scale_0') &&
        detected.contains('rot_0');
    final Nerf3dgsAssetKind kind;
    if (looksSplat) {
      kind = Nerf3dgsAssetKind.gaussianSplatPly;
      if (missing.isNotEmpty) {
        warnings.add('3DGS 属性不完整，缺少：${missing.join(', ')}');
      }
      if (!hasXyz) warnings.add('缺少 x/y/z 位置属性');
    } else {
      kind = Nerf3dgsAssetKind.plainMeshPly;
      if (detected.isNotEmpty) {
        warnings.add(
          '仅含部分 3DGS 属性（${detected.join(', ')}），按普通 PLY 处理，不视为 3DGS',
        );
      }
    }

    Nerf3dgsBoundingBox? bbox;
    var sampled = 0;
    if (hasXyz && count > 0) {
      if (format == Nerf3dgsPlyFormat.ascii) {
        final r = _asciiBoundingBox(lines, endIndex + 1, vertexProps, count);
        bbox = r.$1;
        sampled = r.$2;
        if (r.$3 != null) warnings.add(r.$3!);
      } else {
        warnings.add('二进制 PLY：仅检视头部，不解码顶点数据，包围盒不可用');
      }
    }

    Nerf3dgsCameraRig? rig;
    if (cameraRigJson != null && cameraRigJson.trim().isNotEmpty) {
      rig = _parseCameraRig(cameraRigJson);
      if (rig == null) {
        warnings.add('旁路相机环 JSON 无法解析或未声明 frames，已忽略');
      }
    }

    return Nerf3dgsInspectionReport(
      kind: kind,
      inspected: true,
      sourceLabel: sourceLabel,
      plyFormat: format,
      vertexCount: count,
      vertexProperties: List<String>.unmodifiable(vertexProps),
      detectedSplatProperties: List<String>.unmodifiable(detected),
      missingSplatProperties: List<String>.unmodifiable(missing),
      sphericalHarmonicsRestCount: rest,
      boundingBox: bbox,
      boundingBoxVertexSampleCount: sampled,
      cameraRig: rig,
      warnings: List<String>.unmodifiable(warnings),
    );
  }

  (Nerf3dgsBoundingBox?, int, String?) _asciiBoundingBox(
    List<String> lines,
    int start,
    List<String> vertexProps,
    int count,
  ) {
    final ix = vertexProps.indexOf('x');
    final iy = vertexProps.indexOf('y');
    final iz = vertexProps.indexOf('z');
    final need = vertexProps.length;
    double? minX, minY, minZ, maxX, maxY, maxZ;
    var sampled = 0;
    var i = start;
    String? problem;
    while (sampled < count && i < lines.length) {
      final line = lines[i++].trim();
      if (line.isEmpty) continue;
      final parts = line.split(RegExp(r'\s+'));
      if (parts.length < need) {
        problem = '列数不足';
        break;
      }
      final x = double.tryParse(parts[ix]);
      final y = double.tryParse(parts[iy]);
      final z = double.tryParse(parts[iz]);
      if (x == null ||
          y == null ||
          z == null ||
          !x.isFinite ||
          !y.isFinite ||
          !z.isFinite) {
        problem = '坐标无效';
        break;
      }
      minX = minX == null || x < minX ? x : minX;
      minY = minY == null || y < minY ? y : minY;
      minZ = minZ == null || z < minZ ? z : minZ;
      maxX = maxX == null || x > maxX ? x : maxX;
      maxY = maxY == null || y > maxY ? y : maxY;
      maxZ = maxZ == null || z > maxZ ? z : maxZ;
      sampled++;
    }
    String? warn;
    if (problem != null) {
      warn = 'ASCII 顶点数据$problem，包围盒仅基于已读取的 $sampled 个顶点';
    } else if (sampled < count) {
      warn = 'ASCII 顶点数据少于头部声明的 $count 个（实际 $sampled）';
    }
    final box = minX == null
        ? null
        : Nerf3dgsBoundingBox(
            minX: minX,
            minY: minY!,
            minZ: minZ!,
            maxX: maxX!,
            maxY: maxY!,
            maxZ: maxZ!,
          );
    return (box, sampled, warn);
  }

  Nerf3dgsCameraRig? _parseCameraRig(String json) {
    try {
      final decoded = jsonDecode(json);
      if (decoded is! Map) return null;
      final frames = decoded['frames'];
      if (frames is! List) return null;
      final angle = decoded['camera_angle_x'];
      return Nerf3dgsCameraRig(
        frameCount: frames.length,
        cameraAngleX: angle is num ? angle.toDouble() : null,
      );
    } on FormatException {
      return null;
    }
  }

  Nerf3dgsInspectionReport _inspectNerfManifest(
    String text,
    String sourceLabel,
  ) {
    Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      return Nerf3dgsInspectionReport(
        kind: Nerf3dgsAssetKind.unknown,
        inspected: false,
        sourceLabel: sourceLabel,
        inspectionRefusalCode: nerf3dgsManifestMalformed,
        warnings: const <String>['JSON 清单无法解析（可能被截断）'],
      );
    }
    if (decoded is! Map) {
      return Nerf3dgsInspectionReport(
        kind: Nerf3dgsAssetKind.unknown,
        inspected: false,
        sourceLabel: sourceLabel,
        inspectionRefusalCode: nerf3dgsManifestMalformed,
        warnings: const <String>['JSON 清单不是对象'],
      );
    }
    final rig = _parseCameraRig(text);
    final declaresNerf =
        rig != null ||
        decoded.containsKey('camera_angle_x') ||
        decoded.containsKey('nerf') ||
        decoded['type'] == 'nerf';
    if (!declaresNerf) {
      return Nerf3dgsInspectionReport(
        kind: Nerf3dgsAssetKind.unknown,
        inspected: false,
        sourceLabel: sourceLabel,
        inspectionRefusalCode: nerf3dgsUnrecognizedAsset,
        warnings: const <String>['JSON 未声明 NeRF 相机帧 / camera_angle_x'],
      );
    }
    return Nerf3dgsInspectionReport(
      kind: Nerf3dgsAssetKind.unsupportedNeRF,
      inspected: true,
      sourceLabel: sourceLabel,
      cameraRig: rig,
      warnings: const <String>['NeRF 清单仅做元数据检视：不加载权重、不读取图像帧、不执行神经场推理'],
    );
  }
}
