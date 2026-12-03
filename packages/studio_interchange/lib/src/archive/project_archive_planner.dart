/// Deterministic project-archive planner: collect, trim, remap, strip.
/// Web-safe: this library does not import the dart IO library.
library;

import 'archive_paths.dart';
import 'project_archive_manifest.dart';

/// Input dependency collected from a project before packing.
final class ArchiveAssetSource {
  ArchiveAssetSource({
    required this.assetId,
    required this.kind,
    required this.originalPath,
    required this.byteLength,
    required this.sha256,
    this.sourceDurationMs,
    List<SourceUsageInterval> usages = const [],
    this.isProxy = false,
    this.isCache = false,
  }) : usages = List.unmodifiable(usages);

  final String assetId;
  final ArchiveAssetKind kind;
  final String originalPath;
  final int byteLength;
  final String sha256;
  final int? sourceDurationMs;
  final List<SourceUsageInterval> usages;
  final bool isProxy;
  final bool isCache;
}

/// Builds a deterministic [ProjectArchiveManifest] from project dependencies.
final class ProjectArchivePlanner {
  const ProjectArchivePlanner();

  /// Collect media, captions, LUTs, Brand Kits, and fonts, then pack them
  /// according to [mode].
  ///
  /// In [ProjectArchiveMode.trimmedWithHandles], unused media is omitted,
  /// used media ranges are expanded by [handleMs] (clamped to
  /// `0..sourceDurationMs`) and adjacent / overlapping windows of the same
  /// source are merged, and proxy / cache files are stripped.
  ProjectArchiveManifest plan({
    required String projectId,
    String? projectName,
    required ProjectArchiveMode mode,
    required Iterable<ArchiveAssetSource> assets,
    int handleMs = 0,
  }) {
    final id = projectId.trim();
    if (id.isEmpty) {
      throw const ProjectArchiveException(
        code: ProjectArchiveError.emptyAssetId,
        message: 'projectId must not be empty.',
      );
    }
    if (handleMs < 0) {
      throw const ProjectArchiveException(
        code: ProjectArchiveError.invalidTrim,
        message: 'handleMs must not be negative.',
      );
    }

    final sources = assets.toList();
    _rejectDuplicateAssetIds(sources);

    final prepared = [for (final source in sources) _validatedSource(source)]
      ..sort(_compareSources);

    final packed = <ProjectArchiveAsset>[];
    final omitted = <OmittedArchiveAsset>[];
    final usedPaths = <String>{};

    for (final source in prepared) {
      if (mode == ProjectArchiveMode.trimmedWithHandles &&
          (source.isProxy || source.isCache)) {
        omitted.add(
          OmittedArchiveAsset(
            assetId: source.assetId,
            kind: source.kind,
            originalPath: source.originalPath,
            byteLength: source.byteLength,
            reason: source.isProxy
                ? ArchiveOmissionReason.proxy
                : ArchiveOmissionReason.cache,
          ),
        );
        continue;
      }

      List<ArchiveTrimWindow> windows = const [];
      if (mode == ProjectArchiveMode.trimmedWithHandles &&
          source.kind == ArchiveAssetKind.media) {
        windows = mergeTrimWindows(
          usages: source.usages,
          handleMs: handleMs,
          sourceDurationMs: source.sourceDurationMs,
        );
        if (windows.isEmpty) {
          omitted.add(
            OmittedArchiveAsset(
              assetId: source.assetId,
              kind: source.kind,
              originalPath: source.originalPath,
              byteLength: source.byteLength,
              reason: ArchiveOmissionReason.unused,
            ),
          );
          continue;
        }
      }

      final relativePath = remapToArchiveRelativePath(
        kind: source.kind,
        originalPath: source.originalPath,
        usedRelativePaths: usedPaths,
      );

      packed.add(
        ProjectArchiveAsset(
          assetId: source.assetId,
          kind: source.kind,
          originalPath: source.originalPath,
          archiveRelativePath: relativePath,
          byteLength: source.byteLength,
          sha256: source.sha256,
          sourceDurationMs: source.sourceDurationMs,
          trimStartMs: windows.length == 1 ? windows.first.trimStartMs : null,
          trimEndMs: windows.length == 1 ? windows.first.trimEndMs : null,
          handleMs: windows.length == 1 ? windows.first.handleMs : null,
          trimWindows: windows,
          isProxy: source.isProxy,
          isCache: source.isCache,
        ),
      );
    }

    omitted.sort(_compareOmitted);

    return ProjectArchiveManifest(
      projectId: id,
      projectName: projectName?.trim().isEmpty == true ? null : projectName,
      mode: mode,
      handleMs: handleMs,
      assets: packed,
      omitted: omitted,
    );
  }

  /// Expand [usages] by [handleMs], clamp to `0..sourceDurationMs`, and
  /// merge adjacent or overlapping intervals of the same source.
  static List<ArchiveTrimWindow> mergeTrimWindows({
    required Iterable<SourceUsageInterval> usages,
    required int handleMs,
    int? sourceDurationMs,
  }) {
    if (handleMs < 0) {
      throw const ProjectArchiveException(
        code: ProjectArchiveError.invalidTrim,
        message: 'handleMs must not be negative.',
      );
    }
    if (sourceDurationMs != null && sourceDurationMs < 0) {
      throw const ProjectArchiveException(
        code: ProjectArchiveError.invalidTrim,
        message: 'sourceDurationMs must not be negative.',
      );
    }

    final expanded = <_Range>[];
    for (final usage in usages) {
      if (usage.startMs < 0 || usage.endMs < 0) {
        throw const ProjectArchiveException(
          code: ProjectArchiveError.invalidTrim,
          message: 'Usage intervals must not be negative.',
        );
      }
      if (usage.endMs <= usage.startMs) {
        throw const ProjectArchiveException(
          code: ProjectArchiveError.invalidTrim,
          message: 'Usage interval end must be greater than start.',
        );
      }
      var start = usage.startMs - handleMs;
      var end = usage.endMs + handleMs;
      if (start < 0) {
        start = 0;
      }
      if (sourceDurationMs != null && end > sourceDurationMs) {
        end = sourceDurationMs;
      }
      if (end > start) {
        expanded.add(_Range(start, end));
      }
    }
    if (expanded.isEmpty) {
      return const [];
    }
    expanded.sort((a, b) => a.start.compareTo(b.start));

    final merged = <_Range>[expanded.first];
    for (var i = 1; i < expanded.length; i++) {
      final current = expanded[i];
      final last = merged.last;
      if (current.start <= last.end) {
        if (current.end > last.end) {
          merged[merged.length - 1] = _Range(last.start, current.end);
        }
      } else {
        merged.add(current);
      }
    }

    return [
      for (final range in merged)
        ArchiveTrimWindow(
          trimStartMs: range.start,
          trimEndMs: range.end,
          handleMs: handleMs,
        ),
    ];
  }
}

class _Range {
  const _Range(this.start, this.end);

  final int start;
  final int end;
}

ArchiveAssetSource _validatedSource(ArchiveAssetSource source) {
  final assetId = source.assetId.trim();
  if (assetId.isEmpty) {
    throw const ProjectArchiveException(
      code: ProjectArchiveError.emptyAssetId,
      message: 'assetId must not be empty.',
    );
  }
  if (source.byteLength < 0) {
    throw const ProjectArchiveException(
      code: ProjectArchiveError.invalidDocument,
      message: 'byteLength must not be negative.',
    );
  }
  final sha256 = normalizeSha256(source.sha256);
  if (source.sourceDurationMs != null && source.sourceDurationMs! < 0) {
    throw const ProjectArchiveException(
      code: ProjectArchiveError.invalidTrim,
      message: 'sourceDurationMs must not be negative.',
    );
  }
  // Touch the original path early so traversal / NUL names fail fast.
  archiveBasename(source.originalPath);
  return ArchiveAssetSource(
    assetId: assetId,
    kind: source.kind,
    originalPath: source.originalPath,
    byteLength: source.byteLength,
    sha256: sha256,
    sourceDurationMs: source.sourceDurationMs,
    usages: source.usages,
    isProxy: source.isProxy,
    isCache: source.isCache,
  );
}

void _rejectDuplicateAssetIds(List<ArchiveAssetSource> sources) {
  final seen = <String>{};
  for (final source in sources) {
    final id = source.assetId.trim();
    if (!seen.add(id)) {
      throw ProjectArchiveException(
        code: ProjectArchiveError.duplicateAssetId,
        message: 'Duplicate assetId: $id',
      );
    }
  }
}

int _compareSources(ArchiveAssetSource a, ArchiveAssetSource b) {
  final kind = a.kind.index.compareTo(b.kind.index);
  if (kind != 0) {
    return kind;
  }
  final id = a.assetId.compareTo(b.assetId);
  if (id != 0) {
    return id;
  }
  return a.originalPath.compareTo(b.originalPath);
}

int _compareOmitted(OmittedArchiveAsset a, OmittedArchiveAsset b) {
  final kind = a.kind.index.compareTo(b.kind.index);
  if (kind != 0) {
    return kind;
  }
  final reason = a.reason.index.compareTo(b.reason.index);
  if (reason != 0) {
    return reason;
  }
  return a.assetId.compareTo(b.assetId);
}
