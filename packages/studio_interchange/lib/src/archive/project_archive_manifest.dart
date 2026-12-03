/// Immutable project archive manifest, integrity table, and canonical JSON.
/// Web-safe: this library does not import the dart IO library.
library;

import 'dart:convert';

import '../formats/canonical_json.dart';
import '../review/value_codec.dart';
import 'sha256.dart';

/// Document schema written by [ProjectArchiveManifest.toCanonicalJson].
const String projectArchiveSchema = 'studio.project_archive.v1';

/// Archive packing mode.
enum ProjectArchiveMode {
  /// Keep complete master assets and every referenced dependency.
  fullMaster,

  /// Keep only timeline-used media ranges (plus handles) and strip
  /// proxy / cache files.
  trimmedWithHandles,
}

/// Class of a collected project dependency.
enum ArchiveAssetKind { media, caption, lut, brandKit, font }

/// Why a source asset was omitted from the packed archive.
enum ArchiveOmissionReason { unused, proxy, cache }

/// Stable error codes thrown by the archive planner / verifier helpers.
abstract final class ProjectArchiveError {
  static const unsafePath = 'archive.unsafe_path';
  static const invalidSha256 = 'archive.invalid_sha256';
  static const duplicateAssetId = 'archive.duplicate_asset_id';
  static const invalidTrim = 'archive.invalid_trim';
  static const invalidTargetRoot = 'archive.invalid_target_root';
  static const invalidDocument = 'archive.invalid_document';
  static const emptyAssetId = 'archive.empty_asset_id';
}

/// Domain error raised when archive planning or path validation fails.
final class ProjectArchiveException implements Exception {
  const ProjectArchiveException({required this.code, required this.message});

  final String code;
  final String message;

  @override
  String toString() => 'ProjectArchiveException($code): $message';
}

/// One inclusive-start, exclusive-end usage window on a source asset.
final class SourceUsageInterval {
  const SourceUsageInterval({required this.startMs, required this.endMs});

  /// Inclusive start of the used range, in milliseconds.
  final int startMs;

  /// Exclusive end of the used range, in milliseconds.
  final int endMs;

  Map<String, Object?> toJson() => {'startMs': startMs, 'endMs': endMs};

  factory SourceUsageInterval.fromJson(Map<String, Object?> json) {
    return SourceUsageInterval(
      startMs: _requireInt(json['startMs'], 'startMs'),
      endMs: _requireInt(json['endMs'], 'endMs'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SourceUsageInterval &&
      other.startMs == startMs &&
      other.endMs == endMs;

  @override
  int get hashCode => Object.hash(startMs, endMs);
}

/// A handle-expanded, clamped, and merged trim window on a packed asset.
final class ArchiveTrimWindow {
  const ArchiveTrimWindow({
    required this.trimStartMs,
    required this.trimEndMs,
    required this.handleMs,
  });

  final int trimStartMs;
  final int trimEndMs;
  final int handleMs;

  Map<String, Object?> toJson() => {
    'trimStartMs': trimStartMs,
    'trimEndMs': trimEndMs,
    'handleMs': handleMs,
  };

  factory ArchiveTrimWindow.fromJson(Map<String, Object?> json) {
    return ArchiveTrimWindow(
      trimStartMs: _requireInt(json['trimStartMs'], 'trimStartMs'),
      trimEndMs: _requireInt(json['trimEndMs'], 'trimEndMs'),
      handleMs: _requireInt(json['handleMs'], 'handleMs'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ArchiveTrimWindow &&
      other.trimStartMs == trimStartMs &&
      other.trimEndMs == trimEndMs &&
      other.handleMs == handleMs;

  @override
  int get hashCode => Object.hash(trimStartMs, trimEndMs, handleMs);
}

/// One declared file in the SHA-256 integrity table.
final class ArchiveIntegrityEntry {
  const ArchiveIntegrityEntry({
    required this.relativePath,
    required this.sha256,
    required this.byteLength,
  });

  final String relativePath;
  final String sha256;
  final int byteLength;

  Map<String, Object?> toJson() => {
    'relativePath': relativePath,
    'sha256': sha256,
    'byteLength': byteLength,
  };

  factory ArchiveIntegrityEntry.fromJson(Map<String, Object?> json) {
    return ArchiveIntegrityEntry(
      relativePath: _requireString(json['relativePath'], 'relativePath'),
      sha256: normalizeSha256(_requireString(json['sha256'], 'sha256')),
      byteLength: _requireInt(json['byteLength'], 'byteLength'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ArchiveIntegrityEntry &&
      other.relativePath == relativePath &&
      other.sha256 == sha256 &&
      other.byteLength == byteLength;

  @override
  int get hashCode => Object.hash(relativePath, sha256, byteLength);
}

/// A packed archive member with remapped path and optional trim windows.
final class ProjectArchiveAsset {
  ProjectArchiveAsset({
    required this.assetId,
    required this.kind,
    required this.originalPath,
    required this.archiveRelativePath,
    required this.byteLength,
    required this.sha256,
    this.sourceDurationMs,
    this.trimStartMs,
    this.trimEndMs,
    this.handleMs,
    List<ArchiveTrimWindow> trimWindows = const [],
    this.isProxy = false,
    this.isCache = false,
  }) : trimWindows = List.unmodifiable(trimWindows);

  final String assetId;
  final ArchiveAssetKind kind;
  final String originalPath;
  final String archiveRelativePath;
  final int byteLength;
  final String sha256;
  final int? sourceDurationMs;

  /// Populated when this entry has exactly one trim window.
  final int? trimStartMs;
  final int? trimEndMs;
  final int? handleMs;
  final List<ArchiveTrimWindow> trimWindows;
  final bool isProxy;
  final bool isCache;

  Map<String, Object?> toJson() => {
    'assetId': assetId,
    'kind': kind.name,
    'originalPath': originalPath,
    'archiveRelativePath': archiveRelativePath,
    'byteLength': byteLength,
    'sha256': sha256,
    if (sourceDurationMs != null) 'sourceDurationMs': sourceDurationMs,
    if (trimStartMs != null) 'trimStartMs': trimStartMs,
    if (trimEndMs != null) 'trimEndMs': trimEndMs,
    if (handleMs != null) 'handleMs': handleMs,
    if (trimWindows.isNotEmpty)
      'trimWindows': [for (final window in trimWindows) window.toJson()],
    'isProxy': isProxy,
    'isCache': isCache,
  };

  factory ProjectArchiveAsset.fromJson(Map<String, Object?> json) {
    final windowsRaw = json['trimWindows'];
    final windows = <ArchiveTrimWindow>[
      if (windowsRaw is List)
        for (final item in windowsRaw)
          ArchiveTrimWindow.fromJson(asJsonMap(item, context: 'trimWindow')),
    ];
    return ProjectArchiveAsset(
      assetId: _requireString(json['assetId'], 'assetId'),
      kind: _parseKind(json['kind']),
      originalPath: _requireString(json['originalPath'], 'originalPath'),
      archiveRelativePath: _requireString(
        json['archiveRelativePath'],
        'archiveRelativePath',
      ),
      byteLength: _requireInt(json['byteLength'], 'byteLength'),
      sha256: normalizeSha256(_requireString(json['sha256'], 'sha256')),
      sourceDurationMs: _optionalInt(json['sourceDurationMs']),
      trimStartMs: _optionalInt(json['trimStartMs']),
      trimEndMs: _optionalInt(json['trimEndMs']),
      handleMs: _optionalInt(json['handleMs']),
      trimWindows: windows,
      isProxy: json['isProxy'] == true,
      isCache: json['isCache'] == true,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ProjectArchiveAsset &&
      other.assetId == assetId &&
      other.kind == kind &&
      other.originalPath == originalPath &&
      other.archiveRelativePath == archiveRelativePath &&
      other.byteLength == byteLength &&
      other.sha256 == sha256 &&
      other.sourceDurationMs == sourceDurationMs &&
      other.trimStartMs == trimStartMs &&
      other.trimEndMs == trimEndMs &&
      other.handleMs == handleMs &&
      _listEquals(other.trimWindows, trimWindows) &&
      other.isProxy == isProxy &&
      other.isCache == isCache;

  @override
  int get hashCode => Object.hash(
    assetId,
    kind,
    originalPath,
    archiveRelativePath,
    byteLength,
    sha256,
    sourceDurationMs,
    trimStartMs,
    trimEndMs,
    handleMs,
    Object.hashAll(trimWindows),
    isProxy,
    isCache,
  );
}

/// A dependency that was stripped or omitted while planning the archive.
final class OmittedArchiveAsset {
  const OmittedArchiveAsset({
    required this.assetId,
    required this.kind,
    required this.originalPath,
    required this.byteLength,
    required this.reason,
  });

  final String assetId;
  final ArchiveAssetKind kind;
  final String originalPath;
  final int byteLength;
  final ArchiveOmissionReason reason;

  Map<String, Object?> toJson() => {
    'assetId': assetId,
    'kind': kind.name,
    'originalPath': originalPath,
    'byteLength': byteLength,
    'reason': reason.name,
  };

  factory OmittedArchiveAsset.fromJson(Map<String, Object?> json) {
    return OmittedArchiveAsset(
      assetId: _requireString(json['assetId'], 'assetId'),
      kind: _parseKind(json['kind']),
      originalPath: _requireString(json['originalPath'], 'originalPath'),
      byteLength: _requireInt(json['byteLength'], 'byteLength'),
      reason: _parseOmissionReason(json['reason']),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is OmittedArchiveAsset &&
      other.assetId == assetId &&
      other.kind == kind &&
      other.originalPath == originalPath &&
      other.byteLength == byteLength &&
      other.reason == reason;

  @override
  int get hashCode =>
      Object.hash(assetId, kind, originalPath, byteLength, reason);
}

/// Immutable archive manifest with a deterministic integrity table.
final class ProjectArchiveManifest {
  ProjectArchiveManifest({
    required this.projectId,
    this.projectName,
    required this.mode,
    this.handleMs = 0,
    this.schema = projectArchiveSchema,
    List<ProjectArchiveAsset> assets = const [],
    List<OmittedArchiveAsset> omitted = const [],
    List<ArchiveIntegrityEntry>? integrityTable,
  }) : assets = List.unmodifiable(assets),
       omitted = List.unmodifiable(omitted),
       integrityTable = List.unmodifiable(
         integrityTable ?? buildIntegrityTable(assets),
       );

  final String schema;
  final String projectId;
  final String? projectName;
  final ProjectArchiveMode mode;
  final int handleMs;
  final List<ProjectArchiveAsset> assets;
  final List<OmittedArchiveAsset> omitted;
  final List<ArchiveIntegrityEntry> integrityTable;

  /// Bytes reclaimed by stripping proxies, caches, and unused media.
  int get strippedBytes =>
      omitted.fold<int>(0, (sum, item) => sum + item.byteLength);

  List<OmittedArchiveAsset> get stripped => [
    for (final item in omitted)
      if (item.reason == ArchiveOmissionReason.proxy ||
          item.reason == ArchiveOmissionReason.cache)
        item,
  ];

  /// Canonical JSON payload (does not embed [digest]).
  String toCanonicalJson() => canonicalJson(toJson());

  /// SHA-256 of [toCanonicalJson] UTF-8 bytes.
  String get digest => sha256Hex(utf8.encode(toCanonicalJson()));

  Map<String, Object?> toJson() => {
    'schema': schema,
    'projectId': projectId,
    if (projectName != null) 'projectName': projectName,
    'mode': mode.name,
    'handleMs': handleMs,
    'assets': [for (final asset in assets) asset.toJson()],
    'omitted': [for (final item in omitted) item.toJson()],
    'strippedBytes': strippedBytes,
    'integrityTable': [for (final entry in integrityTable) entry.toJson()],
  };

  /// Canonical JSON plus the payload [digest] (not hashed into itself).
  Map<String, Object?> toJsonWithDigest() => {...toJson(), 'digest': digest};

  factory ProjectArchiveManifest.fromJson(Map<String, Object?> json) {
    final schema = _requireString(json['schema'], 'schema');
    if (schema != projectArchiveSchema) {
      throw ProjectArchiveException(
        code: ProjectArchiveError.invalidDocument,
        message: 'Unsupported archive schema: $schema',
      );
    }
    final assets = <ProjectArchiveAsset>[
      for (final item in _requireList(json['assets'], 'assets'))
        ProjectArchiveAsset.fromJson(asJsonMap(item, context: 'asset')),
    ];
    final omitted = <OmittedArchiveAsset>[
      for (final item in _optionalList(json['omitted']))
        OmittedArchiveAsset.fromJson(asJsonMap(item, context: 'omitted')),
    ];
    final tableRaw = json['integrityTable'];
    final table = tableRaw is List
        ? [
            for (final item in tableRaw)
              ArchiveIntegrityEntry.fromJson(
                asJsonMap(item, context: 'integrityEntry'),
              ),
          ]
        : buildIntegrityTable(assets);
    final manifest = ProjectArchiveManifest(
      projectId: _requireString(json['projectId'], 'projectId'),
      projectName: json['projectName'] is String
          ? (json['projectName'] as String)
          : null,
      mode: _parseMode(json['mode']),
      handleMs: _optionalInt(json['handleMs']) ?? 0,
      schema: schema,
      assets: assets,
      omitted: omitted,
      integrityTable: table,
    );
    final expectedDigest = json['digest'];
    if (expectedDigest is String &&
        expectedDigest.isNotEmpty &&
        expectedDigest.toLowerCase() != manifest.digest) {
      throw ProjectArchiveException(
        code: ProjectArchiveError.invalidDocument,
        message: 'Archive manifest digest mismatch.',
      );
    }
    return manifest;
  }

  static ProjectArchiveManifest parse(String text) {
    final decoded = jsonDecode(text);
    return ProjectArchiveManifest.fromJson(
      asJsonMap(decoded, context: 'manifest'),
    );
  }

  /// Integrity entries sorted by normalized relative path.
  static List<ArchiveIntegrityEntry> buildIntegrityTable(
    Iterable<ProjectArchiveAsset> assets,
  ) {
    final entries = [
      for (final asset in assets)
        ArchiveIntegrityEntry(
          relativePath: asset.archiveRelativePath,
          sha256: asset.sha256,
          byteLength: asset.byteLength,
        ),
    ]..sort((a, b) => a.relativePath.compareTo(b.relativePath));
    return entries;
  }

  @override
  bool operator ==(Object other) =>
      other is ProjectArchiveManifest &&
      other.schema == schema &&
      other.projectId == projectId &&
      other.projectName == projectName &&
      other.mode == mode &&
      other.handleMs == handleMs &&
      _listEquals(other.assets, assets) &&
      _listEquals(other.omitted, omitted) &&
      _listEquals(other.integrityTable, integrityTable);

  @override
  int get hashCode => Object.hash(
    schema,
    projectId,
    projectName,
    mode,
    handleMs,
    Object.hashAll(assets),
    Object.hashAll(omitted),
    Object.hashAll(integrityTable),
  );
}

/// Normalize and validate a SHA-256 hex digest.
String normalizeSha256(String value) {
  final hex = value.trim().toLowerCase();
  if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(hex)) {
    throw ProjectArchiveException(
      code: ProjectArchiveError.invalidSha256,
      message: 'Expected a 64-character SHA-256 hex digest.',
    );
  }
  return hex;
}

ArchiveAssetKind _parseKind(Object? raw) {
  final name = _requireString(raw, 'kind');
  for (final kind in ArchiveAssetKind.values) {
    if (kind.name == name) {
      return kind;
    }
  }
  throw ProjectArchiveException(
    code: ProjectArchiveError.invalidDocument,
    message: 'Unknown archive asset kind: $name',
  );
}

ProjectArchiveMode _parseMode(Object? raw) {
  final name = _requireString(raw, 'mode');
  for (final mode in ProjectArchiveMode.values) {
    if (mode.name == name) {
      return mode;
    }
  }
  throw ProjectArchiveException(
    code: ProjectArchiveError.invalidDocument,
    message: 'Unknown archive mode: $name',
  );
}

ArchiveOmissionReason _parseOmissionReason(Object? raw) {
  final name = _requireString(raw, 'reason');
  for (final reason in ArchiveOmissionReason.values) {
    if (reason.name == name) {
      return reason;
    }
  }
  throw ProjectArchiveException(
    code: ProjectArchiveError.invalidDocument,
    message: 'Unknown omission reason: $name',
  );
}

String _requireString(Object? value, String name) {
  if (value is! String || value.trim().isEmpty) {
    throw ProjectArchiveException(
      code: ProjectArchiveError.invalidDocument,
      message: '$name must be a non-empty string.',
    );
  }
  return value;
}

int _requireInt(Object? value, String name) {
  if (value is int) {
    return value;
  }
  if (value is num && value == value.roundToDouble()) {
    return value.toInt();
  }
  throw ProjectArchiveException(
    code: ProjectArchiveError.invalidDocument,
    message: '$name must be an integer.',
  );
}

int? _optionalInt(Object? value) {
  if (value == null) {
    return null;
  }
  return _requireInt(value, 'value');
}

List<Object?> _requireList(Object? value, String name) {
  if (value is! List) {
    throw ProjectArchiveException(
      code: ProjectArchiveError.invalidDocument,
      message: '$name must be a list.',
    );
  }
  return [for (final item in value) item];
}

List<Object?> _optionalList(Object? value) {
  if (value == null) {
    return const [];
  }
  return _requireList(value, 'list');
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) {
    return true;
  }
  if (a.length != b.length) {
    return false;
  }
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}
