/// Built-in and custom delivery-bumper presets.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'delivery_bumper_exceptions.dart';
import 'delivery_bumper_json.dart';

/// Inclusive maximum for a single bumper duration (10 minutes).
const int deliveryBumperMaxSegmentMs = 10 * 60 * 1000;

/// Immutable timing and slate-style settings for a delivery pack.
///
/// Four built-in presets are exposed through [builtInPresets] and
/// [byId]:
/// - [youtubeStandard] / `youtube_standard`: ~3 s open, 4 s end card
/// - [tiktokShort] / `tiktok_short`: shorter 1.5 s / 2 s cadence
/// - [podcastVideo] / `podcast_video`: lower thirds follow each
///   speaker's appearance window (with a short fade margin)
/// - [broadcastSlate] / `broadcast_slate`: longer formal slate with
///   scene / take / production rows
///
/// `NaN` / `Infinity` are rejected (not applicable to int timings) and
/// durations must be positive. Web-safe: no `dart:io`.
final class DeliveryBumperPreset {
  /// Creates a preset after applying the documented guard-rails.
  factory DeliveryBumperPreset({
    required String id,
    required String nameEn,
    required String nameZh,
    required int openDurationMs,
    required int endDurationMs,
    required int lowerThirdDurationMs,
    required bool lowerThirdFollowsAppearance,
    required int fadeMs,
    required bool formalSlate,
    required String endTagline,
  }) {
    final trimmedId = id.trim();
    if (trimmedId.isEmpty) {
      throw const DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    final trimmedNameEn = nameEn.trim();
    if (trimmedNameEn.isEmpty) {
      throw const DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'nameEn must be a non-empty string',
      );
    }
    final trimmedNameZh = nameZh.trim();
    if (trimmedNameZh.isEmpty) {
      throw const DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'nameZh must be a non-empty string',
      );
    }
    final trimmedTagline = endTagline.trim();
    if (trimmedTagline.isEmpty) {
      throw const DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'endTagline must be a non-empty string',
      );
    }
    final openMs = requireIntRange(
      openDurationMs,
      'openDurationMs',
      1,
      deliveryBumperMaxSegmentMs,
    );
    final endMs = requireIntRange(
      endDurationMs,
      'endDurationMs',
      1,
      deliveryBumperMaxSegmentMs,
    );
    final lowerMs = requireIntRange(
      lowerThirdDurationMs,
      'lowerThirdDurationMs',
      1,
      deliveryBumperMaxSegmentMs,
    );
    final fade = requireIntRange(fadeMs, 'fadeMs', 0, deliveryBumperMaxSegmentMs);
    if (!lowerThirdFollowsAppearance && fade * 2 >= lowerMs) {
      throw DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'fadeMs * 2 must be < lowerThirdDurationMs, got fadeMs=$fade '
        'lowerThirdDurationMs=$lowerMs',
      );
    }
    if (fade * 2 >= openMs || fade * 2 >= endMs) {
      throw DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'fadeMs * 2 must be < openDurationMs and endDurationMs, '
        'got fadeMs=$fade openDurationMs=$openMs endDurationMs=$endMs',
      );
    }
    return DeliveryBumperPreset._(
      id: trimmedId,
      nameEn: trimmedNameEn,
      nameZh: trimmedNameZh,
      openDurationMs: openMs,
      endDurationMs: endMs,
      lowerThirdDurationMs: lowerMs,
      lowerThirdFollowsAppearance: lowerThirdFollowsAppearance,
      fadeMs: fade,
      formalSlate: formalSlate,
      endTagline: trimmedTagline,
    );
  }

  const DeliveryBumperPreset._({
    required this.id,
    required this.nameEn,
    required this.nameZh,
    required this.openDurationMs,
    required this.endDurationMs,
    required this.lowerThirdDurationMs,
    required this.lowerThirdFollowsAppearance,
    required this.fadeMs,
    required this.formalSlate,
    required this.endTagline,
  });

  /// YouTube-style pack: 3 s open bumper, 4 s end card, 4 s name super.
  static const youtubeStandard = DeliveryBumperPreset._(
    id: youtubeStandardId,
    nameEn: 'YouTube Standard',
    nameZh: 'YouTube 标准包装',
    openDurationMs: 3000,
    endDurationMs: 4000,
    lowerThirdDurationMs: 4000,
    lowerThirdFollowsAppearance: false,
    fadeMs: 0,
    formalSlate: false,
    endTagline: 'Thanks for watching',
  );

  /// Short-form vertical cadence: 1.5 s open, 2 s end, 2 s name super.
  static const tiktokShort = DeliveryBumperPreset._(
    id: tiktokShortId,
    nameEn: 'TikTok Short',
    nameZh: '短视频包装',
    openDurationMs: 1500,
    endDurationMs: 2000,
    lowerThirdDurationMs: 2000,
    lowerThirdFollowsAppearance: false,
    fadeMs: 0,
    formalSlate: false,
    endTagline: 'Follow for more',
  );

  /// Podcast / talk: lower thirds track each speaker's appearance
  /// window. The body-visible interval equals the appearance window;
  /// a 200 ms in/out fade margin may extend [DeliveryBumperSegment.startMs]
  /// / [DeliveryBumperSegment.endMs] slightly past that window.
  static const podcastVideo = DeliveryBumperPreset._(
    id: podcastVideoId,
    nameEn: 'Podcast Video',
    nameZh: '播客影像包装',
    openDurationMs: 2000,
    endDurationMs: 2500,
    lowerThirdDurationMs: 4000,
    lowerThirdFollowsAppearance: true,
    fadeMs: 200,
    formalSlate: false,
    endTagline: 'Listen and subscribe',
  );

  /// Formal broadcast slate: 5 s head slate with scene/take rows,
  /// 5 s end card, 5 s name super.
  static const broadcastSlate = DeliveryBumperPreset._(
    id: broadcastSlateId,
    nameEn: 'Broadcast Slate',
    nameZh: '播出场记板',
    openDurationMs: 5000,
    endDurationMs: 5000,
    lowerThirdDurationMs: 5000,
    lowerThirdFollowsAppearance: false,
    fadeMs: 0,
    formalSlate: true,
    endTagline: 'END OF PROGRAM',
  );

  /// Wire id for [youtubeStandard].
  static const youtubeStandardId = 'youtube_standard';

  /// Wire id for [tiktokShort].
  static const tiktokShortId = 'tiktok_short';

  /// Wire id for [podcastVideo].
  static const podcastVideoId = 'podcast_video';

  /// Wire id for [broadcastSlate].
  static const broadcastSlateId = 'broadcast_slate';

  /// Built-in presets in documented order.
  static const List<DeliveryBumperPreset> builtInPresets = [
    youtubeStandard,
    tiktokShort,
    podcastVideo,
    broadcastSlate,
  ];

  /// Looks up a built-in preset by [id] (trimmed). Throws
  /// [DeliveryBumperErrorCode.unknownPreset] when the id is not built
  /// in, or [DeliveryBumperErrorCode.invalidField] when [id] is empty.
  static DeliveryBumperPreset byId(String id) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw const DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    for (final preset in builtInPresets) {
      if (preset.id == trimmed) {
        return preset;
      }
    }
    throw DeliveryBumperException(
      DeliveryBumperErrorCode.unknownPreset,
      'Unknown delivery-bumper preset: $trimmed',
    );
  }

  /// Stable non-empty identifier.
  final String id;

  /// English display name.
  final String nameEn;

  /// Chinese display name.
  final String nameZh;

  /// Open-bumper duration in milliseconds.
  final int openDurationMs;

  /// End-card duration in milliseconds.
  final int endDurationMs;

  /// Fixed lower-third duration when [lowerThirdFollowsAppearance]
  /// is false. Ignored as a cap on the body window when following
  /// appearance (the appearance window itself is the body).
  final int lowerThirdDurationMs;

  /// When true, the lower-third body window equals the speaker
  /// appearance window (podcast behaviour).
  final bool lowerThirdFollowsAppearance;

  /// Optional in/out fade margin in milliseconds. Applied around
  /// the body-visible window and recorded on each segment; the ASS
  /// document uses `{\fad}`. Zero disables the margin.
  final int fadeMs;

  /// When true, the open bumper is a formal slate (scene / take /
  /// production rows are rendered when provided).
  final bool formalSlate;

  /// End-card tagline drawn under the title.
  final String endTagline;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'endDurationMs': endDurationMs,
    'endTagline': endTagline,
    'fadeMs': fadeMs,
    'formalSlate': formalSlate,
    'id': id,
    'lowerThirdDurationMs': lowerThirdDurationMs,
    'lowerThirdFollowsAppearance': lowerThirdFollowsAppearance,
    'nameEn': nameEn,
    'nameZh': nameZh,
    'openDurationMs': openDurationMs,
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a preset (built-in or custom) from JSON.
  factory DeliveryBumperPreset.fromJson(
    Object? json, [
    String name = 'preset',
  ]) {
    final object = requireObject(json, name);
    return DeliveryBumperPreset(
      id: requireNonEmptyString(requireField(object, 'id'), '$name.id'),
      nameEn: requireNonEmptyString(
        requireField(object, 'nameEn'),
        '$name.nameEn',
      ),
      nameZh: requireNonEmptyString(
        requireField(object, 'nameZh'),
        '$name.nameZh',
      ),
      openDurationMs: requireInt(
        requireField(object, 'openDurationMs'),
        '$name.openDurationMs',
      ),
      endDurationMs: requireInt(
        requireField(object, 'endDurationMs'),
        '$name.endDurationMs',
      ),
      lowerThirdDurationMs: requireInt(
        requireField(object, 'lowerThirdDurationMs'),
        '$name.lowerThirdDurationMs',
      ),
      lowerThirdFollowsAppearance: requireBool(
        requireField(object, 'lowerThirdFollowsAppearance'),
        '$name.lowerThirdFollowsAppearance',
      ),
      fadeMs: requireInt(requireField(object, 'fadeMs'), '$name.fadeMs'),
      formalSlate: requireBool(
        requireField(object, 'formalSlate'),
        '$name.formalSlate',
      ),
      endTagline: requireNonEmptyString(
        requireField(object, 'endTagline'),
        '$name.endTagline',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DeliveryBumperPreset &&
      other.id == id &&
      other.nameEn == nameEn &&
      other.nameZh == nameZh &&
      other.openDurationMs == openDurationMs &&
      other.endDurationMs == endDurationMs &&
      other.lowerThirdDurationMs == lowerThirdDurationMs &&
      other.lowerThirdFollowsAppearance == lowerThirdFollowsAppearance &&
      other.fadeMs == fadeMs &&
      other.formalSlate == formalSlate &&
      other.endTagline == endTagline;

  @override
  int get hashCode => Object.hash(
    id,
    nameEn,
    nameZh,
    openDurationMs,
    endDurationMs,
    lowerThirdDurationMs,
    lowerThirdFollowsAppearance,
    fadeMs,
    formalSlate,
    endTagline,
  );
}
