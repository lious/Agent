/// Desktop-only GatedDownloadAuthChannel callback for the editor
/// catalog token field. This library imports dart:io and must never
/// be imported by apps/studio_web.
library;

import 'dart:io';

import 'package:studio_editor_ui/model_pack_manager.dart';
import 'package:studio_model_install/studio_model_install.dart';

/// Connects [EditorModelCatalogController.submitGatedToken] to a
/// one-shot official V-017 probe. The token is an argument only and
/// is never persisted. A successful LICENSE/API probe does not pin
/// official digests or mint a Studio commercial grant.
final class LinuxGatedDownloadBridge implements GatedTokenAttemptPort {
  LinuxGatedDownloadBridge({
    this.probeUrl,
    this.repo,
    this.scratch,
    this.channelFor,
  });

  final Uri? probeUrl;
  final GatedRepoDescriptor? repo;
  final Directory? scratch;
  final GatedDownloadAuthChannel Function(HfTokenProvider tokenProvider)?
  channelFor;

  bool get tokenPersisted => false;
  bool get officialDigestsPinned => false;
  bool get grantMinted => false;

  Uri get officialProbeUrl =>
      probeUrl ??
      Uri.parse(
        'https://huggingface.co/stabilityai/stable-audio-open-small/resolve/main/LICENSE',
      );

  @override
  Future<GatedTokenAttemptResult> attempt({required String token}) async {
    final descriptor = repo ?? officialV017StableAudioOpenSmallRepo;
    final card = descriptor.cardUrl;
    GatedDownloadAuthChannel? channel;
    File? destination;
    try {
      final trimmed = token.trim();
      channel =
          channelFor?.call(() => trimmed) ??
          GatedDownloadAuthChannel(tokenProvider: () => trimmed);
      final check = channel.preflight(
        officialProbeUrl,
        tokenPresent: trimmed.isNotEmpty,
      );
      if (!check.ok) {
        return GatedTokenAttemptResult(
          errorCode: check.errorCode ?? gatedTokenRequired,
          cardUrl: card,
          diagnostics:
              'Gated probe preflight refused. The token was not stored.',
        );
      }
      final root = scratch ?? Directory.systemTemp.createTempSync('studio-v017-probe-');
      destination = File('${root.path}/LICENSE.probe');
      final result = await channel.download(
        url: officialProbeUrl,
        destination: destination,
        repo: descriptor,
      );
      _deleteQuietly(destination);
      return GatedTokenAttemptResult(
        cardUrl: card,
        statusCode: 200,
        diagnostics:
            'Authorized official probe completed with '
            '${result.httpRequestCount} request(s). '
            'pinnedDigestsReady remains false. '
            'licenseStatus=${result.licenseStatus} '
            '${result.licenseDisposition}. '
            'No Studio commercial grant was minted. '
            'The token was not stored.',
      );
    } on GatedDownloadException catch (error) {
      _deleteQuietly(destination);
      return GatedTokenAttemptResult(
        errorCode: error.code,
        cardUrl: error.cardUrl ?? card,
        statusCode: error.statusCode,
        diagnostics: redactToken(
          'path=${error.path} requests=${error.httpRequestCount}',
          token,
        ),
      );
    } finally {
      channel?.close();
    }
  }

  void _deleteQuietly(File? file) {
    if (file == null) return;
    try {
      if (file.existsSync()) file.deleteSync();
    } catch (_) {}
  }
}
