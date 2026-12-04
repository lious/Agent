/// Built-in and custom freeze-hold presets.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'freeze_hold_enums.dart';
import 'freeze_hold_exceptions.dart';
import 'freeze_hold_json.dart';

/// Built-in preset id for a 1.0 s tail clone hold.
const String tailHold1sId = 'tail_hold_1s';

/// Built-in preset id for a 0.5 s head clone hold.
const String headHold0_5sId = 'head_hold_0_5s';

/// Built-in preset id for a 2.0 s tail clone hold.
const String tailHold2sId = 'tail_hold_2s';

/// Built-in preset id for report-only (empty filter graph).
///
/// Named distinctly from `deinterlace`'s `reportOnlyId` and
/// `bookend_fade`'s `bookendFadeReportOnlyId` so all three can be
/// imported from the package barrel without a collision. The wire
/// id remains `report_only`.
const String freezeHoldReportOnlyId = 'report_only';

/// Default short head hold used by [FreezeHoldPreset.headHold0_5s].
const double freezeHoldDefaultHeadSeconds = 0.5;

/// Default 1 s tail hold used by [FreezeHoldPreset.tailHold1s].
const double freezeHoldDefaultTailSeconds = 1.0;

/// Default 2 s tail hold used by [FreezeHoldPreset.tailHold2s].
const double freezeHoldLongTailSeconds = 2.0;

/// Inclusive upper bound for a single hold duration, in seconds.
const double freezeHoldMaxHoldSeconds = 3600.0;

/// Immutable freeze-hold settings: head / tail clone durations.
///
/// Four built-in presets are exposed through [builtInPresets] and
/// [byId]:
/// - [tailHold1s] / `tail_hold_1s`: 1.0 s tail clone of the last frame
/// - [headHold0_5s] / `head_hold_0_5s`: 0.5 s head clone of the first frame
/// - [tailHold2s] / `tail_hold_2s`: 2.0 s tail clone of the last frame
/// - [reportOnlyPreset] / `report_only`: empty graph, pixels unchanged
///
/// Durations are time-based (`start_duration` / `stop_duration`) so
/// acceptance is frame-rate independent. `NaN` / `Infinity` are
/// rejected and `-0.0` is folded to `0.0`. Web-safe: no `dart:io`.
final class FreezeHoldPreset {
  /// Creates a preset after applying the documented guard-rails.
  factory FreezeHoldPreset({
    required String id,
    required String nameEn,
    required String nameZh,
    required double headHoldSeconds,
    required double tailHoldSeconds,
    bool reportOnly = false,
  }) {
    final trimmedId = id.trim();
    if (trimmedId.isEmpty) {
      throw const FreezeHoldException(
        FreezeHoldErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    final trimmedNameEn = nameEn.trim();
    if (trimmedNameEn.isEmpty) {
      throw const FreezeHoldException(
        FreezeHoldErrorCode.invalidField,
        'nameEn must be a non-empty string',
      );
    }
    final trimmedNameZh = nameZh.trim();
    if (trimmedNameZh.isEmpty) {
      throw const FreezeHoldException(
        FreezeHoldErrorCode.invalidField,
        'nameZh must be a non-empty string',
      );
    }
    final headSeconds = requireRange(
      headHoldSeconds,
      'headHoldSeconds',
      0.0,
      freezeHoldMaxHoldSeconds,
    );
    final tailSeconds = requireRange(
      tailHoldSeconds,
      'tailHoldSeconds',
      0.0,
      freezeHoldMaxHoldSeconds,
    );
    if (reportOnly && (headSeconds > 0.0 || tailSeconds > 0.0)) {
      throw const FreezeHoldException(
        FreezeHoldErrorCode.invalidField,
        'reportOnly presets must use zero hold durations',
      );
    }
    return FreezeHoldPreset._(
      id: trimmedId,
      nameEn: trimmedNameEn,
      nameZh: trimmedNameZh,
      headHoldSeconds: headSeconds,
      tailHoldSeconds: tailSeconds,
      reportOnly: reportOnly,
    );
  }

  const FreezeHoldPreset._({
    required this.id,
    required this.nameEn,
    required this.nameZh,
    required this.headHoldSeconds,
    required this.tailHoldSeconds,
    required this.reportOnly,
  });

  /// Tail hold: clone the last frame for 1.0 s.
  static const tailHold1s = FreezeHoldPreset._(
    id: tailHold1sId,
    nameEn: 'Tail Hold 1s',
    nameZh: '片尾定格 1 秒',
    headHoldSeconds: 0.0,
    tailHoldSeconds: freezeHoldDefaultTailSeconds,
    reportOnly: false,
  );

  /// Head hold: clone the first frame for 0.5 s.
  static const headHold0_5s = FreezeHoldPreset._(
    id: headHold0_5sId,
    nameEn: 'Head Hold 0.5s',
    nameZh: '片首定格 0.5 秒',
    headHoldSeconds: freezeHoldDefaultHeadSeconds,
    tailHoldSeconds: 0.0,
    reportOnly: false,
  );

  /// Tail hold: clone the last frame for 2.0 s.
  static const tailHold2s = FreezeHoldPreset._(
    id: tailHold2sId,
    nameEn: 'Tail Hold 2s',
    nameZh: '片尾定格 2 秒',
    headHoldSeconds: 0.0,
    tailHoldSeconds: freezeHoldLongTailSeconds,
    reportOnly: false,
  );

  /// Measure / report only: never emit a pixel-changing filter.
  static const reportOnlyPreset = FreezeHoldPreset._(
    id: freezeHoldReportOnlyId,
    nameEn: 'Report Only',
    nameZh: '仅报告',
    headHoldSeconds: 0.0,
    tailHoldSeconds: 0.0,
    reportOnly: true,
  );

  /// The four built-in presets, in documented order.
  static const builtInPresets = [
    tailHold1s,
    headHold0_5s,
    tailHold2s,
    reportOnlyPreset,
  ];

  /// Looks up a built-in preset by [id], trimming surrounding whitespace.
  static FreezeHoldPreset byId(String id) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw const FreezeHoldException(
        FreezeHoldErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    for (final preset in builtInPresets) {
      if (preset.id == trimmed) {
        return preset;
      }
    }
    throw FreezeHoldException(
      FreezeHoldErrorCode.unknownPreset,
      'Unknown freeze-hold preset: $trimmed',
    );
  }

  /// Stable snake_case identifier.
  final String id;

  /// English display name.
  final String nameEn;

  /// Chinese display name.
  final String nameZh;

  /// Default head hold duration in seconds (`start_duration`).
  final double headHoldSeconds;

  /// Default tail hold duration in seconds (`stop_duration`).
  final double tailHoldSeconds;

  /// When true the planner never emits a pixel-changing filter.
  final bool reportOnly;

  /// Derived hold position from the stored durations.
  FreezeHoldPosition get position {
    if (reportOnly || (headHoldSeconds <= 0.0 && tailHoldSeconds <= 0.0)) {
      return FreezeHoldPosition.none;
    }
    if (headHoldSeconds > 0.0 && tailHoldSeconds > 0.0) {
      return FreezeHoldPosition.headAndTail;
    }
    if (headHoldSeconds > 0.0) {
      return FreezeHoldPosition.head;
    }
    return FreezeHoldPosition.tail;
  }

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
        'headHoldSeconds': headHoldSeconds,
        'id': id,
        'nameEn': nameEn,
        'nameZh': nameZh,
        'reportOnly': reportOnly,
        'tailHoldSeconds': tailHoldSeconds,
      };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a preset from JSON. Built-in ids resolve to the shared
  /// const instances; other ids become custom presets.
  factory FreezeHoldPreset.fromJson(Object? json, [String name = 'preset']) {
    final object = requireObject(json, name);
    final id = requireNonEmptyString(requireField(object, 'id'), '$name.id');
    for (final preset in builtInPresets) {
      if (preset.id == id) {
        return preset;
      }
    }
    return FreezeHoldPreset(
      id: id,
      nameEn: requireNonEmptyString(
        requireField(object, 'nameEn'),
        '$name.nameEn',
      ),
      nameZh: requireNonEmptyString(
        requireField(object, 'nameZh'),
        '$name.nameZh',
      ),
      headHoldSeconds: requireFinite(
        requireField(object, 'headHoldSeconds'),
        '$name.headHoldSeconds',
      ),
      tailHoldSeconds: requireFinite(
        requireField(object, 'tailHoldSeconds'),
        '$name.tailHoldSeconds',
      ),
      reportOnly: requireBool(
        requireField(object, 'reportOnly'),
        '$name.reportOnly',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is FreezeHoldPreset &&
      other.id == id &&
      other.nameEn == nameEn &&
      other.nameZh == nameZh &&
      other.headHoldSeconds == headHoldSeconds &&
      other.tailHoldSeconds == tailHoldSeconds &&
      other.reportOnly == reportOnly;

  @override
  int get hashCode => Object.hash(
        id,
        nameEn,
        nameZh,
        headHoldSeconds,
        tailHoldSeconds,
        reportOnly,
      );
}
