import 'clip_gain.dart';
import 'time.dart';

/// Normalized timeline snapshot used as program-compositor input.
///
/// Carries the fixed content a delivery may need: media versions, caption
/// entries and fonts, per-clip [OfficialClipGain], and whether embedded clip
/// audio is included in program audio. Effect evaluation still happens only
/// inside [ProgramCompositor.compose].
final class NormalizedTimelineSnapshot {
  NormalizedTimelineSnapshot({
    required Map<String, String> mediaVersionsByClipId,
    required List<Map<String, dynamic>> captionEntries,
    required List<String> captionFonts,
    required Map<String, OfficialClipGain> clipGainsByClipId,
    required this.includeEmbeddedAudioInProgramAudio,
    Map<String, dynamic>? fixedProjectJson,
    Map<String, String>? mediaBinUriByAssetId,
    this.captionSequenceFps,
    List<Map<String, dynamic>>? programEffects,
    Map<String, Map<String, dynamic>>? clipColorGradesByClipId,
    Map<String, Map<String, dynamic>>? clipMotionMasksByClipId,
    Map<String, Map<String, dynamic>>? clipAdjustmentLayersByClipId,
    Map<String, Map<String, dynamic>>? clipRetimeByClipId,
    Map<String, dynamic>? programAudioMixerConfig,
    Map<String, Map<String, dynamic>>? clipAudioGainCurvesByClipId,
    this.burnCaptions = true,
    Map<String, Map<String, dynamic>>? captionMotionByCaptionId,
    Map<String, Map<String, dynamic>>? captionStylesByCaptionId,
    Map<String, List<Map<String, dynamic>>>? captionWordsByCaptionId,
  })  : mediaVersionsByClipId = Map.unmodifiable(mediaVersionsByClipId),
        captionEntries = List.unmodifiable(
          captionEntries.map((e) => Map<String, dynamic>.unmodifiable(e)),
        ),
        captionFonts = List.unmodifiable(captionFonts),
        clipGainsByClipId = Map.unmodifiable(clipGainsByClipId),
        fixedProjectJson = fixedProjectJson == null
            ? null
            : Map<String, dynamic>.unmodifiable(
                Map<String, dynamic>.from(fixedProjectJson),
              ),
        mediaBinUriByAssetId = mediaBinUriByAssetId == null
            ? null
            : Map<String, String>.unmodifiable(mediaBinUriByAssetId),
        programEffects = programEffects == null
            ? null
            : List.unmodifiable(
                programEffects.map((e) => Map<String, dynamic>.unmodifiable(e)),
              ),
        clipColorGradesByClipId = clipColorGradesByClipId == null
            ? null
            : Map<String, Map<String, dynamic>>.unmodifiable({
                for (final entry in clipColorGradesByClipId.entries)
                  entry.key: _freezeJsonMap(entry.value),
              }),
        clipMotionMasksByClipId = clipMotionMasksByClipId == null
            ? null
            : Map<String, Map<String, dynamic>>.unmodifiable({
                for (final entry in clipMotionMasksByClipId.entries)
                  entry.key: _freezeJsonMap(entry.value),
              }),
        clipAdjustmentLayersByClipId = clipAdjustmentLayersByClipId == null
            ? null
            : Map<String, Map<String, dynamic>>.unmodifiable({
                for (final entry in clipAdjustmentLayersByClipId.entries)
                  entry.key: _freezeJsonMap(entry.value),
              }),
        clipRetimeByClipId = clipRetimeByClipId == null
            ? null
            : Map<String, Map<String, dynamic>>.unmodifiable({
                for (final entry in clipRetimeByClipId.entries)
                  entry.key: _freezeJsonMap(entry.value),
              }),
        programAudioMixerConfig = programAudioMixerConfig == null
            ? null
            : _freezeJsonMap(programAudioMixerConfig),
        clipAudioGainCurvesByClipId = clipAudioGainCurvesByClipId == null
            ? null
            : Map<String, Map<String, dynamic>>.unmodifiable({
                for (final entry in clipAudioGainCurvesByClipId.entries)
                  entry.key: _freezeJsonMap(entry.value),
              }),
        captionMotionByCaptionId = captionMotionByCaptionId == null
            ? null
            : Map<String, Map<String, dynamic>>.unmodifiable({
                for (final entry in captionMotionByCaptionId.entries)
                  entry.key: _freezeJsonMap(entry.value),
              }),
        captionStylesByCaptionId = captionStylesByCaptionId == null
            ? null
            : Map<String, Map<String, dynamic>>.unmodifiable({
                for (final entry in captionStylesByCaptionId.entries)
                  entry.key: _freezeJsonMap(entry.value),
              }),
        captionWordsByCaptionId = captionWordsByCaptionId == null
            ? null
            : Map<String, List<Map<String, dynamic>>>.unmodifiable({
                for (final entry in captionWordsByCaptionId.entries)
                  entry.key: List<Map<String, dynamic>>.unmodifiable([
                    for (final item in entry.value) _freezeJsonMap(item),
                  ]),
              });

  final Map<String, String> mediaVersionsByClipId;
  final List<Map<String, dynamic>> captionEntries;
  final List<String> captionFonts;
  final Map<String, OfficialClipGain> clipGainsByClipId;

  /// When true, embedded video-clip audio enters program audio through the
  /// same audio evaluation as dedicated audio clips — not a second path.
  final bool includeEmbeddedAudioInProgramAudio;

  /// Frozen ProjectDocument JSON for export-task compose. When non-null,
  /// frame sources must sample this document — not the live editing project.
  /// Monitor / live playback leaves this null.
  final Map<String, dynamic>? fixedProjectJson;

  /// Media-bin original URIs pinned for this export task at enqueue.
  /// Not stored on ProjectDocument assets: `externalLocator` is a schema Id,
  /// not a file path. Null means picture sampling uses the live
  /// [previewAssetUriResolver] (monitor). Non-null, including empty, means
  /// export picture sampling uses only this map and must not fall back to a
  /// later live media-bin resolver.
  final Map<String, String>? mediaBinUriByAssetId;

  /// Sequence frame rate used only for caption glyph hit testing.
  /// Monitor may set this from the live workbench sequence without setting
  /// [fixedProjectJson], which would make picture sampling use a frozen
  /// export document instead of the live workbench document.
  final FrameRate? captionSequenceFps;

  /// Timeline-bound effects for compositor stages (file LUT, …) when
  /// [fixedProjectJson] is null (monitor). Export uses [fixedProjectJson].
  final List<Map<String, dynamic>>? programEffects;

  /// Per-clip whitelisted color grading configs (LUTs, color wheels, HSL,
  /// curves) frozen at snapshot creation. Null when no clip has grading data.
  final Map<String, Map<String, dynamic>>? clipColorGradesByClipId;

  /// Per-clip professional motion curves and shape mask configurations.
  /// Null or empty when no clip carries whitelisted motion/mask parameters.
  final Map<String, Map<String, dynamic>>? clipMotionMasksByClipId;

  /// Per-clip professional adjustment layer configurations (`color.exposure`).
  /// Null or empty when no clip carries whitelisted adjustment layer parameters.
  final Map<String, Map<String, dynamic>>? clipAdjustmentLayersByClipId;
  final Map<String, Map<String, dynamic>>? clipRetimeByClipId;
  final Map<String, dynamic>? programAudioMixerConfig;
  final Map<String, Map<String, dynamic>>? clipAudioGainCurvesByClipId;
  final bool burnCaptions;
  final Map<String, Map<String, dynamic>>? captionMotionByCaptionId;
  final Map<String, Map<String, dynamic>>? captionStylesByCaptionId;
  final Map<String, List<Map<String, dynamic>>>? captionWordsByCaptionId;
}

Map<String, dynamic> _freezeJsonMap(Map<String, dynamic> source) =>
    Map<String, dynamic>.unmodifiable({
      for (final entry in source.entries)
        entry.key: _freezeJsonValue(entry.value),
    });

Object? _freezeJsonValue(Object? value) {
  if (value is Map) {
    return Map<String, dynamic>.unmodifiable({
      for (final entry in value.entries)
        entry.key.toString(): _freezeJsonValue(entry.value),
    });
  }
  if (value is List) {
    return List<Object?>.unmodifiable([
      for (final item in value) _freezeJsonValue(item),
    ]);
  }
  return value;
}

/// Same user limiter choice for preview and export. Not a UI control name.
final class ProgramLimiterChoice {
  const ProgramLimiterChoice({required this.enabled});
  final bool enabled;
}

/// One compose request: snapshot + delivery frame index + limiter choice.
final class ProgramCompositorInput {
  const ProgramCompositorInput({
    required this.snapshot,
    required this.deliveryFrameIndex,
    required this.limiterChoice,
  });

  final NormalizedTimelineSnapshot snapshot;
  final int deliveryFrameIndex;
  final ProgramLimiterChoice limiterChoice;
}

/// One program frame after effects have been evaluated once.
final class ProgramFrame {
  const ProgramFrame({
    required this.deliveryFrameIndex,
    required this.effectEvaluationId,
  });

  final int deliveryFrameIndex;

  /// Opaque id proving this frame came from a single compositor evaluation.
  final String effectEvaluationId;
}

/// One program-audio segment after the same evaluation as the frame.
final class ProgramAudio {
  const ProgramAudio({
    required this.effectEvaluationId,
    required this.includesEmbeddedAudio,
    required this.appliedLimiter,
  });

  final String effectEvaluationId;
  final bool includesEmbeddedAudio;
  final bool appliedLimiter;
}

/// Program compositor output: program frame + program audio.
final class ProgramCompositorOutput {
  const ProgramCompositorOutput({required this.frame, required this.audio});
  final ProgramFrame frame;
  final ProgramAudio audio;
}

/// Sole effect-evaluation entry point for both outlets.
abstract interface class ProgramCompositor {
  ProgramCompositorOutput compose(ProgramCompositorInput input);
}

/// Realtime playback outlet: displays/plays compositor output only.
final class RealtimePlaybackOutlet {
  const RealtimePlaybackOutlet(this.compositor);
  final ProgramCompositor compositor;

  ProgramCompositorOutput present(ProgramCompositorInput input) =>
      compositor.compose(input);
}

/// Offline render outlet: encodes compositor output only.
final class OfflineRenderOutlet {
  const OfflineRenderOutlet(this.compositor);
  final ProgramCompositor compositor;

  ProgramCompositorOutput encode(ProgramCompositorInput input) =>
      compositor.compose(input);
}
