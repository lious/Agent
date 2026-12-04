/// Built-in and custom editorial xfade transition presets.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'edit_transition_enums.dart';
import 'edit_transition_exceptions.dart';
import 'edit_transition_json.dart';

/// Inclusive lower bound for a preset or request transition duration,
/// in seconds (one millisecond).
const double editTransitionMinDurationSeconds = 0.001;

/// Inclusive upper bound for a clip, program or transition duration,
/// in seconds (24 hours).
const double editTransitionMaxDurationSeconds = 86400.0;

/// Immutable editorial transition settings: xfade name, duration and
/// optional `acrossfade` curves.
///
/// Four built-in presets are exposed through [builtInPresets] and
/// [byId]:
/// - [youtubeDissolve] / `youtube_dissolve`: linear `fade` 叠化 at
///   0.80 s with equal-power-ish (`hsin`) audio acrossfade
/// - [filmDipBlack] / `film_dip_black`: `fadeblack` at 1.50 s with
///   linear (`tri`) audio acrossfade over the same window
/// - [socialWhipCut] / `social_whip_cut`: a 0.20 s `slideleft` whip
///   with a matching short linear acrossfade
/// - [podcastSoftFade] / `podcast_soft_fade`: a shorter 0.40 s linear
///   `fade` with `hsin` audio acrossfade
///
/// `NaN` / `Infinity` are rejected and `-0.0` is folded to `0.0`.
/// Web-safe: no `dart:io`.
final class EditTransitionPreset {
  /// Creates a preset after applying the documented guard-rails.
  factory EditTransitionPreset({
    required String id,
    required String nameEn,
    required String nameZh,
    required EditTransitionXfade transition,
    required double durationSeconds,
    bool acrossfadeEnabled = true,
    EditTransitionAudioCurve curve1 = EditTransitionAudioCurve.hsin,
    EditTransitionAudioCurve curve2 = EditTransitionAudioCurve.hsin,
  }) {
    final trimmedId = id.trim();
    if (trimmedId.isEmpty) {
      throw const EditTransitionException(
        EditTransitionErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    final trimmedNameEn = nameEn.trim();
    if (trimmedNameEn.isEmpty) {
      throw const EditTransitionException(
        EditTransitionErrorCode.invalidField,
        'nameEn must be a non-empty string',
      );
    }
    final trimmedNameZh = nameZh.trim();
    if (trimmedNameZh.isEmpty) {
      throw const EditTransitionException(
        EditTransitionErrorCode.invalidField,
        'nameZh must be a non-empty string',
      );
    }
    return EditTransitionPreset._(
      id: trimmedId,
      nameEn: trimmedNameEn,
      nameZh: trimmedNameZh,
      transition: transition,
      durationSeconds: requireRange(
        durationSeconds,
        'durationSeconds',
        editTransitionMinDurationSeconds,
        editTransitionMaxDurationSeconds,
      ),
      acrossfadeEnabled: acrossfadeEnabled,
      curve1: curve1,
      curve2: curve2,
    );
  }

  const EditTransitionPreset._({
    required this.id,
    required this.nameEn,
    required this.nameZh,
    required this.transition,
    required this.durationSeconds,
    required this.acrossfadeEnabled,
    required this.curve1,
    required this.curve2,
  });

  /// YouTube-style linear cross-dissolve (`xfade=fade`, 0.80 s).
  ///
  /// The plan's 叠化 is the editorial dissolve, which FFmpeg 7.1.5
  /// implements as `fade`. The literal `dissolve` transition is a
  /// different noise-style effect and is not used here.
  static const youtubeDissolve = EditTransitionPreset._(
    id: youtubeDissolveId,
    nameEn: 'YouTube Dissolve',
    nameZh: 'YouTube 叠化',
    transition: EditTransitionXfade.fade,
    durationSeconds: 0.80,
    acrossfadeEnabled: true,
    curve1: EditTransitionAudioCurve.hsin,
    curve2: EditTransitionAudioCurve.hsin,
  );

  /// Film dip through black (`xfade=fadeblack`, 1.50 s).
  ///
  /// Audio uses `acrossfade` with linear (`tri`) curves over the same
  /// window rather than a pair of `afade` dips to silence, because
  /// this increment's audio tool is `acrossfade`.
  static const filmDipBlack = EditTransitionPreset._(
    id: filmDipBlackId,
    nameEn: 'Film Dip to Black',
    nameZh: '黑场淡入淡出',
    transition: EditTransitionXfade.fadeblack,
    durationSeconds: 1.50,
    acrossfadeEnabled: true,
    curve1: EditTransitionAudioCurve.tri,
    curve2: EditTransitionAudioCurve.tri,
  );

  /// Very short social whip cut (`xfade=slideleft`, 0.20 s).
  ///
  /// The plan allows 擦除 (wipe) or 滑动 (slide); `slideleft` is the
  /// whip-pan equivalent. A matching 0.20 s linear acrossfade is kept
  /// on so the audio seam does not click.
  static const socialWhipCut = EditTransitionPreset._(
    id: socialWhipCutId,
    nameEn: 'Social Whip Cut',
    nameZh: '社交极短滑动',
    transition: EditTransitionXfade.slideleft,
    durationSeconds: 0.20,
    acrossfadeEnabled: true,
    curve1: EditTransitionAudioCurve.tri,
    curve2: EditTransitionAudioCurve.tri,
  );

  /// Shorter soft podcast fade (`xfade=fade`, 0.40 s) with `hsin`
  /// acrossfade.
  static const podcastSoftFade = EditTransitionPreset._(
    id: podcastSoftFadeId,
    nameEn: 'Podcast Soft Fade',
    nameZh: '播客柔和淡化',
    transition: EditTransitionXfade.fade,
    durationSeconds: 0.40,
    acrossfadeEnabled: true,
    curve1: EditTransitionAudioCurve.hsin,
    curve2: EditTransitionAudioCurve.hsin,
  );

  /// Wire id for [youtubeDissolve].
  static const youtubeDissolveId = 'youtube_dissolve';

  /// Wire id for [filmDipBlack].
  static const filmDipBlackId = 'film_dip_black';

  /// Wire id for [socialWhipCut].
  static const socialWhipCutId = 'social_whip_cut';

  /// Wire id for [podcastSoftFade].
  static const podcastSoftFadeId = 'podcast_soft_fade';

  /// Built-in presets in documented order.
  static const List<EditTransitionPreset> builtInPresets = [
    youtubeDissolve,
    filmDipBlack,
    socialWhipCut,
    podcastSoftFade,
  ];

  /// Looks up a built-in preset by [id] (trimmed). Throws
  /// [EditTransitionErrorCode.unknownPreset] when the id is not built
  /// in, or [EditTransitionErrorCode.invalidField] when [id] is empty.
  static EditTransitionPreset byId(String id) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw const EditTransitionException(
        EditTransitionErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    for (final preset in builtInPresets) {
      if (preset.id == trimmed) {
        return preset;
      }
    }
    throw EditTransitionException(
      EditTransitionErrorCode.unknownPreset,
      'Unknown edit-transition preset: $trimmed',
    );
  }

  /// Stable non-empty identifier.
  final String id;

  /// English display name.
  final String nameEn;

  /// Chinese display name.
  final String nameZh;

  /// FFmpeg `xfade` transition, verified against FFmpeg 7.1.5.
  final EditTransitionXfade transition;

  /// Default transition duration in seconds.
  final double durationSeconds;

  /// Whether a matching `acrossfade` is compiled for every seam.
  final bool acrossfadeEnabled;

  /// `acrossfade` curve for the outgoing clip.
  final EditTransitionAudioCurve curve1;

  /// `acrossfade` curve for the incoming clip.
  final EditTransitionAudioCurve curve2;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'acrossfadeEnabled': acrossfadeEnabled,
    'curve1': curve1.id,
    'curve2': curve2.id,
    'durationSeconds': durationSeconds,
    'id': id,
    'nameEn': nameEn,
    'nameZh': nameZh,
    'transition': transition.id,
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a preset (built-in or custom) from JSON.
  factory EditTransitionPreset.fromJson(
    Object? json, [
    String name = 'preset',
  ]) {
    final object = requireObject(json, name);
    return EditTransitionPreset(
      id: requireNonEmptyString(requireField(object, 'id'), '$name.id'),
      nameEn: requireNonEmptyString(
        requireField(object, 'nameEn'),
        '$name.nameEn',
      ),
      nameZh: requireNonEmptyString(
        requireField(object, 'nameZh'),
        '$name.nameZh',
      ),
      transition: EditTransitionXfade.fromId(
        requireNonEmptyString(
          requireField(object, 'transition'),
          '$name.transition',
        ),
      ),
      durationSeconds: requireFinite(
        requireField(object, 'durationSeconds'),
        '$name.durationSeconds',
      ),
      acrossfadeEnabled: requireBool(
        requireField(object, 'acrossfadeEnabled'),
        '$name.acrossfadeEnabled',
      ),
      curve1: EditTransitionAudioCurve.fromId(
        requireNonEmptyString(requireField(object, 'curve1'), '$name.curve1'),
      ),
      curve2: EditTransitionAudioCurve.fromId(
        requireNonEmptyString(requireField(object, 'curve2'), '$name.curve2'),
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is EditTransitionPreset &&
      other.id == id &&
      other.nameEn == nameEn &&
      other.nameZh == nameZh &&
      other.transition == transition &&
      other.durationSeconds == durationSeconds &&
      other.acrossfadeEnabled == acrossfadeEnabled &&
      other.curve1 == curve1 &&
      other.curve2 == curve2;

  @override
  int get hashCode => Object.hash(
    id,
    nameEn,
    nameZh,
    transition,
    durationSeconds,
    acrossfadeEnabled,
    curve1,
    curve2,
  );
}
