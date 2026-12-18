import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:json_canonicalizer/json_canonicalizer.dart';

import 'caption.dart';
import 'caption_sidecar_delivery_envelope.dart';
import 'caption_sidecar_delivery_package.dart';

/// Per-format read-only diff between two verified sidecar delivery snapshots.
class CaptionSidecarFormatDiff {
  CaptionSidecarFormatDiff({
    required this.format,
    required this.baselineContentSha256,
    required this.candidateContentSha256,
    required this.baselineByteLength,
    required this.candidateByteLength,
    required List<String> addedWarningCodes,
    required List<String> removedWarningCodes,
    required this.contentChanged,
  }) : addedWarningCodes = List<String>.unmodifiable(addedWarningCodes),
       removedWarningCodes = List<String>.unmodifiable(removedWarningCodes);

  final CaptionFormat format;
  final String? baselineContentSha256;
  final String? candidateContentSha256;
  final int? baselineByteLength;
  final int? candidateByteLength;
  final List<String> addedWarningCodes;
  final List<String> removedWarningCodes;
  final bool contentChanged;

  Map<String, Object?> toJson() => <String, Object?>{
    'format': format.name,
    'baselineContentSha256': baselineContentSha256,
    'candidateContentSha256': candidateContentSha256,
    'baselineByteLength': baselineByteLength,
    'candidateByteLength': candidateByteLength,
    'addedWarningCodes': addedWarningCodes,
    'removedWarningCodes': removedWarningCodes,
    'contentChanged': contentChanged,
  };
}

/// Deterministic, canonicalized read-only diff report comparing two verified
/// [CaptionSidecarDeliveryPackage] or [CaptionSidecarDeliveryEnvelope] snapshots.
class CaptionSidecarDeliveryDiffReport {
  CaptionSidecarDeliveryDiffReport({
    required this.baselinePackageSha256,
    required this.candidatePackageSha256,
    required this.baselineManifestSha256,
    required this.candidateManifestSha256,
    required this.identical,
    required this.isRegressionFree,
    required List<CaptionFormat> addedFormats,
    required List<CaptionFormat> removedFormats,
    required List<CaptionFormat> contentChangedFormats,
    required List<CaptionFormat> unchangedFormats,
    required List<CaptionFormat> newlyBlockedFormats,
    required List<CaptionFormat> unblockedFormats,
    required List<CaptionFormat> stillBlockedFormats,
    required List<CaptionSidecarFormatDiff> formatDiffs,
    required this.diffJson,
    required this.diffSha256,
  }) : addedFormats = List<CaptionFormat>.unmodifiable(addedFormats),
       removedFormats = List<CaptionFormat>.unmodifiable(removedFormats),
       contentChangedFormats = List<CaptionFormat>.unmodifiable(
         contentChangedFormats,
       ),
       unchangedFormats = List<CaptionFormat>.unmodifiable(unchangedFormats),
       newlyBlockedFormats = List<CaptionFormat>.unmodifiable(
         newlyBlockedFormats,
       ),
       unblockedFormats = List<CaptionFormat>.unmodifiable(unblockedFormats),
       stillBlockedFormats = List<CaptionFormat>.unmodifiable(
         stillBlockedFormats,
       ),
       formatDiffs = List<CaptionSidecarFormatDiff>.unmodifiable(formatDiffs);

  static const String schemaId = 'studio.captionSidecarDeliveryDiff.v1';

  final String baselinePackageSha256;
  final String candidatePackageSha256;
  final String baselineManifestSha256;
  final String candidateManifestSha256;
  final bool identical;
  final bool isRegressionFree;
  final List<CaptionFormat> addedFormats;
  final List<CaptionFormat> removedFormats;
  final List<CaptionFormat> contentChangedFormats;
  final List<CaptionFormat> unchangedFormats;
  final List<CaptionFormat> newlyBlockedFormats;
  final List<CaptionFormat> unblockedFormats;
  final List<CaptionFormat> stillBlockedFormats;
  final List<CaptionSidecarFormatDiff> formatDiffs;
  final String diffJson;
  final String diffSha256;

  bool get neverBurnsInCaptions => true;
  bool get arbitraryAssLosslessClaimed => false;
  bool get asrNeverOverwritesManual => true;
  bool get verifiedOnLinuxOnly => true;
}

/// Compares two [CaptionSidecarDeliveryPackage] snapshots in a pure, fail-closed
/// manner.
///
/// Both [baseline] and [candidate] must pass [verifyCaptionSidecarDeliveryPackage];
/// otherwise an [ArgumentError] is thrown.
CaptionSidecarDeliveryDiffReport compareCaptionSidecarDeliveryPackages({
  required CaptionSidecarDeliveryPackage baseline,
  required CaptionSidecarDeliveryPackage candidate,
}) {
  final baselineCheck = verifyCaptionSidecarDeliveryPackage(baseline);
  if (!baselineCheck.valid) {
    throw ArgumentError.value(
      baselineCheck.mismatchReasons,
      'baseline',
      'Invalid or tampered baseline delivery package: ${baselineCheck.mismatchReasons.join(", ")}',
    );
  }
  final candidateCheck = verifyCaptionSidecarDeliveryPackage(candidate);
  if (!candidateCheck.valid) {
    throw ArgumentError.value(
      candidateCheck.mismatchReasons,
      'candidate',
      'Invalid or tampered candidate delivery package: ${candidateCheck.mismatchReasons.join(", ")}',
    );
  }

  final baselineIncluded = <CaptionFormat, CaptionSidecarPackagedFile>{
    for (final file in baseline.includedFiles) file.format: file,
  };
  final candidateIncluded = <CaptionFormat, CaptionSidecarPackagedFile>{
    for (final file in candidate.includedFiles) file.format: file,
  };
  final baselineExcluded = <CaptionFormat>{
    for (final excluded in baseline.excludedFormats) excluded.format,
  };
  final candidateExcluded = <CaptionFormat>{
    for (final excluded in candidate.excludedFormats) excluded.format,
  };

  final addedFormats = <CaptionFormat>[];
  final removedFormats = <CaptionFormat>[];
  final contentChangedFormats = <CaptionFormat>[];
  final unchangedFormats = <CaptionFormat>[];
  final newlyBlockedFormats = <CaptionFormat>[];
  final unblockedFormats = <CaptionFormat>[];
  final stillBlockedFormats = <CaptionFormat>[];
  final formatDiffs = <CaptionSidecarFormatDiff>[];

  var hasAddedWarningsOnIncluded = false;
  var hasRemovedWarningsOnIncluded = false;

  for (final format in CaptionFormat.values) {
    final baseFile = baselineIncluded[format];
    final candFile = candidateIncluded[format];
    final baseBlocked = baselineExcluded.contains(format);
    final candBlocked = candidateExcluded.contains(format);

    if (!baseBlocked && candBlocked) {
      newlyBlockedFormats.add(format);
    } else if (baseBlocked && !candBlocked) {
      unblockedFormats.add(format);
    } else if (baseBlocked && candBlocked) {
      stillBlockedFormats.add(format);
    }

    if (baseFile == null && candFile == null) {
      continue;
    }

    final baseWarnings = baseFile == null
        ? const <String>{}
        : baseFile.warningCodes.toSet();
    final candWarnings = candFile == null
        ? const <String>{}
        : candFile.warningCodes.toSet();

    final addedWarnings = candWarnings.difference(baseWarnings).toList()
      ..sort();
    final removedWarnings = baseWarnings.difference(candWarnings).toList()
      ..sort();

    if (baseFile == null && candFile != null) {
      addedFormats.add(format);
      if (addedWarnings.isNotEmpty) {
        hasAddedWarningsOnIncluded = true;
      }
      formatDiffs.add(
        CaptionSidecarFormatDiff(
          format: format,
          baselineContentSha256: null,
          candidateContentSha256: candFile.contentSha256,
          baselineByteLength: null,
          candidateByteLength: candFile.byteLength,
          addedWarningCodes: addedWarnings,
          removedWarningCodes: removedWarnings,
          contentChanged: true,
        ),
      );
    } else if (baseFile != null && candFile == null) {
      removedFormats.add(format);
      formatDiffs.add(
        CaptionSidecarFormatDiff(
          format: format,
          baselineContentSha256: baseFile.contentSha256,
          candidateContentSha256: null,
          baselineByteLength: baseFile.byteLength,
          candidateByteLength: null,
          addedWarningCodes: addedWarnings,
          removedWarningCodes: removedWarnings,
          contentChanged: true,
        ),
      );
    } else if (baseFile != null && candFile != null) {
      final changed =
          baseFile.contentSha256 != candFile.contentSha256 ||
          baseFile.byteLength != candFile.byteLength;
      if (changed) {
        contentChangedFormats.add(format);
      } else {
        unchangedFormats.add(format);
      }
      if (addedWarnings.isNotEmpty) {
        hasAddedWarningsOnIncluded = true;
      }
      if (removedWarnings.isNotEmpty) {
        hasRemovedWarningsOnIncluded = true;
      }
      formatDiffs.add(
        CaptionSidecarFormatDiff(
          format: format,
          baselineContentSha256: baseFile.contentSha256,
          candidateContentSha256: candFile.contentSha256,
          baselineByteLength: baseFile.byteLength,
          candidateByteLength: candFile.byteLength,
          addedWarningCodes: addedWarnings,
          removedWarningCodes: removedWarnings,
          contentChanged: changed,
        ),
      );
    }
  }

  final identical =
      addedFormats.isEmpty &&
      removedFormats.isEmpty &&
      contentChangedFormats.isEmpty &&
      newlyBlockedFormats.isEmpty &&
      unblockedFormats.isEmpty &&
      !hasAddedWarningsOnIncluded &&
      !hasRemovedWarningsOnIncluded;

  final isRegressionFree =
      removedFormats.isEmpty &&
      newlyBlockedFormats.isEmpty &&
      !hasAddedWarningsOnIncluded;

  final payload = <String, Object?>{
    'schema': CaptionSidecarDeliveryDiffReport.schemaId,
    'baselinePackageSha256': baseline.packageSha256,
    'candidatePackageSha256': candidate.packageSha256,
    'baselineManifestSha256': baseline.manifestSha256,
    'candidateManifestSha256': candidate.manifestSha256,
    'identical': identical,
    'isRegressionFree': isRegressionFree,
    'addedFormats': [for (final f in addedFormats) f.name],
    'removedFormats': [for (final f in removedFormats) f.name],
    'contentChangedFormats': [for (final f in contentChangedFormats) f.name],
    'unchangedFormats': [for (final f in unchangedFormats) f.name],
    'newlyBlockedFormats': [for (final f in newlyBlockedFormats) f.name],
    'unblockedFormats': [for (final f in unblockedFormats) f.name],
    'stillBlockedFormats': [for (final f in stillBlockedFormats) f.name],
    'formatDiffs': [for (final d in formatDiffs) d.toJson()],
    'honesty': const <String, Object?>{
      'neverBurnsInCaptions': true,
      'arbitraryAssLosslessClaimed': false,
      'asrNeverOverwritesManual': true,
      'verifiedOnLinuxOnly': true,
    },
  };

  final diffJson = canonicalize(payload);
  final diffSha256 = sha256.convert(utf8.encode(diffJson)).toString();

  return CaptionSidecarDeliveryDiffReport(
    baselinePackageSha256: baseline.packageSha256,
    candidatePackageSha256: candidate.packageSha256,
    baselineManifestSha256: baseline.manifestSha256,
    candidateManifestSha256: candidate.manifestSha256,
    identical: identical,
    isRegressionFree: isRegressionFree,
    addedFormats: addedFormats,
    removedFormats: removedFormats,
    contentChangedFormats: contentChangedFormats,
    unchangedFormats: unchangedFormats,
    newlyBlockedFormats: newlyBlockedFormats,
    unblockedFormats: unblockedFormats,
    stillBlockedFormats: stillBlockedFormats,
    formatDiffs: formatDiffs,
    diffJson: diffJson,
    diffSha256: diffSha256,
  );
}

/// Decodes, verifies, and compares two canonicalized UTF-8 JSON sidecar
/// delivery envelopes. Fails closed with [ArgumentError] on any malformed or
/// tampered input.
CaptionSidecarDeliveryDiffReport compareCaptionSidecarDeliveryEnvelopes({
  required String baselineEnvelopeJson,
  required String candidateEnvelopeJson,
  String? expectedBaselineEnvelopeSha256,
  String? expectedCandidateEnvelopeSha256,
}) {
  final baselineEnvelope = decodeAndVerifyCaptionSidecarDeliveryEnvelope(
    baselineEnvelopeJson,
    expectedEnvelopeSha256: expectedBaselineEnvelopeSha256,
  );
  final candidateEnvelope = decodeAndVerifyCaptionSidecarDeliveryEnvelope(
    candidateEnvelopeJson,
    expectedEnvelopeSha256: expectedCandidateEnvelopeSha256,
  );
  return compareCaptionSidecarDeliveryPackages(
    baseline: baselineEnvelope.package,
    candidate: candidateEnvelope.package,
  );
}
