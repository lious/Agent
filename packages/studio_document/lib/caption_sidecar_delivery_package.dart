import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:json_canonicalizer/json_canonicalizer.dart';

import 'caption.dart';
import 'caption_sidecar_bundle.dart';
import 'caption_sidecar_delivery_manifest.dart';

final RegExp _captionPackageSha256Pattern = RegExp(r'^[0-9a-f]{64}$');
final RegExp _captionPackageBaseNamePattern = RegExp(r'^[A-Za-z0-9._-]+$');

const List<CaptionFormat> _canonicalCaptionPackageFormatOrder = <CaptionFormat>[
  CaptionFormat.srt,
  CaptionFormat.vtt,
  CaptionFormat.ass,
];

bool _isSafeCaptionPackageBaseName(String value) {
  if (value.isEmpty || value != value.trim()) {
    return false;
  }
  if (value == '.' || value == '..' || value.contains('..')) {
    return false;
  }
  if (value.contains('/') || value.contains(r'\')) {
    return false;
  }
  return _captionPackageBaseNamePattern.hasMatch(value);
}

int _formatOrderIndex(CaptionFormat format) {
  return _canonicalCaptionPackageFormatOrder.indexOf(format);
}

/// One deliverable caption sidecar file packaged with UTF-8 byte length and SHA-256 digest.
class CaptionSidecarPackagedFile {
  CaptionSidecarPackagedFile({
    required this.format,
    required this.fileName,
    required this.verdict,
    required this.content,
    required this.byteLength,
    required this.contentSha256,
    required List<String> warningCodes,
  }) : warningCodes = List<String>.unmodifiable(warningCodes);

  final CaptionFormat format;
  final String fileName;
  final CaptionSidecarDeliveryVerdict verdict;
  final String content;
  final int byteLength;
  final String contentSha256;
  final List<String> warningCodes;

  Map<String, Object?> toJson() => <String, Object?>{
    'format': format.name,
    'fileName': fileName,
    'verdict': verdict.name,
    'byteLength': byteLength,
    'contentSha256': contentSha256,
    'warningCodes': warningCodes,
  };
}

/// A non-deliverable format explicitly excluded from a delivery package with its blocking reasons.
class CaptionSidecarExcludedFormat {
  CaptionSidecarExcludedFormat({
    required this.format,
    required List<String> blockingIssues,
  }) : blockingIssues = List<String>.unmodifiable(blockingIssues);

  final CaptionFormat format;
  final List<String> blockingIssues;

  Map<String, Object?> toJson() => <String, Object?>{
    'format': format.name,
    'blockingIssues': blockingIssues,
  };
}

/// Pure-Dart Web-safe sidecar delivery package gated by Batch 15 manifest.
///
/// Honesty invariants are immutable: sidecars are never burned into MP4 or
/// preview frames, arbitrary ASS lossless roundtrip is never claimed, ASR
/// never overwrites manual edits, and verification is limited to cloud Linux.
class CaptionSidecarDeliveryPackage {
  CaptionSidecarDeliveryPackage({
    required this.deliveryLabel,
    required this.baseFileName,
    required this.manifestSha256,
    required this.sourceReadinessSha256,
    required List<CaptionSidecarPackagedFile> includedFiles,
    required List<CaptionSidecarExcludedFormat> excludedFormats,
    required this.packageSha256,
  }) : includedFiles = List<CaptionSidecarPackagedFile>.unmodifiable(
         includedFiles,
       ),
       excludedFormats = List<CaptionSidecarExcludedFormat>.unmodifiable(
         excludedFormats,
       );

  static const String schemaId = 'studio.captionSidecarDeliveryPackage.v1';

  final String deliveryLabel;
  final String baseFileName;
  final String manifestSha256;
  final String sourceReadinessSha256;
  final List<CaptionSidecarPackagedFile> includedFiles;
  final List<CaptionSidecarExcludedFormat> excludedFormats;
  final String packageSha256;

  bool get neverBurnsInCaptions => true;
  bool get arbitraryAssLosslessClaimed => false;
  bool get asrNeverOverwritesManual => true;
  bool get verifiedOnLinuxOnly => true;

  Map<String, Object?> toJson() => <String, Object?>{
    'schema': schemaId,
    'deliveryLabel': deliveryLabel,
    'baseFileName': baseFileName,
    'manifestSha256': manifestSha256,
    'sourceReadinessSha256': sourceReadinessSha256,
    'includedFiles': [for (final file in includedFiles) file.toJson()],
    'excludedFormats': [for (final excluded in excludedFormats) excluded.toJson()],
    'packageSha256': packageSha256,
    'honesty': <String, Object?>{
      'neverBurnsInCaptions': neverBurnsInCaptions,
      'arbitraryAssLosslessClaimed': arbitraryAssLosslessClaimed,
      'asrNeverOverwritesManual': asrNeverOverwritesManual,
      'verifiedOnLinuxOnly': verifiedOnLinuxOnly,
    },
  };
}

/// Result of side-effect-free integrity verification for [CaptionSidecarDeliveryPackage].
class CaptionSidecarPackageVerificationResult {
  CaptionSidecarPackageVerificationResult({
    required this.valid,
    required List<String> mismatchReasons,
    required this.expectedPackageSha256,
    required this.actualPackageSha256,
  }) : mismatchReasons = List<String>.unmodifiable(mismatchReasons);

  static const String schemaId = 'studio.captionSidecarPackageVerification.v1';

  final bool valid;
  final List<String> mismatchReasons;
  final String expectedPackageSha256;
  final String actualPackageSha256;

  Map<String, Object?> toJson() => <String, Object?>{
    'schema': schemaId,
    'valid': valid,
    'mismatchReasons': mismatchReasons,
    'expectedPackageSha256': expectedPackageSha256,
    'actualPackageSha256': actualPackageSha256,
  };
}

String _computeCaptionDeliveryPackageSha256({
  required String deliveryLabel,
  required String baseFileName,
  required String manifestSha256,
  required String sourceReadinessSha256,
  required List<Map<String, Object?>> includedFilePayload,
  required List<CaptionSidecarExcludedFormat> excludedFormats,
}) {
  final payload = <String, Object?>{
    'schema': CaptionSidecarDeliveryPackage.schemaId,
    'deliveryLabel': deliveryLabel,
    'baseFileName': baseFileName,
    'manifestSha256': manifestSha256,
    'sourceReadinessSha256': sourceReadinessSha256,
    'includedFiles': includedFilePayload,
    'excludedFormats': [for (final excluded in excludedFormats) excluded.toJson()],
    'honesty': const <String, Object?>{
      'neverBurnsInCaptions': true,
      'arbitraryAssLosslessClaimed': false,
      'asrNeverOverwritesManual': true,
      'verifiedOnLinuxOnly': true,
    },
  };
  final canonicalJson = canonicalize(payload);
  return sha256.convert(utf8.encode(canonicalJson)).toString();
}

/// Assembles a deterministic, pure-Dart sidecar delivery package gated by [manifest].
///
/// Only formats marked `deliverable == true` in [manifest] are included, in
/// canonical `[srt, vtt, ass]` order. Non-deliverable formats are recorded in
/// `excludedFormats` without leaking their content. Fails closed with
/// [ArgumentError] if [baseFileName] is unsafe, if [manifest] has no
/// deliverable formats or an invalid digest, or if any deliverable format lacks
/// an exported sidecar in [bundle].
CaptionSidecarDeliveryPackage assembleCaptionSidecarDeliveryPackage({
  required String baseFileName,
  required CaptionSidecarDeliveryManifest manifest,
  required CaptionSidecarBundleResult bundle,
}) {
  if (!_isSafeCaptionPackageBaseName(baseFileName)) {
    throw ArgumentError.value(
      baseFileName,
      'baseFileName',
      'Must be a non-empty safe filename stem matching [A-Za-z0-9._-]+ without path traversal',
    );
  }
  final manifestSha256 = manifest.manifestSha256;
  if (manifestSha256 == null ||
      !_captionPackageSha256Pattern.hasMatch(manifestSha256)) {
    throw ArgumentError.value(
      manifestSha256,
      'manifest.manifestSha256',
      'Manifest must have a valid 64-hex manifestSha256 (all-blocked manifests cannot be packaged)',
    );
  }
  if (!_captionPackageSha256Pattern.hasMatch(manifest.sourceReadinessSha256)) {
    throw ArgumentError.value(
      manifest.sourceReadinessSha256,
      'manifest.sourceReadinessSha256',
      'Manifest must have a valid 64-hex sourceReadinessSha256',
    );
  }
  if (manifest.deliverableFormats.isEmpty) {
    throw ArgumentError.value(
      manifest.deliverableFormats,
      'manifest.deliverableFormats',
      'At least one deliverable format is required to assemble a delivery package',
    );
  }

  final manifestByFormat = <CaptionFormat, CaptionSidecarDeliveryEntry>{};
  for (final entry in manifest.entries) {
    if (manifestByFormat.containsKey(entry.format)) {
      throw ArgumentError.value(
        entry.format,
        'manifest.entries',
        'Duplicate format entry in manifest: ${entry.format.name}',
      );
    }
    manifestByFormat[entry.format] = entry;
  }

  final includedFiles = <CaptionSidecarPackagedFile>[];
  final excludedFormats = <CaptionSidecarExcludedFormat>[];

  for (final format in _canonicalCaptionPackageFormatOrder) {
    final entry = manifestByFormat[format];
    if (entry == null) {
      continue;
    }
    if (entry.deliverable &&
        entry.verdict != CaptionSidecarDeliveryVerdict.blocked) {
      final bundleEntry = bundle.entries[format];
      final export = bundleEntry?.export;
      if (export == null) {
        throw ArgumentError.value(
          format.name,
          'bundle.entries',
          'Missing exported sidecar content for deliverable format ${format.name}',
        );
      }
      final bytes = utf8.encode(export.text);
      final digest = sha256.convert(bytes).toString();
      final mergedWarnings = <String>{
        ...entry.warningCodes,
        ...export.warnings,
      }.toList()..sort();

      includedFiles.add(
        CaptionSidecarPackagedFile(
          format: format,
          fileName: '$baseFileName.${format.name}',
          verdict: entry.verdict,
          content: export.text,
          byteLength: bytes.length,
          contentSha256: digest,
          warningCodes: mergedWarnings,
        ),
      );
    } else {
      excludedFormats.add(
        CaptionSidecarExcludedFormat(
          format: format,
          blockingIssues: entry.blockingIssues,
        ),
      );
    }
  }

  if (includedFiles.isEmpty) {
    throw ArgumentError(
      'No deliverable files resolved from manifest entries',
    );
  }

  final packageSha256 = _computeCaptionDeliveryPackageSha256(
    deliveryLabel: manifest.deliveryLabel,
    baseFileName: baseFileName,
    manifestSha256: manifestSha256,
    sourceReadinessSha256: manifest.sourceReadinessSha256,
    includedFilePayload: [for (final file in includedFiles) file.toJson()],
    excludedFormats: excludedFormats,
  );

  return CaptionSidecarDeliveryPackage(
    deliveryLabel: manifest.deliveryLabel,
    baseFileName: baseFileName,
    manifestSha256: manifestSha256,
    sourceReadinessSha256: manifest.sourceReadinessSha256,
    includedFiles: includedFiles,
    excludedFormats: excludedFormats,
    packageSha256: packageSha256,
  );
}

/// Side-effect-free integrity verification for [package].
CaptionSidecarPackageVerificationResult verifyCaptionSidecarDeliveryPackage(
  CaptionSidecarDeliveryPackage package,
) {
  final mismatchReasons = <String>[];

  if (!_isSafeCaptionPackageBaseName(package.baseFileName)) {
    mismatchReasons.add('INVALID_BASE_FILE_NAME');
  }
  if (!_captionPackageSha256Pattern.hasMatch(package.manifestSha256)) {
    mismatchReasons.add('INVALID_MANIFEST_SHA256');
  }
  if (!_captionPackageSha256Pattern.hasMatch(package.sourceReadinessSha256)) {
    mismatchReasons.add('INVALID_SOURCE_READINESS_SHA256');
  }
  if (package.includedFiles.isEmpty) {
    mismatchReasons.add('INCLUDED_FILES_EMPTY');
  }

  final seenFormats = <CaptionFormat>{};
  var lastFormatIndex = -1;
  final recomputedFilePayloads = <Map<String, Object?>>[];

  for (final file in package.includedFiles) {
    final fmtName = file.format.name;
    final currentIndex = _formatOrderIndex(file.format);
    if (!seenFormats.add(file.format) || currentIndex <= lastFormatIndex) {
      if (!mismatchReasons.contains('INVALID_FORMAT_ORDER_OR_DUPLICATE')) {
        mismatchReasons.add('INVALID_FORMAT_ORDER_OR_DUPLICATE');
      }
    }
    lastFormatIndex = currentIndex;

    if (file.verdict == CaptionSidecarDeliveryVerdict.blocked) {
      mismatchReasons.add('BLOCKED_VERDICT_INCLUDED:$fmtName');
    }
    final expectedFileName = '${package.baseFileName}.$fmtName';
    if (file.fileName != expectedFileName) {
      mismatchReasons.add('INVALID_FILE_NAME:$fmtName');
    }

    final actualBytes = utf8.encode(file.content);
    final actualSha256 = sha256.convert(actualBytes).toString();
    if (actualBytes.length != file.byteLength) {
      mismatchReasons.add('FILE_BYTE_LENGTH_MISMATCH:$fmtName');
    }
    if (actualSha256 != file.contentSha256) {
      mismatchReasons.add('FILE_SHA256_MISMATCH:$fmtName');
    }

    recomputedFilePayloads.add(<String, Object?>{
      'format': fmtName,
      'fileName': file.fileName,
      'verdict': file.verdict.name,
      'byteLength': actualBytes.length,
      'contentSha256': actualSha256,
      'warningCodes': file.warningCodes,
    });
  }

  final expectedPackageSha256 = _computeCaptionDeliveryPackageSha256(
    deliveryLabel: package.deliveryLabel,
    baseFileName: package.baseFileName,
    manifestSha256: package.manifestSha256,
    sourceReadinessSha256: package.sourceReadinessSha256,
    includedFilePayload: recomputedFilePayloads,
    excludedFormats: package.excludedFormats,
  );

  if (expectedPackageSha256 != package.packageSha256) {
    mismatchReasons.add('PACKAGE_SHA256_MISMATCH');
  }

  return CaptionSidecarPackageVerificationResult(
    valid: mismatchReasons.isEmpty,
    mismatchReasons: mismatchReasons,
    expectedPackageSha256: expectedPackageSha256,
    actualPackageSha256: package.packageSha256,
  );
}
