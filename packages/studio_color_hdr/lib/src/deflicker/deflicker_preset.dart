/// Built-in frame-to-frame deflicker presets.
/// Web-safe: no `dart:io`.
library;

import '../optical/optical_json.dart';
import '../optical/optical_validate.dart';
import 'deflicker_codes.dart';
import 'deflicker_hash.dart';

/// Smoothing modes accepted by FFmpeg 7.1.5 `deflicker` (`mode` / `m`).
/// Identifiers match the filter help exactly.
enum DeflickerMode {
  am,
  gm,
  hm,
  qm,
  cm,
  pm,
  median;

  /// FFmpeg `mode` / `m` token.
  String get id => name;

  static const List<DeflickerMode> catalog = <DeflickerMode>[
    DeflickerMode.am,
    DeflickerMode.gm,
    DeflickerMode.hm,
    DeflickerMode.qm,
    DeflickerMode.cm,
    DeflickerMode.pm,
    DeflickerMode.median,
  ];

  static DeflickerMode fromId(String id) {
    return DeflickerMode.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throwInvalid(deflickerInvalid, 'mode'),
    );
  }
}

/// Four catalogued deflicker targets for [DeflickerPlanner].
/// Identifiers are stable snake_case strings matching the
/// Increment 25.03 brief.
enum DeflickerPresetId {
  interviewLights('interview_lights', '访谈灯光', 'Interview Lights'),
  timelapseSmooth('timelapse_smooth', '延时平滑', 'Timelapse Smooth'),
  archivalGentle('archival_gentle', '档案保守', 'Archival Gentle'),
  reportOnly('report_only', '仅报告', 'Report Only');

  const DeflickerPresetId(this.id, this.nameZh, this.nameEn);

  /// Stable snake_case identifier.
  final String id;
  final String nameZh;
  final String nameEn;

  static const List<DeflickerPresetId> catalog = <DeflickerPresetId>[
    DeflickerPresetId.interviewLights,
    DeflickerPresetId.timelapseSmooth,
    DeflickerPresetId.archivalGentle,
    DeflickerPresetId.reportOnly,
  ];

  static DeflickerPresetId fromId(String id) {
    return DeflickerPresetId.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throwInvalid(deflickerUnknownPreset, 'presetId'),
    );
  }
}

/// A validated deflicker window and smoothing mode, plus whether the
/// preset is measurement-only.
final class DeflickerPreset {
  DeflickerPreset({
    required this.id,
    required this.size,
    required this.mode,
    required this.reportOnly,
  }) {
    _validate();
  }

  static const jsonKeys = <String>[
    'id',
    'mode',
    'nameEn',
    'nameZh',
    'reportOnly',
    'size',
  ];

  final DeflickerPresetId id;

  /// Sliding window length forwarded as FFmpeg `deflicker` `size`.
  final int size;

  /// Smoothing mode forwarded as FFmpeg `deflicker` `mode`.
  final DeflickerMode mode;

  /// When true the planner never emits a pixel-changing filter.
  final bool reportOnly;

  String get nameZh => id.nameZh;
  String get nameEn => id.nameEn;

  /// Short window, arithmetic mean: interview / practical-light flicker.
  /// (`am` or `median` are both allowed; `am` damps periodic lamp
  /// flicker that `median` leaves nearly untouched on FFmpeg 7.1.5.)
  static final interviewLights = DeflickerPreset(
    id: DeflickerPresetId.interviewLights,
    size: deflickerInterviewWindowSize,
    mode: DeflickerMode.am,
    reportOnly: false,
  );

  /// Longer window, arithmetic mean: timelapse exposure pumping.
  static final timelapseSmooth = DeflickerPreset(
    id: DeflickerPresetId.timelapseSmooth,
    size: deflickerTimelapseWindowSize,
    mode: DeflickerMode.am,
    reportOnly: false,
  );

  /// Conservative short window, arithmetic mean: archival footage.
  static final archivalGentle = DeflickerPreset(
    id: DeflickerPresetId.archivalGentle,
    size: deflickerArchivalWindowSize,
    mode: DeflickerMode.am,
    reportOnly: false,
  );

  /// Measure flicker only; never emit a filter or change pixels.
  static final reportOnlyPreset = DeflickerPreset(
    id: DeflickerPresetId.reportOnly,
    size: deflickerDefaultWindowSize,
    mode: DeflickerMode.am,
    reportOnly: true,
  );

  static final List<DeflickerPreset> catalog = <DeflickerPreset>[
    interviewLights,
    timelapseSmooth,
    archivalGentle,
    reportOnlyPreset,
  ];

  static DeflickerPreset byId(DeflickerPresetId id) {
    switch (id) {
      case DeflickerPresetId.interviewLights:
        return interviewLights;
      case DeflickerPresetId.timelapseSmooth:
        return timelapseSmooth;
      case DeflickerPresetId.archivalGentle:
        return archivalGentle;
      case DeflickerPresetId.reportOnly:
        return reportOnlyPreset;
    }
  }

  static DeflickerPreset fromId(String id) =>
      byId(DeflickerPresetId.fromId(id));

  void _validate() {
    requireIntInRange(
      size,
      'size',
      code: deflickerInvalid,
      min: deflickerMinWindowSize,
      max: deflickerMaxWindowSize,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id.id,
    'mode': mode.id,
    'nameEn': nameEn,
    'nameZh': nameZh,
    'reportOnly': reportOnly,
    'size': size,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  String get canonicalHash => deflickerCanonicalHash(toJson());

  factory DeflickerPreset.fromJson(Map<String, dynamic> json) {
    final id = requireNonEmptyString(json['id'], 'id', code: deflickerInvalid);
    final reportOnly = json['reportOnly'];
    if (reportOnly is! bool) {
      throwInvalid(deflickerInvalid, 'reportOnly');
    }
    final nameZh = requireNonEmptyString(
      json['nameZh'],
      'nameZh',
      code: deflickerInvalid,
    );
    final nameEn = requireNonEmptyString(
      json['nameEn'],
      'nameEn',
      code: deflickerInvalid,
    );
    final preset = DeflickerPreset(
      id: DeflickerPresetId.fromId(id),
      size: requireIntInRange(
        json['size'],
        'size',
        code: deflickerInvalid,
        min: deflickerMinWindowSize,
        max: deflickerMaxWindowSize,
      ),
      mode: DeflickerMode.fromId(
        requireNonEmptyString(json['mode'], 'mode', code: deflickerInvalid),
      ),
      reportOnly: reportOnly,
    );
    if (preset.nameZh != nameZh || preset.nameEn != nameEn) {
      throwInvalid(deflickerInvalid, 'preset');
    }
    if (preset != byId(preset.id)) {
      throwInvalid(deflickerInvalid, 'preset');
    }
    return byId(preset.id);
  }

  @override
  bool operator ==(Object other) {
    return other is DeflickerPreset &&
        other.id == id &&
        other.size == size &&
        other.mode == mode &&
        other.reportOnly == reportOnly;
  }

  @override
  int get hashCode => Object.hash(id, size, mode, reportOnly);
}
