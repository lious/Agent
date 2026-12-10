import 'package:studio_contracts/studio_contracts.dart';

import 'program_audio_contributions.dart';
import 'program_compositor_contract.dart';

/// Shared product-shell program-audio plan for the monitor
/// ([RealtimePlaybackOutlet]) and S1 encode ([OfflineRenderOutlet]).
///
/// Both outlets must use the same [includeEmbeddedAudioInProgramAudio] and
/// [limiterChoice]. Export may mux program audio only when the monitor can
/// play that same prepareAudio / mix48k evaluation — never an export-only
/// sound path.
final class ProductShellProgramAudioPlan {
  const ProductShellProgramAudioPlan({
    required this.includeEmbeddedAudioInProgramAudio,
    required this.limiterChoice,
    required this.previewCanPlayProgramAudio,
  });

  final bool includeEmbeddedAudioInProgramAudio;
  final ProgramLimiterChoice limiterChoice;

  /// True only when the product monitor can run prepareAudio / mix48k (gain,
  /// overlap, embedded contributions, optional post-bus limiter) and play it.
  final bool previewCanPlayProgramAudio;

  /// Mux into S1 only when preview can play the same evaluation.
  bool get exportMayIncludeProgramAudio => previewCanPlayProgramAudio;
}

ProductShellProgramAudioPlan planProductShellProgramAudio({
  required bool includeEmbeddedAudioInProgramAudio,
  required ProgramLimiterChoice limiterChoice,
  required bool previewCanPlayProgramAudio,
}) {
  return ProductShellProgramAudioPlan(
    includeEmbeddedAudioInProgramAudio: includeEmbeddedAudioInProgramAudio,
    limiterChoice: limiterChoice,
    previewCanPlayProgramAudio: previewCanPlayProgramAudio,
  );
}

/// Refuse export muxing program audio the product monitor cannot play.
void admitProductShellProgramAudioMux({
  required ProductShellProgramAudioPlan plan,
  required bool exportIncludesProgramAudio,
}) {
  if (exportIncludesProgramAudio && !plan.exportMayIncludeProgramAudio) {
    throw const StudioException(
      'PRODUCT_SHELL_PROGRAM_AUDIO_PREVIEW_UNAVAILABLE',
    );
  }
}

/// Same limiterChoice map shape the shared prepareAudio recipe already uses.
Map<String, dynamic> productShellPrepareAudioLimiterChoice(
  ProgramLimiterChoice limiterChoice,
) =>
    {'enabled': limiterChoice.enabled};

/// Collect program-audio contributions from the snapshot's fixed project
/// document through the same [collectProgramAudioContributions] Foundation uses.
List<ProgramAudioContribution> productShellProgramAudioContributions({
  required NormalizedTimelineSnapshot snapshot,
}) {
  final doc = snapshot.fixedProjectJson;
  if (doc == null) return const [];
  final sequences = doc['sequences'];
  if (sequences is! List || sequences.isEmpty) return const [];
  final first = sequences.first;
  if (first is! Map) return const [];
  return collectProgramAudioContributions(
    sequence: Map<String, dynamic>.from(first),
    includeEmbeddedAudioInProgramAudio:
        snapshot.includeEmbeddedAudioInProgramAudio,
  );
}

/// One prepareAudio / mix48k result shared by monitor playback and S1 mux.
final class ProductShellProgramAudioEvaluation {
  const ProductShellProgramAudioEvaluation({
    required this.path,
    required this.sampleCount,
    required this.appliedLimiter,
    required this.peak,
  });

  /// Path to interleaved stereo f32 PCM from prepareAudio (mix.f32).
  final String path;
  final int sampleCount;
  final bool appliedLimiter;
  final double peak;
}

/// Bound prepareAudio + Pulse playback for the product shell.
///
/// Implementations call the same NativeMedia prepareAudioAsync / playback path
/// Foundation uses. Web-safe interface: no dart:io here.
abstract interface class ProductShellProgramAudioEvaluator {
  /// True when Pulse playback adapter is available (capabilities).
  bool get pulsePlaybackAvailable;

  /// Run shared prepareAudio / mix48k for [projectDocument] with the same
  /// [includeEmbeddedAudioInProgramAudio] and [limiterChoice] both outlets use.
  Future<ProductShellProgramAudioEvaluation> prepareProgramAudio({
    required Map<String, dynamic> projectDocument,
    required bool includeEmbeddedAudioInProgramAudio,
    required ProgramLimiterChoice limiterChoice,
    required String directory,
  });

  /// Start audible play of [evaluation] through Pulse (same PCM S1 may mux).
  ///
  /// Uses native `open` with [startSample] (48 kHz). This is not scrub/seek.
  /// Scrub uses [seekProgramAudio]. Do not use seek to start play.
  void playProgramAudio({
    required ProductShellProgramAudioEvaluation evaluation,
    String? sink,
    int startSample = 0,
  });

  /// Playhead drag / scrub: native `seek` with existing `sample`.
  ///
  /// Moves the playback position only. Does not start play. Native keeps the
  /// prior `paused` flag. If playback was playing before this seek, callers
  /// pause first ([pauseProgramAudio]) and then seek, so the seek stays silent.
  /// No-op when playback is not open.
  void seekProgramAudio({required int sample});

  /// Native `pause`. Keeps playback open and sets `paused`. Not `stop`.
  /// Used before seek when the transport was playing.
  void pauseProgramAudio();

  void stopProgramAudio();
}

/// [previewCanPlayProgramAudio] is true only when an evaluator is bound and
/// reports Pulse playback available.
bool previewCanPlayProgramAudioFromEvaluator(
  ProductShellProgramAudioEvaluator? evaluator,
) =>
    evaluator != null && evaluator.pulsePlaybackAvailable;

/// Copy MediaCacheSource URIs onto matching assets as [externalLocator] so the
/// shared prepareAudio evaluator can open files without inventing resolver fields.
/// [uriByAssetId] keys are workbench/media-source asset ids; nle assets use
/// `asset-<id>` as well as the raw id.
void patchProductShellAssetExternalLocators(
  Map<String, dynamic> projectDocument, {
  required Map<String, String> uriByAssetId,
}) {
  if (uriByAssetId.isEmpty) return;
  final assets = projectDocument['assets'];
  if (assets is! List) return;
  for (final raw in assets) {
    if (raw is! Map) continue;
    final id = raw['id'];
    if (id is! String) continue;
    final rawId = id.startsWith('asset-') ? id.substring(6) : id;
    final uri = uriByAssetId[rawId] ?? uriByAssetId[id];
    if (uri == null || uri.isEmpty) continue;
    raw['externalLocator'] = uri.startsWith('file://')
        ? Uri.parse(uri).toFilePath()
        : uri;
  }
}
