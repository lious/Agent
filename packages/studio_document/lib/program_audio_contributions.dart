import 'package:studio_contracts/studio_contracts.dart';

/// One clip that contributes to the shared prepareAudio / mix48k program-audio
/// evaluation. [embeddedFromVideo] means the contribution is the video clip's
/// embedded audio stream, not a dedicated audio-track clip.
final class ProgramAudioContribution {
  const ProgramAudioContribution({
    required this.track,
    required this.clip,
    required this.embeddedFromVideo,
  });

  final Map track;
  final Map clip;
  final bool embeddedFromVideo;

  String get clipId => clip['id'] as String;
}

/// Collect clips that enter program audio for both play and export.
///
/// When [includeEmbeddedAudioInProgramAudio] is false, only audible audio-track
/// clips with a source are listed. When true, audible video-track clips with a
/// source are listed as embedded contributions instead — never both modes at
/// once ([AUDIO_SOURCE_MODE_AMBIGUOUS]).
///
/// Track mute skips the whole track. When any track has `solo == true`, only
/// soloed tracks contribute (muted solo tracks still count as "any solo" but
/// contribute nothing). Clip `muted == true` on the prepare copy skips that
/// clip without requiring `enabled == false` (picture stays).
List<ProgramAudioContribution> collectProgramAudioContributions({
  required Map sequence,
  required bool includeEmbeddedAudioInProgramAudio,
}) {
  final tracks = sequence['tracks'] as List? ?? const [];
  final hasPersistent = tracks.any(
    (t) =>
        t is Map &&
        t['kind'] == 'audio' &&
        ((t['items'] as List?) ?? const []).any(
          (c) => c is Map && c['source'] != null,
        ),
  );
  if (hasPersistent && includeEmbeddedAudioInProgramAudio) {
    throw const StudioException('AUDIO_SOURCE_MODE_AMBIGUOUS');
  }

  final anySolo = tracks.any((t) => t is Map && t['solo'] == true);
  final out = <ProgramAudioContribution>[];
  for (final raw in tracks) {
    if (raw is! Map) continue;
    if (raw['muted'] == true) continue;
    // Match product session trackAudible: when any track is solo, only soloed
    // tracks contribute. Mute still wins above. Picture composition ignores this.
    if (anySolo && raw['solo'] != true) continue;
    final kind = raw['kind'];
    final items = (raw['items'] as List?) ?? const [];
    if (kind == 'audio' && !includeEmbeddedAudioInProgramAudio) {
      for (final item in items) {
        if (item is! Map) continue;
        if (item['source'] == null || item['enabled'] == false) continue;
        // Prepare-copy session/pinned clip mute (not project Clip schema).
        if (item['muted'] == true) continue;
        out.add(
          ProgramAudioContribution(
            track: raw,
            clip: item,
            embeddedFromVideo: false,
          ),
        );
      }
    } else if (kind == 'video' && includeEmbeddedAudioInProgramAudio) {
      for (final item in items) {
        if (item is! Map) continue;
        if (item['source'] == null || item['enabled'] == false) continue;
        if (item['muted'] == true) continue;
        out.add(
          ProgramAudioContribution(
            track: raw,
            clip: item,
            embeddedFromVideo: true,
          ),
        );
      }
    }
  }
  return out;
}

/// Export must not request embedded video audio unless the same program-audio
/// flag that play uses is also true. Prevents「成片有、预览无」from the
/// export-only checkbox.
void admitExportEmbeddedAudioMatchesProgramAudio({
  required bool exportIncludeEmbeddedAudio,
  required bool includeEmbeddedAudioInProgramAudio,
}) {
  if (exportIncludeEmbeddedAudio && !includeEmbeddedAudioInProgramAudio) {
    throw const StudioException('EMBEDDED_AUDIO_EXPORT_PREVIEW_MISMATCH');
  }
}

/// Resolve the program-audio embedded flag for [exportVideo].
///
/// When [includeEmbeddedAudioInProgramAudio] is omitted, the program flag is
/// **false** — never backfilled from [exportIncludeEmbeddedAudio]. Export-only
/// embedded requests are refused with [EMBEDDED_AUDIO_EXPORT_PREVIEW_MISMATCH].
bool resolveExportProgramEmbeddedAudioFlag({
  required bool exportIncludeEmbeddedAudio,
  bool? includeEmbeddedAudioInProgramAudio,
}) {
  final programFlag = includeEmbeddedAudioInProgramAudio ?? false;
  admitExportEmbeddedAudioMatchesProgramAudio(
    exportIncludeEmbeddedAudio: exportIncludeEmbeddedAudio,
    includeEmbeddedAudioInProgramAudio: programFlag,
  );
  return programFlag;
}
