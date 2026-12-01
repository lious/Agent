/// Web-safe gated-repository types and official V-017 descriptor.
/// This library does not import dart:io and does not invent file digests.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';

/// Structured fail-closed codes for the gated download channel.
abstract final class GatedDownloadErrorCode {
  static const tokenRequired = gatedTokenRequired;
  static const authHostDisallowed = gatedAuthHostDisallowed;
  static const authUnauthorized = gatedAuthUnauthorized;
  static const licenseNotAccepted = gatedLicenseNotAccepted;
}

/// Official gated-repository metadata. This is not an
/// [OfficialModelPackPin] and does not invent file digests.
final class GatedRepoDescriptor {
  GatedRepoDescriptor({
    required this.repoId,
    required this.cardUrl,
    required this.validationTaskId,
    this.gated = true,
    this.licenseAcceptanceRequired = true,
    this.authScheme = 'bearer',
    this.pinnedDigestsReady = false,
    this.licenseStatus = 'unknown',
    this.licenseDisposition = 'allow_with_warning',
    this.grantRef,
    this.sourceRevisionNote = '',
  }) {
    if (repoId.isEmpty) {
      throw const StudioException('INVALID_ID', 'repoId');
    }
    if (authScheme != 'bearer') {
      throw const StudioException('INVALID_ID', 'authScheme');
    }
    if (grantRef != null) {
      throw const StudioException('INVALID_ID', 'grantRef');
    }
  }

  final String repoId;
  final Uri cardUrl;
  final String validationTaskId;
  final bool gated;
  final bool licenseAcceptanceRequired;
  final String authScheme;
  final bool pinnedDigestsReady;
  final String licenseStatus;
  final String licenseDisposition;
  final String? grantRef;
  final String sourceRevisionNote;

  /// Official V-017 stays unpinned until an authorized fetch verifies
  /// real upstream digests. No unofficial mirror is used.
  bool get officialPinReady => pinnedDigestsReady;
}

const officialV017RemainingAcceptance =
    '4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。';

/// Official V-017 card. Digests are not fabricated.
final officialV017StableAudioOpenSmallRepo = GatedRepoDescriptor(
  repoId: 'stabilityai/stable-audio-open-small',
  cardUrl: Uri.parse(
    'https://huggingface.co/stabilityai/stable-audio-open-small',
  ),
  validationTaskId: 'V-017',
  gated: true,
  licenseAcceptanceRequired: true,
  authScheme: 'bearer',
  pinnedDigestsReady: false,
  licenseStatus: 'unknown',
  licenseDisposition: 'allow_with_warning',
  sourceRevisionNote:
      'Increment 4.68 live-checked official '
      'stabilityai/stable-audio-open-small: the model card and API are '
      'HTTP 200 with gated=auto, and anonymous LICENSE/weight resolve '
      'returns HTTP 401 with x-error-code GatedRepo. Increment 4.71 '
      'adds the client channel that can attach a user-supplied Hugging '
      'Face token. Official file digests, sizes, and snapshot commits '
      'remain unpinned until an authorized upstream fetch verifies them. '
      'No unofficial mirror is used. Missing commercial-grant evidence '
      'stays unknown with allow_with_warning; no Studio commercial grant '
      'is minted.',
);

/// Result of a fail-closed preflight check. A false [ok] means the
/// channel must not open a network request or attach a Bearer token.
final class GatedDownloadPreflight {
  const GatedDownloadPreflight({
    required this.ok,
    required this.tokenPresent,
    required this.hostAllowed,
    required this.schemeAllowed,
    required this.mayAttachAuthorization,
    this.errorCode,
  });

  final bool ok;
  final bool tokenPresent;
  final bool hostAllowed;
  final bool schemeAllowed;
  final bool mayAttachAuthorization;
  final String? errorCode;
}

/// Fail-closed gated-download error. The raw token is never stored or
/// rendered. [cardUrl] is the official model card the user can open.
final class GatedDownloadException implements Exception {
  GatedDownloadException(
    this.code, {
    this.cardUrl,
    this.path = '',
    this.statusCode,
    this.xErrorCode,
    this.httpRequestCount = 0,
  });

  final String code;
  final Uri? cardUrl;
  final String path;
  final int? statusCode;
  final String? xErrorCode;
  final int httpRequestCount;

  @override
  String toString() {
    final buffer = StringBuffer(code);
    if (path.isNotEmpty) buffer.write(' at $path');
    if (cardUrl != null) buffer.write(' card=$cardUrl');
    if (statusCode != null) buffer.write(' status=$statusCode');
    if (xErrorCode != null) buffer.write(' x-error-code=$xErrorCode');
    return buffer.toString();
  }
}

/// Redacts [token] from diagnostic text. A missing or blank token is a
/// no-op. The raw token must never appear in logs or exceptions.
String redactToken(String text, String? token) {
  final secret = token?.trim() ?? '';
  if (secret.isEmpty) return text;
  return text.replaceAll(secret, '***');
}
