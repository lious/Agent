/// Built-in and custom bookend fade presets.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'bookend_fade_exceptions.dart';
import 'bookend_fade_json.dart';

/// Built-in preset id for soft black fade-in + fade-out.
const String softBlackInoutId = 'soft_black_inout';

/// Built-in preset id for open-from-black (fade-in only).
const String openFromBlackId = 'open_from_black';

/// Built-in preset id for close-to-black (fade-out only).
const String closeToBlackId = 'close_to_black';

/// Built-in preset id for report-only (empty filter graph).
const String bookendFadeReportOnlyId = 'report_only';

/// Default soft bookend duration used by built-in presets (0.50 s).
const double bookendFadeDefaultSoftSeconds = 0.5;

/// Immutable bookend fade settings: fade-in / fade-out durations and color.
///
/// Four built-in presets are exposed through [builtInPresets] and
/// [byId]:
/// - [softBlackInout] / `soft_black_inout`: 0.50 s in + 0.50 s out, black
/// - [openFromBlack] / `open_from_black`: fade-in only, black
/// - [closeToBlack] / `close_to_black`: fade-out only, black
/// - [reportOnlyPreset] / `report_only`: empty graph, pixels unchanged
///
/// Durations are time-based (`st` / `d`) so acceptance is frame-rate
/// independent. `NaN` / `Infinity` are rejected and `-0.0` is folded to
/// `0.0`. Web-safe: no `dart:io`.
final class BookendFadePreset {
  /// Creates a preset after applying the documented guard-rails.
  factory BookendFadePreset({
    required String id,
    required String nameEn,
    required String nameZh,
    required double fadeInSeconds,
    required double fadeOutSeconds,
    String color = 'black',
    bool reportOnly = false,
  }) {
    final trimmedId = id.trim();
    if (trimmedId.isEmpty) {
      throw const BookendFadeException(
        BookendFadeErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    final trimmedNameEn = nameEn.trim();
    if (trimmedNameEn.isEmpty) {
      throw const BookendFadeException(
        BookendFadeErrorCode.invalidField,
        'nameEn must be a non-empty string',
      );
    }
    final trimmedNameZh = nameZh.trim();
    if (trimmedNameZh.isEmpty) {
      throw const BookendFadeException(
        BookendFadeErrorCode.invalidField,
        'nameZh must be a non-empty string',
      );
    }
    final trimmedColor = _requireColor(color, 'color');
    final inSeconds = requireRange(
      fadeInSeconds,
      'fadeInSeconds',
      0.0,
      bookendFadeMaxFadeSeconds,
    );
    final outSeconds = requireRange(
      fadeOutSeconds,
      'fadeOutSeconds',
      0.0,
      bookendFadeMaxFadeSeconds,
    );
    if (reportOnly && (inSeconds > 0.0 || outSeconds > 0.0)) {
      throw const BookendFadeException(
        BookendFadeErrorCode.invalidField,
        'reportOnly presets must use zero fade durations',
      );
    }
    return BookendFadePreset._(
      id: trimmedId,
      nameEn: trimmedNameEn,
      nameZh: trimmedNameZh,
      fadeInSeconds: inSeconds,
      fadeOutSeconds: outSeconds,
      color: trimmedColor,
      reportOnly: reportOnly,
    );
  }

  const BookendFadePreset._({
    required this.id,
    required this.nameEn,
    required this.nameZh,
    required this.fadeInSeconds,
    required this.fadeOutSeconds,
    required this.color,
    required this.reportOnly,
  });

  /// Soft black bookends: 0.50 s fade-in and 0.50 s fade-out.
  static const softBlackInout = BookendFadePreset._(
    id: softBlackInoutId,
    nameEn: 'Soft Black In/Out',
    nameZh: '软黑书签淡入淡出',
    fadeInSeconds: bookendFadeDefaultSoftSeconds,
    fadeOutSeconds: bookendFadeDefaultSoftSeconds,
    color: 'black',
    reportOnly: false,
  );

  /// Open from black: fade-in only.
  static const openFromBlack = BookendFadePreset._(
    id: openFromBlackId,
    nameEn: 'Open From Black',
    nameZh: '黑场淡入',
    fadeInSeconds: bookendFadeDefaultSoftSeconds,
    fadeOutSeconds: 0.0,
    color: 'black',
    reportOnly: false,
  );

  /// Close to black: fade-out only.
  static const closeToBlack = BookendFadePreset._(
    id: closeToBlackId,
    nameEn: 'Close To Black',
    nameZh: '淡出至黑场',
    fadeInSeconds: 0.0,
    fadeOutSeconds: bookendFadeDefaultSoftSeconds,
    color: 'black',
    reportOnly: false,
  );

  /// Measure / report only: never emit a pixel-changing filter.
  static const reportOnlyPreset = BookendFadePreset._(
    id: bookendFadeReportOnlyId,
    nameEn: 'Report Only',
    nameZh: '仅报告',
    fadeInSeconds: 0.0,
    fadeOutSeconds: 0.0,
    color: 'black',
    reportOnly: true,
  );

  /// The four built-in presets, in documented order.
  static const builtInPresets = [
    softBlackInout,
    openFromBlack,
    closeToBlack,
    reportOnlyPreset,
  ];

  /// Looks up a built-in preset by [id], trimming surrounding whitespace.
  static BookendFadePreset byId(String id) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw const BookendFadeException(
        BookendFadeErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    for (final preset in builtInPresets) {
      if (preset.id == trimmed) {
        return preset;
      }
    }
    throw BookendFadeException(
      BookendFadeErrorCode.unknownPreset,
      'Unknown bookend fade preset: $trimmed',
    );
  }

  /// Stable snake_case identifier.
  final String id;

  /// English display name.
  final String nameEn;

  /// Chinese display name.
  final String nameZh;

  /// Default fade-in duration in seconds (`d` for `t=in`).
  final double fadeInSeconds;

  /// Default fade-out duration in seconds (`d` for `t=out`).
  final double fadeOutSeconds;

  /// FFmpeg `color` / `c` value (default `black`).
  final String color;

  /// When true the planner never emits a pixel-changing filter.
  final bool reportOnly;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
        'color': color,
        'fadeInSeconds': fadeInSeconds,
        'fadeOutSeconds': fadeOutSeconds,
        'id': id,
        'nameEn': nameEn,
        'nameZh': nameZh,
        'reportOnly': reportOnly,
      };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a preset from JSON. Built-in ids resolve to the shared
  /// const instances; other ids become custom presets.
  factory BookendFadePreset.fromJson(Object? json, [String name = 'preset']) {
    final object = requireObject(json, name);
    final id = requireNonEmptyString(requireField(object, 'id'), '$name.id');
    for (final preset in builtInPresets) {
      if (preset.id == id) {
        return preset;
      }
    }
    return BookendFadePreset(
      id: id,
      nameEn: requireNonEmptyString(
        requireField(object, 'nameEn'),
        '$name.nameEn',
      ),
      nameZh: requireNonEmptyString(
        requireField(object, 'nameZh'),
        '$name.nameZh',
      ),
      fadeInSeconds: requireFinite(
        requireField(object, 'fadeInSeconds'),
        '$name.fadeInSeconds',
      ),
      fadeOutSeconds: requireFinite(
        requireField(object, 'fadeOutSeconds'),
        '$name.fadeOutSeconds',
      ),
      color: requireNonEmptyString(requireField(object, 'color'), '$name.color'),
      reportOnly: requireBool(
        requireField(object, 'reportOnly'),
        '$name.reportOnly',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is BookendFadePreset &&
      other.id == id &&
      other.nameEn == nameEn &&
      other.nameZh == nameZh &&
      other.fadeInSeconds == fadeInSeconds &&
      other.fadeOutSeconds == fadeOutSeconds &&
      other.color == color &&
      other.reportOnly == reportOnly;

  @override
  int get hashCode => Object.hash(
        id,
        nameEn,
        nameZh,
        fadeInSeconds,
        fadeOutSeconds,
        color,
        reportOnly,
      );
}

/// Inclusive upper bound for a single fade duration, in seconds.
const double bookendFadeMaxFadeSeconds = 3600.0;

String _requireColor(String value, String name) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) {
    throw BookendFadeException(
      BookendFadeErrorCode.invalidField,
      '$name must be a non-empty string',
    );
  }
  if (trimmed.contains(',') ||
      trimmed.contains(';') ||
      trimmed.contains('[') ||
      trimmed.contains(']') ||
      trimmed.contains(' ') ||
      trimmed.contains('\n') ||
      trimmed.contains('\r') ||
      trimmed.contains('\u0000')) {
    throw BookendFadeException(
      BookendFadeErrorCode.invalidField,
      '$name must be a single FFmpeg color token without spaces or '
      'filter separators',
    );
  }
  return trimmed;
}
