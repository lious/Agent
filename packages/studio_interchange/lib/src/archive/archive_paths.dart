/// Cross-platform path remapping and safety checks for project archives.
/// Web-safe: this library does not import the dart IO library.
library;

import 'project_archive_manifest.dart';

/// POSIX directory prefix used for a given asset kind inside an archive.
String archiveDirectoryFor(ArchiveAssetKind kind) {
  switch (kind) {
    case ArchiveAssetKind.media:
      return 'media/';
    case ArchiveAssetKind.caption:
      return 'captions/';
    case ArchiveAssetKind.lut:
      return 'luts/';
    case ArchiveAssetKind.brandKit:
      return 'brandkits/';
    case ArchiveAssetKind.font:
      return 'fonts/';
  }
}

/// Extract a file basename from a Unix, Windows, or UNC path.
///
/// The original path may be absolute; the result is only the final
/// path segment, still subject to [validateSafePathSegment].
String archiveBasename(String originalPath) {
  _rejectControlCharacters(originalPath, context: 'original path');
  _rejectTraversalInOriginal(originalPath);
  var normalized = originalPath.replaceAll('\\', '/').trim();
  if (normalized.isEmpty) {
    throw ProjectArchiveException(
      code: ProjectArchiveError.unsafePath,
      message: 'Original path must not be empty.',
    );
  }
  while (normalized.endsWith('/') && normalized.length > 1) {
    normalized = normalized.substring(0, normalized.length - 1);
  }
  final slash = normalized.lastIndexOf('/');
  final name = slash >= 0 ? normalized.substring(slash + 1) : normalized;
  validateSafePathSegment(name, context: 'original file name');
  return name;
}

/// Map [originalPath] into a deterministic POSIX archive-relative path
/// under the kind directory, resolving basename collisions stably.
String remapToArchiveRelativePath({
  required ArchiveAssetKind kind,
  required String originalPath,
  required Set<String> usedRelativePaths,
}) {
  final directory = archiveDirectoryFor(kind);
  final name = archiveBasename(originalPath);
  final unique = _uniqueFileName(directory, name, usedRelativePaths);
  validateSafeRelativePath(unique);
  usedRelativePaths.add(unique);
  return unique;
}

/// Join a destination-machine root with a safe archive-relative path
/// using deterministic POSIX separators.
String joinTargetRoot(String targetRoot, String relativePath) {
  validateSafeRelativePath(relativePath);
  _rejectControlCharacters(targetRoot, context: 'target root');
  var root = targetRoot.replaceAll('\\', '/').trim();
  if (root.isEmpty) {
    throw ProjectArchiveException(
      code: ProjectArchiveError.invalidTargetRoot,
      message: 'Target root must not be empty.',
    );
  }
  while (root.endsWith('/') && !_isWindowsDriveRoot(root)) {
    root = root.substring(0, root.length - 1);
  }
  if (root.endsWith(':')) {
    root = '$root/';
  }
  _rejectTraversalInRoot(root);
  return root.endsWith('/') ? '$root$relativePath' : '$root/$relativePath';
}

/// Reject any relative path that could escape the archive root, inject a
/// drive or UNC prefix, or use illegal / reserved Windows names.
void validateSafeRelativePath(String path, {String context = 'relative path'}) {
  _rejectControlCharacters(path, context: context);
  if (path.trim().isEmpty) {
    throw ProjectArchiveException(
      code: ProjectArchiveError.unsafePath,
      message: 'Archive $context must not be empty.',
    );
  }
  if (path.contains('\\')) {
    throw ProjectArchiveException(
      code: ProjectArchiveError.unsafePath,
      message: 'Archive $context must use POSIX separators: $path',
    );
  }
  if (path.startsWith('/') || path.startsWith('~')) {
    throw ProjectArchiveException(
      code: ProjectArchiveError.unsafePath,
      message: 'Archive $context must not be absolute: $path',
    );
  }
  if (_looksLikeWindowsDrive(path)) {
    throw ProjectArchiveException(
      code: ProjectArchiveError.unsafePath,
      message: 'Archive $context must not inject a drive letter: $path',
    );
  }

  final candidates = <String>{path};
  final decoded = _percentDecodeRepeated(path);
  if (decoded != path) {
    candidates.add(decoded);
    candidates.add(decoded.replaceAll('\\', '/'));
  }

  for (final candidate in candidates) {
    if (candidate.startsWith('/') ||
        candidate.startsWith('\\\\') ||
        candidate.startsWith('//') ||
        _looksLikeWindowsDrive(candidate) ||
        candidate.contains('://')) {
      throw ProjectArchiveException(
        code: ProjectArchiveError.unsafePath,
        message: 'Archive $context must not inject a root or URL: $path',
      );
    }
    final segments = candidate.split('/');
    if (segments.isEmpty || segments.first.isEmpty || segments.last.isEmpty) {
      throw ProjectArchiveException(
        code: ProjectArchiveError.unsafePath,
        message: 'Archive $context has an empty path segment: $path',
      );
    }
    for (final segment in segments) {
      if (segment == '.' || segment == '..') {
        throw ProjectArchiveException(
          code: ProjectArchiveError.unsafePath,
          message: 'Archive $context must not contain path traversal: $path',
        );
      }
      validateSafePathSegment(segment, context: context);
    }
  }
}

/// Validate a single path segment (file or directory name).
void validateSafePathSegment(
  String segment, {
  String context = 'path segment',
}) {
  if (segment.isEmpty) {
    throw ProjectArchiveException(
      code: ProjectArchiveError.unsafePath,
      message: 'Archive $context must not be empty.',
    );
  }
  _rejectControlCharacters(segment, context: context);
  if (segment == '.' || segment == '..') {
    throw ProjectArchiveException(
      code: ProjectArchiveError.unsafePath,
      message: 'Archive $context must not be a traversal segment: $segment',
    );
  }
  for (var i = 0; i < segment.length; i++) {
    final code = segment.codeUnitAt(i);
    if (_windowsIllegal.contains(code) || code == 0x2F /* / */ ) {
      throw ProjectArchiveException(
        code: ProjectArchiveError.unsafePath,
        message: 'Archive $context contains an illegal character: $segment',
      );
    }
  }
  if (segment.endsWith(' ') || segment.endsWith('.')) {
    throw ProjectArchiveException(
      code: ProjectArchiveError.unsafePath,
      message: 'Archive $context must not end with a space or dot: $segment',
    );
  }
  final stem = _stemOf(segment);
  if (_windowsReserved.contains(stem.toUpperCase())) {
    throw ProjectArchiveException(
      code: ProjectArchiveError.unsafePath,
      message: 'Archive $context uses a reserved Windows device name: $segment',
    );
  }
}

/// Return true when [path] is rejected by [validateSafeRelativePath].
bool isUnsafeRelativePath(String path) {
  try {
    validateSafeRelativePath(path);
    return false;
  } on ProjectArchiveException {
    return true;
  }
}

void _rejectControlCharacters(String value, {required String context}) {
  for (var i = 0; i < value.length; i++) {
    final code = value.codeUnitAt(i);
    if (code < 0x20 || code == 0x7F) {
      throw ProjectArchiveException(
        code: ProjectArchiveError.unsafePath,
        message: 'Archive $context contains a control character.',
      );
    }
  }
}

void _rejectTraversalInOriginal(String originalPath) {
  final normalized = originalPath.replaceAll('\\', '/');
  final candidates = <String>{
    normalized,
    _percentDecodeRepeated(normalized).replaceAll('\\', '/'),
  };
  for (final candidate in candidates) {
    for (final segment in candidate.split('/')) {
      if (segment == '..') {
        throw ProjectArchiveException(
          code: ProjectArchiveError.unsafePath,
          message:
              'Original path must not contain path traversal: $originalPath',
        );
      }
    }
  }
}

void _rejectTraversalInRoot(String root) {
  final normalized = root.replaceAll('\\', '/');
  final body = _stripRootPrefix(normalized);
  for (final segment in body.split('/')) {
    if (segment == '..') {
      throw ProjectArchiveException(
        code: ProjectArchiveError.invalidTargetRoot,
        message: 'Target root must not contain path traversal: $root',
      );
    }
  }
}

String _stripRootPrefix(String normalized) {
  if (normalized.startsWith('//')) {
    return normalized.substring(2);
  }
  if (_looksLikeWindowsDrive(normalized)) {
    final slash = normalized.indexOf('/');
    return slash >= 0 ? normalized.substring(slash + 1) : '';
  }
  if (normalized.startsWith('/')) {
    return normalized.substring(1);
  }
  return normalized;
}

bool _looksLikeWindowsDrive(String path) {
  if (path.length < 2) {
    return false;
  }
  final c0 = path.codeUnitAt(0);
  final isLetter = (c0 >= 0x41 && c0 <= 0x5A) || (c0 >= 0x61 && c0 <= 0x7A);
  return isLetter && path.codeUnitAt(1) == 0x3A;
}

bool _isWindowsDriveRoot(String root) {
  // "C:" or "C:/" should keep its slash when we would otherwise strip it.
  return _looksLikeWindowsDrive(root) &&
      (root.length == 2 || (root.length == 3 && root.endsWith('/')));
}

String _uniqueFileName(
  String directory,
  String fileName,
  Set<String> usedRelativePaths,
) {
  final initial = '$directory$fileName';
  if (!usedRelativePaths.contains(initial)) {
    return initial;
  }
  final stem = _stemOf(fileName);
  final extension = _extensionOf(fileName);
  var index = 2;
  while (true) {
    final candidate = '$directory${stem}_$index$extension';
    if (!usedRelativePaths.contains(candidate)) {
      return candidate;
    }
    index++;
  }
}

String _stemOf(String fileName) {
  final dot = fileName.lastIndexOf('.');
  if (dot <= 0) {
    return fileName;
  }
  return fileName.substring(0, dot);
}

String _extensionOf(String fileName) {
  final dot = fileName.lastIndexOf('.');
  if (dot <= 0) {
    return '';
  }
  return fileName.substring(dot);
}

String _percentDecodeRepeated(String input) {
  var current = input;
  for (var i = 0; i < 3; i++) {
    final next = _percentDecodeOnce(current);
    if (next == current) {
      return current;
    }
    current = next;
  }
  return current;
}

String _percentDecodeOnce(String input) {
  final buffer = StringBuffer();
  for (var i = 0; i < input.length; i++) {
    final char = input[i];
    if (char == '%' && i + 2 < input.length) {
      final hex = input.substring(i + 1, i + 3);
      final value = int.tryParse(hex, radix: 16);
      if (value == null) {
        buffer.write(char);
        continue;
      }
      buffer.writeCharCode(value);
      i += 2;
    } else {
      buffer.write(char);
    }
  }
  return buffer.toString();
}

const Set<int> _windowsIllegal = {
  0x22, // "
  0x2A, // *
  0x3A, // :
  0x3C, // <
  0x3E, // >
  0x3F, // ?
  0x7C, // |
};

const Set<String> _windowsReserved = {
  'CON',
  'PRN',
  'AUX',
  'NUL',
  'COM1',
  'COM2',
  'COM3',
  'COM4',
  'COM5',
  'COM6',
  'COM7',
  'COM8',
  'COM9',
  'LPT1',
  'LPT2',
  'LPT3',
  'LPT4',
  'LPT5',
  'LPT6',
  'LPT7',
  'LPT8',
  'LPT9',
};
