import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:json_canonicalizer/json_canonicalizer.dart';

import 'caption.dart';
import 'caption_sidecar_delivery_manifest.dart';
import 'caption_sidecar_delivery_package.dart';

final RegExp _captionEnvelopeSha256Pattern = RegExp(r'^[0-9a-f]{64}$');

/// Self-contained, canonicalized UTF-8 JSON delivery envelope for a verified
/// [CaptionSidecarDeliveryPackage].
class CaptionSidecarDeliveryEnvelope {
  CaptionSidecarDeliveryEnvelope({
    required this.package,
    required this.envelopeJson,
    required this.envelopeByteLength,
    required this.envelopeSha256,
  });

  static const String schemaId = 'studio.captionSidecarDeliveryEnvelope.v1';

  final CaptionSidecarDeliveryPackage package;
  final String envelopeJson;
  final int envelopeByteLength;
  final String envelopeSha256;

  bool get neverBurnsInCaptions => true;
  bool get arbitraryAssLosslessClaimed => false;
  bool get asrNeverOverwritesManual => true;
  bool get verifiedOnLinuxOnly => true;
}

/// Encodes a verified [CaptionSidecarDeliveryPackage] into a canonicalized,
/// self-contained UTF-8 JSON delivery envelope.
///
/// Fails closed with [ArgumentError] if [package] fails
/// [verifyCaptionSidecarDeliveryPackage].
CaptionSidecarDeliveryEnvelope encodeCaptionSidecarDeliveryEnvelope(
  CaptionSidecarDeliveryPackage package,
) {
  final verification = verifyCaptionSidecarDeliveryPackage(package);
  if (!verification.valid) {
    throw ArgumentError.value(
      verification.mismatchReasons,
      'package',
      'Cannot encode invalid or tampered delivery package: ${verification.mismatchReasons.join(", ")}',
    );
  }

  final payload = <String, Object?>{
    'schema': CaptionSidecarDeliveryEnvelope.schemaId,
    'deliveryLabel': package.deliveryLabel,
    'baseFileName': package.baseFileName,
    'manifestSha256': package.manifestSha256,
    'sourceReadinessSha256': package.sourceReadinessSha256,
    'packageSha256': package.packageSha256,
    'includedFiles': [
      for (final file in package.includedFiles)
        <String, Object?>{
          'format': file.format.name,
          'fileName': file.fileName,
          'verdict': file.verdict.name,
          'content': file.content,
          'byteLength': file.byteLength,
          'contentSha256': file.contentSha256,
          'warningCodes': file.warningCodes,
        },
    ],
    'excludedFormats': [
      for (final excluded in package.excludedFormats) excluded.toJson(),
    ],
    'honesty': const <String, Object?>{
      'neverBurnsInCaptions': true,
      'arbitraryAssLosslessClaimed': false,
      'asrNeverOverwritesManual': true,
      'verifiedOnLinuxOnly': true,
    },
  };

  final envelopeJson = canonicalize(payload);
  final bytes = utf8.encode(envelopeJson);
  final envelopeSha256 = sha256.convert(bytes).toString();

  return CaptionSidecarDeliveryEnvelope(
    package: package,
    envelopeJson: envelopeJson,
    envelopeByteLength: bytes.length,
    envelopeSha256: envelopeSha256,
  );
}

String _requireStringField(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value is! String) {
    throw ArgumentError('Envelope field "$key" must be a String');
  }
  return value;
}

int _requireIntField(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value is! int) {
    throw ArgumentError('Envelope field "$key" must be an int');
  }
  return value;
}

List<String> _requireStringListField(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value is! List) {
    throw ArgumentError('Envelope field "$key" must be a List<String>');
  }
  final out = <String>[];
  for (final item in value) {
    if (item is! String) {
      throw ArgumentError('Envelope field "$key" contains non-String item');
    }
    out.add(item);
  }
  return out;
}

CaptionFormat _parseCaptionFormat(String name) {
  for (final value in CaptionFormat.values) {
    if (value.name == name) {
      return value;
    }
  }
  throw ArgumentError('Unknown CaptionFormat "$name"');
}

CaptionSidecarDeliveryVerdict _parseVerdict(String name) {
  for (final value in CaptionSidecarDeliveryVerdict.values) {
    if (value.name == name) {
      return value;
    }
  }
  throw ArgumentError('Unknown CaptionSidecarDeliveryVerdict "$name"');
}

void _verifyHonestyMap(Object? rawHonesty) {
  if (rawHonesty is! Map) {
    throw ArgumentError('Envelope field "honesty" must be an object');
  }
  final honesty = Map<String, Object?>.from(rawHonesty);
  if (honesty['neverBurnsInCaptions'] != true ||
      honesty['arbitraryAssLosslessClaimed'] != false ||
      honesty['asrNeverOverwritesManual'] != true ||
      honesty['verifiedOnLinuxOnly'] != true) {
    throw ArgumentError('Envelope honesty invariants forged or incomplete');
  }
}

/// Decodes and verifies a canonicalized sidecar delivery envelope JSON string.
///
/// Fails closed with [ArgumentError] on malformed JSON, wrong schema, forged
/// honesty flags, mismatched [expectedEnvelopeSha256] or
/// [expectedManifestSha256], or any [verifyCaptionSidecarDeliveryPackage]
/// integrity violation.
CaptionSidecarDeliveryEnvelope decodeAndVerifyCaptionSidecarDeliveryEnvelope(
  String envelopeJson, {
  String? expectedEnvelopeSha256,
  String? expectedManifestSha256,
}) {
  final bytes = utf8.encode(envelopeJson);
  final actualEnvelopeSha256 = sha256.convert(bytes).toString();

  if (expectedEnvelopeSha256 != null) {
    if (!_captionEnvelopeSha256Pattern.hasMatch(expectedEnvelopeSha256)) {
      throw ArgumentError.value(
        expectedEnvelopeSha256,
        'expectedEnvelopeSha256',
        'Must be a 64-hex lowercase SHA-256 digest',
      );
    }
    if (actualEnvelopeSha256 != expectedEnvelopeSha256) {
      throw ArgumentError(
        'Envelope SHA-256 mismatch: expected $expectedEnvelopeSha256, got $actualEnvelopeSha256',
      );
    }
  }

  final Object? decoded;
  try {
    decoded = jsonDecode(envelopeJson);
  } on FormatException catch (error) {
    throw ArgumentError('Malformed envelope JSON: ${error.message}');
  }

  if (decoded is! Map) {
    throw ArgumentError('Envelope JSON root must be an object');
  }
  final root = Map<String, Object?>.from(decoded);

  final schema = _requireStringField(root, 'schema');
  if (schema != CaptionSidecarDeliveryEnvelope.schemaId) {
    throw ArgumentError(
      'Unexpected envelope schema "$schema" (expected "${CaptionSidecarDeliveryEnvelope.schemaId}")',
    );
  }

  _verifyHonestyMap(root['honesty']);

  final deliveryLabel = _requireStringField(root, 'deliveryLabel');
  final baseFileName = _requireStringField(root, 'baseFileName');
  final manifestSha256 = _requireStringField(root, 'manifestSha256');
  final sourceReadinessSha256 = _requireStringField(
    root,
    'sourceReadinessSha256',
  );
  final packageSha256 = _requireStringField(root, 'packageSha256');

  if (expectedManifestSha256 != null) {
    if (!_captionEnvelopeSha256Pattern.hasMatch(expectedManifestSha256)) {
      throw ArgumentError.value(
        expectedManifestSha256,
        'expectedManifestSha256',
        'Must be a 64-hex lowercase SHA-256 digest',
      );
    }
    if (manifestSha256 != expectedManifestSha256) {
      throw ArgumentError(
        'Envelope manifestSha256 mismatch: expected $expectedManifestSha256, got $manifestSha256',
      );
    }
  }

  final rawIncluded = root['includedFiles'];
  if (rawIncluded is! List) {
    throw ArgumentError('Envelope field "includedFiles" must be a List');
  }
  final includedFiles = <CaptionSidecarPackagedFile>[];
  for (final item in rawIncluded) {
    if (item is! Map) {
      throw ArgumentError('Each includedFiles entry must be an object');
    }
    final fileMap = Map<String, Object?>.from(item);
    includedFiles.add(
      CaptionSidecarPackagedFile(
        format: _parseCaptionFormat(_requireStringField(fileMap, 'format')),
        fileName: _requireStringField(fileMap, 'fileName'),
        verdict: _parseVerdict(_requireStringField(fileMap, 'verdict')),
        content: _requireStringField(fileMap, 'content'),
        byteLength: _requireIntField(fileMap, 'byteLength'),
        contentSha256: _requireStringField(fileMap, 'contentSha256'),
        warningCodes: _requireStringListField(fileMap, 'warningCodes'),
      ),
    );
  }

  final rawExcluded = root['excludedFormats'];
  if (rawExcluded is! List) {
    throw ArgumentError('Envelope field "excludedFormats" must be a List');
  }
  final excludedFormats = <CaptionSidecarExcludedFormat>[];
  for (final item in rawExcluded) {
    if (item is! Map) {
      throw ArgumentError('Each excludedFormats entry must be an object');
    }
    final excludedMap = Map<String, Object?>.from(item);
    excludedFormats.add(
      CaptionSidecarExcludedFormat(
        format: _parseCaptionFormat(
          _requireStringField(excludedMap, 'format'),
        ),
        blockingIssues: _requireStringListField(excludedMap, 'blockingIssues'),
      ),
    );
  }

  final package = CaptionSidecarDeliveryPackage(
    deliveryLabel: deliveryLabel,
    baseFileName: baseFileName,
    manifestSha256: manifestSha256,
    sourceReadinessSha256: sourceReadinessSha256,
    includedFiles: includedFiles,
    excludedFormats: excludedFormats,
    packageSha256: packageSha256,
  );

  final verification = verifyCaptionSidecarDeliveryPackage(package);
  if (!verification.valid) {
    throw ArgumentError(
      'Decoded delivery package failed integrity verification: ${verification.mismatchReasons.join(", ")}',
    );
  }

  return CaptionSidecarDeliveryEnvelope(
    package: package,
    envelopeJson: envelopeJson,
    envelopeByteLength: bytes.length,
    envelopeSha256: actualEnvelopeSha256,
  );
}
