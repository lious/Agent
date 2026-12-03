/// Unpack verification and deterministic one-click relink planning.
/// Web-safe: this library does not import the dart IO library.
library;

import 'archive_paths.dart';
import 'project_archive_manifest.dart';
import 'sha256.dart';

/// Issue kinds reported while verifying an unpacked archive.
enum ArchiveIssueKind { missing, corrupted, unsafePath, unexpected }

/// Action kinds in a one-click relink plan.
enum RelinkActionKind { ready, needsLocate, needsRepair, rejected }

/// One observed file from the unpack side (hash and/or raw bytes).
final class UnpackedArchiveFile {
  const UnpackedArchiveFile({
    required this.relativePath,
    this.byteLength,
    this.sha256,
    this.bytes,
  });

  final String relativePath;
  final int? byteLength;
  final String? sha256;
  final List<int>? bytes;
}

/// A single missing, corrupted, unsafe, or unexpected path.
final class ArchiveVerificationIssue {
  const ArchiveVerificationIssue({
    required this.kind,
    required this.relativePath,
    required this.message,
    this.expectedSha256,
    this.actualSha256,
    this.expectedByteLength,
    this.actualByteLength,
  });

  final ArchiveIssueKind kind;
  final String relativePath;
  final String message;
  final String? expectedSha256;
  final String? actualSha256;
  final int? expectedByteLength;
  final int? actualByteLength;

  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'relativePath': relativePath,
    'message': message,
    if (expectedSha256 != null) 'expectedSha256': expectedSha256,
    if (actualSha256 != null) 'actualSha256': actualSha256,
    if (expectedByteLength != null) 'expectedByteLength': expectedByteLength,
    if (actualByteLength != null) 'actualByteLength': actualByteLength,
  };

  @override
  bool operator ==(Object other) =>
      other is ArchiveVerificationIssue &&
      other.kind == kind &&
      other.relativePath == relativePath &&
      other.message == message &&
      other.expectedSha256 == expectedSha256 &&
      other.actualSha256 == actualSha256 &&
      other.expectedByteLength == expectedByteLength &&
      other.actualByteLength == actualByteLength;

  @override
  int get hashCode => Object.hash(
    kind,
    relativePath,
    message,
    expectedSha256,
    actualSha256,
    expectedByteLength,
    actualByteLength,
  );
}

/// Result of comparing a manifest with an unpacked file list.
final class ProjectArchiveVerification {
  ProjectArchiveVerification({List<ArchiveVerificationIssue> issues = const []})
    : issues = List.unmodifiable(issues);

  final List<ArchiveVerificationIssue> issues;

  bool get passed => issues.isEmpty;

  List<ArchiveVerificationIssue> ofKind(ArchiveIssueKind kind) => [
    for (final issue in issues)
      if (issue.kind == kind) issue,
  ];

  Map<String, Object?> toJson() => {
    'passed': passed,
    'issues': [for (final issue in issues) issue.toJson()],
  };

  @override
  bool operator ==(Object other) =>
      other is ProjectArchiveVerification &&
      other.passed == passed &&
      other.issues.length == issues.length &&
      _pairsEqual(other.issues, issues);

  @override
  int get hashCode => Object.hash(passed, Object.hashAll(issues));
}

/// One original-path → target-path remapping step.
final class RelinkAction {
  const RelinkAction({
    required this.assetId,
    required this.originalPath,
    required this.targetPath,
    required this.archiveRelativePath,
    required this.kind,
    this.issue,
  });

  final String assetId;
  final String originalPath;
  final String targetPath;
  final String archiveRelativePath;
  final RelinkActionKind kind;
  final String? issue;

  Map<String, Object?> toJson() => {
    'assetId': assetId,
    'originalPath': originalPath,
    'targetPath': targetPath,
    'archiveRelativePath': archiveRelativePath,
    'kind': kind.name,
    if (issue != null) 'issue': issue,
  };

  @override
  bool operator ==(Object other) =>
      other is RelinkAction &&
      other.assetId == assetId &&
      other.originalPath == originalPath &&
      other.targetPath == targetPath &&
      other.archiveRelativePath == archiveRelativePath &&
      other.kind == kind &&
      other.issue == issue;

  @override
  int get hashCode => Object.hash(
    assetId,
    originalPath,
    targetPath,
    archiveRelativePath,
    kind,
    issue,
  );
}

/// Deterministic one-click relink plan for a destination machine.
final class ProjectRelinkPlan {
  ProjectRelinkPlan({
    required this.targetRoot,
    List<RelinkAction> actions = const [],
  }) : actions = List.unmodifiable(actions);

  final String targetRoot;
  final List<RelinkAction> actions;

  List<RelinkAction> ofKind(RelinkActionKind kind) => [
    for (final action in actions)
      if (action.kind == kind) action,
  ];

  Map<String, Object?> toJson() => {
    'targetRoot': targetRoot,
    'actions': [for (final action in actions) action.toJson()],
  };

  @override
  bool operator ==(Object other) =>
      other is ProjectRelinkPlan &&
      other.targetRoot == targetRoot &&
      other.actions.length == actions.length &&
      _pairsEqual(other.actions, actions);

  @override
  int get hashCode => Object.hash(targetRoot, Object.hashAll(actions));
}

/// Verifies unpacked files against a [ProjectArchiveManifest] and builds
/// a one-click relink plan.
final class ProjectArchiveVerifier {
  const ProjectArchiveVerifier();

  /// Compare [manifest] with the files observed after unpacking.
  ///
  /// [unpacked] may supply a SHA-256 digest, raw [UnpackedArchiveFile.bytes],
  /// and/or a byte length. Bytes are hashed when present.
  ProjectArchiveVerification verify({
    required ProjectArchiveManifest manifest,
    required Iterable<UnpackedArchiveFile> unpacked,
  }) {
    final declared = _declaredEntries(manifest);
    final observed = <String, _ObservedFile>{};
    final issues = <ArchiveVerificationIssue>[];

    for (final file in unpacked) {
      if (isUnsafeRelativePath(file.relativePath)) {
        issues.add(
          ArchiveVerificationIssue(
            kind: ArchiveIssueKind.unsafePath,
            relativePath: file.relativePath,
            message: 'Unpacked path is unsafe or escapes the archive root.',
          ),
        );
        continue;
      }
      final observedFile = _observe(file);
      final existing = observed[file.relativePath];
      if (existing != null) {
        issues.add(
          ArchiveVerificationIssue(
            kind: ArchiveIssueKind.unexpected,
            relativePath: file.relativePath,
            message: 'Duplicate unpacked path.',
            actualSha256: observedFile.sha256,
            actualByteLength: observedFile.byteLength,
          ),
        );
        continue;
      }
      observed[file.relativePath] = observedFile;
    }

    for (final entry in declared) {
      if (isUnsafeRelativePath(entry.relativePath)) {
        issues.add(
          ArchiveVerificationIssue(
            kind: ArchiveIssueKind.unsafePath,
            relativePath: entry.relativePath,
            message: 'Manifest path is unsafe or escapes the archive root.',
            expectedSha256: entry.sha256,
            expectedByteLength: entry.byteLength,
          ),
        );
        continue;
      }
      final found = observed.remove(entry.relativePath);
      if (found == null) {
        issues.add(
          ArchiveVerificationIssue(
            kind: ArchiveIssueKind.missing,
            relativePath: entry.relativePath,
            message: 'Declared archive file is missing.',
            expectedSha256: entry.sha256,
            expectedByteLength: entry.byteLength,
          ),
        );
        continue;
      }
      final shaMismatch = found.sha256 != null && found.sha256 != entry.sha256;
      final sizeMismatch =
          found.byteLength != null && found.byteLength != entry.byteLength;
      if (shaMismatch || sizeMismatch) {
        issues.add(
          ArchiveVerificationIssue(
            kind: ArchiveIssueKind.corrupted,
            relativePath: entry.relativePath,
            message: shaMismatch
                ? 'SHA-256 does not match the integrity table.'
                : 'Byte length does not match the integrity table.',
            expectedSha256: entry.sha256,
            actualSha256: found.sha256,
            expectedByteLength: entry.byteLength,
            actualByteLength: found.byteLength,
          ),
        );
      }
    }

    final unexpected = observed.keys.toList()..sort();
    for (final path in unexpected) {
      final found = observed[path]!;
      issues.add(
        ArchiveVerificationIssue(
          kind: ArchiveIssueKind.unexpected,
          relativePath: path,
          message: 'Unpacked file is not declared in the manifest.',
          actualSha256: found.sha256,
          actualByteLength: found.byteLength,
        ),
      );
    }

    issues.sort(_compareIssues);
    return ProjectArchiveVerification(issues: issues);
  }

  /// Build a deterministic original-path → destination-path relink plan.
  ///
  /// Ready files can be remapped automatically; missing files need to be
  /// located; corrupted files need to be retransmitted or repaired.
  ProjectRelinkPlan buildRelinkPlan({
    required ProjectArchiveManifest manifest,
    required ProjectArchiveVerification verification,
    required String targetRoot,
  }) {
    final issuesByPath = <String, List<ArchiveVerificationIssue>>{};
    for (final issue in verification.issues) {
      issuesByPath.putIfAbsent(issue.relativePath, () => []).add(issue);
    }

    final actions = <RelinkAction>[
      for (final asset in manifest.assets)
        _actionFor(
          asset: asset,
          targetRoot: targetRoot,
          issues: issuesByPath[asset.archiveRelativePath] ?? const [],
        ),
    ]..sort(_compareActions);

    return ProjectRelinkPlan(targetRoot: targetRoot, actions: actions);
  }

  /// Verify then immediately build the relink plan.
  ProjectRelinkPlan verifyAndPlan({
    required ProjectArchiveManifest manifest,
    required Iterable<UnpackedArchiveFile> unpacked,
    required String targetRoot,
  }) {
    final verification = verify(manifest: manifest, unpacked: unpacked);
    return buildRelinkPlan(
      manifest: manifest,
      verification: verification,
      targetRoot: targetRoot,
    );
  }
}

class _ObservedFile {
  const _ObservedFile({this.byteLength, this.sha256});

  final int? byteLength;
  final String? sha256;
}

List<ArchiveIntegrityEntry> _declaredEntries(ProjectArchiveManifest manifest) {
  final byPath = <String, ArchiveIntegrityEntry>{};
  for (final entry in manifest.integrityTable) {
    byPath[entry.relativePath] = entry;
  }
  for (final asset in manifest.assets) {
    byPath.putIfAbsent(
      asset.archiveRelativePath,
      () => ArchiveIntegrityEntry(
        relativePath: asset.archiveRelativePath,
        sha256: asset.sha256,
        byteLength: asset.byteLength,
      ),
    );
  }
  final entries = byPath.values.toList()
    ..sort((a, b) => a.relativePath.compareTo(b.relativePath));
  return entries;
}

_ObservedFile _observe(UnpackedArchiveFile file) {
  String? digest = file.sha256 == null ? null : normalizeSha256(file.sha256!);
  var length = file.byteLength;
  if (file.bytes != null) {
    final hashed = sha256Hex(file.bytes!);
    if (digest != null && digest != hashed) {
      // Prefer the content hash: a stale declared digest still corrupts.
      digest = hashed;
    } else {
      digest = hashed;
    }
    length ??= file.bytes!.length;
  }
  return _ObservedFile(byteLength: length, sha256: digest);
}

RelinkAction _actionFor({
  required ProjectArchiveAsset asset,
  required String targetRoot,
  required List<ArchiveVerificationIssue> issues,
}) {
  final unsafeDeclared = isUnsafeRelativePath(asset.archiveRelativePath);
  final unsafeIssue = issues.any(
    (issue) => issue.kind == ArchiveIssueKind.unsafePath,
  );
  if (unsafeDeclared || unsafeIssue) {
    return RelinkAction(
      assetId: asset.assetId,
      originalPath: asset.originalPath,
      targetPath: '',
      archiveRelativePath: asset.archiveRelativePath,
      kind: RelinkActionKind.rejected,
      issue: 'unsafePath',
    );
  }

  final targetPath = joinTargetRoot(targetRoot, asset.archiveRelativePath);
  final hasMissing = issues.any(
    (issue) => issue.kind == ArchiveIssueKind.missing,
  );
  final hasCorrupted = issues.any(
    (issue) => issue.kind == ArchiveIssueKind.corrupted,
  );
  if (hasMissing) {
    return RelinkAction(
      assetId: asset.assetId,
      originalPath: asset.originalPath,
      targetPath: targetPath,
      archiveRelativePath: asset.archiveRelativePath,
      kind: RelinkActionKind.needsLocate,
      issue: 'missing',
    );
  }
  if (hasCorrupted) {
    return RelinkAction(
      assetId: asset.assetId,
      originalPath: asset.originalPath,
      targetPath: targetPath,
      archiveRelativePath: asset.archiveRelativePath,
      kind: RelinkActionKind.needsRepair,
      issue: 'corrupted',
    );
  }
  return RelinkAction(
    assetId: asset.assetId,
    originalPath: asset.originalPath,
    targetPath: targetPath,
    archiveRelativePath: asset.archiveRelativePath,
    kind: RelinkActionKind.ready,
  );
}

int _compareIssues(ArchiveVerificationIssue a, ArchiveVerificationIssue b) {
  final kind = a.kind.index.compareTo(b.kind.index);
  if (kind != 0) {
    return kind;
  }
  return a.relativePath.compareTo(b.relativePath);
}

int _compareActions(RelinkAction a, RelinkAction b) {
  final original = a.originalPath.compareTo(b.originalPath);
  if (original != 0) {
    return original;
  }
  final relative = a.archiveRelativePath.compareTo(b.archiveRelativePath);
  if (relative != 0) {
    return relative;
  }
  return a.assetId.compareTo(b.assetId);
}

bool _pairsEqual<T>(List<T> a, List<T> b) {
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}
