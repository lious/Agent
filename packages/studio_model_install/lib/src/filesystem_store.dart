import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';

import 'manifest.dart';
import 'store.dart';

/// Durable directory-tree pack store. The pack root must live outside the
/// git work tree. This is not a ProjectDocument writer.
final class FilesystemModelPackStore implements ModelPackStore {
  FilesystemModelPackStore(
    this.root, {
    this.availableBytesOverride,
    this.diskReserveBytes = 1 << 30,
  }) {
    if (diskReserveBytes < 0) {
      throw const StudioException('INVALID_ID', 'diskReserveBytes');
    }
    root.createSync(recursive: true);
  }

  final Directory root;

  /// Test hook. When set, [availableBytes] returns this value.
  int? availableBytesOverride;

  /// Refuse a write that would leave fewer than this many free bytes.
  final int diskReserveBytes;

  static const currentName = 'current';
  static const manifestName = 'manifest.json';
  static const stagingPayloadName = 'payload.partial';
  static const progressName = 'progress.json';
  static const defaultPayloadName = 'payload.bin';
  static const stagingPayloadSuffix = '.partial';
  static const progressSuffix = '.progress.json';

  Directory _packDir(String packId) =>
      Directory('${root.path}/${_seg(packId)}');

  Directory _versionDir(String packId, String version) =>
      Directory('${_packDir(packId).path}/versions/${_seg(version)}');

  Directory _stagingDir(String packId, String version) =>
      Directory('${_packDir(packId).path}/staging/${_seg(version)}');

  Directory _isolatedDir(String packId, String version) =>
      Directory('${_packDir(packId).path}/isolated/${_seg(version)}');

  File _stagingFile(String packId, String version, {String? relativePath}) {
    if (relativePath == null) {
      return File('${_stagingDir(packId, version).path}/$stagingPayloadName');
    }
    requirePackRelativePath(relativePath);
    return File(
      '${_stagingDir(packId, version).path}/files/$relativePath$stagingPayloadSuffix',
    );
  }

  File _progressFile(String packId, String version, {String? relativePath}) {
    if (relativePath == null) {
      return File('${_stagingDir(packId, version).path}/$progressName');
    }
    requirePackRelativePath(relativePath);
    return File(
      '${_stagingDir(packId, version).path}/files/$relativePath$progressSuffix',
    );
  }

  File _currentFile(String packId) =>
      File('${_packDir(packId).path}/$currentName');

  File _versionsFile(String packId) =>
      File('${_packDir(packId).path}/versions.json');

  String _seg(String value) {
    requireId(value);
    if (value.contains('/') || value.contains('\\') || value == '..') {
      throw StudioException('INVALID_ID', value);
    }
    return value;
  }

  @override
  int get availableBytes {
    final override = availableBytesOverride;
    if (override != null) return override;
    final free = _posixAvailableBytes(root);
    final usable = free - diskReserveBytes;
    return usable < 0 ? 0 : usable;
  }

  int _posixAvailableBytes(Directory dir) {
    dir.createSync(recursive: true);
    final result = Process.runSync('df', ['-B1', '--output=avail', dir.path]);
    if (result.exitCode != 0) {
      throw const StudioException('INVALID_ID', 'availableBytes');
    }
    final lines = const LineSplitter()
        .convert((result.stdout as String).trim())
        .where((line) => line.trim().isNotEmpty)
        .toList();
    if (lines.length < 2) {
      throw const StudioException('INVALID_ID', 'availableBytes');
    }
    return int.parse(lines.last.trim());
  }

  @override
  int stagingLength(String packId, String version, {String? relativePath}) {
    final file = _stagingFile(packId, version, relativePath: relativePath);
    return file.existsSync() ? file.lengthSync() : 0;
  }

  @override
  List<int>? stagingBytes(
    String packId,
    String version, {
    String? relativePath,
  }) {
    final file = _stagingFile(packId, version, relativePath: relativePath);
    if (!file.existsSync()) return null;
    return file.readAsBytesSync();
  }

  @override
  void appendStaging(
    String packId,
    String version,
    List<int> chunk, {
    String? relativePath,
  }) {
    final file = _stagingFile(packId, version, relativePath: relativePath);
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(chunk, mode: FileMode.append);
  }

  @override
  void clearStaging(String packId, String version, {String? relativePath}) {
    if (relativePath != null) {
      final file = _stagingFile(packId, version, relativePath: relativePath);
      if (file.existsSync()) file.deleteSync();
      final progress = _progressFile(
        packId,
        version,
        relativePath: relativePath,
      );
      if (progress.existsSync()) progress.deleteSync();
      return;
    }
    final dir = _stagingDir(packId, version);
    if (dir.existsSync()) {
      dir.deleteSync(recursive: true);
    }
  }

  @override
  Map<String, Object?>? readProgress(
    String packId,
    String version, {
    String? relativePath,
  }) {
    final file = _progressFile(packId, version, relativePath: relativePath);
    if (!file.existsSync()) return null;
    final decoded = jsonDecode(file.readAsStringSync());
    if (decoded is! Map) return null;
    return Map<String, Object?>.from(decoded);
  }

  @override
  void writeProgress(
    String packId,
    String version,
    Map<String, Object?> progress, {
    String? relativePath,
  }) {
    final file = _progressFile(packId, version, relativePath: relativePath);
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(jsonEncode(progress));
  }

  List<String> _order(String packId) {
    final file = _versionsFile(packId);
    if (!file.existsSync()) return const [];
    final decoded = jsonDecode(file.readAsStringSync());
    if (decoded is! List) return const [];
    return [for (final item in decoded) item.toString()];
  }

  void _writeOrder(String packId, List<String> versions) {
    final file = _versionsFile(packId);
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(jsonEncode(versions));
  }

  String _payloadName(Map<String, Object?> manifest) {
    final name = manifest['filename'];
    if (name is String && name.isNotEmpty) {
      if (name.contains('/') || name.contains('\\') || name == '..') {
        throw const StudioException('INVALID_ID', 'filename');
      }
      return name;
    }
    return defaultPayloadName;
  }

  File _payloadFile(String packId, String version, Map<String, Object?>? meta) {
    final name = _payloadName(meta ?? const {});
    return File('${_versionDir(packId, version).path}/$name');
  }

  Map<String, Object?>? _meta(String packId, String version) {
    final file = File('${_versionDir(packId, version).path}/$manifestName');
    if (!file.existsSync()) return null;
    final decoded = jsonDecode(file.readAsStringSync());
    if (decoded is! Map) return null;
    return Map<String, Object?>.from(decoded);
  }

  @override
  void install(
    String packId,
    String version,
    List<int> bytes,
    Map<String, Object?> manifest,
  ) {
    final destDir = _versionDir(packId, version);
    destDir.createSync(recursive: true);
    final dest = _payloadFile(packId, version, manifest);
    final staging = _stagingFile(packId, version);
    if (staging.existsSync() && staging.lengthSync() == bytes.length) {
      if (dest.existsSync()) dest.deleteSync();
      staging.renameSync(dest.path);
    } else {
      dest.writeAsBytesSync(bytes);
    }
    File('${destDir.path}/$manifestName')
        .writeAsStringSync(jsonEncode(manifest));
    final order = [
      for (final item in _order(packId))
        if (item != version) item,
    ];
    order.add(version);
    _writeOrder(packId, order);
    _currentFile(packId).writeAsStringSync(version);
    clearStaging(packId, version);
  }

  @override
  void installSnapshot(
    String packId,
    String version,
    List<String> files,
    Map<String, Object?> manifest,
  ) {
    final destDir = _versionDir(packId, version);
    destDir.createSync(recursive: true);
    for (final relativePath in files) {
      requirePackRelativePath(relativePath);
      final dest = File('${destDir.path}/$relativePath');
      dest.parent.createSync(recursive: true);
      final staging = _stagingFile(packId, version, relativePath: relativePath);
      if (!staging.existsSync()) {
        throw StudioException('INVALID_ID', relativePath);
      }
      if (dest.existsSync()) dest.deleteSync();
      staging.renameSync(dest.path);
    }
    File('${destDir.path}/$manifestName')
        .writeAsStringSync(jsonEncode(manifest));
    final order = [
      for (final item in _order(packId))
        if (item != version) item,
    ];
    order.add(version);
    _writeOrder(packId, order);
    _currentFile(packId).writeAsStringSync(version);
    clearStaging(packId, version);
  }

  @override
  bool hasInstalled(String packId) => installedVersion(packId) != null;

  @override
  String? installedVersion(String packId) {
    final current = _currentFile(packId);
    if (current.existsSync()) {
      final version = current.readAsStringSync().trim();
      if (version.isNotEmpty && _payloadExists(packId, version)) {
        return version;
      }
    }
    final versions = installedVersions(packId);
    return versions.isEmpty ? null : versions.last;
  }

  bool _isSnapshot(Map<String, Object?> meta) {
    final files = meta['files'];
    return meta['snapshot'] == true && files is List && files.isNotEmpty;
  }

  bool _snapshotFilesExist(
    String packId,
    String version,
    Map<String, Object?> meta,
  ) {
    final files = meta['files'];
    if (files is! List) return false;
    final destDir = _versionDir(packId, version);
    for (final item in files) {
      if (item is! Map) return false;
      final relativePath = item['relativePath'];
      if (relativePath is! String) return false;
      requirePackRelativePath(relativePath);
      final file = File('${destDir.path}/$relativePath');
      if (!file.existsSync()) return false;
      final size = item['sizeBytes'];
      if (size is int && file.lengthSync() != size) return false;
    }
    return true;
  }

  bool _payloadExists(String packId, String version) {
    final meta = _meta(packId, version);
    if (meta == null) return false;
    if (_isSnapshot(meta)) {
      return _snapshotFilesExist(packId, version, meta);
    }
    return _payloadFile(packId, version, meta).existsSync();
  }

  @override
  List<int>? installedBytes(String packId, {String? version}) {
    final path = installedPath(packId, version: version);
    if (path == null) return null;
    return File(path).readAsBytesSync();
  }

  @override
  List<String> installedVersions(String packId) {
    final listed = [
      for (final version in _order(packId))
        if (_payloadExists(packId, version)) version,
    ];
    return List.unmodifiable(listed);
  }

  @override
  void isolateStaging(String packId, String version, String reason) {
    final staging = _stagingDir(packId, version);
    final isolated = _isolatedDir(packId, version);
    if (isolated.existsSync()) {
      isolated.deleteSync(recursive: true);
    }
    if (staging.existsSync()) {
      isolated.parent.createSync(recursive: true);
      staging.renameSync(isolated.path);
    } else {
      isolated.createSync(recursive: true);
    }
    File('${isolated.path}/reason').writeAsStringSync(reason);
  }

  @override
  bool isIsolated(String packId, String version) =>
      _isolatedDir(packId, version).existsSync();

  @override
  void uninstall(String packId, {String? version}) {
    if (version == null) {
      final dir = _packDir(packId);
      if (dir.existsSync()) {
        dir.deleteSync(recursive: true);
      }
      return;
    }
    final currentFile = _currentFile(packId);
    final previousCurrent = currentFile.existsSync()
        ? currentFile.readAsStringSync().trim()
        : '';
    clearStaging(packId, version);
    final dest = _versionDir(packId, version);
    if (dest.existsSync()) {
      dest.deleteSync(recursive: true);
    }
    final remaining = [
      for (final item in _order(packId))
        if (item != version) item,
    ];
    _writeOrder(packId, remaining);
    if (previousCurrent == version ||
        previousCurrent.isEmpty ||
        !remaining.contains(previousCurrent)) {
      if (remaining.isEmpty) {
        if (currentFile.existsSync()) currentFile.deleteSync();
      } else {
        currentFile.writeAsStringSync(remaining.last);
      }
    }
    if (remaining.isEmpty) {
      // Keep an empty pack dir only if isolated leftovers exist.
      final isolatedRoot = Directory('${_packDir(packId).path}/isolated');
      final versionsRoot = Directory('${_packDir(packId).path}/versions');
      if (versionsRoot.existsSync() && versionsRoot.listSync().isEmpty) {
        versionsRoot.deleteSync();
      }
      if (!isolatedRoot.existsSync() || isolatedRoot.listSync().isEmpty) {
        final dir = _packDir(packId);
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      }
    }
  }

  @override
  String? installedPath(String packId, {String? version}) {
    final resolved = version ?? installedVersion(packId);
    if (resolved == null) return null;
    final meta = _meta(packId, resolved);
    if (meta == null) return null;
    if (_isSnapshot(meta) && _snapshotFilesExist(packId, resolved, meta)) {
      return _versionDir(packId, resolved).path;
    }
    final file = _payloadFile(packId, resolved, meta);
    return file.existsSync() ? file.path : null;
  }
}

/// Recommended production pack root, outside the git work tree.
const defaultStudioModelPackRoot = '/workspace/studio-model-packs';
