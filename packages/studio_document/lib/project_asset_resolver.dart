/// Pure-Dart, Web-safe project asset relative-path resolver and guard.
///
/// Never imports `dart:io`. The host supplies the runtime `projectRoot` when
/// opening or saving a draft; `projectRoot` is never serialized into draft JSON.
library;

/// Canonical error codes for [ProjectAssetPathException].
abstract final class ProjectAssetPathErrorCode {
  static const String absolute = 'ASSET_PATH_ABSOLUTE';
  static const String traversal = 'ASSET_PATH_TRAVERSAL';
  static const String invalid = 'ASSET_PATH_INVALID';
  static const String suspectAbsolute = 'ASSET_PATH_SUSPECT_ABSOLUTE';
}

/// Thrown when a stored or candidate project asset path violates relative-path
/// portability rules.
final class ProjectAssetPathException implements Exception {
  const ProjectAssetPathException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => 'ProjectAssetPathException($code: $message)';
}

/// Classification of a path found in a draft or legacy project snapshot.
enum LegacyAssetPathKind {
  relative,
  posixAbsolute,
  windowsDrive,
  windowsUnc,
  fileUri,
  invalid,
}

/// A single portability violation found when scanning serialized project JSON.
final class ProjectAssetPathViolation {
  const ProjectAssetPathViolation({
    required this.fieldPath,
    required this.value,
    required this.code,
    required this.message,
  });

  final String fieldPath;
  final String value;
  final String code;
  final String message;

  @override
  String toString() =>
      'ProjectAssetPathViolation($fieldPath: $code - $message [$value])';
}

/// Known portable asset field kinds shared by save, load, scan, and archive.
enum ProjectAssetFieldKind {
  mediaOriginal,
  mediaNestedSource,
  mediaProxy,
  captionSidecar,
  fontRef,
  professionalBlobPackagePath,
}

/// A single visited resource field inside serialized workbench project JSON.
final class ProjectAssetFieldEntry {
  const ProjectAssetFieldEntry({
    required this.fieldPath,
    required this.kind,
    required this.value,
    required this.writeValue,
  });

  final String fieldPath;
  final ProjectAssetFieldKind kind;
  final String value;
  final void Function(String nextValue) writeValue;
}
/// Pure-Dart resolver mapping between sandbox-independent relative POSIX paths
/// stored in drafts and host-injected runtime paths under `projectRoot`.
final class ProjectAssetResolver {
  const ProjectAssetResolver();

  /// Canonical POSIX subdirectories under `projectRoot`.
  ///
  /// Aligned with schema `Blob.packagePath` prefixes plus `captions/` for
  /// workbench-layer subtitle sidecars.
  static const Set<String> allowedDirectories = <String>{
    'assets',
    'originals',
    'fonts',
    'proxies',
    'thumbnails',
    'captions',
    'renders',
  };

  static final RegExp _windowsDrivePattern = RegExp(r'^[A-Za-z]:');
  static final RegExp _fileUriPattern = RegExp(r'^file://', caseSensitive: false);

  /// Validates and normalizes a relative POSIX path.
  ///
  /// Throws [ProjectAssetPathException] with [ProjectAssetPathErrorCode.absolute],
  /// [ProjectAssetPathErrorCode.traversal], or [ProjectAssetPathErrorCode.invalid].
  String normalizeRelative(
    String path, {
    bool requireAllowedDirectory = false,
  }) {
    if (path.isEmpty || path.trim().isEmpty) {
      throw const ProjectAssetPathException(
        ProjectAssetPathErrorCode.invalid,
        'Asset path must not be empty',
      );
    }
    for (var i = 0; i < path.length; i++) {
      final unit = path.codeUnitAt(i);
      if (unit == 0 || unit < 0x20) {
        throw const ProjectAssetPathException(
          ProjectAssetPathErrorCode.invalid,
          'Asset path contains control or NUL characters',
        );
      }
    }
    if (_fileUriPattern.hasMatch(path)) {
      throw ProjectAssetPathException(
        ProjectAssetPathErrorCode.absolute,
        'file:// URI is not allowed in portable drafts: $path',
      );
    }
    if (path.startsWith(r'\\') || path.startsWith('//')) {
      throw ProjectAssetPathException(
        ProjectAssetPathErrorCode.absolute,
        'UNC path is not allowed in portable drafts: $path',
      );
    }
    if (_windowsDrivePattern.hasMatch(path)) {
      throw ProjectAssetPathException(
        ProjectAssetPathErrorCode.absolute,
        'Drive-letter path is not allowed in portable drafts: $path',
      );
    }
    if (path.startsWith('/')) {
      throw ProjectAssetPathException(
        ProjectAssetPathErrorCode.absolute,
        'Absolute POSIX path is not allowed in portable drafts: $path',
      );
    }
    if (path.contains(r'\')) {
      throw ProjectAssetPathException(
        ProjectAssetPathErrorCode.invalid,
        'Backslash separator is not allowed in portable drafts: $path',
      );
    }

    final segments = path.split('/');
    for (final segment in segments) {
      if (segment == '..') {
        throw ProjectAssetPathException(
          ProjectAssetPathErrorCode.traversal,
          'Parent directory traversal ("..") is not allowed: $path',
        );
      }
      if (segment.isEmpty || segment == '.') {
        throw ProjectAssetPathException(
          ProjectAssetPathErrorCode.invalid,
          'Empty or "." path segment is not allowed: $path',
        );
      }
    }

    if (requireAllowedDirectory &&
        (segments.length < 2 || !allowedDirectories.contains(segments.first))) {
      throw ProjectAssetPathException(
        ProjectAssetPathErrorCode.invalid,
        'Path must live under one of ${allowedDirectories.join(', ')}: $path',
      );
    }

    return segments.join('/');
  }

  /// Classifies a stored path as relative or a legacy absolute/invalid form.
  LegacyAssetPathKind classifyLegacy(String stored) {
    if (stored.isEmpty || stored.trim().isEmpty) {
      return LegacyAssetPathKind.invalid;
    }
    for (var i = 0; i < stored.length; i++) {
      final unit = stored.codeUnitAt(i);
      if (unit == 0 || unit < 0x20) return LegacyAssetPathKind.invalid;
    }
    if (_fileUriPattern.hasMatch(stored)) {
      return LegacyAssetPathKind.fileUri;
    }
    if (stored.startsWith(r'\\')) {
      return LegacyAssetPathKind.windowsUnc;
    }
    if (_windowsDrivePattern.hasMatch(stored)) {
      return LegacyAssetPathKind.windowsDrive;
    }
    if (stored.startsWith('/')) {
      return LegacyAssetPathKind.posixAbsolute;
    }
    try {
      normalizeRelative(stored);
      return LegacyAssetPathKind.relative;
    } on ProjectAssetPathException {
      return LegacyAssetPathKind.invalid;
    }
  }

  /// Converts a runtime path under [projectRoot] (or an already-relative path)
  /// into a validated relative POSIX path for serialization.
  String toRelative(
    String stored, {
    required String projectRoot,
    bool requireAllowedDirectory = false,
  }) {
    if (classifyLegacy(stored) == LegacyAssetPathKind.relative) {
      return normalizeRelative(
        stored,
        requireAllowedDirectory: requireAllowedDirectory,
      );
    }
    final normRoot = _normalizeHostPath(projectRoot);
    final normStored = _normalizeHostPath(stored);
    final rootPrefix = normRoot.endsWith('/') ? normRoot : '$normRoot/';

    final matches = _startsWithPathPrefix(normStored, rootPrefix);
    if (!matches) {
      throw ProjectAssetPathException(
        ProjectAssetPathErrorCode.absolute,
        'Path "$stored" is outside projectRoot "$projectRoot"',
      );
    }
    final relative = normStored.substring(rootPrefix.length);
    return normalizeRelative(
      relative,
      requireAllowedDirectory: requireAllowedDirectory,
    );
  }

  /// Resolves a validated relative POSIX path against the runtime [projectRoot].
  String resolve(String relative, {required String projectRoot}) {
    final clean = normalizeRelative(relative);
    if (projectRoot.isEmpty || projectRoot.trim().isEmpty) {
      throw const ProjectAssetPathException(
        ProjectAssetPathErrorCode.invalid,
        'projectRoot must not be empty',
      );
    }
    var trimmed = projectRoot;
    while (trimmed.length > 1 &&
        (trimmed.endsWith('/') || trimmed.endsWith(r'\'))) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed == '/' ? '/$clean' : '$trimmed/$clean';
  }

  /// Attempts to extract a portable relative path from a legacy absolute path
  /// using [previousProjectRoot]. Returns `null` if not under that root.
  String? tryExtractLegacyRelative(
    String stored, {
    String? previousProjectRoot,
  }) {
    if (previousProjectRoot == null || previousProjectRoot.trim().isEmpty) {
      return null;
    }
    try {
      return toRelative(stored, projectRoot: previousProjectRoot);
    } on ProjectAssetPathException {
      return null;
    }
  }

  /// Plain-text keys inside `professional` that must never be flagged as
  /// suspected absolute paths.
  static const Set<String> _plainTextKeys = <String>{
    'text',
    'label',
    'title',
    'name',
    'cubeText',
    'note',
    'summary',
    'description',
    'script',
    'transcript',
    'lyrics',
    'prompt',
    'message',
    'reason',
    'expression',
    'comment',
  };

  /// Visits every confirmed resource path field in [projectJson] in a
  /// deterministic order. Shared by save, load, scanner, and archive.
  ///
  /// Never visits plain-text fields such as clip labels or caption text.
  static void visitKnownAssetFields(
    Map<String, dynamic> projectJson,
    void Function(ProjectAssetFieldEntry entry) visitor,
  ) {
    final media = projectJson['media'];
    if (media is List) {
      for (var i = 0; i < media.length; i++) {
        final item = media[i];
        if (item is! Map) continue;
        final topUri = item['uri'];
        if (topUri is String) {
          visitor(
            ProjectAssetFieldEntry(
              fieldPath: 'media[$i].uri',
              kind: ProjectAssetFieldKind.mediaOriginal,
              value: topUri,
              writeValue: (next) => item['uri'] = next,
            ),
          );
        }
        final source = item['source'];
        if (source is Map) {
          final nestedUri = source['uri'];
          if (nestedUri is String) {
            visitor(
              ProjectAssetFieldEntry(
                fieldPath: 'media[$i].source.uri',
                kind: ProjectAssetFieldKind.mediaNestedSource,
                value: nestedUri,
                writeValue: (next) => source['uri'] = next,
              ),
            );
          }
        }
        final proxies = item['proxies'];
        if (proxies is List) {
          for (var j = 0; j < proxies.length; j++) {
            final proxy = proxies[j];
            if (proxy is! Map) continue;
            final pUri = proxy['uri'];
            if (pUri is String) {
              visitor(
                ProjectAssetFieldEntry(
                  fieldPath: 'media[$i].proxies[$j].uri',
                  kind: ProjectAssetFieldKind.mediaProxy,
                  value: pUri,
                  writeValue: (next) => proxy['uri'] = next,
                ),
              );
            }
          }
        }
      }
    }

    final captionSidecars = projectJson['captionSidecars'];
    if (captionSidecars is List) {
      for (var i = 0; i < captionSidecars.length; i++) {
        final item = captionSidecars[i];
        if (item is! Map) continue;
        final uri = item['uri'];
        if (uri is String) {
          visitor(
            ProjectAssetFieldEntry(
              fieldPath: 'captionSidecars[$i].uri',
              kind: ProjectAssetFieldKind.captionSidecar,
              value: uri,
              writeValue: (next) => item['uri'] = next,
            ),
          );
        }
      }
    }

    final fontRefUris = projectJson['fontRefUris'];
    if (fontRefUris is Map) {
      for (final key in fontRefUris.keys.toList()) {
        final val = fontRefUris[key];
        if (val is String) {
          visitor(
            ProjectAssetFieldEntry(
              fieldPath: 'fontRefUris.$key',
              kind: ProjectAssetFieldKind.fontRef,
              value: val,
              writeValue: (next) => fontRefUris[key] = next,
            ),
          );
        }
      }
    }

    final professional = projectJson['professional'];
    if (professional is Map) {
      final nleDoc = professional['nleDocument'];
      if (nleDoc is Map) {
        final blobs = nleDoc['blobs'];
        if (blobs is List) {
          for (var i = 0; i < blobs.length; i++) {
            final blob = blobs[i];
            if (blob is! Map) continue;
            final pkgPath = blob['packagePath'];
            if (pkgPath is String) {
              visitor(
                ProjectAssetFieldEntry(
                  fieldPath: 'professional.nleDocument.blobs[$i].packagePath',
                  kind: ProjectAssetFieldKind.professionalBlobPackagePath,
                  value: pkgPath,
                  writeValue: (next) => blob['packagePath'] = next,
                ),
              );
            }
          }
        }
      }
    }
  }

  /// Guard scanner: verifies that serialized workbench project JSON contains
  /// zero absolute paths, drive letters, UNC paths, `file://` URIs, traversal
  /// segments, backslashes, or leaked `projectRoot` keys across all confirmed
  /// resource fields, and reports suspected absolute paths inside `professional`.
  static List<ProjectAssetPathViolation> scanProjectJsonForAbsolutePaths(
    Map<String, dynamic> projectJson,
  ) {
    const resolver = ProjectAssetResolver();
    final violations = <ProjectAssetPathViolation>[];
    final confirmedFields = <String>{};

    if (projectJson.containsKey('projectRoot')) {
      violations.add(
        ProjectAssetPathViolation(
          fieldPath: 'projectRoot',
          value: '${projectJson['projectRoot']}',
          code: ProjectAssetPathErrorCode.absolute,
          message: 'Runtime projectRoot must not be persisted in draft JSON',
        ),
      );
    }

    visitKnownAssetFields(projectJson, (entry) {
      confirmedFields.add(entry.fieldPath);
      try {
        resolver.normalizeRelative(entry.value);
      } on ProjectAssetPathException catch (e) {
        violations.add(
          ProjectAssetPathViolation(
            fieldPath: entry.fieldPath,
            value: entry.value,
            code: e.code,
            message: e.message,
          ),
        );
      }
    });

    void scanSuspectProfessional(String prefix, Object? node, {String? keyName}) {
      if (confirmedFields.contains(prefix)) return;
      if (keyName != null && _plainTextKeys.contains(keyName)) return;
      if (node is String) {
        final trimmed = node.trim();
        if (trimmed.isEmpty) return;
        final kind = resolver.classifyLegacy(trimmed);
        if (kind == LegacyAssetPathKind.posixAbsolute ||
            kind == LegacyAssetPathKind.windowsDrive ||
            kind == LegacyAssetPathKind.windowsUnc ||
            kind == LegacyAssetPathKind.fileUri) {
          violations.add(
            ProjectAssetPathViolation(
              fieldPath: prefix,
              value: node,
              code: ProjectAssetPathErrorCode.suspectAbsolute,
              message: 'Suspected absolute path inside professional payload',
            ),
          );
        }
        return;
      }
      if (node is Map) {
        for (final entry in node.entries) {
          final k = '${entry.key}';
          scanSuspectProfessional('$prefix.$k', entry.value, keyName: k);
        }
      } else if (node is List) {
        for (var i = 0; i < node.length; i++) {
          scanSuspectProfessional('$prefix[$i]', node[i]);
        }
      }
    }

    if (projectJson['professional'] != null) {
      scanSuspectProfessional('professional', projectJson['professional']);
    }

    return violations;
  }
  String _normalizeHostPath(String raw) {
    if (raw.isEmpty || raw.trim().isEmpty) {
      throw const ProjectAssetPathException(
        ProjectAssetPathErrorCode.invalid,
        'Host path must not be empty',
      );
    }
    var value = raw;
    if (_fileUriPattern.hasMatch(value)) {
      value = value.substring('file://'.length);
      if (value.startsWith('localhost/')) {
        value = value.substring('localhost'.length);
      }
      value = Uri.decodeFull(value);
      if (value.length >= 3 &&
          value.startsWith('/') &&
          _windowsDrivePattern.hasMatch(value.substring(1))) {
        value = value.substring(1);
      }
    }
    value = value.replaceAll(r'\', '/');
    while (value.length > 1 && value.endsWith('/')) {
      value = value.substring(0, value.length - 1);
    }
    return value;
  }

  bool _startsWithPathPrefix(String path, String prefix) {
    if (path.startsWith(prefix)) return true;
    if (_windowsDrivePattern.hasMatch(path) &&
        _windowsDrivePattern.hasMatch(prefix) &&
        path.length >= prefix.length) {
      return path[0].toLowerCase() == prefix[0].toLowerCase() &&
          path.substring(1).startsWith(prefix.substring(1));
    }
    return false;
  }
}