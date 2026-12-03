/// Structured manifest validation issues.
/// Web-safe: this library does not import the dart IO library.
library;

/// One deterministic rejection reason for a manifest or variant.
final class ManifestValidationIssue {
  const ManifestValidationIssue({
    required this.code,
    required this.path,
    required this.messageZh,
    required this.messageEn,
  });

  /// Stable machine code such as `MISSING_SHA256`.
  final String code;

  /// JSON-pointer style path, e.g. `/variants/0/sha256`.
  final String path;

  final String messageZh;
  final String messageEn;

  Map<String, Object?> toJson() => {
        'code': code,
        'messageEn': messageEn,
        'messageZh': messageZh,
        'path': path,
      };

  @override
  bool operator ==(Object other) =>
      other is ManifestValidationIssue &&
      other.code == code &&
      other.path == path &&
      other.messageZh == messageZh &&
      other.messageEn == messageEn;

  @override
  int get hashCode => Object.hash(code, path, messageZh, messageEn);

  @override
  String toString() => 'ManifestValidationIssue($code, $path)';
}

/// Thrown when a caller asked for a strict, already-valid manifest.
final class ManifestValidationException implements Exception {
  ManifestValidationException(List<ManifestValidationIssue> issues)
      : issues = List<ManifestValidationIssue>.unmodifiable(issues);

  final List<ManifestValidationIssue> issues;

  @override
  String toString() {
    final codes = issues.map((issue) => issue.code).join(', ');
    return 'ManifestValidationException: $codes';
  }
}

/// 64-character lowercase hexadecimal SHA-256 digest.
final RegExp sha256LowerHex = RegExp(r'^[0-9a-f]{64}$');
