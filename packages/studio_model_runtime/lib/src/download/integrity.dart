/// Model integrity verification built on the in-tree SHA-256 hasher.
/// Web-safe: this library does not import the dart IO library.
library;

import '../validation.dart';
import 'sha256.dart';

/// Stable machine code for a [ModelIntegrityVerificationResult].
enum ModelIntegrityCode {
  ok,
  sha256Mismatch,
  invalidExpectedSha256,
  invalidActualSha256,
}

extension ModelIntegrityCodeWire on ModelIntegrityCode {
  String get wireCode => switch (this) {
    ModelIntegrityCode.ok => 'OK',
    ModelIntegrityCode.sha256Mismatch => 'SHA256_MISMATCH',
    ModelIntegrityCode.invalidExpectedSha256 => 'INVALID_EXPECTED_SHA256',
    ModelIntegrityCode.invalidActualSha256 => 'INVALID_ACTUAL_SHA256',
  };

  static ModelIntegrityCode fromWire(String code) {
    for (final value in ModelIntegrityCode.values) {
      if (value.wireCode == code || value.name == code) {
        return value;
      }
    }
    throw FormatException('Unknown ModelIntegrityCode: $code');
  }
}

/// Structured outcome of a SHA-256 integrity check.
final class ModelIntegrityVerificationResult {
  const ModelIntegrityVerificationResult({
    required this.isValid,
    required this.expectedSha256,
    required this.actualSha256,
    required this.quarantineRequired,
    required this.code,
    required this.reasonZh,
    required this.reasonEn,
  });

  final bool isValid;
  final String expectedSha256;
  final String actualSha256;
  final bool quarantineRequired;
  final ModelIntegrityCode code;
  final String reasonZh;
  final String reasonEn;

  Map<String, Object?> toJson() => {
    'actualSha256': actualSha256,
    'code': code.wireCode,
    'expectedSha256': expectedSha256,
    'isValid': isValid,
    'quarantineRequired': quarantineRequired,
    'reasonEn': reasonEn,
    'reasonZh': reasonZh,
  };

  factory ModelIntegrityVerificationResult.fromJson(Map<String, Object?> json) {
    return ModelIntegrityVerificationResult(
      isValid: json['isValid'] == true,
      expectedSha256: (json['expectedSha256'] as String?) ?? '',
      actualSha256: (json['actualSha256'] as String?) ?? '',
      quarantineRequired: json['quarantineRequired'] == true,
      code: ModelIntegrityCodeWire.fromWire((json['code'] as String?) ?? 'OK'),
      reasonZh: (json['reasonZh'] as String?) ?? '',
      reasonEn: (json['reasonEn'] as String?) ?? '',
    );
  }
}

/// Compares declared and computed SHA-256 digests. A mismatch always
/// requires quarantine; a malformed expected digest is a hard reject
/// but does not mark already-written bytes as a digest mismatch.
final class ModelIntegrityVerifier {
  const ModelIntegrityVerifier();

  /// Hash [bytes] to a 64-character lowercase hex digest.
  String hashBytes(List<int> bytes) => Sha256Hasher.hashHex(bytes);

  /// Hash [chunks] in order to a 64-character lowercase hex digest.
  String hashChunks(Iterable<List<int>> chunks) =>
      Sha256Hasher.hashChunksHex(chunks);

  /// Strict hex-digest comparison. Both values are normalized to
  /// lowercase; whitespace is rejected.
  ModelIntegrityVerificationResult verifyDigest({
    required String expectedSha256,
    required String actualSha256,
  }) {
    final expected = expectedSha256.trim().toLowerCase();
    final actual = actualSha256.trim().toLowerCase();
    if (expected != expectedSha256 || !sha256LowerHex.hasMatch(expected)) {
      return ModelIntegrityVerificationResult(
        isValid: false,
        expectedSha256: expectedSha256,
        actualSha256: actualSha256,
        quarantineRequired: false,
        code: ModelIntegrityCode.invalidExpectedSha256,
        reasonZh: '期望的 SHA-256 必须是 64 位小写十六进制，当前值非法，拒绝作为通过条件。',
        reasonEn:
            'The expected SHA-256 must be a 64-character lowercase hex digest; '
            'the provided value is rejected.',
      );
    }
    if (actual != actualSha256 || !sha256LowerHex.hasMatch(actual)) {
      return ModelIntegrityVerificationResult(
        isValid: false,
        expectedSha256: expected,
        actualSha256: actualSha256,
        quarantineRequired: true,
        code: ModelIntegrityCode.invalidActualSha256,
        reasonZh: '实际 SHA-256 必须是 64 位小写十六进制，当前值非法，产物必须隔离清理。',
        reasonEn:
            'The actual SHA-256 must be a 64-character lowercase hex digest; '
            'the artifact must be quarantined.',
      );
    }
    if (expected != actual) {
      return ModelIntegrityVerificationResult(
        isValid: false,
        expectedSha256: expected,
        actualSha256: actual,
        quarantineRequired: true,
        code: ModelIntegrityCode.sha256Mismatch,
        reasonZh: 'SHA-256 校验失败：期望 $expected，实际 $actual。损坏产物必须隔离清理，不得标记为可用。',
        reasonEn:
            'SHA-256 mismatch: expected $expected, actual $actual. The '
            'corrupted artifact must be quarantined and must not be marked usable.',
      );
    }
    return ModelIntegrityVerificationResult(
      isValid: true,
      expectedSha256: expected,
      actualSha256: actual,
      quarantineRequired: false,
      code: ModelIntegrityCode.ok,
      reasonZh: 'SHA-256 校验通过（$expected）。',
      reasonEn: 'SHA-256 verification succeeded ($expected).',
    );
  }

  /// Hash [bytes] and compare against [expectedSha256].
  ModelIntegrityVerificationResult verifyBytes({
    required String expectedSha256,
    required List<int> bytes,
  }) {
    return verifyDigest(
      expectedSha256: expectedSha256,
      actualSha256: hashBytes(bytes),
    );
  }

  /// Hash [chunks] in index order and compare against [expectedSha256].
  ModelIntegrityVerificationResult verifyChunks({
    required String expectedSha256,
    required Iterable<List<int>> chunks,
  }) {
    return verifyDigest(
      expectedSha256: expectedSha256,
      actualSha256: hashChunks(chunks),
    );
  }
}
