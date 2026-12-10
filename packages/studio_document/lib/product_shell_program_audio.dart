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
