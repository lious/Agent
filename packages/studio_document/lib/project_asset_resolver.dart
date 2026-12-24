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

  /// Guard scanner: verifies that serialized workbench project JSON contains
  /// zero absolute paths, drive letters, UNC paths, `file://` URIs, traversal
  /// segments, backslashes, or leaked `projectRoot` keys.
  static List<ProjectAssetPathViolation> scanProjectJsonForAbsolutePaths(
    Map<String, dynamic> projectJson,
  ) {
    const resolver = ProjectAssetResolver();
    final violations = <ProjectAssetPathViolation>[];

    void check(String fieldPath, Object? raw) {
      if (raw is! String) return;
      try {
        resolver.normalizeRelative(raw);
      } on ProjectAssetPathException catch (e) {
        violations.add(
          ProjectAssetPathViolation(
            fieldPath: fieldPath,
            value: raw,
            code: e.code,
            message: e.message,
          ),
        );
      }
    }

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

    final media = projectJson['media'];
    if (media is List) {
      for (var i = 0; i < media.length; i++) {
        final item = media[i];
        if (item is! Map) continue;
        check('media[$i].uri', item['uri']);
        final proxies = item['proxies'];
        if (proxies is List) {
          for (var j = 0; j < proxies.length; j++) {
            final proxy = proxies[j];
            if (proxy is! Map) continue;
            check('media[$i].proxies[$j].uri', proxy['uri']);
          }
        }
      }
    }

    final captionSidecars = projectJson['captionSidecars'];
    if (captionSidecars is List) {
      for (var i = 0; i < captionSidecars.length; i++) {
        final item = captionSidecars[i];
        if (item is! Map) continue;
        check('captionSidecars[$i].uri', item['uri']);
      }
    }

    final fontRefUris = projectJson['fontRefUris'];
    if (fontRefUris is Map) {
      for (final entry in fontRefUris.entries) {
        check('fontRefUris[${entry.key}]', entry.value);
      }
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
