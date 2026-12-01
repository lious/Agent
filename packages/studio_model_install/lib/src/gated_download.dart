/// Client channel for downloading official gated Hugging Face models
/// with a user-supplied token. The token is supplied per download, is
/// never persisted, and is never written into manifests, logs, or
/// exception text. Official file digests are not fabricated.
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';
import 'manifest.dart';

/// Structured fail-closed codes for the gated download channel.
abstract final class GatedDownloadErrorCode {
  static const tokenRequired = gatedTokenRequired;
  static const authHostDisallowed = gatedAuthHostDisallowed;
  static const authUnauthorized = gatedAuthUnauthorized;
  static const licenseNotAccepted = gatedLicenseNotAccepted;
}

/// Supplies a Hugging Face token for one download attempt. The return
/// value must not be written to disk, SQLite, a manifest, or logs.
typedef HfTokenProvider = FutureOr<String?> Function();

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

/// One redirect hop recorded without secrets.
final class GatedDownloadHop {
  const GatedDownloadHop({
    required this.url,
    required this.authorizationAttached,
    this.statusCode,
  });

  final Uri url;
  final bool authorizationAttached;
  final int? statusCode;
}

/// Successful gated download. The token is never included.
final class GatedDownloadResult {
  const GatedDownloadResult({
    required this.destination,
    required this.digestSha256,
    required this.bytesWritten,
    required this.httpRequestCount,
    required this.finalUrl,
    required this.hops,
    this.licenseStatus = 'unknown',
    this.licenseDisposition = 'allow_with_warning',
    this.grantRef,
  });

  final File destination;
  final String digestSha256;
  final int bytesWritten;
  final int httpRequestCount;
  final Uri finalUrl;
  final List<GatedDownloadHop> hops;
  final String licenseStatus;
  final String licenseDisposition;
  final String? grantRef;

  @override
  String toString() =>
      'GatedDownloadResult($digestSha256, $bytesWritten bytes, '
      'requests=$httpRequestCount)';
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

const _loopbackHosts = {'127.0.0.1', 'localhost', '::1', '[::1]'};

bool _isLoopbackHost(String host) =>
    _loopbackHosts.contains(host.toLowerCase());

/// HTTPS + host-allowlist gated download channel. Authorization is
/// attached only on allowlisted hops and is always stripped when a
/// redirect leaves the allowlist (Hugging Face Xet / S3 / CDN).
final class GatedDownloadAuthChannel {
  GatedDownloadAuthChannel({
    required this.tokenProvider,
    HttpClient? client,
    Set<String>? allowedHosts,
    this.allowInsecureLoopback = false,
    this.maxRedirects = 8,
    this.timeout = const Duration(minutes: 5),
  }) : _owned = client == null,
       client = client ?? HttpClient(),
       allowedHosts = Set.unmodifiable(
         (allowedHosts ?? defaultAllowedHosts).map(
           (host) => host.toLowerCase(),
         ),
       ) {
    if (maxRedirects <= 0) {
      throw const StudioException('INVALID_ID', 'maxRedirects');
    }
    if (this.allowedHosts.isEmpty) {
      throw const StudioException('INVALID_ID', 'allowedHosts');
    }
  }

  /// Production allowlist. Injectable overrides are for loopback tests
  /// only.
  static const defaultAllowedHosts = {'huggingface.co'};

  final HfTokenProvider tokenProvider;
  final HttpClient client;
  final bool _owned;
  final Set<String> allowedHosts;
  final bool allowInsecureLoopback;
  final int maxRedirects;
  final Duration timeout;

  void close() {
    if (_owned) client.close(force: false);
  }

  bool hostAllowed(Uri url) => allowedHosts.contains(url.host.toLowerCase());

  bool schemeAllowed(Uri url) {
    if (url.scheme == 'https') return true;
    return allowInsecureLoopback &&
        url.scheme == 'http' &&
        _isLoopbackHost(url.host);
  }

  bool mayAttachAuthorization(Uri url) =>
      hostAllowed(url) && schemeAllowed(url);

  GatedDownloadPreflight preflight(Uri url, {required bool tokenPresent}) {
    final host = hostAllowed(url);
    final scheme = schemeAllowed(url);
    if (!tokenPresent) {
      return const GatedDownloadPreflight(
        ok: false,
        tokenPresent: false,
        hostAllowed: false,
        schemeAllowed: false,
        mayAttachAuthorization: false,
        errorCode: gatedTokenRequired,
      );
    }
    if (!scheme || !host) {
      return GatedDownloadPreflight(
        ok: false,
        tokenPresent: true,
        hostAllowed: host,
        schemeAllowed: scheme,
        mayAttachAuthorization: false,
        errorCode: gatedAuthHostDisallowed,
      );
    }
    return const GatedDownloadPreflight(
      ok: true,
      tokenPresent: true,
      hostAllowed: true,
      schemeAllowed: true,
      mayAttachAuthorization: true,
    );
  }

  /// Downloads [url] to [destination]. When [expectedSha256] is set,
  /// the digest is verified and a mismatch deletes the partial file.
  /// The token is never persisted.
  Future<GatedDownloadResult> download({
    required Uri url,
    required File destination,
    String? expectedSha256,
    GatedRepoDescriptor? repo,
  }) async {
    final token = (await tokenProvider())?.trim() ?? '';
    final check = preflight(url, tokenPresent: token.isNotEmpty);
    if (!check.ok) {
      throw GatedDownloadException(
        check.errorCode ?? gatedAuthHostDisallowed,
        cardUrl: repo?.cardUrl,
        path: url.host,
        httpRequestCount: 0,
      );
    }
    if (expectedSha256 != null) {
      requireSha256Hex(expectedSha256);
    }

    var current = url;
    var requests = 0;
    final hops = <GatedDownloadHop>[];
    HttpClientResponse? response;
    var attached = false;
    try {
      for (var hop = 0; hop <= maxRedirects; hop++) {
        if (!schemeAllowed(current) && hop > 0) {
          throw GatedDownloadException(
            gatedAuthHostDisallowed,
            cardUrl: repo?.cardUrl,
            path: current.host,
            httpRequestCount: requests,
          );
        }
        attached = mayAttachAuthorization(current);
        final request = await client.getUrl(current);
        request.followRedirects = false;
        request.maxRedirects = 0;
        request.headers.set(
          HttpHeaders.acceptHeader,
          'application/octet-stream',
        );
        request.headers.set(
          HttpHeaders.userAgentHeader,
          'studio-model-install/0.1',
        );
        if (attached) {
          request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
        } else {
          request.headers.removeAll(HttpHeaders.authorizationHeader);
        }
        try {
          response = await request.close().timeout(timeout);
        } on TimeoutException {
          throw GatedDownloadException(
            modelPackTransferInterrupted,
            cardUrl: repo?.cardUrl,
            path: 'timeout',
            httpRequestCount: requests,
          );
        }
        requests++;
        hops.add(
          GatedDownloadHop(
            url: current,
            authorizationAttached: attached,
            statusCode: response.statusCode,
          ),
        );
        if (response.isRedirect) {
          final location = response.headers.value(HttpHeaders.locationHeader);
          await response.drain();
          response = null;
          if (location == null || location.isEmpty) {
            throw GatedDownloadException(
              modelPackTransferInterrupted,
              cardUrl: repo?.cardUrl,
              path: 'redirect',
              httpRequestCount: requests,
            );
          }
          current = current.resolve(location);
          continue;
        }
        break;
      }
      final body = response;
      if (body == null) {
        throw GatedDownloadException(
          modelPackTransferInterrupted,
          cardUrl: repo?.cardUrl,
          path: 'empty',
          httpRequestCount: requests,
        );
      }
      final card = repo?.cardUrl;
      if (body.statusCode == HttpStatus.unauthorized) {
        final xError = body.headers.value('x-error-code');
        await body.drain();
        throw GatedDownloadException(
          gatedAuthUnauthorized,
          cardUrl: card,
          path: current.host,
          statusCode: HttpStatus.unauthorized,
          xErrorCode: xError,
          httpRequestCount: requests,
        );
      }
      if (body.statusCode == HttpStatus.forbidden) {
        final xError = body.headers.value('x-error-code');
        await body.drain();
        throw GatedDownloadException(
          gatedLicenseNotAccepted,
          cardUrl: card,
          path: current.host,
          statusCode: HttpStatus.forbidden,
          xErrorCode: xError,
          httpRequestCount: requests,
        );
      }
      if (body.statusCode != HttpStatus.ok &&
          body.statusCode != HttpStatus.partialContent) {
        await body.drain();
        throw GatedDownloadException(
          modelPackTransferInterrupted,
          cardUrl: card,
          path: 'status',
          statusCode: body.statusCode,
          httpRequestCount: requests,
        );
      }

      destination.parent.createSync(recursive: true);
      final part = File('${destination.path}.part');
      _deleteIfExists(part);
      _deleteIfExists(destination);
      final output = part.openWrite();
      final digestSink = _DigestSink();
      final hash = sha256.startChunkedConversion(digestSink);
      var bytesWritten = 0;
      try {
        await for (final chunk in body.timeout(timeout)) {
          final data = chunk is Uint8List ? chunk : Uint8List.fromList(chunk);
          hash.add(data);
          output.add(data);
          bytesWritten += data.length;
        }
        await output.flush();
        await output.close();
        hash.close();
      } catch (error) {
        try {
          await output.close();
        } catch (_) {}
        _deleteIfExists(part);
        _deleteIfExists(destination);
        if (error is GatedDownloadException) rethrow;
        throw GatedDownloadException(
          modelPackTransferInterrupted,
          cardUrl: card,
          path: 'body',
          httpRequestCount: requests,
        );
      }
      final digest = digestSink.digest.toString();
      if (expectedSha256 != null && digest != expectedSha256) {
        _deleteIfExists(part);
        _deleteIfExists(destination);
        throw GatedDownloadException(
          modelPackBadSignature,
          cardUrl: card,
          path: 'digest',
          httpRequestCount: requests,
        );
      }
      part.renameSync(destination.path);
      return GatedDownloadResult(
        destination: destination,
        digestSha256: digest,
        bytesWritten: bytesWritten,
        httpRequestCount: requests,
        finalUrl: current,
        hops: List.unmodifiable(hops),
        licenseStatus: repo?.licenseStatus ?? 'unknown',
        licenseDisposition: repo?.licenseDisposition ?? 'allow_with_warning',
        grantRef: null,
      );
    } on GatedDownloadException catch (error) {
      throw GatedDownloadException(
        error.code,
        cardUrl: error.cardUrl ?? repo?.cardUrl,
        path: redactToken(error.path, token),
        statusCode: error.statusCode,
        xErrorCode: error.xErrorCode,
        httpRequestCount: requests,
      );
    }
  }
}

void _deleteIfExists(File file) {
  if (file.existsSync()) {
    file.deleteSync();
  }
}

final class _DigestSink implements Sink<Digest> {
  late final Digest digest;

  @override
  void add(Digest data) => digest = data;

  @override
  void close() {}
}
