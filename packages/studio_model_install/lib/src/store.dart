import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';
import 'manifest.dart';

/// Durable staging / installed / isolated layout. Implementations may be
/// in-memory or a directory tree. This is not a ProjectDocument writer.
abstract class ModelPackStore {
  int get availableBytes;

  int stagingLength(String packId, String version, {String? relativePath});
  List<int>? stagingBytes(
    String packId,
    String version, {
    String? relativePath,
  });
  void appendStaging(
    String packId,
    String version,
    List<int> chunk, {
    String? relativePath,
  });
  void clearStaging(String packId, String version, {String? relativePath});

  Map<String, Object?>? readProgress(
    String packId,
    String version, {
    String? relativePath,
  });
  void writeProgress(
    String packId,
    String version,
    Map<String, Object?> progress, {
    String? relativePath,
  });

  void install(
    String packId,
    String version,
    List<int> bytes,
    Map<String, Object?> manifest,
  );

  /// Promotes already-verified staged snapshot files into the installed
  /// version directory. [files] is the official relative-path list.
  void installSnapshot(
    String packId,
    String version,
    List<String> files,
    Map<String, Object?> manifest,
  );

  bool hasInstalled(String packId);
  String? installedVersion(String packId);
  List<int>? installedBytes(String packId, {String? version});
  List<String> installedVersions(String packId);

  void isolateStaging(String packId, String version, String reason);
  bool isIsolated(String packId, String version);

  /// Removes an installed version, or every installed version when
  /// [version] is omitted. Staging and progress for the removed version
  /// are also cleared. A missing install is a no-op on the store; the
  /// installer decides whether to raise [modelNotInstalled].
  void uninstall(String packId, {String? version});

  /// Filesystem path of an installed payload, if this store is durable.
  /// The in-memory store returns null. For an official snapshot pack
  /// the filesystem store returns the version directory.
  String? installedPath(String packId, {String? version});
}

/// In-memory store used by interface tests.
final class MemoryModelPackStore implements ModelPackStore {
  MemoryModelPackStore({this.availableBytes = 1 << 20});

  @override
  int availableBytes;

  final Map<String, List<int>> _staging = {};
  final Map<String, Map<String, Object?>> _progress = {};
  final Map<String, Map<String, List<int>>> _installed = {};
  final Map<String, Map<String, Map<String, Object?>>> _installedMeta = {};
  final Map<String, Map<String, Map<String, List<int>>>> _snapshotFiles = {};
  final Set<String> _isolated = {};
  String _key(String packId, String version, [String? relativePath]) =>
      relativePath == null
      ? '$packId@$version'
      : '$packId@$version#$relativePath';

  @override
  int stagingLength(String packId, String version, {String? relativePath}) =>
      _staging[_key(packId, version, relativePath)]?.length ?? 0;

  @override
  List<int>? stagingBytes(
    String packId,
    String version, {
    String? relativePath,
  }) {
    final bytes = _staging[_key(packId, version, relativePath)];
    return bytes == null ? null : List.unmodifiable(bytes);
  }

  @override
  void appendStaging(
    String packId,
    String version,
    List<int> chunk, {
    String? relativePath,
  }) {
    final key = _key(packId, version, relativePath);
    _staging[key] = [...(_staging[key] ?? const <int>[]), ...chunk];
  }

  @override
  void clearStaging(String packId, String version, {String? relativePath}) {
    if (relativePath != null) {
      final key = _key(packId, version, relativePath);
      _staging.remove(key);
      _progress.remove(key);
      return;
    }
    final prefix = _key(packId, version);
    for (final key in [..._staging.keys]) {
      if (key == prefix || key.startsWith('$prefix#')) {
        _staging.remove(key);
      }
    }
    for (final key in [..._progress.keys]) {
      if (key == prefix || key.startsWith('$prefix#')) {
        _progress.remove(key);
      }
    }
  }

  @override
  Map<String, Object?>? readProgress(
    String packId,
    String version, {
    String? relativePath,
  }) {
    final raw = _progress[_key(packId, version, relativePath)];
    return raw == null ? null : Map<String, Object?>.from(raw);
  }

  @override
  void writeProgress(
    String packId,
    String version,
    Map<String, Object?> progress, {
    String? relativePath,
  }) {
    _progress[_key(packId, version, relativePath)] = Map<String, Object?>.from(
      progress,
    );
  }

  @override
  void install(
    String packId,
    String version,
    List<int> bytes,
    Map<String, Object?> manifest,
  ) {
    _installed.putIfAbsent(packId, () => {});
    _installedMeta.putIfAbsent(packId, () => {});
    _installed[packId]![version] = List.unmodifiable(bytes);
    _installedMeta[packId]![version] = Map<String, Object?>.from(manifest);
    clearStaging(packId, version);
  }

  @override
  void installSnapshot(
    String packId,
    String version,
    List<String> files,
    Map<String, Object?> manifest,
  ) {
    final stored = <String, List<int>>{};
    for (final relativePath in files) {
      requirePackRelativePath(relativePath);
      final bytes = stagingBytes(packId, version, relativePath: relativePath);
      if (bytes == null) {
        throw StudioException(modelPackBadSignature, relativePath);
      }
      stored[relativePath] = List.unmodifiable(bytes);
    }
    _installed.putIfAbsent(packId, () => {});
    _installedMeta.putIfAbsent(packId, () => {});
    _snapshotFiles.putIfAbsent(packId, () => {});
    _installed[packId]![version] = const [];
    _installedMeta[packId]![version] = Map<String, Object?>.from(manifest);
    _snapshotFiles[packId]![version] = stored;
    clearStaging(packId, version);
  }

  @override
  bool hasInstalled(String packId) =>
      (_installed[packId]?.isNotEmpty ?? false) ||
      (_snapshotFiles[packId]?.isNotEmpty ?? false);

  @override
  String? installedVersion(String packId) {
    final versions = installedVersions(packId);
    return versions.isEmpty ? null : versions.last;
  }

  @override
  List<int>? installedBytes(String packId, {String? version}) {
    final v = version ?? installedVersion(packId);
    if (v == null) return null;
    if (_snapshotFiles[packId]?[v] != null) return null;
    return _installed[packId]?[v];
  }

  @override
  List<String> installedVersions(String packId) {
    final versions = <String>{
      ...?_installed[packId]?.keys,
      ...?_snapshotFiles[packId]?.keys,
    };
    return List.unmodifiable(versions.toList());
  }

  @override
  void isolateStaging(String packId, String version, String reason) {
    _isolated.add('${_key(packId, version)}:$reason');
    clearStaging(packId, version);
  }

  @override
  bool isIsolated(String packId, String version) =>
      _isolated.any((e) => e.startsWith('${_key(packId, version)}:'));

  @override
  void uninstall(String packId, {String? version}) {
    if (version == null) {
      final versions = installedVersions(packId);
      for (final item in versions) {
        clearStaging(packId, item);
      }
      _installed.remove(packId);
      _installedMeta.remove(packId);
      _snapshotFiles.remove(packId);
      return;
    }
    clearStaging(packId, version);
    _installed[packId]?.remove(version);
    _installedMeta[packId]?.remove(version);
    _snapshotFiles[packId]?.remove(version);
    if (_installed[packId]?.isEmpty ?? true) {
      _installed.remove(packId);
      _installedMeta.remove(packId);
    }
    if (_snapshotFiles[packId]?.isEmpty ?? true) {
      _snapshotFiles.remove(packId);
    }
  }

  @override
  String? installedPath(String packId, {String? version}) => null;
}
