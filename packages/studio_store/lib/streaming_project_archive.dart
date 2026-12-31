import 'dart:convert';
import 'dart:typed_data';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'package:path/path.dart' as p;
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:uuid/uuid.dart' show Uuid;

import 'atomic_file.dart';
import 'blob_store.dart';
import 'project_archive.dart';

final class ArchiveCancelToken {
  bool _cancelled = false;
  bool get isCancelled => _cancelled;
  void cancel() => _cancelled = true;
  void throwIfCancelled() {
    if (_cancelled) {
      throw const StudioException('ARCHIVE_CANCELLED');
    }
  }
}

final class ArchiveProgress {
  const ArchiveProgress({
    required this.phase,
    required this.entriesCompleted,
    required this.entriesTotal,
    required this.bytesProcessed,
    required this.bytesTotal,
  });

  final String phase;
  final int entriesCompleted;
  final int entriesTotal;
  final int bytesProcessed;
  final int bytesTotal;
}

final class StreamingArchiveMetrics {
  const StreamingArchiveMetrics({
    required this.bytesRead,
    required this.bytesWritten,
    required this.entryCount,
    required this.deduplicatedCount,
    required this.elapsedMs,
    required this.throughputMiBPerSec,
    required this.peakRssBytes,
  });

  final int bytesRead;
  final int bytesWritten;
  final int entryCount;
  final int deduplicatedCount;
  final int elapsedMs;
  final double throughputMiBPerSec;
  final int peakRssBytes;
}

final class StreamingUnpackDocumentResult {
  const StreamingUnpackDocumentResult({
    required this.project,
    required this.destinationDir,
    required this.manifest,
    required this.metrics,
  });

  final ProjectDocument project;
  final Directory destinationDir;
  final Map<String, dynamic> manifest;
  final StreamingArchiveMetrics metrics;
}

final class WorkbenchArchivePackResult {
  const WorkbenchArchivePackResult({
    required this.archiveFile,
    required this.syncedProjectJson,
    required this.manifest,
    required this.missingExternalRefs,
    required this.metrics,
    this.excludedUnusedAssetCount = 0,
    this.excludedUnusedAssetBytes = 0,
  });

  final File archiveFile;
  final Map<String, dynamic> syncedProjectJson;
  final Map<String, dynamic> manifest;
  final List<String> missingExternalRefs;
  final StreamingArchiveMetrics metrics;
  final int excludedUnusedAssetCount;
  final int excludedUnusedAssetBytes;
}

final class WorkbenchArchiveUnpackResult {
  const WorkbenchArchiveUnpackResult({
    required this.projectRoot,
    required this.projectJson,
    required this.manifest,
    required this.metrics,
  });

  final String projectRoot;
  final Map<String, dynamic> projectJson;
  final Map<String, dynamic> manifest;
  final StreamingArchiveMetrics metrics;
}

final class _DigestSink implements Sink<crypto.Digest> {
  crypto.Digest? digest;
  @override
  void add(crypto.Digest data) {
    digest = data;
  }

  @override
  void close() {}
}


/// Wraps [FileHandle] to compute SHA-256 and byte count in the exact same
/// streaming pass as [ZipFileEncoder] reads the file into the archive.
final class _HashingFileHandle implements AbstractFileHandle {
  _HashingFileHandle(this._inner) {
    _hashInput = crypto.sha256.startChunkedConversion(_digestSink);
  }

  final FileHandle _inner;
  final _DigestSink _digestSink = _DigestSink();
  late final Sink<List<int>> _hashInput;
  int _hashedUpTo = 0;
  bool _hashFinalized = false;

  int get hashedBytes => _hashedUpTo;

  String finalizeHash() {
    if (!_hashFinalized) {
      _hashInput.close();
      _hashFinalized = true;
    }
    return 'sha256:${_digestSink.digest}';
  }

  @override
  int get position => _inner.position;

  @override
  set position(int p) => _inner.position = p;

  @override
  int get length => _inner.length;

  @override
  bool get isOpen => _inner.isOpen;

  @override
  bool open({FileAccess mode = FileAccess.read}) => _inner.open(mode: mode);

  @override
  Future<void> close() => _inner.close();

  @override
  void closeSync() => _inner.closeSync();

  @override
  int readInto(Uint8List buffer, [int? length]) {
    final startPos = _inner.position;
    final n = _inner.readInto(buffer, length);
    if (n > 0 && !_hashFinalized) {
      if (startPos == _hashedUpTo) {
        _hashInput.add(Uint8List.sublistView(buffer, 0, n));
        _hashedUpTo += n;
      } else if (startPos < _hashedUpTo && startPos + n > _hashedUpTo) {
        final skip = _hashedUpTo - startPos;
        _hashInput.add(Uint8List.sublistView(buffer, skip, n));
        _hashedUpTo = startPos + n;
      }
    }
    return n;
  }

  @override
  void writeFromSync(List<int> buffer, [int start = 0, int? end]) =>
      _inner.writeFromSync(buffer, start, end);
}
final class _StagedEntry {
  _StagedEntry({
    required this.archivePath,
    required this.hash,
    required this.bytes,
    this.sourceFile,
    this.inlineBytes,
  });

  final String archivePath;
  final String hash;
  final int bytes;
  final File? sourceFile;
  final List<int>? inlineBytes;
}

/// Streaming, chunked ZIP archive packer and unpacker with no hardcoded
/// 128/256 MiB whole-file or whole-archive in-memory caps.
///
/// Aligns with CapCut (剪映) project bundle packaging: copies originals/proxies,
/// caption sidecars, and fontRef closure into canonical POSIX relative paths,
/// deduplicates identical content by SHA-256, syncs timeline paths, and verifies
/// checksums.json on both pack and unpack with atomic publication and cleanup.
final class StreamingProjectArchive {
  StreamingProjectArchive({
    this.chunkSize = 256 * 1024,
    this.maxEntryCount = 10000,
    this.maxArchiveBytes,
    this.maxExpandedBytes,
    AtomicFilePublisher? publisher,
  }) : _publisher = publisher ?? AtomicFilePublisher() {
    if (chunkSize <= 0) {
      throw ArgumentError.value(chunkSize, 'chunkSize', 'must be positive');
    }
    if (maxEntryCount <= 0) {
      throw ArgumentError.value(
        maxEntryCount,
        'maxEntryCount',
        'must be positive',
      );
    }
  }

  final int chunkSize;
  final int maxEntryCount;
  final int? maxArchiveBytes;
  final int? maxExpandedBytes;
  final AtomicFilePublisher _publisher;

  static void _validateSafeEntryPath(String entryPath) {
    if (entryPath.isEmpty ||
        entryPath.startsWith('/') ||
        entryPath.contains('\\') ||
        entryPath.contains('\x00') ||
        RegExp(r'^[A-Za-z]:').hasMatch(entryPath)) {
      throw const StudioException('ARCHIVE_UNSAFE_ENTRY');
    }
    final segments = entryPath.split('/');
    for (final seg in segments) {
      if (seg.isEmpty || seg == '.' || seg == '..') {
        throw const StudioException('ARCHIVE_UNSAFE_ENTRY');
      }
    }
  }

  /// Read-only streaming SHA-256 of [file] for offline media relink scans.
  ///
  /// Checks [isCancelled] before each 64 KiB chunk and before returning;
  /// throws `StudioException('ARCHIVE_CANCELLED')` when cancelled. Does not
  /// modify [file].
  Future<({String hash, int bytes})> hashFileForRelink(
    File file, {
    required bool Function() isCancelled,
  }) async {
    final sink = _DigestSink();
    final input = crypto.sha256.startChunkedConversion(sink);
    var total = 0;
    final raf = await file.open(mode: FileMode.read);
    try {
      while (true) {
        if (isCancelled()) {
          throw const StudioException('ARCHIVE_CANCELLED');
        }
        final chunk = await raf.read(64 * 1024);
        if (chunk.isEmpty) break;
        input.add(chunk);
        total += chunk.length;
      }
      if (isCancelled()) {
        throw const StudioException('ARCHIVE_CANCELLED');
      }
    } finally {
      await raf.close();
    }
    input.close();
    return (hash: 'sha256:${sink.digest!}', bytes: total);
  }

  Future<({String hash, int bytes})> _streamHashFile(
    File file, {
    ArchiveCancelToken? cancelToken,
  }) async {
    final sink = _DigestSink();
    final input = crypto.sha256.startChunkedConversion(sink);
    var total = 0;
    final raf = await file.open(mode: FileMode.read);
    try {
      while (true) {
        cancelToken?.throwIfCancelled();
        final chunk = await raf.read(chunkSize);
        if (chunk.isEmpty) break;
        input.add(chunk);
        total += chunk.length;
      }
    } finally {
      await raf.close();
    }
    input.close();
    return (hash: 'sha256:${sink.digest!}', bytes: total);
  }

  Future<int> _writeZipStreaming(
    File stageZip,
    List<_StagedEntry> entries, {
    ArchiveCancelToken? cancelToken,
    void Function(ArchiveProgress)? onProgress,
  }) async {
    final totalBytes = entries.fold<int>(0, (sum, e) => sum + e.bytes);
    var processedBytes = 0;
    var completed = 0;

    final encoder = ZipFileEncoder();
    encoder.create(stageZip.path, level: ZipFileEncoder.store);
    try {
      for (final entry in entries) {
        cancelToken?.throwIfCancelled();
        _validateSafeEntryPath(entry.archivePath);
        if (entry.sourceFile != null) {
          final file = entry.sourceFile!;
          final handle = _HashingFileHandle(FileHandle(file.path));
          final fileStream = InputFileStream.withFileHandle(handle);
          try {
            final archiveFile = ArchiveFile.stream(
              entry.archivePath,
              fileStream,
            );
            archiveFile.compression = CompressionType.none;
            archiveFile.lastModTime =
                (await file.lastModified()).millisecondsSinceEpoch ~/ 1000;
            archiveFile.mode = (await file.stat()).mode;
            encoder.addArchiveFile(archiveFile);
            final actualHash = handle.finalizeHash();
            if (handle.hashedBytes != entry.bytes || actualHash != entry.hash) {
              throw StudioException('ARCHIVE_SOURCE_MODIFIED', entry.archivePath);
            }
          } finally {
            await fileStream.close();
          }
        } else {
          final raw = entry.inlineBytes ?? const <int>[];
          encoder.addArchiveFile(
            ArchiveFile.bytes(entry.archivePath, raw),
          );
        }
        completed++;
        processedBytes += entry.bytes;
        onProgress?.call(
          ArchiveProgress(
            phase: 'pack',
            entriesCompleted: completed,
            entriesTotal: entries.length,
            bytesProcessed: processedBytes,
            bytesTotal: totalBytes,
          ),
        );
      }
      await encoder.close();
    } catch (_) {
      try {
        await encoder.close();
      } catch (_) {}
      rethrow;
    }

    final written = await stageZip.length();
    if (maxArchiveBytes != null && written > maxArchiveBytes!) {
      throw const StudioException('ARCHIVE_LIMIT');
    }
    return written;
  }

  Future<Map<String, ({File file, String hash, int bytes})>> _extractAndVerify(
    File archiveFile,
    Directory stagingDir, {
    ArchiveCancelToken? cancelToken,
    void Function(ArchiveProgress)? onProgress,
  }) async {
    if (FileSystemEntity.typeSync(archiveFile.path, followLinks: false) !=
        FileSystemEntityType.file) {
      throw const StudioException('LOCAL_FILE_REQUIRED');
    }
    final archiveLen = archiveFile.lengthSync();
    if (maxArchiveBytes != null && archiveLen > maxArchiveBytes!) {
      throw const StudioException('ARCHIVE_LIMIT');
    }

    final inputForDir = InputFileStream(archiveFile.path);
    final names = <String>{};
    var totalExpanded = 0;
    try {
      final directory = ZipDirectory()..read(inputForDir, verify: true);
      if (directory.fileHeaders.length > maxEntryCount) {
        throw const StudioException('ARCHIVE_LIMIT');
      }
      for (final h in directory.fileHeaders) {
        cancelToken?.throwIfCancelled();
        _validateSafeEntryPath(h.filename);
        if (!names.add(h.filename)) {
          throw const StudioException('ARCHIVE_DUPLICATE_PATH');
        }
        if (h.generalPurposeBitFlag & 1 != 0 ||
            ((h.externalFileAttributes >> 16) & 0xf000) == 0xa000) {
          throw const StudioException('ARCHIVE_UNSAFE_ENTRY');
        }
        if (h.uncompressedSize < 0) {
          throw const StudioException('ARCHIVE_LIMIT');
        }
        totalExpanded += h.uncompressedSize;
        if (maxExpandedBytes != null && totalExpanded > maxExpandedBytes!) {
          throw const StudioException('ARCHIVE_LIMIT');
        }
      }
    } on StudioException {
      rethrow;
    } on ArchiveException {
      throw const StudioException('ARCHIVE_DAMAGED');
    } on FormatException {
      throw const StudioException('ARCHIVE_DAMAGED');
    } finally {
      inputForDir.closeSync();
    }

    final extracted = <String, ({File file, String hash, int bytes})>{};
    final inputForDecode = InputFileStream(archiveFile.path);
    var processedBytes = 0;
    var completed = 0;
    try {
      final archive = ZipDecoder().decodeStream(
        inputForDecode,
        verify: true,
        throwOnError: true,
      );
      if (archive.length != names.length) {
        throw const StudioException('ARCHIVE_DIRECTORY_MISMATCH');
      }
      for (final entry in archive) {
        cancelToken?.throwIfCancelled();
        _validateSafeEntryPath(entry.name);
        if (!names.contains(entry.name) || extracted.containsKey(entry.name)) {
          throw const StudioException('ARCHIVE_DIRECTORY_MISMATCH');
        }
        if (!entry.isFile || entry.isSymbolicLink) {
          throw const StudioException('ARCHIVE_UNSAFE_ENTRY');
        }
        final outFile = File(p.join(stagingDir.path, entry.name));
        outFile.parent.createSync(recursive: true);
        final outStream = OutputFileStream(outFile.path);
        try {
          entry.writeContent(outStream);
        } finally {
          outStream.closeSync();
        }
        final stat = await _streamHashFile(outFile, cancelToken: cancelToken);
        if (stat.bytes != entry.size) {
          throw const StudioException('ARCHIVE_SIZE_MISMATCH');
        }
        extracted[entry.name] = (
          file: outFile,
          hash: stat.hash,
          bytes: stat.bytes,
        );
        completed++;
        processedBytes += stat.bytes;
        onProgress?.call(
          ArchiveProgress(
            phase: 'unpack',
            entriesCompleted: completed,
            entriesTotal: names.length,
            bytesProcessed: processedBytes,
            bytesTotal: totalExpanded,
          ),
        );
      }
    } on StudioException {
      rethrow;
    } on ArchiveException {
      throw const StudioException('ARCHIVE_DAMAGED');
    } on FormatException {
      throw const StudioException('ARCHIVE_DAMAGED');
    } finally {
      inputForDecode.closeSync();
    }

    // Verify checksums.json covers 100% of extracted entries.
    final checksEntry = extracted['checksums.json'];
    if (checksEntry == null) {
      throw const StudioException('ARCHIVE_MISSING_ENTRY');
    }
    final checksRaw = readStrictJson(checksEntry.file.readAsBytesSync());
    if (checksRaw is! Map<String, dynamic> ||
        checksRaw.keys.length != 1 ||
        checksRaw['files'] is! List) {
      throw const StudioException('CHECKSUM_SCHEMA');
    }
    final checked = <String>{'checksums.json'};
    for (final row in checksRaw['files'] as List) {
      if (row is! Map ||
          row.length != 3 ||
          row['path'] is! String ||
          row['hash'] is! String ||
          row['bytes'] is! String) {
        throw const StudioException('CHECKSUM_SCHEMA');
      }
      final entryPath = row['path'] as String;
      _validateSafeEntryPath(entryPath);
      if (!checked.add(entryPath)) {
        throw const StudioException('ARCHIVE_DUPLICATE_PATH');
      }
      final actual = extracted[entryPath];
      if (actual == null ||
          actual.hash != row['hash'] ||
          actual.bytes.toString() != row['bytes']) {
        throw const StudioException('ARCHIVE_CHECKSUM_MISMATCH');
      }
    }
    if (checked.length != extracted.length ||
        !extracted.keys.every(checked.contains)) {
      throw const StudioException('ARCHIVE_UNCHECKED_ENTRY');
    }

    return extracted;
  }

  static StreamingArchiveMetrics _buildMetrics({
    required int bytesRead,
    required int bytesWritten,
    required int entryCount,
    required int deduplicatedCount,
    required int elapsedUs,
  }) {
    final elapsedMs = (elapsedUs / 1000).round();
    final seconds = elapsedUs <= 0 ? 0.001 : elapsedUs / 1000000.0;
    final throughput = ((bytesRead + bytesWritten) / (1024 * 1024)) / seconds;
    return StreamingArchiveMetrics(
      bytesRead: bytesRead,
      bytesWritten: bytesWritten,
      entryCount: entryCount,
      deduplicatedCount: deduplicatedCount,
      elapsedMs: elapsedMs,
      throughputMiBPerSec: throughput,
      peakRssBytes: ProcessInfo.maxRss,
    );
  }

  // ---------------------------------------------------------------------------
  // Part A: ProjectDocument + BlobStore Streaming Pack & Unpack
  // ---------------------------------------------------------------------------

  Future<StreamingArchiveMetrics> saveDocumentStreaming(
    ProjectDocument project,
    BlobStore blobs,
    File destination, {
    ArchiveOptions options = const ArchiveOptions(),
    ArchiveCancelToken? cancelToken,
    void Function(ArchiveProgress)? onProgress,
  }) async {
    if (options.sessionPolicy != 'excluded') {
      throw const StudioException('FEATURE_NOT_IMPLEMENTED', 'sessionPolicy');
    }
    if (options.mode == ArchiveExportMode.originals) {
      requireLocalEditingWritable(project);
    }

    final sw = Stopwatch()..start();
    final stage = _publisher.stagingFor(destination);
    var totalBytesRead = 0;

    try {
      final entries = <_StagedEntry>[];
      final snapshotBytes = utf8.encode(project.canonicalJson);
      final snapshotPath = 'snapshots/${project.hash.substring(7)}.json';
      entries.add(
        _StagedEntry(
          archivePath: snapshotPath,
          hash: rawBytesHash(snapshotBytes),
          bytes: snapshotBytes.length,
          inlineBytes: snapshotBytes,
        ),
      );
      totalBytesRead += snapshotBytes.length;

      var expanded = snapshotBytes.length;
      final packedRows = <Map<String, dynamic>>[];
      for (final rawBlob in project.toJson()['blobs'] as List) {
        cancelToken?.throwIfCancelled();
        final row = Map<String, dynamic>.from(rawBlob as Map);
        final role = row['role'] as String?;
        final shouldPack = switch (options.mode) {
          ArchiveExportMode.originals => true,
          ArchiveExportMode.proxies => role == 'proxy' || role == 'ptsMap',
          ArchiveExportMode.linked => role == 'font',
        };
        if (!shouldPack) continue;

        final file = await blobs.resolve(row['hash'] as String);
        final stat = await _streamHashFile(file, cancelToken: cancelToken);
        if (stat.bytes.toString() != row['bytes']) {
          throw const StudioException('BLOB_SIZE_MISMATCH');
        }
        if (stat.hash != row['hash']) {
          throw const StudioException('BLOB_HASH_MISMATCH');
        }
        expanded += stat.bytes;
        if (maxExpandedBytes != null && expanded > maxExpandedBytes!) {
          throw const StudioException('ARCHIVE_LIMIT');
        }
        packedRows.add(row);
        entries.add(
          _StagedEntry(
            archivePath: row['packagePath'] as String,
            hash: stat.hash,
            bytes: stat.bytes,
            sourceFile: file,
          ),
        );
        totalBytesRead += stat.bytes;
      }

      final packMode = options.mode == ArchiveExportMode.originals
          ? 'embedded'
          : 'linked';
      final packedHashes = {for (final b in packedRows) b['hash'] as String};
      final missing = [
        for (final a in project.toJson()['assets'] as List)
          if (a['originalBlobHash'] is String &&
              !packedHashes.contains(a['originalBlobHash']))
            a['id'] as String,
      ]..sort();

      final manifest = <String, dynamic>{
        'format': 'studio-project',
        'schemaVersion': '2.0.0',
        'minReaderVersion': '2.0.0',
        'archiveId': const Uuid().v7(),
        'projectId': project.projectId,
        'namespace': project.namespace.toJson(),
        'revision': project.revision.toString(),
        'snapshotPath': snapshotPath,
        'snapshotHash': project.hash,
        'packMode': packMode,
        'includedGroups': [
          'project',
          if (packedRows.any((b) => b['role'] == 'original')) 'originals',
          if (packedRows.any((b) => b['role'] == 'proxy' || b['role'] == 'ptsMap'))
            'proxies',
          if (packedRows.any((b) => b['role'] == 'font')) 'fonts',
        ],
        'missingExternalRefs': missing,
        'checksumsPath': 'checksums.json',
        'createdAt': DateTime.now().toUtc().toIso8601String(),
        'writerVersion': '0.2.0',
        'sessionArchive': null,
      };
      final manifestBytes = utf8.encode(jsonEncode(manifest));
      entries.add(
        _StagedEntry(
          archivePath: 'manifest.json',
          hash: rawBytesHash(manifestBytes),
          bytes: manifestBytes.length,
          inlineBytes: manifestBytes,
        ),
      );
      totalBytesRead += manifestBytes.length;

      final checksumsBytes = utf8.encode(
        jsonEncode({
          'files': [
            for (final e in entries)
              {
                'path': e.archivePath,
                'hash': e.hash,
                'bytes': e.bytes.toString(),
              },
          ],
        }),
      );
      entries.add(
        _StagedEntry(
          archivePath: 'checksums.json',
          hash: rawBytesHash(checksumsBytes),
          bytes: checksumsBytes.length,
          inlineBytes: checksumsBytes,
        ),
      );

      final bytesWritten = await _writeZipStreaming(
        stage,
        entries,
        cancelToken: cancelToken,
        onProgress: onProgress,
      );
      _publisher.publish(stage, destination);
      sw.stop();
      return _buildMetrics(
        bytesRead: totalBytesRead,
        bytesWritten: bytesWritten,
        entryCount: entries.length,
        deduplicatedCount: 0,
        elapsedUs: sw.elapsedMicroseconds,
      );
    } finally {
      if (stage.existsSync()) {
        try {
          stage.deleteSync();
        } catch (_) {}
      }
    }
  }

  Future<StreamingUnpackDocumentResult> unpackDocumentStreaming(
    File archiveFile,
    Directory destinationDir, {
    ArchiveCancelToken? cancelToken,
    void Function(ArchiveProgress)? onProgress,
  }) async {
    final sw = Stopwatch()..start();
    final parent = destinationDir.absolute.parent;
    if (!parent.existsSync()) parent.createSync(recursive: true);
    final stagingDir = Directory(
      p.join(parent.path, '.studio-unpack-${const Uuid().v7()}.pending'),
    )..createSync(recursive: true);

    try {
      final extracted = await _extractAndVerify(
        archiveFile,
        stagingDir,
        cancelToken: cancelToken,
        onProgress: onProgress,
      );
      final manifestEntry = extracted['manifest.json'];
      if (manifestEntry == null) {
        throw const StudioException('ARCHIVE_MISSING_ENTRY');
      }
      final manifest = readStrictJson(manifestEntry.file.readAsBytesSync());
      if (manifest is! Map<String, dynamic> ||
          manifest['format'] != 'studio-project') {
        throw const StudioException('MANIFEST_SCHEMA');
      }
      final snapshotPath = manifest['snapshotPath'];
      if (snapshotPath is! String || !extracted.containsKey(snapshotPath)) {
        throw const StudioException('MANIFEST_SCHEMA');
      }
      final snapJson = readStrictJson(
        extracted[snapshotPath]!.file.readAsBytesSync(),
      );
      if (snapJson is! Map<String, dynamic>) {
        throw const StudioException('INVALID_JSON');
      }
      final project = ProjectDocument.fromJson(snapJson);
      if (project.hash != manifest['snapshotHash']) {
        throw const StudioException('MANIFEST_SNAPSHOT_MISMATCH');
      }

      if (destinationDir.existsSync()) {
        destinationDir.deleteSync(recursive: true);
      }
      stagingDir.renameSync(destinationDir.absolute.path);
      sw.stop();

      final totalBytes = extracted.values.fold<int>(0, (s, e) => s + e.bytes);
      return StreamingUnpackDocumentResult(
        project: project,
        destinationDir: destinationDir,
        manifest: manifest,
        metrics: _buildMetrics(
          bytesRead: archiveFile.lengthSync(),
          bytesWritten: totalBytes,
          entryCount: extracted.length,
          deduplicatedCount: 0,
          elapsedUs: sw.elapsedMicroseconds,
        ),
      );
    } catch (_) {
      if (stagingDir.existsSync()) {
        try {
          stagingDir.deleteSync(recursive: true);
        } catch (_) {}
      }
      rethrow;
    }
  }

  // ---------------------------------------------------------------------------
  // Part B: Workbench Draft Bundle Streaming Pack & Unpack (CapCut-aligned)
  // ---------------------------------------------------------------------------

  static const _resolver = ProjectAssetResolver();

  static String _resolveSourcePath(String rawUri, String projectRoot) {
    final trimmed = rawUri.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('file://')) {
      return Uri.parse(trimmed).toFilePath();
    }
    final legacy = _resolver.classifyLegacy(trimmed);
    if (legacy != LegacyAssetPathKind.relative) {
      return trimmed;
    }
    return _resolver.resolve(trimmed, projectRoot: projectRoot);
  }

  static String _safeExt(String pathStr, String fallback) {
    final ext = p.extension(pathStr).toLowerCase();
    if (ext.isNotEmpty && RegExp(r'^\.[a-z0-9]{1,8}$').hasMatch(ext)) {
      return ext;
    }
    return fallback;
  }

  static String _normalizeAssetIdRef(String rawId) {
    if (rawId.startsWith('asset-placeholder-')) {
      return rawId.substring('asset-placeholder-'.length);
    }
    if (rawId.startsWith('asset-')) {
      return rawId.substring('asset-'.length);
    }
    return rawId;
  }

  static Set<String> _computeUsedAssetClosure(Map<String, dynamic> project) {
    final used = <String>{};
    void addRef(Object? raw) {
      if (raw is! String) return;
      final trimmed = raw.trim();
      if (trimmed.isEmpty) return;
      used.add(trimmed);
      final normalized = _normalizeAssetIdRef(trimmed);
      if (normalized.isNotEmpty) used.add(normalized);
    }

    // 1. Workbench clips (includes video & audio track clips)
    final clips = project['clips'];
    if (clips is List) {
      for (final rawClip in clips) {
        if (rawClip is! Map<String, dynamic>) continue;
        addRef(rawClip['assetId']);
      }
    }

    // 2. Workbench prefabs
    final prefabs = project['prefabs'];
    if (prefabs is List) {
      for (final rawPrefab in prefabs) {
        if (rawPrefab is! Map<String, dynamic>) continue;
        addRef(rawPrefab['assetId']);
      }
    }

    // 3 & 4. Professional NLE document sequences & nested compound sequences (with cycle guard)
    final professional = project['professional'];
    if (professional is Map<String, dynamic>) {
      final nleDoc = professional['nleDocument'];
      if (nleDoc is Map<String, dynamic>) {
        final sequences = nleDoc['sequences'];
        if (sequences is List) {
          final seqById = <String, Map<String, dynamic>>{};
          final allSeqs = <Map<String, dynamic>>[];
          for (final rawSeq in sequences) {
            if (rawSeq is! Map<String, dynamic>) continue;
            allSeqs.add(rawSeq);
            final id = rawSeq['id'];
            if (id is String && id.isNotEmpty) {
              seqById[id] = rawSeq;
            }
          }
          final visitedSeqIds = <String>{};
          void visitSequence(Map<String, dynamic> seq, String fallbackKey) {
            final seqKey = (seq['id'] is String && (seq['id'] as String).isNotEmpty)
                ? seq['id'] as String
                : fallbackKey;
            if (!visitedSeqIds.add(seqKey)) return;
            final tracks = seq['tracks'];
            if (tracks is! List) return;
            for (final rawTrack in tracks) {
              if (rawTrack is! Map<String, dynamic>) continue;
              final items = rawTrack['items'];
              if (items is! List) continue;
              for (final rawItem in items) {
                if (rawItem is! Map<String, dynamic>) continue;
                final source = rawItem['source'];
                if (source is! Map<String, dynamic>) continue;
                final kind = source['kind'];
                final srcId = source['id'];
                if (kind == 'asset') {
                  addRef(srcId);
                } else if (kind == 'sequence' && srcId is String) {
                  final nested = seqById[srcId];
                  if (nested != null) {
                    visitSequence(nested, srcId);
                  }
                }
              }
            }
          }
          for (var i = 0; i < allSeqs.length; i++) {
            visitSequence(allSeqs[i], 'seq-index-$i');
          }
        }
      }
    }

    // 5. Auxiliary references from used media entries to other media entries (fixed point)
    final mediaList = project['media'];
    if (mediaList is List) {
      final allMediaIds = <String>{};
      final mediaIdByUri = <String, String>{};
      for (final rawEntry in mediaList) {
        if (rawEntry is! Map<String, dynamic>) continue;
        final id = rawEntry['id'];
        if (id is String && id.isNotEmpty) {
          allMediaIds.add(id);
          final uri = rawEntry['uri'];
          if (uri is String && uri.isNotEmpty) {
            mediaIdByUri[uri] = id;
          }
        }
      }
      var changed = true;
      while (changed) {
        changed = false;
        for (final rawEntry in mediaList) {
          if (rawEntry is! Map<String, dynamic>) continue;
          final entryId = rawEntry['id'];
          if (entryId is! String || entryId.isEmpty) continue;
          if (!used.contains(entryId) &&
              !used.contains(_normalizeAssetIdRef(entryId))) {
            continue;
          }
          void scanValue(Object? val) {
            if (val is String) {
              final norm = _normalizeAssetIdRef(val);
              if (allMediaIds.contains(val) && !used.contains(val)) {
                addRef(val);
                changed = true;
              } else if (allMediaIds.contains(norm) && !used.contains(norm)) {
                addRef(norm);
                changed = true;
              } else {
                final byUri = mediaIdByUri[val];
                if (byUri != null && !used.contains(byUri)) {
                  addRef(byUri);
                  changed = true;
                }
              }
            } else if (val is List) {
              for (final item in val) {
                scanValue(item);
              }
            } else if (val is Map) {
              for (final item in val.values) {
                scanValue(item);
              }
            }
          }
          for (final kv in rawEntry.entries) {
            if (kv.key == 'id' || kv.key == 'name' || kv.key == 'type') continue;
            scanValue(kv.value);
          }
        }
      }
    }

    return used;
  }

  Future<WorkbenchArchivePackResult> packWorkbenchBundle({
    required Map<String, dynamic> projectJson,
    required String projectRoot,
    required File destination,
    ArchiveExportMode mode = ArchiveExportMode.originals,
    Map<String, String> runtimeSourcePaths = const <String, String>{},
    ArchiveCancelToken? cancelToken,
    void Function(ArchiveProgress)? onProgress,
    void Function()? beforeWriteZipHookForTest,
    bool includeUnusedAssets = true,
  }) async {
    final sw = Stopwatch()..start();
    final stage = _publisher.stagingFor(destination);

    // Deep-copy JSON so caller's map is never mutated.
    final synced = jsonDecode(jsonEncode(projectJson)) as Map<String, dynamic>;
    final entriesByPath = <String, _StagedEntry>{};
    final pathByCategoryHash = <String, String>{};
    final missingExternalRefs = <String>[];
    var deduplicatedCount = 0;
    var totalBytesRead = 0;

    Future<String?> stageAsset({
      required String rawUri,
      required String category,
      required String fallbackExt,
      required String refId,
      required bool requiredInMode,
    }) async {
      cancelToken?.throwIfCancelled();
      final runtimeOverride = runtimeSourcePaths[rawUri];
      final resolved = (runtimeOverride != null && runtimeOverride.isNotEmpty)
          ? runtimeOverride
          : _resolveSourcePath(rawUri, projectRoot);
      final file = File(resolved);
      if (resolved.isEmpty || !file.existsSync()) {
        if (requiredInMode) {
          throw StudioException('ARCHIVE_MISSING_SOURCE', refId);
        }
        missingExternalRefs.add(refId);
        return null;
      }
      final stat = await _streamHashFile(file, cancelToken: cancelToken);
      totalBytesRead += stat.bytes;
      final hex = stat.hash.substring(7); // strip 'sha256:'
      final dedupKey = '$category:$hex';
      final existingPath = pathByCategoryHash[dedupKey];
      if (existingPath != null) {
        deduplicatedCount++;
        return existingPath;
      }
      final ext = _safeExt(resolved, fallbackExt);
      final relPath = '$category/$hex$ext';
      _resolver.normalizeRelative(relPath);
      pathByCategoryHash[dedupKey] = relPath;
      entriesByPath[relPath] = _StagedEntry(
        archivePath: relPath,
        hash: stat.hash,
        bytes: stat.bytes,
        sourceFile: file,
      );
      return relPath;
    }

    var unusedExclusionApplied = false;
    var excludedUnusedAssetCount = 0;
    var excludedUnusedAssetBytes = 0;
    final excludedUnusedAssetIds = <String>[];

    try {
      // 1. Media originals & proxies
      final rawMediaList = synced['media'];
      List<dynamic>? mediaList = rawMediaList is List ? rawMediaList : null;
      if (!includeUnusedAssets && mediaList != null) {
        if (synced['clips'] is List) {
          unusedExclusionApplied = true;
          final usedIds = _computeUsedAssetClosure(synced);
          final retained = <dynamic>[];
          final excludedSeenHashes = <String>{};
          Future<void> measureExcludedUri(String rawUri, String category) async {
            cancelToken?.throwIfCancelled();
            final runtimeOverride = runtimeSourcePaths[rawUri];
            final resolved =
                (runtimeOverride != null && runtimeOverride.isNotEmpty)
                    ? runtimeOverride
                    : _resolveSourcePath(rawUri, projectRoot);
            if (resolved.isEmpty) return;
            final file = File(resolved);
            if (!file.existsSync()) return;
            final stat = await _streamHashFile(file, cancelToken: cancelToken);
            final key = '$category:${stat.hash}';
            if (excludedSeenHashes.add(key)) {
              excludedUnusedAssetBytes += stat.bytes;
            }
          }

          for (final rawEntry in mediaList) {
            if (rawEntry is! Map<String, dynamic>) {
              retained.add(rawEntry);
              continue;
            }
            final entryId = (rawEntry['id'] as String?) ?? '';
            final isUsed = entryId.isEmpty ||
                usedIds.contains(entryId) ||
                usedIds.contains(_normalizeAssetIdRef(entryId));
            if (isUsed) {
              retained.add(rawEntry);
              continue;
            }
            excludedUnusedAssetCount++;
            excludedUnusedAssetIds.add(entryId);
            final hasTopUri = rawEntry['uri'] is String;
            final nestedSource = rawEntry['source'] is Map<String, dynamic>
                ? rawEntry['source'] as Map<String, dynamic>
                : null;
            final hasNestedUri =
                nestedSource != null && nestedSource['uri'] is String;
            final String? primaryUri = hasTopUri
                ? rawEntry['uri'] as String
                : (hasNestedUri ? nestedSource['uri'] as String : null);
            if (primaryUri != null && mode == ArchiveExportMode.originals) {
              await measureExcludedUri(primaryUri, 'originals');
            }
            final proxies = rawEntry['proxies'];
            if (proxies is List &&
                (mode == ArchiveExportMode.originals ||
                    mode == ArchiveExportMode.proxies)) {
              for (final rawProxy in proxies) {
                if (rawProxy is! Map<String, dynamic>) continue;
                final pUri = rawProxy['uri'];
                if (pUri is! String || pUri.isEmpty) continue;
                await measureExcludedUri(pUri, 'proxies');
              }
            }
          }
          excludedUnusedAssetIds.sort();
          synced['media'] = retained;
          mediaList = retained;
        }
      }
      if (mediaList is List) {
        for (final rawEntry in mediaList) {
          if (rawEntry is! Map<String, dynamic>) continue;
          final entryId = (rawEntry['id'] as String?) ?? 'media';
          final hasTopUri = rawEntry['uri'] is String;
          final nestedSource = rawEntry['source'] is Map<String, dynamic>
              ? rawEntry['source'] as Map<String, dynamic>
              : null;
          final hasNestedUri = nestedSource != null && nestedSource['uri'] is String;
          final String? primaryUri = hasTopUri
              ? rawEntry['uri'] as String
              : (hasNestedUri ? nestedSource['uri'] as String : null);
          void writeBothUris(String nextRel) {
            if (hasTopUri) rawEntry['uri'] = nextRel;
            if (hasNestedUri) nestedSource['uri'] = nextRel;
          }
          if (primaryUri != null) {
            if (mode == ArchiveExportMode.originals) {
              final rel = await stageAsset(
                rawUri: primaryUri,
                category: 'originals',
                fallbackExt: '.bin',
                refId: entryId,
                requiredInMode: true,
              );
              if (rel != null) writeBothUris(rel);
            } else {
              missingExternalRefs.add(entryId);
              final legacy = _resolver.classifyLegacy(primaryUri);
              if (legacy != LegacyAssetPathKind.relative) {
                final base = p.basename(primaryUri);
                final safeName = base.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
                writeBothUris('originals/$safeName');
              } else if (hasTopUri && hasNestedUri) {
                nestedSource['uri'] = primaryUri;
              }
            }
          }
          final proxies = rawEntry['proxies'];
          if (proxies is List) {
            for (final rawProxy in proxies) {
              if (rawProxy is! Map<String, dynamic>) continue;
              final pUri = rawProxy['uri'];
              if (pUri is! String || pUri.isEmpty) continue;
              if (mode == ArchiveExportMode.originals ||
                  mode == ArchiveExportMode.proxies) {
                final rel = await stageAsset(
                  rawUri: pUri,
                  category: 'proxies',
                  fallbackExt: '.mkv',
                  refId: '$entryId-proxy',
                  requiredInMode: false,
                );
                if (rel != null) rawProxy['uri'] = rel;
              } else {
                final legacy = _resolver.classifyLegacy(pUri);
                if (legacy != LegacyAssetPathKind.relative) {
                  final base = p.basename(pUri);
                  final safeName = base.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
                  rawProxy['uri'] = 'proxies/$safeName';
                }
              }
            }
          }
        }
      }

      // 2. Caption sidecars (SRT / VTT / ASS)
      final sidecars = synced['captionSidecars'];
      if (sidecars is List) {
        for (final rawCap in sidecars) {
          if (rawCap is! Map<String, dynamic>) continue;
          final capUri = rawCap['uri'];
          if (capUri is! String || capUri.isEmpty) continue;
          final fmt = (rawCap['format'] as String?) ?? 'srt';
          final rel = await stageAsset(
            rawUri: capUri,
            category: 'captions',
            fallbackExt: '.$fmt',
            refId: (rawCap['id'] as String?) ?? 'caption',
            requiredInMode: mode == ArchiveExportMode.originals,
          );
          if (rel != null) rawCap['uri'] = rel;
        }
      }

      // 3. Font closure (fontRefUris)
      final fonts = synced['fontRefUris'];
      if (fonts is Map<String, dynamic>) {
        for (final fontKey in fonts.keys.toList()) {
          final fontUri = fonts[fontKey];
          if (fontUri is! String || fontUri.isEmpty) continue;
          final rel = await stageAsset(
            rawUri: fontUri,
            category: 'fonts',
            fallbackExt: '.ttf',
            refId: 'font:$fontKey',
            requiredInMode: false,
          );
          if (rel != null) fonts[fontKey] = rel;
        }
      }

      // 4. Professional NLE document blobs (unified path manifest)
      final professional = synced['professional'];
      if (professional is Map<String, dynamic>) {
        final nleDoc = professional['nleDocument'];
        if (nleDoc is Map<String, dynamic>) {
          final blobs = nleDoc['blobs'];
          if (blobs is List) {
            for (var i = 0; i < blobs.length; i++) {
              final rawBlob = blobs[i];
              if (rawBlob is! Map<String, dynamic>) continue;
              final pkgPath = rawBlob['packagePath'];
              if (pkgPath is! String || pkgPath.isEmpty) continue;
              final rel = await stageAsset(
                rawUri: pkgPath,
                category: 'assets',
                fallbackExt: '.bin',
                refId: (rawBlob['id'] as String?) ?? 'blob-$i',
                requiredInMode: false,
              );
              if (rel != null) rawBlob['packagePath'] = rel;
            }
          }
        }
      }
      // Fail-closed guard: verify zero absolute paths remain in synced project JSON!
      final leaks = ProjectAssetResolver.scanProjectJsonForAbsolutePaths(synced);
      if (leaks.isNotEmpty) {
        throw StudioException('ARCHIVE_PATH_SYNC_FAILED', leaks.first.toString());
      }

      final allEntries = <_StagedEntry>[...entriesByPath.values];

      final projectBytes = utf8.encode(jsonEncode(synced));
      allEntries.add(
        _StagedEntry(
          archivePath: 'project.json',
          hash: rawBytesHash(projectBytes),
          bytes: projectBytes.length,
          inlineBytes: projectBytes,
        ),
      );
      totalBytesRead += projectBytes.length;

      final manifest = <String, dynamic>{
        'format': 'studio-workbench-bundle',
        'schemaVersion': '1.0.0',
        'archiveId': const Uuid().v7(),
        'archiveMode': mode.name,
        'projectJsonPath': 'project.json',
        'checksumsPath': 'checksums.json',
        'missingExternalRefs': missingExternalRefs,
        'deduplicatedCount': deduplicatedCount,
        'createdAt': DateTime.now().toUtc().toIso8601String(),
        'writerVersion': '0.2.0',
        if (!includeUnusedAssets) ...{
          'includeUnusedAssets': false,
          'unusedExclusionApplied': unusedExclusionApplied,
          'excludedUnusedAssetCount': excludedUnusedAssetCount,
          'excludedUnusedAssetBytes': excludedUnusedAssetBytes,
          'excludedUnusedAssetIds': excludedUnusedAssetIds,
        },
      };
      final manifestBytes = utf8.encode(jsonEncode(manifest));
      allEntries.add(
        _StagedEntry(
          archivePath: 'manifest.json',
          hash: rawBytesHash(manifestBytes),
          bytes: manifestBytes.length,
          inlineBytes: manifestBytes,
        ),
      );
      totalBytesRead += manifestBytes.length;

      final checksumsBytes = utf8.encode(
        jsonEncode({
          'files': [
            for (final e in allEntries)
              {
                'path': e.archivePath,
                'hash': e.hash,
                'bytes': e.bytes.toString(),
              },
          ],
        }),
      );
      allEntries.add(
        _StagedEntry(
          archivePath: 'checksums.json',
          hash: rawBytesHash(checksumsBytes),
          bytes: checksumsBytes.length,
          inlineBytes: checksumsBytes,
        ),
      );

      beforeWriteZipHookForTest?.call();
      final bytesWritten = await _writeZipStreaming(
        stage,
        allEntries,
        cancelToken: cancelToken,
        onProgress: onProgress,
      );
      _publisher.publish(stage, destination);
      sw.stop();

      return WorkbenchArchivePackResult(
        archiveFile: destination,
        syncedProjectJson: synced,
        manifest: manifest,
        missingExternalRefs: List.unmodifiable(missingExternalRefs),
        metrics: _buildMetrics(
          bytesRead: totalBytesRead,
          bytesWritten: bytesWritten,
          entryCount: allEntries.length,
          deduplicatedCount: deduplicatedCount,
          elapsedUs: sw.elapsedMicroseconds,
        ),
        excludedUnusedAssetCount: excludedUnusedAssetCount,
        excludedUnusedAssetBytes: excludedUnusedAssetBytes,
      );
    } finally {
      if (stage.existsSync()) {
        try {
          stage.deleteSync();
        } catch (_) {}
      }
    }
  }

  Future<WorkbenchArchiveUnpackResult> unpackWorkbenchBundle(
    File archiveFile,
    Directory destinationDir, {
    ArchiveCancelToken? cancelToken,
    void Function(ArchiveProgress)? onProgress,
  }) async {
    final sw = Stopwatch()..start();
    final parent = destinationDir.absolute.parent;
    if (!parent.existsSync()) parent.createSync(recursive: true);
    final stagingDir = Directory(
      p.join(parent.path, '.studio-unpack-${const Uuid().v7()}.pending'),
    )..createSync(recursive: true);

    try {
      final extracted = await _extractAndVerify(
        archiveFile,
        stagingDir,
        cancelToken: cancelToken,
        onProgress: onProgress,
      );
      final manifestEntry = extracted['manifest.json'];
      final projectEntry = extracted['project.json'];
      if (manifestEntry == null || projectEntry == null) {
        throw const StudioException('ARCHIVE_MISSING_ENTRY');
      }
      final manifest = readStrictJson(manifestEntry.file.readAsBytesSync());
      if (manifest is! Map<String, dynamic> ||
          manifest['format'] != 'studio-workbench-bundle') {
        throw const StudioException('MANIFEST_SCHEMA');
      }
      final projectJson = readStrictJson(projectEntry.file.readAsBytesSync());
      if (projectJson is! Map<String, dynamic>) {
        throw const StudioException('INVALID_JSON');
      }
      final leaks = ProjectAssetResolver.scanProjectJsonForAbsolutePaths(
        projectJson,
      );
      if (leaks.isNotEmpty) {
        throw StudioException('ARCHIVE_PATH_SYNC_FAILED', leaks.first.toString());
      }

      if (destinationDir.existsSync()) {
        destinationDir.deleteSync(recursive: true);
      }
      stagingDir.renameSync(destinationDir.absolute.path);
      sw.stop();

      final totalBytes = extracted.values.fold<int>(0, (s, e) => s + e.bytes);
      return WorkbenchArchiveUnpackResult(
        projectRoot: destinationDir.path,
        projectJson: projectJson,
        manifest: manifest,
        metrics: _buildMetrics(
          bytesRead: archiveFile.lengthSync(),
          bytesWritten: totalBytes,
          entryCount: extracted.length,
          deduplicatedCount: (manifest['deduplicatedCount'] as int?) ?? 0,
          elapsedUs: sw.elapsedMicroseconds,
        ),
      );
    } catch (_) {
      if (stagingDir.existsSync()) {
        try {
          stagingDir.deleteSync(recursive: true);
        } catch (_) {}
      }
      rethrow;
    }
  }
}
