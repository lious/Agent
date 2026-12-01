import 'dart:convert';

import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';

final class GltfBudget {
  const GltfBudget({
    this.maxNodes = 512,
    this.maxVertices = 20000,
    this.maxTriangles = 10000,
  });

  final int maxNodes;
  final int maxVertices;
  final int maxTriangles;
}

final class GltfValidation {
  const GltfValidation({
    required this.admitted,
    required this.document,
    required this.warnings,
    required this.nodeCount,
    required this.vertexCount,
    required this.triangleCount,
    this.refusalCode,
    this.networkRequestCount = 0,
  });

  final bool admitted;
  final Map<String, Object?> document;
  final List<String> warnings;
  final int nodeCount;
  final int vertexCount;
  final int triangleCount;
  final String? refusalCode;
  final int networkRequestCount;

  bool get externalFetchPerformed => false;
}

/// glTF 2.0 JSON inspector with no-silent-extension-drop and
/// no-external-fetch guards. This does not fetch the network and is
/// not a GPU runtime.
final class GltfSceneValidator {
  GltfSceneValidator({
    this.budget = const GltfBudget(),
    this.supportedExtensions = const <String>{},
    this.bundleAssets = const <String>{},
  });

  final GltfBudget budget;
  final Set<String> supportedExtensions;

  /// Verified local-bundle asset names (no scheme, no slash).
  final Set<String> bundleAssets;

  int get networkRequestCount => 0;

  GltfValidation validate(Object input) {
    try {
      return _validate(input);
    } on StudioException catch (error) {
      return GltfValidation(
        admitted: false,
        document: const {},
        warnings: const [],
        nodeCount: 0,
        vertexCount: 0,
        triangleCount: 0,
        refusalCode: error.code,
      );
    } on Object {
      return GltfValidation(
        admitted: false,
        document: const {},
        warnings: const [],
        nodeCount: 0,
        vertexCount: 0,
        triangleCount: 0,
        refusalCode: gltfDamagedInput,
      );
    }
  }

  GltfValidation _validate(Object input) {
    final raw = _decode(input);
    if (raw is! Map) {
      throw const StudioException(gltfDamagedInput, 'gltf');
    }
    final document = <String, Object?>{
      for (final entry in raw.entries)
        if (entry.key is String) entry.key as String: entry.value,
    };
    final asset = document['asset'];
    if (asset is! Map || asset['version'] is! String) {
      throw const StudioException(gltfDamagedInput, 'asset');
    }
    final version = asset['version'] as String;
    if (!version.startsWith('2')) {
      throw const StudioException(gltfDamagedInput, 'version');
    }

    for (final uri in _collectUris(document)) {
      if (!_isAllowedUri(uri)) {
        throw const StudioException(gltfExternalUriForbidden, 'uri');
      }
    }

    final required = _stringList(document['extensionsRequired']);
    final used = _stringList(document['extensionsUsed']);
    final unsupportedRequired = [
      for (final name in required)
        if (!supportedExtensions.contains(name)) name,
    ];
    if (unsupportedRequired.isNotEmpty) {
      throw StudioException(
        gltfRequiredExtensionUnsupported,
        unsupportedRequired.join(','),
      );
    }
    final warnings = [
      for (final name in used)
        if (!supportedExtensions.contains(name) && !required.contains(name))
          'UNSUPPORTED_OPTIONAL_EXTENSION:$name',
    ];

    final nodeCount = _length(document['nodes']);
    final vertexCount = _positionCount(document);
    final triangleCount = _triangleCount(document);
    if (nodeCount > budget.maxNodes ||
        vertexCount > budget.maxVertices ||
        triangleCount > budget.maxTriangles) {
      throw const StudioException(gltfBudgetExceeded, 'budget');
    }

    return GltfValidation(
      admitted: true,
      document: document,
      warnings: warnings,
      nodeCount: nodeCount,
      vertexCount: vertexCount,
      triangleCount: triangleCount,
    );
  }

  Object? _decode(Object input) {
    if (input is Map) return input;
    if (input is String) return jsonDecode(input);
    if (input is List<int>) {
      return jsonDecode(utf8.decode(input, allowMalformed: false));
    }
    throw const StudioException(gltfDamagedInput, 'gltf');
  }

  List<String> _collectUris(Map<String, Object?> document) {
    final uris = <String>[];
    void walk(Object? node) {
      if (node is Map) {
        final uri = node['uri'];
        if (uri is String) uris.add(uri);
        for (final value in node.values) {
          walk(value);
        }
      } else if (node is List) {
        for (final value in node) {
          walk(value);
        }
      }
    }

    walk(document);
    return uris;
  }

  bool _isAllowedUri(String uri) {
    final trimmed = uri.trim();
    final lower = trimmed.toLowerCase();
    if (lower.startsWith('data:')) return true;
    if (lower.startsWith('bundle:')) {
      final name = trimmed.substring('bundle:'.length);
      return bundleAssets.contains(name) && _isBundleName(name);
    }
    if (bundleAssets.contains(trimmed) && _isBundleName(trimmed)) {
      return true;
    }
    if (lower.startsWith('//')) return false;
    if (lower.startsWith('http://') ||
        lower.startsWith('https://') ||
        lower.startsWith('file://') ||
        lower.startsWith('ftp://')) {
      return false;
    }
    final normalized = trimmed.replaceAll(r'\', '/');
    if (normalized.contains('../') ||
        normalized.contains('/..') ||
        normalized == '..' ||
        normalized.startsWith('/') ||
        normalized.contains(':')) {
      return false;
    }
    return false;
  }

  bool _isBundleName(String name) =>
      RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]{0,127}$').hasMatch(name);

  List<String> _stringList(Object? value) {
    if (value == null) return const [];
    if (value is! List) {
      throw const StudioException(gltfDamagedInput, 'extensions');
    }
    return [
      for (final item in value)
        if (item is String)
          item
        else
          throw const StudioException(gltfDamagedInput, 'extensions'),
    ];
  }

  int _length(Object? value) => value is List ? value.length : 0;

  int _positionCount(Map<String, Object?> document) {
    final meshes = document['meshes'];
    final accessors = document['accessors'];
    if (meshes is! List || accessors is! List) return 0;
    var total = 0;
    for (final mesh in meshes) {
      if (mesh is! Map) continue;
      final primitives = mesh['primitives'];
      if (primitives is! List) continue;
      for (final primitive in primitives) {
        if (primitive is! Map) continue;
        final attributes = primitive['attributes'];
        if (attributes is! Map) continue;
        final index = attributes['POSITION'];
        if (index is int && index >= 0 && index < accessors.length) {
          final accessor = accessors[index];
          if (accessor is Map && accessor['count'] is int) {
            final count = accessor['count'] as int;
            if (count < 0) {
              throw const StudioException(gltfDamagedInput, 'accessor');
            }
            total += count;
          }
        }
      }
    }
    return total;
  }

  int _triangleCount(Map<String, Object?> document) {
    final meshes = document['meshes'];
    final accessors = document['accessors'];
    if (meshes is! List) return 0;
    var total = 0;
    for (final mesh in meshes) {
      if (mesh is! Map) continue;
      final primitives = mesh['primitives'];
      if (primitives is! List) continue;
      for (final primitive in primitives) {
        if (primitive is! Map) continue;
        final indices = primitive['indices'];
        if (indices is int &&
            accessors is List &&
            indices >= 0 &&
            indices < accessors.length) {
          final accessor = accessors[indices];
          if (accessor is Map && accessor['count'] is int) {
            final count = accessor['count'] as int;
            if (count < 0) {
              throw const StudioException(gltfDamagedInput, 'accessor');
            }
            total += count ~/ 3;
            continue;
          }
        }
        final attributes = primitive['attributes'];
        if (attributes is Map && attributes['POSITION'] is int) {
          final index = attributes['POSITION'] as int;
          if (accessors is List && index >= 0 && index < accessors.length) {
            final accessor = accessors[index];
            if (accessor is Map && accessor['count'] is int) {
              total += (accessor['count'] as int) ~/ 3;
            }
          }
        }
      }
    }
    return total;
  }
}
