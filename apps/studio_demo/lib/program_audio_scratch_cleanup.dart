import 'dart:io';

/// Result of one startup cleanup of the program-audio scratch directory.
class ProgramAudioScratchCleanupReport {
  const ProgramAudioScratchCleanupReport({
    this.removedSubdirectories = 0,
    this.removedRootFiles = 0,
    this.skippedEntries = 0,
    this.failedEntries = 0,
  });

  final int removedSubdirectories;
  final int removedRootFiles;
  final int skippedEntries;
  final int failedEntries;
}

final RegExp _monitorDirectory = RegExp(r'^monitor-r\d+-p\d+$');
final RegExp _exportDirectory = RegExp(r'^g\d+(?:-s\d+)?(?:-p\d+)?$');
final RegExp _legacyRootFile = RegExp(r'^(?:mix|region-\d+)\.f32$');
final RegExp _windowsDrive = RegExp(r'^[A-Za-z]:$');

bool _isSeparator(String char, bool windows) =>
    char == '/' || (windows && char == r'\');

String _stripTrailingSeparators(String path, bool windows) {
  var end = path.length;
  while (end > 0 && _isSeparator(path[end - 1], windows)) {
    end--;
  }
  if (end == path.length) return path;
  if (end == 0) return path.substring(0, 1);
  if (windows && end == 2 && _windowsDrive.hasMatch(path.substring(0, 2))) {
    // Keep the separator that distinguishes a drive root from a drive-relative path.
    return path.substring(0, 3);
  }
  return path.substring(0, end);
}

String _basename(String path, bool windows) {
  final normalized = _stripTrailingSeparators(path, windows);
  for (var i = normalized.length - 1; i >= 0; i--) {
    if (_isSeparator(normalized[i], windows)) {
      return normalized.substring(i + 1);
    }
  }
  return normalized;
}

/// Removes stale, allowlisted program-audio scratch entries before startup.
///
/// Never deletes or intentionally follows symbolic links. [isWindowsOverride]
/// changes only the path-separator rules, for testing. When provided,
/// [deleteEntryForTest] replaces the actual deletion of each allowlisted entry.
ProgramAudioScratchCleanupReport cleanupStaleProgramAudioScratchDirectory(
  String scratchRoot, {
  bool? isWindowsOverride,
  void Function(FileSystemEntity)? deleteEntryForTest,
}) {
  if (scratchRoot.trim().isEmpty) {
    return const ProgramAudioScratchCleanupReport();
  }
  final windows = isWindowsOverride ?? Platform.isWindows;
  final normalizedRoot = _stripTrailingSeparators(scratchRoot, windows);

  List<FileSystemEntity> entries;
  try {
    if (FileSystemEntity.typeSync(normalizedRoot, followLinks: false) !=
        FileSystemEntityType.directory) {
      return const ProgramAudioScratchCleanupReport();
    }
    entries = Directory(normalizedRoot).listSync(followLinks: false);
  } on FileSystemException {
    return const ProgramAudioScratchCleanupReport(failedEntries: 1);
  }

  var removedSubdirectories = 0;
  var removedRootFiles = 0;
  var skippedEntries = 0;
  var failedEntries = 0;

  for (final entry in entries) {
    try {
      final entryPath = _stripTrailingSeparators(entry.path, windows);
      final type = FileSystemEntity.typeSync(entryPath, followLinks: false);
      if (type == FileSystemEntityType.link) {
        skippedEntries++;
        continue;
      }
      final basename = _basename(entryPath, windows);
      final isDirectory =
          type == FileSystemEntityType.directory &&
          (_monitorDirectory.hasMatch(basename) ||
              _exportDirectory.hasMatch(basename));
      final isFile =
          type == FileSystemEntityType.file &&
          _legacyRootFile.hasMatch(basename);
      if (!isDirectory && !isFile) {
        skippedEntries++;
        continue;
      }

      final FileSystemEntity target = isDirectory
          ? Directory(entryPath)
          : File(entryPath);
      if (deleteEntryForTest != null) {
        deleteEntryForTest(target);
      } else if (isDirectory) {
        target.deleteSync(recursive: true);
      } else {
        target.deleteSync();
      }
      if (isDirectory) {
        removedSubdirectories++;
      } else {
        removedRootFiles++;
      }
    } on FileSystemException {
      failedEntries++;
    }
  }

  return ProgramAudioScratchCleanupReport(
    removedSubdirectories: removedSubdirectories,
    removedRootFiles: removedRootFiles,
    skippedEntries: skippedEntries,
    failedEntries: failedEntries,
  );
}
