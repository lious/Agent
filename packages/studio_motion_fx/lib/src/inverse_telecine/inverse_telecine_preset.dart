/// Built-in and custom inverse-telecine presets.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'inverse_telecine_enums.dart';
import 'inverse_telecine_exceptions.dart';
import 'inverse_telecine_json.dart';

/// Built-in preset id for 2:3 inverse telecine with top-field-first order.
const String ivtc23TffId = 'ivtc_23_tff';

/// Built-in preset id for 2:3 inverse telecine with bottom-field-first order.
const String ivtc23BffId = 'ivtc_23_bff';

/// Built-in preset id for report-only (empty filter graph).
///
/// Named distinctly from the other planners' `*ReportOnlyId`
/// constants so every planner can be imported from the package
/// barrel without a collision. The wire id remains `report_only`.
const String inverseTelecineReportOnlyId = 'report_only';

/// Locked FFmpeg `decimate` cycle for 2:3 inverse telecine.
const int inverseTelecineCycle = 5;

/// Documented 2:3 telecine pattern echoed on plans (not a filter option).
const String inverseTelecinePattern = '23';

/// Locked FFmpeg `fieldmatch` match mode for this phase.
const InverseTelecineMatchMode inverseTelecineLockedMode =
    InverseTelecineMatchMode.pc;

/// Input pad written on applied graphs.
const String inverseTelecineInputPad = '0:v';

/// Output pad written on applied graphs. Not a deinterlace pad name.
const String inverseTelecineOutputPad = 'vout';

/// Locked export graph for [InverseTelecinePreset.ivtc23Tff].
const String ivtc23TffExportGraph =
    '[0:v]fieldmatch=order=tff:mode=pc,decimate=cycle=5,format=yuv420p[vout]';

/// Locked export graph for [InverseTelecinePreset.ivtc23Bff].
const String ivtc23BffExportGraph =
    '[0:v]fieldmatch=order=bff:mode=pc,decimate=cycle=5,format=yuv420p[vout]';

/// Immutable inverse-telecine settings: declared field order, locked
/// `mode=pc`, locked `cycle=5`, and whether this is a 2:3 telecine
/// apply preset.
///
/// Three built-in presets are exposed through [builtInPresets] and
/// [byId]:
/// - [ivtc23Tff] / `ivtc_23_tff`: locked TFF export graph
/// - [ivtc23Bff] / `ivtc_23_bff`: locked BFF export graph
/// - [reportOnlyPreset] / `report_only`: empty graph, pixels unchanged
///
/// `NaN` / `Infinity` are rejected and `-0.0` is folded to `0.0`.
/// Web-safe: no `dart:io`.
final class InverseTelecinePreset {
  /// Creates a preset after applying the documented guard-rails.
  factory InverseTelecinePreset({
    required String id,
    required String nameEn,
    required String nameZh,
    InverseTelecineFieldOrder? fieldOrder,
    InverseTelecineMatchMode matchMode = inverseTelecineLockedMode,
    int cycle = inverseTelecineCycle,
    bool reportOnly = false,
    bool telecineDeclared = false,
  }) {
    final trimmedId = id.trim();
    if (trimmedId.isEmpty) {
      throw const InverseTelecineException(
        InverseTelecineErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    final trimmedNameEn = nameEn.trim();
    if (trimmedNameEn.isEmpty) {
      throw const InverseTelecineException(
        InverseTelecineErrorCode.invalidField,
        'nameEn must be a non-empty string',
      );
    }
    final trimmedNameZh = nameZh.trim();
    if (trimmedNameZh.isEmpty) {
      throw const InverseTelecineException(
        InverseTelecineErrorCode.invalidField,
        'nameZh must be a non-empty string',
      );
    }
    if (matchMode != inverseTelecineLockedMode) {
      throw InverseTelecineException(
        InverseTelecineErrorCode.invalidField,
        'matchMode must be ${inverseTelecineLockedMode.id}, got ${matchMode.id}',
      );
    }
    if (cycle != inverseTelecineCycle) {
      throw const InverseTelecineException(
        InverseTelecineErrorCode.invalidField,
        'cycle must be $inverseTelecineCycle (2:3 decimate), got a '
        'different value',
      );
    }
    return InverseTelecinePreset._(
      id: trimmedId,
      nameEn: trimmedNameEn,
      nameZh: trimmedNameZh,
      fieldOrder: fieldOrder,
      matchMode: matchMode,
      cycle: cycle,
      reportOnly: reportOnly,
      telecineDeclared: telecineDeclared,
    );
  }

  const InverseTelecinePreset._({
    required this.id,
    required this.nameEn,
    required this.nameZh,
    required this.fieldOrder,
    required this.matchMode,
    required this.cycle,
    required this.reportOnly,
    required this.telecineDeclared,
  });

  /// 2:3 inverse telecine assuming top-field-first telecine material.
  static const ivtc23Tff = InverseTelecinePreset._(
    id: ivtc23TffId,
    nameEn: '2:3 Inverse Telecine TFF',
    nameZh: '2:3 逆电编顶场优先',
    fieldOrder: InverseTelecineFieldOrder.tff,
    matchMode: inverseTelecineLockedMode,
    cycle: inverseTelecineCycle,
    reportOnly: false,
    telecineDeclared: true,
  );

  /// 2:3 inverse telecine assuming bottom-field-first telecine material.
  static const ivtc23Bff = InverseTelecinePreset._(
    id: ivtc23BffId,
    nameEn: '2:3 Inverse Telecine BFF',
    nameZh: '2:3 逆电编底场优先',
    fieldOrder: InverseTelecineFieldOrder.bff,
    matchMode: inverseTelecineLockedMode,
    cycle: inverseTelecineCycle,
    reportOnly: false,
    telecineDeclared: true,
  );

  /// Measure / report only: never emit a pixel-changing filter.
  static const reportOnlyPreset = InverseTelecinePreset._(
    id: inverseTelecineReportOnlyId,
    nameEn: 'Report Only',
    nameZh: '仅报告',
    fieldOrder: null,
    matchMode: inverseTelecineLockedMode,
    cycle: inverseTelecineCycle,
    reportOnly: true,
    telecineDeclared: false,
  );

  /// The three built-in presets, in documented order.
  static const builtInPresets = [ivtc23Tff, ivtc23Bff, reportOnlyPreset];

  /// Looks up a built-in preset by [id], trimming surrounding whitespace.
  static InverseTelecinePreset byId(String id) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw const InverseTelecineException(
        InverseTelecineErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    for (final preset in builtInPresets) {
      if (preset.id == trimmed) {
        return preset;
      }
    }
    throw InverseTelecineException(
      InverseTelecineErrorCode.unknownPreset,
      'Unknown inverse-telecine preset: $trimmed',
    );
  }

  /// Stable snake_case identifier.
  final String id;

  /// English display name.
  final String nameEn;

  /// Chinese display name.
  final String nameZh;

  /// Built-in or custom declared field order. Null on `report_only`.
  final InverseTelecineFieldOrder? fieldOrder;

  /// Locked FFmpeg `fieldmatch` `mode=` value (`pc`).
  final InverseTelecineMatchMode matchMode;

  /// Locked FFmpeg `decimate` `cycle=` value (`5`).
  final int cycle;

  /// When true the planner never emits a pixel-changing filter.
  final bool reportOnly;

  /// Whether this preset itself declares 2:3 telecine material.
  final bool telecineDeclared;

  /// Canonical FFmpeg core expression for this preset (empty when
  /// [reportOnly] is true or [fieldOrder] is missing).
  String get filterExpression {
    final order = fieldOrder;
    if (reportOnly || order == null) {
      return '';
    }
    return compileInverseTelecineCore(fieldOrder: order);
  }

  /// Canonical export graph for this preset, or empty.
  String get exportFilterGraph {
    if (id == ivtc23TffId) {
      return ivtc23TffExportGraph;
    }
    if (id == ivtc23BffId) {
      return ivtc23BffExportGraph;
    }
    final order = fieldOrder;
    if (reportOnly || order == null) {
      return '';
    }
    return compileInverseTelecineGraph(
      fieldOrder: order,
      pixelFormat: 'yuv420p',
    );
  }

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'cycle': cycle,
    'fieldOrder': fieldOrder?.id,
    'id': id,
    'matchMode': matchMode.id,
    'nameEn': nameEn,
    'nameZh': nameZh,
    'reportOnly': reportOnly,
    'telecineDeclared': telecineDeclared,
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a preset from JSON. Built-in ids resolve to the shared
  /// const instances; other ids become custom presets.
  factory InverseTelecinePreset.fromJson(
    Object? json, [
    String name = 'preset',
  ]) {
    final object = requireObject(json, name);
    final id = requireNonEmptyString(requireField(object, 'id'), '$name.id');
    for (final preset in builtInPresets) {
      if (preset.id == id) {
        return preset;
      }
    }
    final orderJson = object['fieldOrder'];
    return InverseTelecinePreset(
      id: id,
      nameEn: requireNonEmptyString(
        requireField(object, 'nameEn'),
        '$name.nameEn',
      ),
      nameZh: requireNonEmptyString(
        requireField(object, 'nameZh'),
        '$name.nameZh',
      ),
      fieldOrder: orderJson == null
          ? null
          : InverseTelecineFieldOrder.fromId(
              requireNonEmptyString(orderJson, '$name.fieldOrder'),
              '$name.fieldOrder',
            ),
      matchMode: InverseTelecineMatchMode.fromId(
        requireNonEmptyString(
          requireField(object, 'matchMode'),
          '$name.matchMode',
        ),
        '$name.matchMode',
      ),
      cycle: requireInt(requireField(object, 'cycle'), '$name.cycle'),
      reportOnly: requireBool(
        requireField(object, 'reportOnly'),
        '$name.reportOnly',
      ),
      telecineDeclared: requireBool(
        requireField(object, 'telecineDeclared'),
        '$name.telecineDeclared',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is InverseTelecinePreset &&
      other.id == id &&
      other.nameEn == nameEn &&
      other.nameZh == nameZh &&
      other.fieldOrder == fieldOrder &&
      other.matchMode == matchMode &&
      other.cycle == cycle &&
      other.reportOnly == reportOnly &&
      other.telecineDeclared == telecineDeclared;

  @override
  int get hashCode => Object.hash(
    id,
    nameEn,
    nameZh,
    fieldOrder,
    matchMode,
    cycle,
    reportOnly,
    telecineDeclared,
  );
}

/// Compiles the locked `fieldmatch` + `decimate` core expression.
///
/// Option order follows the filter help: `fieldmatch` `order` then
/// `mode`, then `decimate` `cycle`. [fieldOrder] is always written
/// explicitly as `tff` or `bff`.
String compileInverseTelecineCore({
  required InverseTelecineFieldOrder fieldOrder,
}) {
  return 'fieldmatch=order=${fieldOrder.id}:mode=${inverseTelecineLockedMode.id},'
      'decimate=cycle=$inverseTelecineCycle';
}

/// Compiles a labeled single-stream inverse-telecine graph.
///
/// The graph always starts at `[0:v]` and ends at `[vout]`. It never
/// appends `fps`, `setpts`, `minterpolate`, `bwdif`, `yadif`,
/// `detelecine`, or `enable=`.
String compileInverseTelecineGraph({
  required InverseTelecineFieldOrder fieldOrder,
  required String pixelFormat,
  bool selectPreviewFrame = false,
  int previewFrameIndex = 0,
}) {
  final format = pixelFormat.trim();
  if (format.isEmpty) {
    throw const InverseTelecineException(
      InverseTelecineErrorCode.invalidField,
      'pixelFormat must be a non-empty string',
    );
  }
  final parts = <String>[
    compileInverseTelecineCore(fieldOrder: fieldOrder),
    'format=$format',
    if (selectPreviewFrame) 'select=eq(n\\,$previewFrameIndex)',
  ];
  return '[$inverseTelecineInputPad]${parts.join(',')}[$inverseTelecineOutputPad]';
}

/// Output frame rate after `decimate=cycle=5` (four frames kept in five).
double inverseTelecineOutputFrameRate(double sourceFrameRate) {
  return canonicalDouble(
    sourceFrameRate * (inverseTelecineCycle - 1) / inverseTelecineCycle,
    'outputFrameRate',
  );
}
