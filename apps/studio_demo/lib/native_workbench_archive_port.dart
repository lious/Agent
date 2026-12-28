import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_editor_ui/streaming_archive_panel.dart';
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
final class NativeWorkbenchArchivePort implements WorkbenchArchivePort {
  NativeWorkbenchArchivePort({
    required this.defaultProjectRoot,
    StreamingProjectArchive? archive,
  }) : _archive = archive ?? StreamingProjectArchive();

  /// Fallback project root when `projectJson['projectRoot']` is absent or blank.
  final String defaultProjectRoot;
  final StreamingProjectArchive _archive;

  @override
  Future<WorkbenchArchiveUiOutcome> pack({
    required Map<String, dynamic> projectJson,
    required String destinationPath,
    required WorkbenchArchiveUiMode mode,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
    Map<String, String> runtimeSourcePaths = const <String, String>{},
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
