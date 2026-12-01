import 'dart:convert';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';
import 'math3d.dart';
import 'validator.dart';

final class Triangle3 {
  const Triangle3(this.a, this.b, this.c);
  final Vec3 a, b, c;
}

final class Preview3DScene {
  const Preview3DScene({
    required this.triangles,
    required this.bounds,
    required this.nodeCount,
    required this.vertexCount,
    required this.triangleCount,
    required this.warnings,
  });

  final List<Triangle3> triangles;
  final Aabb bounds;
  final int nodeCount;
  final int vertexCount;
  final int triangleCount;
  final List<String> warnings;

  static Preview3DScene fromValidation(GltfValidation validation) {
    if (!validation.admitted) {
      throw StudioException(
        validation.refusalCode ?? gltfNotAdmitted,
        'scene',
      );
    }
    final document = validation.document;
    final buffers = _decodeBuffers(document);
    final positions = _positionAccessors(document, buffers);
    final indexTables = _indexAccessors(document, buffers);
    final nodes = document['nodes'] is List
        ? document['nodes'] as List
        : const [];
    final worlds = _worldTransforms(nodes);
    final triangles = <Triangle3>[];
    var min = const Vec3(1e9, 1e9, 1e9);
    var max = const Vec3(-1e9, -1e9, -1e9);

    void include(Vec3 p) {
      min = Vec3(
        p.x < min.x ? p.x : min.x,
        p.y < min.y ? p.y : min.y,
        p.z < min.z ? p.z : min.z,
      );
      max = Vec3(
        p.x > max.x ? p.x : max.x,
        p.y > max.y ? p.y : max.y,
        p.z > max.z ? p.z : max.z,
      );
    }

    for (var i = 0; i < nodes.length; i++) {
      final node = nodes[i];
      if (node is! Map) continue;
      final meshIndex = node['mesh'];
      if (meshIndex is! int) continue;
      final meshes = document['meshes'];
      if (meshes is! List || meshIndex < 0 || meshIndex >= meshes.length) {
        continue;
      }
      final mesh = meshes[meshIndex];
      if (mesh is! Map) continue;
      final primitives = mesh['primitives'];
      if (primitives is! List) continue;
      final world = worlds[i];
      for (final primitive in primitives) {
        if (primitive is! Map) continue;
        final attributes = primitive['attributes'];
        if (attributes is! Map || attributes['POSITION'] is! int) continue;
        final pos = positions[attributes['POSITION'] as int];
        if (pos == null || pos.isEmpty) continue;
        final worldPos = [for (final p in pos) world.transformPoint(p)];
        final indices = primitive['indices'] is int
            ? indexTables[primitive['indices'] as int]
            : null;
        if (indices != null && indices.isNotEmpty) {
          for (var t = 0; t + 2 < indices.length; t += 3) {
            final a = worldPos[indices[t]];
            final b = worldPos[indices[t + 1]];
            final c = worldPos[indices[t + 2]];
            triangles.add(Triangle3(a, b, c));
            include(a);
            include(b);
            include(c);
          }
        } else {
          for (var t = 0; t + 2 < worldPos.length; t += 3) {
            final a = worldPos[t];
            final b = worldPos[t + 1];
            final c = worldPos[t + 2];
            triangles.add(Triangle3(a, b, c));
            include(a);
            include(b);
            include(c);
          }
        }
      }
    }
    if (triangles.isEmpty) {
      min = const Vec3(-0.5, -0.5, -0.5);
      max = const Vec3(0.5, 0.5, 0.5);
    }
    return Preview3DScene(
      triangles: triangles,
      bounds: Aabb(min, max),
      nodeCount: validation.nodeCount,
      vertexCount: validation.vertexCount,
      triangleCount: validation.triangleCount,
      warnings: validation.warnings,
    );
  }
}

List<Mat4> _worldTransforms(List<dynamic> nodes) {
  final locals = <Mat4>[
    for (final node in nodes)
      node is Map ? _localTransform(node) : Mat4.identity,
  ];
  final parents = List<int>.filled(nodes.length, -1);
  for (var i = 0; i < nodes.length; i++) {
    final node = nodes[i];
    if (node is! Map) continue;
    final children = node['children'];
    if (children is! List) continue;
    for (final child in children) {
      if (child is int && child >= 0 && child < nodes.length) {
        parents[child] = i;
      }
    }
  }
  final worlds = List<Mat4?>.filled(nodes.length, null);
  Mat4 world(int i) {
    final cached = worlds[i];
    if (cached != null) return cached;
    final parent = parents[i];
    final result = parent >= 0 ? world(parent) * locals[i] : locals[i];
    worlds[i] = result;
    return result;
  }

  return [for (var i = 0; i < nodes.length; i++) world(i)];
}

Mat4 _localTransform(Map<dynamic, dynamic> node) {
  if (node['matrix'] is List) {
    return Mat4.fromColumnMajor(
      [for (final v in node['matrix'] as List) v is num ? v : 0],
    );
  }
  final t = _vec(node['translation'], const Vec3(0, 0, 0));
  final s = _vec(node['scale'], const Vec3(1, 1, 1));
  final r = node['rotation'];
  var rotation = Mat4.identity;
  if (r is List && r.length == 4 && r.every((v) => v is num)) {
    rotation = Mat4.fromQuaternion(
      (r[0] as num).toDouble(),
      (r[1] as num).toDouble(),
      (r[2] as num).toDouble(),
      (r[3] as num).toDouble(),
    );
  }
  return Mat4.translation(t) * rotation * Mat4.scaling(s);
}

Vec3 _vec(Object? value, Vec3 fallback) {
  if (value is List && value.length >= 3 && value[0] is num && value[1] is num && value[2] is num) {
    return Vec3(
      (value[0] as num).toDouble(),
      (value[1] as num).toDouble(),
      (value[2] as num).toDouble(),
    );
  }
  return fallback;
}

List<Uint8List> _decodeBuffers(Map<String, Object?> document) {
  final buffers = document['buffers'];
  if (buffers is! List) return const [];
  return [
    for (final buffer in buffers)
      buffer is Map ? _decodeBuffer(buffer) : Uint8List(0),
  ];
}

Uint8List _decodeBuffer(Map<dynamic, dynamic> buffer) {
  final uri = buffer['uri'];
  if (uri is! String || !uri.toLowerCase().startsWith('data:')) {
    return Uint8List(0);
  }
  final comma = uri.indexOf(',');
  if (comma < 0) return Uint8List(0);
  final meta = uri.substring(0, comma).toLowerCase();
  final payload = uri.substring(comma + 1);
  if (meta.contains(';base64')) {
    return Uint8List.fromList(base64Decode(payload));
  }
  return Uint8List.fromList(utf8.encode(Uri.decodeComponent(payload)));
}

Map<int, List<Vec3>> _positionAccessors(
  Map<String, Object?> document,
  List<Uint8List> buffers,
) {
  final accessors = document['accessors'];
  final views = document['bufferViews'];
  final result = <int, List<Vec3>>{};
  if (accessors is! List) return result;
  for (var i = 0; i < accessors.length; i++) {
    final accessor = accessors[i];
    if (accessor is! Map) continue;
    if (accessor['type'] != 'VEC3' || accessor['componentType'] != 5126) {
      continue;
    }
    final count = accessor['count'] is int ? accessor['count'] as int : 0;
    final bytes = _accessorBytes(accessor, views, buffers);
    if (bytes == null || bytes.length < count * 12) continue;
    final data = ByteData.sublistView(bytes);
    result[i] = [
      for (var v = 0; v < count; v++)
        Vec3(
          data.getFloat32(v * 12, Endian.little),
          data.getFloat32(v * 12 + 4, Endian.little),
          data.getFloat32(v * 12 + 8, Endian.little),
        ),
    ];
  }
  return result;
}

Map<int, List<int>> _indexAccessors(
  Map<String, Object?> document,
  List<Uint8List> buffers,
) {
  final accessors = document['accessors'];
  final views = document['bufferViews'];
  final result = <int, List<int>>{};
  if (accessors is! List) return result;
  for (var i = 0; i < accessors.length; i++) {
    final accessor = accessors[i];
    if (accessor is! Map) continue;
    if (accessor['type'] != 'SCALAR') continue;
    final component = accessor['componentType'];
    final count = accessor['count'] is int ? accessor['count'] as int : 0;
    final bytes = _accessorBytes(accessor, views, buffers);
    if (bytes == null) continue;
    final data = ByteData.sublistView(bytes);
    if (component == 5123 && bytes.length >= count * 2) {
      result[i] = [
        for (var v = 0; v < count; v++) data.getUint16(v * 2, Endian.little),
      ];
    } else if (component == 5125 && bytes.length >= count * 4) {
      result[i] = [
        for (var v = 0; v < count; v++) data.getUint32(v * 4, Endian.little),
      ];
    }
  }
  return result;
}

Uint8List? _accessorBytes(
  Map<dynamic, dynamic> accessor,
  Object? views,
  List<Uint8List> buffers,
) {
  if (views is! List) return null;
  final viewIndex = accessor['bufferView'];
  if (viewIndex is! int || viewIndex < 0 || viewIndex >= views.length) {
    return null;
  }
  final view = views[viewIndex];
  if (view is! Map) return null;
  final bufferIndex = view['buffer'];
  if (bufferIndex is! int ||
      bufferIndex < 0 ||
      bufferIndex >= buffers.length) {
    return null;
  }
  final viewOffset = view['byteOffset'] is int ? view['byteOffset'] as int : 0;
  final accessorOffset =
      accessor['byteOffset'] is int ? accessor['byteOffset'] as int : 0;
  final start = viewOffset + accessorOffset;
  final buffer = buffers[bufferIndex];
  if (start < 0 || start >= buffer.length) return null;
  return Uint8List.sublistView(buffer, start);
}
