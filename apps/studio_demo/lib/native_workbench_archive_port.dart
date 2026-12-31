import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_editor_ui/cross_device_project_handoff_panel.dart';
import 'package:studio_editor_ui/offline_media_relink_panel.dart';
import 'package:studio_editor_ui/streaming_archive_panel.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:studio_store/project_archive.dart';
import 'package:studio_store/streaming_project_archive.dart';

/// Lists regular files directly inside [directory], sorted lexicographically.
///
/// Matches `DirectoryFileLister` in `studio_editor_ui` for same-directory batch
/// offline media relinking. Returns an empty list if [directory] does not exist
/// or cannot be read.
Future<List<String>> listLocalDirectoryFiles(String directory) async {
  final trimmed = directory.trim();
  if (trimmed.isEmpty) {
    return const <String>[];
  }
  final dir = Directory(trimmed);
  try {
    if (!await dir.exists()) {
      return const <String>[];
    }
    final files = <String>[];
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is File) {
        files.add(entity.path);
      }
    }
    files.sort();
    return files;
  } on FileSystemException {
    return const <String>[];
  }
}

/// Native desktop host adapter bridging `studio_editor_ui`'s
/// [WorkbenchArchivePort] to `studio_store`'s [StreamingProjectArchive].
///
/// Lives strictly inside `apps/studio_demo` so `packages/studio_editor_ui` and
/// `apps/studio_web` remain 100% Web-safe (zero `dart:io`).
const Set<String> _adoptWhitelistDirs = <String>{
  'originals',
  'proxies',
  'captions',
  'fonts',
  'assets',
};
const String _renderQueueFileName = 'render_queue.json';

String _normalizeAbsoluteSlashPath(String rawPath) {
  final slash = rawPath.replaceAll('\\', '/');
  final winMatch = RegExp(r'^([a-zA-Z]:)(?:/(.*))?$').firstMatch(slash);
  if (winMatch != null) {
    final drive = winMatch.group(1)!;
    final rest = winMatch.group(2) ?? '';
    final segments = <String>[];
    for (final part in rest.split('/')) {
      if (part.isEmpty || part == '.') continue;
      if (part == '..') {
        if (segments.isNotEmpty) segments.removeLast();
        continue;
      }
      segments.add(part);
    }
    final normalized = segments.isEmpty
        ? '$drive/'
        : '$drive/${segments.join('/')}';
    return Platform.isWindows ? normalized.toLowerCase() : normalized;
  }
  if (slash.startsWith('/')) {
    final segments = <String>[];
    for (final part in slash.substring(1).split('/')) {
      if (part.isEmpty || part == '.') continue;
      if (part == '..') {
        if (segments.isNotEmpty) segments.removeLast();
        continue;
      }
      segments.add(part);
    }
    final normalized = segments.isEmpty ? '/' : '/${segments.join('/')}';
    return Platform.isWindows ? normalized.toLowerCase() : normalized;
  }
  return Platform.isWindows ? slash.toLowerCase() : slash;
}

bool _isFilesystemRootPath(String normalized) {
  if (normalized == '/') return true;
  return RegExp(r'^[a-zA-Z]:/$').hasMatch(normalized);
}

String _parentNormalizedPath(String normalized) {
  if (_isFilesystemRootPath(normalized)) return normalized;
  final idx = normalized.lastIndexOf('/');
  if (idx <= 0) return '/';
  final prefix = normalized.substring(0, idx);
  if (RegExp(r'^[a-zA-Z]:$').hasMatch(prefix)) {
    return '$prefix/';
  }
  return prefix;
}

String _basenameNormalizedPath(String normalized) {
  final idx = normalized.lastIndexOf('/');
  if (idx < 0) return normalized;
  return normalized.substring(idx + 1);
}

/// Authoritative filesystem canonicalizer for archive guard and adopt checks.
///
/// Resolves symlinks on existing paths (or the nearest existing ancestor for
/// not-yet-created paths), unifies separators to `/`, collapses `.` and `..`,
/// and lowercases on Windows. Throws [FileSystemException] on dangling symlinks.
String canonicalizeArchiveFilesystemPath(String rawPath) {
  final trimmed = rawPath.trim();
  if (trimmed.isEmpty) return '';
  final abs = _normalizeAbsoluteSlashPath(Directory(trimmed).absolute.path);
  final pendingSuffix = <String>[];
  var current = abs;
  while (true) {
    final entityType = FileSystemEntity.typeSync(current, followLinks: false);
    if (entityType != FileSystemEntityType.notFound) {
      final resolved = _normalizeAbsoluteSlashPath(
        File(current).resolveSymbolicLinksSync(),
      );
      if (pendingSuffix.isEmpty) {
        return resolved;
      }
      final joined = resolved.endsWith('/')
          ? '$resolved${pendingSuffix.reversed.join('/')}'
          : '$resolved/${pendingSuffix.reversed.join('/')}';
      return _normalizeAbsoluteSlashPath(joined);
    }
    if (_isFilesystemRootPath(current)) {
      return abs;
    }
    pendingSuffix.add(_basenameNormalizedPath(current));
    current = _parentNormalizedPath(current);
  }
}

/// Authoritative three-way native overlap check between unpack destination and
/// active project root.
bool isNativeArchiveDestinationInUse({
  required String destinationDirectory,
  required String? activeProjectRoot,
}) {
  if (destinationDirectory.trim().isEmpty ||
      activeProjectRoot == null ||
      activeProjectRoot.trim().isEmpty) {
    return false;
  }
  final dest = canonicalizeArchiveFilesystemPath(destinationDirectory);
  final root = canonicalizeArchiveFilesystemPath(activeProjectRoot);
  if (dest.isEmpty || root.isEmpty) return false;
  if (dest == root) return true;
  final destPrefix = dest.endsWith('/') ? dest : '$dest/';
  final rootPrefix = root.endsWith('/') ? root : '$root/';
  return root.startsWith(destPrefix) || dest.startsWith(rootPrefix);
}

final class _AdoptFileEntry {
  const _AdoptFileEntry({
    required this.relativePath,
    required this.sourceFile,
  });

  final String relativePath;
  final File sourceFile;
}

void _ensureDirectoryRecordingCreated(
  Directory dir,
  List<String> createdDirPaths,
) {
  final missing = <Directory>[];
  var current = Directory(_normalizeAbsoluteSlashPath(dir.absolute.path));
  while (true) {
    if (FileSystemEntity.isLinkSync(current.path)) {
      throw StudioException('ARCHIVE_ADOPT_SYMLINK_REJECTED', current.path);
    }
    if (current.existsSync()) {
      break;
    }
    missing.add(current);
    final parentPath = _parentNormalizedPath(current.path);
    if (parentPath == current.path) {
      break;
    }
    current = Directory(parentPath);
  }
  for (final d in missing.reversed) {
    d.createSync();
    createdDirPaths.add(d.path);
  }
}

void _guardNoSymlinkSegments(String rootPath, String relativePath) {
  final normalizedRoot = _normalizeAbsoluteSlashPath(
    Directory(rootPath).absolute.path,
  );
  if (FileSystemEntity.isLinkSync(normalizedRoot)) {
    throw StudioException('ARCHIVE_ADOPT_SYMLINK_REJECTED', normalizedRoot);
  }
  var current = normalizedRoot;
  for (final segment in relativePath.split('/')) {
    if (segment.isEmpty || segment == '.' || segment == '..') {
      throw StudioException('ARCHIVE_ADOPT_INVALID_PATH', relativePath);
    }
    current = current.endsWith('/') ? '$current$segment' : '$current/$segment';
    if (FileSystemEntity.isLinkSync(current)) {
      throw StudioException('ARCHIVE_ADOPT_SYMLINK_REJECTED', current);
    }
  }
}

void _scanWhitelistDirectory(
  Directory dir,
  String relativePrefix,
  List<_AdoptFileEntry> out,
) {
  for (final entity in dir.listSync(followLinks: false)) {
    if (FileSystemEntity.isLinkSync(entity.path)) {
      throw StudioException('ARCHIVE_ADOPT_SYMLINK_REJECTED', entity.path);
    }
    final name = _basenameNormalizedPath(
      entity.path.replaceAll('\\', '/'),
    );
    if (name.isEmpty || name == '.' || name == '..') {
      throw StudioException('ARCHIVE_ADOPT_INVALID_PATH', entity.path);
    }
    final rel = '$relativePrefix/$name';
    if (entity is Directory) {
      _scanWhitelistDirectory(entity, rel, out);
    } else if (entity is File) {
      out.add(_AdoptFileEntry(relativePath: rel, sourceFile: entity));
    }
  }
}

/// Transactionally adopts whitelisted bundle assets (`originals/`, `proxies/`,
/// `captions/`, `fonts/`, `assets/`, and optional `render_queue.json`) from
/// [unpackedDirectory] into [targetProjectRoot].
///
/// Creates missing parent directories and [targetProjectRoot] (recording them
/// for reverse cleanup on rollback), rejects symlinks at every source/target
/// path segment, isolates any stale `render_queue.json` when the bundle omits
/// one, and supports atomic `commit()` / byte-for-byte `rollback()`.
Future<UnpackedArchiveAdoptTransaction> adoptNativeUnpackedArchiveDirectory({
  required String unpackedDirectory,
  required String targetProjectRoot,
}) async {
  final srcRaw = unpackedDirectory.trim();
  final dstRaw = targetProjectRoot.trim();
  if (srcRaw.isEmpty || dstRaw.isEmpty) {
    throw const StudioException('ARCHIVE_ADOPT_INVALID_PATH');
  }
  if (FileSystemEntity.isLinkSync(srcRaw)) {
    throw StudioException('ARCHIVE_ADOPT_SYMLINK_REJECTED', srcRaw);
  }
  final srcDir = Directory(srcRaw);
  if (!srcDir.existsSync()) {
    throw StudioException('ARCHIVE_ADOPT_SOURCE_NOT_FOUND', srcRaw);
  }
  if (FileSystemEntity.isLinkSync(dstRaw)) {
    throw StudioException('ARCHIVE_ADOPT_SYMLINK_REJECTED', dstRaw);
  }

  final srcCanon = canonicalizeArchiveFilesystemPath(srcRaw);
  final dstCanon = canonicalizeArchiveFilesystemPath(dstRaw);
  if (srcCanon == dstCanon) {
    return UnpackedArchiveAdoptTransaction(
      projectRoot: dstRaw,
      commit: () async {},
      rollback: () async {},
    );
  }
  final srcPrefix = srcCanon.endsWith('/') ? srcCanon : '$srcCanon/';
  if (dstCanon.startsWith(srcPrefix)) {
    throw StudioException('ARCHIVE_ADOPT_INVALID_TARGET', dstRaw);
  }

  final entries = <_AdoptFileEntry>[];
  for (final entity in srcDir.listSync(followLinks: false)) {
    if (FileSystemEntity.isLinkSync(entity.path)) {
      throw StudioException('ARCHIVE_ADOPT_SYMLINK_REJECTED', entity.path);
    }
    final name = _basenameNormalizedPath(
      entity.path.replaceAll('\\', '/'),
    );
    if (name.isEmpty || name == '.' || name == '..') {
      throw StudioException('ARCHIVE_ADOPT_INVALID_PATH', entity.path);
    }
    if (entity is File && name == _renderQueueFileName) {
      entries.add(
        _AdoptFileEntry(relativePath: _renderQueueFileName, sourceFile: entity),
      );
    } else if (entity is Directory && _adoptWhitelistDirs.contains(name)) {
      _scanWhitelistDirectory(entity, name, entries);
    }
  }
  entries.sort((a, b) => a.relativePath.compareTo(b.relativePath));
  final bundleHasRenderQueue = entries.any(
    (e) => e.relativePath == _renderQueueFileName,
  );

  final createdDirPaths = <String>[];
  final targetDir = Directory(dstRaw);
  Directory? stageDir;
  Directory? backupDir;
  final movedInRelativePaths = <String>[];
  final backedUpRelativePaths = <String>[];
  var settled = false;

  void rollbackSync() {
    if (settled) return;
    settled = true;
    for (final rel in movedInRelativePaths.reversed) {
      final f = File('${targetDir.path}/$rel');
      if (!FileSystemEntity.isLinkSync(f.path) && f.existsSync()) {
        f.deleteSync();
      }
    }
    if (backupDir != null && backupDir.existsSync()) {
      for (final rel in backedUpRelativePaths.reversed) {
        final b = File('${backupDir.path}/$rel');
        final t = File('${targetDir.path}/$rel');
        if (!FileSystemEntity.isLinkSync(t.path) && b.existsSync()) {
          if (!t.parent.existsSync()) {
            t.parent.createSync(recursive: true);
          }
          b.renameSync(t.path);
        }
      }
    }
    if (stageDir != null && stageDir.existsSync()) {
      stageDir.deleteSync(recursive: true);
    }
    if (backupDir != null && backupDir.existsSync()) {
      backupDir.deleteSync(recursive: true);
    }
    for (final dirPath in createdDirPaths.reversed) {
      final d = Directory(dirPath);
      if (!FileSystemEntity.isLinkSync(d.path) && d.existsSync()) {
        if (d.listSync(followLinks: false).isEmpty) {
          d.deleteSync();
        }
      }
    }
  }

  try {
    _ensureDirectoryRecordingCreated(targetDir, createdDirPaths);
    for (final entry in entries) {
      _guardNoSymlinkSegments(targetDir.path, entry.relativePath);
    }
    _guardNoSymlinkSegments(targetDir.path, _renderQueueFileName);

    final suffix = '${pid}_${DateTime.now().microsecondsSinceEpoch}';
    final tempHostParent = targetDir.absolute.parent;
    stageDir = Directory('${tempHostParent.path}/.adopt_stage_$suffix')
      ..createSync();
    backupDir = Directory('${tempHostParent.path}/.adopt_backup_$suffix')
      ..createSync();

    // Phase 1: stage copies from source bundle.
    for (final entry in entries) {
      final stagedFile = File('${stageDir.path}/${entry.relativePath}');
      stagedFile.parent.createSync(recursive: true);
      entry.sourceFile.copySync(stagedFile.path);
    }

    // Phase 2: backup existing target files (and isolate stale render_queue.json).
    for (final entry in entries) {
      final targetFile = File('${targetDir.path}/${entry.relativePath}');
      _ensureDirectoryRecordingCreated(targetFile.parent, createdDirPaths);
      _guardNoSymlinkSegments(targetDir.path, entry.relativePath);
      if (targetFile.existsSync()) {
        final backupFile = File('${backupDir.path}/${entry.relativePath}');
        backupFile.parent.createSync(recursive: true);
        targetFile.renameSync(backupFile.path);
        backedUpRelativePaths.add(entry.relativePath);
      }
    }
    if (!bundleHasRenderQueue) {
      final oldQueueFile = File('${targetDir.path}/$_renderQueueFileName');
      if (FileSystemEntity.isLinkSync(oldQueueFile.path)) {
        throw StudioException(
          'ARCHIVE_ADOPT_SYMLINK_REJECTED',
          oldQueueFile.path,
        );
      }
      if (oldQueueFile.existsSync()) {
        final backupQueue = File('${backupDir.path}/$_renderQueueFileName');
        backupQueue.parent.createSync(recursive: true);
        oldQueueFile.renameSync(backupQueue.path);
        backedUpRelativePaths.add(_renderQueueFileName);
      }
    }

    // Phase 3: atomic rename from stage into target root.
    for (final entry in entries) {
      final stagedFile = File('${stageDir.path}/${entry.relativePath}');
      final targetFile = File('${targetDir.path}/${entry.relativePath}');
      stagedFile.renameSync(targetFile.path);
      movedInRelativePaths.add(entry.relativePath);
    }
  } catch (_) {
    rollbackSync();
    rethrow;
  }

  return UnpackedArchiveAdoptTransaction(
    projectRoot: dstRaw,
    commit: () async {
      if (settled) return;
      settled = true;
      if (stageDir != null && stageDir.existsSync()) {
        stageDir.deleteSync(recursive: true);
      }
      if (backupDir != null && backupDir.existsSync()) {
        backupDir.deleteSync(recursive: true);
      }
    },
    rollback: () async {
      rollbackSync();
    },
  );
}

const int _relinkScanMaxFiles = 20000;
const int _relinkScanMaxEntries = 50000;
const int _relinkScanMaxDepth = 64;

void _throwIfRelinkScanCancelled(bool Function() isCancelled) {
  if (isCancelled()) {
    throw const WorkbenchRelinkException(
      'RELINK_SCAN_CANCELLED',
      '已取消递归搜索，工程未修改',
    );
  }
}

bool _isWithinCanonicalRoot(String canonicalRoot, String candidate) {
  if (candidate == canonicalRoot) return true;
  final prefix = canonicalRoot.endsWith('/')
      ? canonicalRoot
      : '$canonicalRoot/';
  return candidate.startsWith(prefix);
}

/// Opens the operating system directory picker (Linux desktop host).
///
/// Returns the selected directory path, or null when the user closes it.
Future<String?> pickLocalRelinkDirectory() =>
    FileSelectorPlatform.instance.getDirectoryPathWithOptions(
        const FileDialogOptions(confirmButtonText: '选择文件夹'),
      );

/// Recursively lists regular files under [directory] for offline media relink.
Future<List<RelinkScanEntry>> scanLocalDirectoryRecursively(
  String directory, {
  required bool computeSha256,
}) => scanLocalDirectoryRecursivelyCancellable(
  directory,
  computeSha256: computeSha256,
  isCancelled: () => false,
);

/// Cancellable, read-only recursive scan of regular files under [directory].
///
/// Never follows symbolic links below the selected root, never returns partial
/// results, and reports failures as [WorkbenchRelinkException].
Future<List<RelinkScanEntry>> scanLocalDirectoryRecursivelyCancellable(
  String directory, {
  required bool computeSha256,
  required bool Function() isCancelled,
}) async {
  final trimmed = directory.trim();
  if (trimmed.isEmpty) {
    throw const WorkbenchRelinkException(
      'RELINK_SCAN_INVALID_DIRECTORY',
      '请输入要搜索的文件夹路径',
    );
  }
  _throwIfRelinkScanCancelled(isCancelled);
  final rootPath = Directory(trimmed).absolute.path;
  final normalizedRoot = _normalizeAbsoluteSlashPath(rootPath);
  if (_isFilesystemRootPath(normalizedRoot)) {
    throw const WorkbenchRelinkException(
      'RELINK_SCAN_INVALID_DIRECTORY',
      '不能直接搜索文件系统根目录，请选择具体的素材文件夹',
    );
  }

  final String canonicalRoot;
  try {
    final type = await FileSystemEntity.type(rootPath, followLinks: true);
    if (type != FileSystemEntityType.directory) {
      throw const WorkbenchRelinkException(
        'RELINK_SCAN_NOT_FOUND',
        '找不到所选文件夹，请检查路径',
      );
    }
    canonicalRoot = await Directory(rootPath).resolveSymbolicLinks();
  } on FileSystemException {
    throw const WorkbenchRelinkException(
      'RELINK_SCAN_NOT_FOUND',
      '找不到所选文件夹，请检查路径',
    );
  }
  if (_isFilesystemRootPath(_normalizeAbsoluteSlashPath(canonicalRoot))) {
    throw const WorkbenchRelinkException(
      'RELINK_SCAN_INVALID_DIRECTORY',
      '不能直接搜索文件系统根目录，请选择具体的素材文件夹',
    );
  }

  const ioError = WorkbenchRelinkException(
    'RELINK_SCAN_IO_ERROR',
    '无法读取所选文件夹中的部分内容，请检查权限后重试',
  );
  const limitError = WorkbenchRelinkException(
    'RELINK_SCAN_LIMIT',
    '文件夹内容过多或层级过深，请选择更具体的子文件夹',
  );

  final archive = StreamingProjectArchive();
  final results = <RelinkScanEntry>[];
  var entryCount = 0;
  final stack = <(String display, String canonical, int depth)>[
    (rootPath, canonicalRoot, 0),
  ];

  while (stack.isNotEmpty) {
    final (displayDir, canonicalDir, depth) = stack.removeLast();
    _throwIfRelinkScanCancelled(isCancelled);
    final children = <FileSystemEntity>[];
    try {
      await for (final entity in Directory(
        canonicalDir,
      ).list(followLinks: false)) {
        _throwIfRelinkScanCancelled(isCancelled);
        children.add(entity);
      }
    } on FileSystemException {
      throw ioError;
    }
    for (final child in children) {
      _throwIfRelinkScanCancelled(isCancelled);
      entryCount++;
      if (entryCount > _relinkScanMaxEntries) {
        throw limitError;
      }
      final name = child.path.substring(child.path.lastIndexOf('/') + 1);
      final displayPath = displayDir.endsWith('/')
          ? '$displayDir$name'
          : '$displayDir/$name';
      final FileSystemEntityType type;
      try {
        type = await FileSystemEntity.type(child.path, followLinks: false);
      } on FileSystemException {
        throw ioError;
      }
      if (type == FileSystemEntityType.link ||
          type == FileSystemEntityType.notFound) {
        continue;
      }
      if (type == FileSystemEntityType.directory) {
        if (depth + 1 > _relinkScanMaxDepth) {
          throw limitError;
        }
        final String canonicalChild;
        try {
          canonicalChild = await Directory(child.path).resolveSymbolicLinks();
        } on FileSystemException {
          throw ioError;
        }
        if (!_isWithinCanonicalRoot(canonicalRoot, canonicalChild)) {
          continue;
        }
        stack.add((displayPath, canonicalChild, depth + 1));
        continue;
      }
      if (type != FileSystemEntityType.file) {
        continue;
      }
      final String canonicalFile;
      try {
        canonicalFile = await File(child.path).resolveSymbolicLinks();
      } on FileSystemException {
        throw ioError;
      }
      if (!_isWithinCanonicalRoot(canonicalRoot, canonicalFile)) {
        continue;
      }
      if (results.length + 1 > _relinkScanMaxFiles) {
        throw limitError;
      }
      String? sha;
      int bytes;
      try {
        if (computeSha256) {
          final before = await File(child.path).stat();
          final hashed = await archive.hashFileForRelink(
            File(child.path),
            isCancelled: isCancelled,
          );
          final after = await File(child.path).stat();
          if (before.size != after.size ||
              before.modified != after.modified ||
              hashed.bytes != after.size) {
            throw const WorkbenchRelinkException(
              'RELINK_SCAN_CHANGED',
              '扫描期间文件发生变化，请重新搜索',
            );
          }
          sha = hashed.hash;
          bytes = hashed.bytes;
        } else {
          bytes = (await File(child.path).stat()).size;
        }
      } on StudioException catch (e) {
        if (e.code == 'ARCHIVE_CANCELLED') {
          throw const WorkbenchRelinkException(
            'RELINK_SCAN_CANCELLED',
            '已取消递归搜索，工程未修改',
          );
        }
        throw ioError;
      } on FileSystemException {
        throw ioError;
      }
      _throwIfRelinkScanCancelled(isCancelled);
      results.add(
        RelinkScanEntry(path: displayPath, sha256: sha, bytes: bytes),
      );
    }
  }
  _throwIfRelinkScanCancelled(isCancelled);
  results.sort((a, b) => a.path.compareTo(b.path));
  return List<RelinkScanEntry>.unmodifiable(results);
}

final class NativeWorkbenchArchivePort
    implements WorkbenchArchivePort, WorkbenchArchiveUnusedAssetOptionPort {
  NativeWorkbenchArchivePort({
    required this.defaultProjectRoot,
    this.activeProjectRootProvider,
    StreamingProjectArchive? archive,
  }) : _archive = archive ?? StreamingProjectArchive();

  /// Fallback project root when `projectJson['projectRoot']` is absent or blank.
  final String defaultProjectRoot;
  final String? Function()? activeProjectRootProvider;
  final StreamingProjectArchive _archive;

  Future<UnpackedArchiveAdoptTransaction> adoptUnpackedDirectory({
    required String unpackedDirectory,
    required String targetProjectRoot,
  }) => adoptNativeUnpackedArchiveDirectory(
    unpackedDirectory: unpackedDirectory,
    targetProjectRoot: targetProjectRoot,
  );

  @override
  Future<WorkbenchArchiveUiOutcome> pack({
    required Map<String, dynamic> projectJson,
    required String destinationPath,
    required WorkbenchArchiveUiMode mode,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
    Map<String, String> runtimeSourcePaths = const <String, String>{},
  }) => _pack(
    projectJson: projectJson,
    destinationPath: destinationPath,
    mode: mode,
    cancelSignal: cancelSignal,
    onProgress: onProgress,
    runtimeSourcePaths: runtimeSourcePaths,
    includeUnusedAssets: true,
  );

  @override
  Future<WorkbenchArchiveUiOutcome> packWithUnusedAssetOption({
    required Map<String, dynamic> projectJson,
    required String destinationPath,
    required WorkbenchArchiveUiMode mode,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
    Map<String, String> runtimeSourcePaths = const <String, String>{},
    bool includeUnusedAssets = true,
  }) => _pack(
    projectJson: projectJson,
    destinationPath: destinationPath,
    mode: mode,
    cancelSignal: cancelSignal,
    onProgress: onProgress,
    runtimeSourcePaths: runtimeSourcePaths,
    includeUnusedAssets: includeUnusedAssets,
  );

  Future<WorkbenchArchiveUiOutcome> _pack({
    required Map<String, dynamic> projectJson,
    required String destinationPath,
    required WorkbenchArchiveUiMode mode,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
    required Map<String, String> runtimeSourcePaths,
    required bool includeUnusedAssets,
  }) async {
    final token = ArchiveCancelToken();
    if (cancelSignal.isCancelled) {
      token.cancel();
      return const WorkbenchArchiveUiOutcome(
        ok: false,
        errorCode: 'ARCHIVE_CANCELLED',
        errorDetail: 'Cancelled before archive packing started.',
      );
    }

    final rawRoot = projectJson['projectRoot'];
    final projectRoot = (rawRoot is String && rawRoot.trim().isNotEmpty)
        ? rawRoot.trim()
        : defaultProjectRoot;
    final sanitizedProjectJson = Map<String, dynamic>.of(projectJson)
      ..remove('projectRoot');

    try {
      final result = await _archive.packWorkbenchBundle(
        projectJson: sanitizedProjectJson,
        projectRoot: projectRoot,
        destination: File(destinationPath),
        mode: _mapMode(mode),
        runtimeSourcePaths: runtimeSourcePaths,
        includeUnusedAssets: includeUnusedAssets,
        cancelToken: token,
        onProgress: (progress) {
          if (cancelSignal.isCancelled && !token.isCancelled) {
            token.cancel();
          }
          onProgress(_mapProgress(progress));
        },
      );
      return WorkbenchArchiveUiOutcome(
        ok: true,
        outputPath: result.archiveFile.path,
        missingExternalRefs: result.missingExternalRefs,
        deduplicatedCount: result.metrics.deduplicatedCount,
        projectJson: result.syncedProjectJson,
        excludedUnusedAssetCount: result.excludedUnusedAssetCount,
        excludedUnusedAssetBytes: result.excludedUnusedAssetBytes,
      );
    } on StudioException catch (e) {
      return WorkbenchArchiveUiOutcome(
        ok: false,
        errorCode: e.code,
        errorDetail: e.path.isEmpty ? null : e.path,
      );
    } on FileSystemException catch (e) {
      return WorkbenchArchiveUiOutcome(
        ok: false,
        errorCode: 'ARCHIVE_IO_ERROR',
        errorDetail: e.message,
      );
    }
  }

  @override
  Future<WorkbenchArchiveUiOutcome> unpack({
    required String archivePath,
    required String destinationDirectory,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
  }) async {
    final token = ArchiveCancelToken();
    if (cancelSignal.isCancelled) {
      token.cancel();
      return const WorkbenchArchiveUiOutcome(
        ok: false,
        errorCode: 'ARCHIVE_CANCELLED',
        errorDetail: 'Cancelled before archive unpacking started.',
      );
    }

    try {
      final activeRoot = activeProjectRootProvider?.call();
      if (isNativeArchiveDestinationInUse(
        destinationDirectory: destinationDirectory,
        activeProjectRoot: activeRoot,
      )) {
        return const WorkbenchArchiveUiOutcome(
          ok: false,
          errorCode: 'ARCHIVE_DESTINATION_IN_USE',
          errorDetail:
              '解包目标目录与当前活跃工程根目录重叠，为防止误删已打开工程素材已拦截，请选择独立解包目录。',
        );
      }
      final result = await _archive.unpackWorkbenchBundle(
        File(archivePath),
        Directory(destinationDirectory),
        cancelToken: token,
        onProgress: (progress) {
          if (cancelSignal.isCancelled && !token.isCancelled) {
            token.cancel();
          }
          onProgress(_mapProgress(progress));
        },
      );
      return WorkbenchArchiveUiOutcome(
        ok: true,
        outputPath: result.projectRoot,
        deduplicatedCount: result.metrics.deduplicatedCount,
        projectJson: result.projectJson,
      );
    } on StudioException catch (e) {
      return WorkbenchArchiveUiOutcome(
        ok: false,
        errorCode: e.code,
        errorDetail: e.path.isEmpty ? null : e.path,
      );
    } on FileSystemException catch (e) {
      return WorkbenchArchiveUiOutcome(
        ok: false,
        errorCode: 'ARCHIVE_IO_ERROR',
        errorDetail: e.message,
      );
    }
  }

  ArchiveExportMode _mapMode(WorkbenchArchiveUiMode mode) {
    return switch (mode) {
      WorkbenchArchiveUiMode.originals => ArchiveExportMode.originals,
      WorkbenchArchiveUiMode.proxies => ArchiveExportMode.proxies,
      WorkbenchArchiveUiMode.linked => ArchiveExportMode.linked,
    };
  }

  WorkbenchArchiveUiProgress _mapProgress(ArchiveProgress progress) {
    return WorkbenchArchiveUiProgress(
      phase: progress.phase,
      entriesCompleted: progress.entriesCompleted,
      entriesTotal: progress.entriesTotal,
      bytesProcessed: progress.bytesProcessed,
      bytesTotal: progress.bytesTotal,
    );
  }
}
