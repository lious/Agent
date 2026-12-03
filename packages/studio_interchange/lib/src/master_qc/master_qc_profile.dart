/// Built-in and custom Master QC delivery profiles.
/// Web-safe: this library does not import the dart IO library.
library;

import 'master_qc_json.dart';
import 'master_qc_validate.dart';

/// Normalized subtitle / title-safe insets plus a small overflow slack.
final class MasterQcSubtitleSafeArea {
  factory MasterQcSubtitleSafeArea({
    required double left,
    required double right,
    required double top,
    required double bottom,
    double overflowTolerance = 0.0,
  }) {
    final l = _requireInset(left, 'left');
    final r = _requireInset(right, 'right');
    final t = _requireInset(top, 'top');
    final b = _requireInset(bottom, 'bottom');
    if (l + r >= 1.0) {
      throw ArgumentError.value(
        l + r,
        'left + right',
        'safe-area insets must leave a positive horizontal window',
      );
    }
    if (t + b >= 1.0) {
      throw ArgumentError.value(
        t + b,
        'top + bottom',
        'safe-area insets must leave a positive vertical window',
      );
    }
    final tolerance = canonicalizeFinite(
      overflowTolerance,
      'overflowTolerance',
    );
    if (tolerance < 0.0) {
      throw ArgumentError.value(
        overflowTolerance,
        'overflowTolerance',
        'must be >= 0',
      );
    }
    return MasterQcSubtitleSafeArea._(
      left: l,
      right: r,
      top: t,
      bottom: b,
      overflowTolerance: tolerance,
    );
  }

  const MasterQcSubtitleSafeArea._({
    required this.left,
    required this.right,
    required this.top,
    required this.bottom,
    required this.overflowTolerance,
  });

  /// Normalized inset from the left edge in `0 .. 0.5`.
  final double left;

  /// Normalized inset from the right edge in `0 .. 0.5`.
  final double right;

  /// Normalized inset from the top edge in `0 .. 0.5`.
  final double top;

  /// Normalized inset from the bottom edge in `0 .. 0.5`.
  final double bottom;

  /// Allowed excursion past the safe edge before a finding is emitted.
  final double overflowTolerance;

  static double _requireInset(double value, String name) {
    final normalized = canonicalizeFinite(value, name);
    if (normalized < 0.0 || normalized > 0.5) {
      throw ArgumentError.value(value, name, 'must be in the range 0.0..=0.5');
    }
    return normalized;
  }

  factory MasterQcSubtitleSafeArea.fromJson(
    Object? json, {
    String path = 'subtitleSafeArea',
  }) {
    final map = asJsonMap(json, path);
    return MasterQcSubtitleSafeArea(
      left: requireJsonFinite(map['left'], '$path.left'),
      right: requireJsonFinite(map['right'], '$path.right'),
      top: requireJsonFinite(map['top'], '$path.top'),
      bottom: requireJsonFinite(map['bottom'], '$path.bottom'),
      overflowTolerance: requireJsonFinite(
        map['overflowTolerance'],
        '$path.overflowTolerance',
      ),
    );
  }

  Map<String, Object?> toJson() => toCanonicalJson();

  Map<String, Object?> toCanonicalJson() => orderedMap({
    'bottom': bottom,
    'left': left,
    'overflowTolerance': overflowTolerance,
    'right': right,
    'top': top,
  });

  String toCanonicalJsonString() => encodeCanonicalJson(toCanonicalJson());

  @override
  bool operator ==(Object other) =>
      other is MasterQcSubtitleSafeArea &&
      other.left == left &&
      other.right == right &&
      other.top == top &&
      other.bottom == bottom &&
      other.overflowTolerance == overflowTolerance;

  @override
  int get hashCode => Object.hash(left, right, top, bottom, overflowTolerance);
}

/// Delivery-profile thresholds for black frames, freezes, A/V sync,
/// loudness / true peak, and subtitle geometry.
final class MasterQcProfile {
  factory MasterQcProfile({
    required String profileId,
    required String displayName,
    required int maxBlackFrameDurationMs,
    required int warningBlackFrameDurationMs,
    required double blackLumaThreshold,
    required int maxFreezeFrameDurationMs,
    required int warningFreezeFrameDurationMs,
    required double freezeMotionThreshold,
    required double maxAvSyncDriftMs,
    required double warningAvSyncDriftMs,
    required double maxTruePeakDbtp,
    required double warningTruePeakDbtp,
    required double targetLoudnessLufs,
    required double loudnessToleranceLu,
    required double warningLoudnessToleranceLu,
    required MasterQcSubtitleSafeArea subtitleSafeArea,
  }) {
    final id = requireNonEmptyString(profileId, 'profileId');
    final name = requireNonEmptyString(displayName, 'displayName');
    final maxBlack = requireIntArg(
      maxBlackFrameDurationMs,
      'maxBlackFrameDurationMs',
    );
    final warnBlack = requireIntArg(
      warningBlackFrameDurationMs,
      'warningBlackFrameDurationMs',
    );
    if (warnBlack > maxBlack) {
      throw ArgumentError.value(
        warningBlackFrameDurationMs,
        'warningBlackFrameDurationMs',
        'must be <= maxBlackFrameDurationMs ($maxBlack)',
      );
    }
    final blackLuma = canonicalizeFinite(
      blackLumaThreshold,
      'blackLumaThreshold',
    );
    if (blackLuma < 0.0 || blackLuma > 1.0) {
      throw ArgumentError.value(
        blackLumaThreshold,
        'blackLumaThreshold',
        'must be in the range 0.0..=1.0',
      );
    }
    final maxFreeze = requireIntArg(
      maxFreezeFrameDurationMs,
      'maxFreezeFrameDurationMs',
    );
    final warnFreeze = requireIntArg(
      warningFreezeFrameDurationMs,
      'warningFreezeFrameDurationMs',
    );
    if (warnFreeze > maxFreeze) {
      throw ArgumentError.value(
        warningFreezeFrameDurationMs,
        'warningFreezeFrameDurationMs',
        'must be <= maxFreezeFrameDurationMs ($maxFreeze)',
      );
    }
    final freezeMotion = canonicalizeFinite(
      freezeMotionThreshold,
      'freezeMotionThreshold',
    );
    if (freezeMotion < 0.0) {
      throw ArgumentError.value(
        freezeMotionThreshold,
        'freezeMotionThreshold',
        'must be >= 0',
      );
    }
    final maxSync = canonicalizeFinite(maxAvSyncDriftMs, 'maxAvSyncDriftMs');
    if (maxSync < 0.0) {
      throw ArgumentError.value(
        maxAvSyncDriftMs,
        'maxAvSyncDriftMs',
        'must be >= 0',
      );
    }
    final warnSync = canonicalizeFinite(
      warningAvSyncDriftMs,
      'warningAvSyncDriftMs',
    );
    if (warnSync < 0.0) {
      throw ArgumentError.value(
        warningAvSyncDriftMs,
        'warningAvSyncDriftMs',
        'must be >= 0',
      );
    }
    if (warnSync > maxSync) {
      throw ArgumentError.value(
        warningAvSyncDriftMs,
        'warningAvSyncDriftMs',
        'must be <= maxAvSyncDriftMs ($maxSync)',
      );
    }
    final maxPeak = canonicalizeFinite(maxTruePeakDbtp, 'maxTruePeakDbtp');
    final warnPeak = canonicalizeFinite(
      warningTruePeakDbtp,
      'warningTruePeakDbtp',
    );
    if (warnPeak > maxPeak) {
      throw ArgumentError.value(
        warningTruePeakDbtp,
        'warningTruePeakDbtp',
        'must be <= maxTruePeakDbtp ($maxPeak)',
      );
    }
    final targetLufs = canonicalizeFinite(
      targetLoudnessLufs,
      'targetLoudnessLufs',
    );
    final loudnessTol = canonicalizeFinite(
      loudnessToleranceLu,
      'loudnessToleranceLu',
    );
    if (loudnessTol < 0.0) {
      throw ArgumentError.value(
        loudnessToleranceLu,
        'loudnessToleranceLu',
        'must be >= 0',
      );
    }
    final warnLoudness = canonicalizeFinite(
      warningLoudnessToleranceLu,
      'warningLoudnessToleranceLu',
    );
    if (warnLoudness < 0.0) {
      throw ArgumentError.value(
        warningLoudnessToleranceLu,
        'warningLoudnessToleranceLu',
        'must be >= 0',
      );
    }
    if (warnLoudness > loudnessTol) {
      throw ArgumentError.value(
        warningLoudnessToleranceLu,
        'warningLoudnessToleranceLu',
        'must be <= loudnessToleranceLu ($loudnessTol)',
      );
    }
    return MasterQcProfile._(
      profileId: id,
      displayName: name,
      maxBlackFrameDurationMs: maxBlack,
      warningBlackFrameDurationMs: warnBlack,
      blackLumaThreshold: blackLuma,
      maxFreezeFrameDurationMs: maxFreeze,
      warningFreezeFrameDurationMs: warnFreeze,
      freezeMotionThreshold: freezeMotion,
      maxAvSyncDriftMs: maxSync,
      warningAvSyncDriftMs: warnSync,
      maxTruePeakDbtp: maxPeak,
      warningTruePeakDbtp: warnPeak,
      targetLoudnessLufs: targetLufs,
      loudnessToleranceLu: loudnessTol,
      warningLoudnessToleranceLu: warnLoudness,
      subtitleSafeArea: subtitleSafeArea,
    );
  }

  const MasterQcProfile._({
    required this.profileId,
    required this.displayName,
    required this.maxBlackFrameDurationMs,
    required this.warningBlackFrameDurationMs,
    required this.blackLumaThreshold,
    required this.maxFreezeFrameDurationMs,
    required this.warningFreezeFrameDurationMs,
    required this.freezeMotionThreshold,
    required this.maxAvSyncDriftMs,
    required this.warningAvSyncDriftMs,
    required this.maxTruePeakDbtp,
    required this.warningTruePeakDbtp,
    required this.targetLoudnessLufs,
    required this.loudnessToleranceLu,
    required this.warningLoudnessToleranceLu,
    required this.subtitleSafeArea,
  });

  final String profileId;
  final String displayName;
  final int maxBlackFrameDurationMs;
  final int warningBlackFrameDurationMs;
  final double blackLumaThreshold;
  final int maxFreezeFrameDurationMs;
  final int warningFreezeFrameDurationMs;
  final double freezeMotionThreshold;
  final double maxAvSyncDriftMs;
  final double warningAvSyncDriftMs;
  final double maxTruePeakDbtp;
  final double warningTruePeakDbtp;
  final double targetLoudnessLufs;
  final double loudnessToleranceLu;
  final double warningLoudnessToleranceLu;
  final MasterQcSubtitleSafeArea subtitleSafeArea;

  /// YouTube / 4K web delivery: -14 LUFS ±1.5 LU, -1.0 dBTP, ~45 ms sync.
  static final youtube4kWeb = MasterQcProfile(
    profileId: 'youtube_4k_web',
    displayName: 'YouTube 4K Web',
    maxBlackFrameDurationMs: 2000,
    warningBlackFrameDurationMs: 1000,
    blackLumaThreshold: 0.025,
    maxFreezeFrameDurationMs: 3000,
    warningFreezeFrameDurationMs: 1500,
    freezeMotionThreshold: 0.002,
    maxAvSyncDriftMs: 45,
    warningAvSyncDriftMs: 25,
    maxTruePeakDbtp: -1.0,
    warningTruePeakDbtp: -1.0,
    targetLoudnessLufs: -14.0,
    loudnessToleranceLu: 1.5,
    warningLoudnessToleranceLu: 1.0,
    subtitleSafeArea: MasterQcSubtitleSafeArea(
      left: 0.05,
      right: 0.05,
      top: 0.05,
      bottom: 0.05,
    ),
  );

  /// Vertical short-form social: tighter head/tail safe areas and shorter
  /// black / freeze budgets, with a slightly wider loudness window.
  static final shortVerticalSocial = MasterQcProfile(
    profileId: 'short_vertical_social',
    displayName: 'Short Vertical Social',
    maxBlackFrameDurationMs: 800,
    warningBlackFrameDurationMs: 400,
    blackLumaThreshold: 0.025,
    maxFreezeFrameDurationMs: 1200,
    warningFreezeFrameDurationMs: 600,
    freezeMotionThreshold: 0.002,
    maxAvSyncDriftMs: 45,
    warningAvSyncDriftMs: 30,
    maxTruePeakDbtp: -1.0,
    warningTruePeakDbtp: -1.0,
    targetLoudnessLufs: -14.0,
    loudnessToleranceLu: 2.0,
    warningLoudnessToleranceLu: 1.5,
    subtitleSafeArea: MasterQcSubtitleSafeArea(
      left: 0.08,
      right: 0.08,
      top: 0.15,
      bottom: 0.22,
    ),
  );

  /// Broadcast EBU R128: -23 LUFS ±1.0 LU (warning at ±0.5 LU),
  /// -1.0 dBTP, ±25 ms sync, and EBU title-safe 10% insets.
  static final broadcastEbuR128 = MasterQcProfile(
    profileId: 'broadcast_ebu_r128',
    displayName: 'Broadcast EBU R128',
    maxBlackFrameDurationMs: 1000,
    warningBlackFrameDurationMs: 400,
    blackLumaThreshold: 0.02,
    maxFreezeFrameDurationMs: 1000,
    warningFreezeFrameDurationMs: 400,
    freezeMotionThreshold: 0.0015,
    maxAvSyncDriftMs: 25,
    warningAvSyncDriftMs: 16,
    maxTruePeakDbtp: -1.0,
    warningTruePeakDbtp: -1.0,
    targetLoudnessLufs: -23.0,
    loudnessToleranceLu: 1.0,
    warningLoudnessToleranceLu: 0.5,
    subtitleSafeArea: MasterQcSubtitleSafeArea(
      left: 0.10,
      right: 0.10,
      top: 0.10,
      bottom: 0.10,
    ),
  );

  /// All built-in delivery profiles, in a stable declaration order.
  static final List<MasterQcProfile> builtInProfiles = List.unmodifiable([
    youtube4kWeb,
    shortVerticalSocial,
    broadcastEbuR128,
  ]);

  /// Look up a built-in profile by [profileId].
  static MasterQcProfile byId(String profileId) {
    final id = requireNonEmptyString(profileId, 'profileId');
    for (final profile in builtInProfiles) {
      if (profile.profileId == id) {
        return profile;
      }
    }
    throw ArgumentError.value(
      profileId,
      'profileId',
      'unknown built-in Master QC profile',
    );
  }

  factory MasterQcProfile.fromJson(Object? json, {String path = 'profile'}) {
    final map = asJsonMap(json, path);
    return MasterQcProfile(
      profileId: requireJsonString(map['profileId'], '$path.profileId'),
      displayName: requireJsonString(map['displayName'], '$path.displayName'),
      maxBlackFrameDurationMs: requireJsonInt(
        map['maxBlackFrameDurationMs'],
        '$path.maxBlackFrameDurationMs',
        min: 0,
      ),
      warningBlackFrameDurationMs: requireJsonInt(
        map['warningBlackFrameDurationMs'],
        '$path.warningBlackFrameDurationMs',
        min: 0,
      ),
      blackLumaThreshold: requireJsonFinite(
        map['blackLumaThreshold'],
        '$path.blackLumaThreshold',
      ),
      maxFreezeFrameDurationMs: requireJsonInt(
        map['maxFreezeFrameDurationMs'],
        '$path.maxFreezeFrameDurationMs',
        min: 0,
      ),
      warningFreezeFrameDurationMs: requireJsonInt(
        map['warningFreezeFrameDurationMs'],
        '$path.warningFreezeFrameDurationMs',
        min: 0,
      ),
      freezeMotionThreshold: requireJsonFinite(
        map['freezeMotionThreshold'],
        '$path.freezeMotionThreshold',
      ),
      maxAvSyncDriftMs: requireJsonFinite(
        map['maxAvSyncDriftMs'],
        '$path.maxAvSyncDriftMs',
      ),
      warningAvSyncDriftMs: requireJsonFinite(
        map['warningAvSyncDriftMs'],
        '$path.warningAvSyncDriftMs',
      ),
      maxTruePeakDbtp: requireJsonFinite(
        map['maxTruePeakDbtp'],
        '$path.maxTruePeakDbtp',
      ),
      warningTruePeakDbtp: requireJsonFinite(
        map['warningTruePeakDbtp'],
        '$path.warningTruePeakDbtp',
      ),
      targetLoudnessLufs: requireJsonFinite(
        map['targetLoudnessLufs'],
        '$path.targetLoudnessLufs',
      ),
      loudnessToleranceLu: requireJsonFinite(
        map['loudnessToleranceLu'],
        '$path.loudnessToleranceLu',
      ),
      warningLoudnessToleranceLu: requireJsonFinite(
        map['warningLoudnessToleranceLu'],
        '$path.warningLoudnessToleranceLu',
      ),
      subtitleSafeArea: MasterQcSubtitleSafeArea.fromJson(
        map['subtitleSafeArea'],
        path: '$path.subtitleSafeArea',
      ),
    );
  }

  Map<String, Object?> toJson() => toCanonicalJson();

  Map<String, Object?> toCanonicalJson() => orderedMap({
    'blackLumaThreshold': blackLumaThreshold,
    'displayName': displayName,
    'freezeMotionThreshold': freezeMotionThreshold,
    'loudnessToleranceLu': loudnessToleranceLu,
    'maxAvSyncDriftMs': maxAvSyncDriftMs,
    'maxBlackFrameDurationMs': maxBlackFrameDurationMs,
    'maxFreezeFrameDurationMs': maxFreezeFrameDurationMs,
    'maxTruePeakDbtp': maxTruePeakDbtp,
    'profileId': profileId,
    'subtitleSafeArea': subtitleSafeArea.toCanonicalJson(),
    'targetLoudnessLufs': targetLoudnessLufs,
    'warningAvSyncDriftMs': warningAvSyncDriftMs,
    'warningBlackFrameDurationMs': warningBlackFrameDurationMs,
    'warningFreezeFrameDurationMs': warningFreezeFrameDurationMs,
    'warningLoudnessToleranceLu': warningLoudnessToleranceLu,
    'warningTruePeakDbtp': warningTruePeakDbtp,
  });

  String toCanonicalJsonString() => encodeCanonicalJson(toCanonicalJson());

  @override
  bool operator ==(Object other) =>
      other is MasterQcProfile &&
      other.profileId == profileId &&
      other.displayName == displayName &&
      other.maxBlackFrameDurationMs == maxBlackFrameDurationMs &&
      other.warningBlackFrameDurationMs == warningBlackFrameDurationMs &&
      other.blackLumaThreshold == blackLumaThreshold &&
      other.maxFreezeFrameDurationMs == maxFreezeFrameDurationMs &&
      other.warningFreezeFrameDurationMs == warningFreezeFrameDurationMs &&
      other.freezeMotionThreshold == freezeMotionThreshold &&
      other.maxAvSyncDriftMs == maxAvSyncDriftMs &&
      other.warningAvSyncDriftMs == warningAvSyncDriftMs &&
      other.maxTruePeakDbtp == maxTruePeakDbtp &&
      other.warningTruePeakDbtp == warningTruePeakDbtp &&
      other.targetLoudnessLufs == targetLoudnessLufs &&
      other.loudnessToleranceLu == loudnessToleranceLu &&
      other.warningLoudnessToleranceLu == warningLoudnessToleranceLu &&
      other.subtitleSafeArea == subtitleSafeArea;

  @override
  int get hashCode => Object.hash(
    profileId,
    displayName,
    maxBlackFrameDurationMs,
    warningBlackFrameDurationMs,
    blackLumaThreshold,
    maxFreezeFrameDurationMs,
    warningFreezeFrameDurationMs,
    freezeMotionThreshold,
    maxAvSyncDriftMs,
    warningAvSyncDriftMs,
    maxTruePeakDbtp,
    warningTruePeakDbtp,
    targetLoudnessLufs,
    loudnessToleranceLu,
    warningLoudnessToleranceLu,
    subtitleSafeArea,
  );
}
