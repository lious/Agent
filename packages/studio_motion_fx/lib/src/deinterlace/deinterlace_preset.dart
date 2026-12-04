/// Built-in and custom deinterlace presets.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'deinterlace_enums.dart';
import 'deinterlace_exceptions.dart';
import 'deinterlace_json.dart';

/// Built-in preset id for broadcast top-field-first `bwdif`.
const String broadcastTffId = 'broadcast_tff';

/// Built-in preset id for broadcast bottom-field-first `bwdif`.
const String broadcastBffId = 'broadcast_bff';

/// Built-in preset id for archival `yadif`.
const String archivalYadifId = 'archival_yadif';

/// Built-in preset id for report-only (empty filter graph).
const String reportOnlyId = 'report_only';

/// Immutable deinterlace settings: engine, mode, parity and deint scope.
///
/// Four built-in presets are exposed through [builtInPresets] and
/// [byId]:
/// - [broadcastTff] / `broadcast_tff`:
///   `bwdif=mode=send_frame:parity=tff:deint=all`
/// - [broadcastBff] / `broadcast_bff`:
///   `bwdif=mode=send_frame:parity=bff:deint=all`
/// - [archivalYadif] / `archival_yadif`:
///   `yadif=mode=send_frame:parity=auto:deint=all`
/// - [reportOnlyPreset] / `report_only`: empty graph, pixels unchanged
///
/// Built-in repair presets prefer `bwdif` and `send_frame` so duration
/// and frame rate stay equal to the source. `NaN` / `Infinity` are
/// rejected and `-0.0` is folded to `0.0`. Web-safe: no `dart:io`.
final class DeinterlacePreset {
  /// Creates a preset after applying the documented guard-rails.
  factory DeinterlacePreset({
    required String id,
    required String nameEn,
    required String nameZh,
    required DeinterlaceEngine engine,
    required DeinterlaceMode mode,
    required DeinterlaceParity parity,
    required DeinterlaceDeint deint,
    bool reportOnly = false,
  }) {
    final trimmedId = id.trim();
    if (trimmedId.isEmpty) {
      throw const DeinterlaceException(
        DeinterlaceErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    final trimmedNameEn = nameEn.trim();
    if (trimmedNameEn.isEmpty) {
      throw const DeinterlaceException(
        DeinterlaceErrorCode.invalidField,
        'nameEn must be a non-empty string',
      );
    }
    final trimmedNameZh = nameZh.trim();
    if (trimmedNameZh.isEmpty) {
      throw const DeinterlaceException(
        DeinterlaceErrorCode.invalidField,
        'nameZh must be a non-empty string',
      );
    }
    _validateEngineMode(engine, mode);
    return DeinterlacePreset._(
      id: trimmedId,
      nameEn: trimmedNameEn,
      nameZh: trimmedNameZh,
      engine: engine,
      mode: mode,
      parity: parity,
      deint: deint,
      reportOnly: reportOnly,
    );
  }

  const DeinterlacePreset._({
    required this.id,
    required this.nameEn,
    required this.nameZh,
    required this.engine,
    required this.mode,
    required this.parity,
    required this.deint,
    required this.reportOnly,
  });

  /// Broadcast TFF: modern `bwdif` with top-field-first parity.
  static const broadcastTff = DeinterlacePreset._(
    id: broadcastTffId,
    nameEn: 'Broadcast TFF',
    nameZh: '播出顶场优先',
    engine: DeinterlaceEngine.bwdif,
    mode: DeinterlaceMode.sendFrame,
    parity: DeinterlaceParity.tff,
    deint: DeinterlaceDeint.all,
    reportOnly: false,
  );

  /// Broadcast BFF: modern `bwdif` with bottom-field-first parity.
  static const broadcastBff = DeinterlacePreset._(
    id: broadcastBffId,
    nameEn: 'Broadcast BFF',
    nameZh: '播出底场优先',
    engine: DeinterlaceEngine.bwdif,
    mode: DeinterlaceMode.sendFrame,
    parity: DeinterlaceParity.bff,
    deint: DeinterlaceDeint.all,
    reportOnly: false,
  );

  /// Archival `yadif` with auto parity.
  static const archivalYadif = DeinterlacePreset._(
    id: archivalYadifId,
    nameEn: 'Archival Yadif',
    nameZh: '档案 Yadif',
    engine: DeinterlaceEngine.yadif,
    mode: DeinterlaceMode.sendFrame,
    parity: DeinterlaceParity.auto,
    deint: DeinterlaceDeint.all,
    reportOnly: false,
  );

  /// Measure / report only: never emit a pixel-changing filter.
  static const reportOnlyPreset = DeinterlacePreset._(
    id: reportOnlyId,
    nameEn: 'Report Only',
    nameZh: '仅报告',
    engine: DeinterlaceEngine.bwdif,
    mode: DeinterlaceMode.sendFrame,
    parity: DeinterlaceParity.auto,
    deint: DeinterlaceDeint.all,
    reportOnly: true,
  );

  /// The four built-in presets, in documented order.
  static const builtInPresets = [
    broadcastTff,
    broadcastBff,
    archivalYadif,
    reportOnlyPreset,
  ];

  /// Looks up a built-in preset by [id], trimming surrounding whitespace.
  static DeinterlacePreset byId(String id) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw const DeinterlaceException(
        DeinterlaceErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    for (final preset in builtInPresets) {
      if (preset.id == trimmed) {
        return preset;
      }
    }
    throw DeinterlaceException(
      DeinterlaceErrorCode.unknownPreset,
      'Unknown deinterlace preset: $trimmed',
    );
  }

  /// Stable snake_case identifier.
  final String id;

  /// English display name.
  final String nameEn;

  /// Chinese display name.
  final String nameZh;

  /// FFmpeg filter engine (`bwdif` or `yadif`).
  final DeinterlaceEngine engine;

  /// FFmpeg `mode=` value.
  final DeinterlaceMode mode;

  /// FFmpeg `parity=` value.
  final DeinterlaceParity parity;

  /// FFmpeg `deint=` value.
  final DeinterlaceDeint deint;

  /// When true the planner never emits a pixel-changing filter.
  final bool reportOnly;

  /// Canonical FFmpeg filter expression for this preset (empty when
  /// [reportOnly] is true). Request overrides may change parity / deint
  /// at plan time; this getter reflects the preset defaults only.
  String get filterExpression {
    if (reportOnly) {
      return '';
    }
    return compileFilterExpression(
      engine: engine,
      mode: mode,
      parity: parity,
      deint: deint,
    );
  }

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
        'deint': deint.id,
        'engine': engine.id,
        'id': id,
        'mode': mode.id,
        'nameEn': nameEn,
        'nameZh': nameZh,
        'parity': parity.id,
        'reportOnly': reportOnly,
      };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a preset from JSON. Built-in ids resolve to the shared
  /// const instances; other ids become custom presets.
  factory DeinterlacePreset.fromJson(Object? json, [String name = 'preset']) {
    final object = requireObject(json, name);
    final id = requireNonEmptyString(requireField(object, 'id'), '$name.id');
    for (final preset in builtInPresets) {
      if (preset.id == id) {
        return preset;
      }
    }
    return DeinterlacePreset(
      id: id,
      nameEn: requireNonEmptyString(
        requireField(object, 'nameEn'),
        '$name.nameEn',
      ),
      nameZh: requireNonEmptyString(
        requireField(object, 'nameZh'),
        '$name.nameZh',
      ),
      engine: DeinterlaceEngine.fromId(
        requireNonEmptyString(requireField(object, 'engine'), '$name.engine'),
        '$name.engine',
      ),
      mode: DeinterlaceMode.fromId(
        requireNonEmptyString(requireField(object, 'mode'), '$name.mode'),
        '$name.mode',
      ),
      parity: DeinterlaceParity.fromId(
        requireNonEmptyString(requireField(object, 'parity'), '$name.parity'),
        '$name.parity',
      ),
      deint: DeinterlaceDeint.fromId(
        requireNonEmptyString(requireField(object, 'deint'), '$name.deint'),
        '$name.deint',
      ),
      reportOnly: requireBool(
        requireField(object, 'reportOnly'),
        '$name.reportOnly',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DeinterlacePreset &&
      other.id == id &&
      other.nameEn == nameEn &&
      other.nameZh == nameZh &&
      other.engine == engine &&
      other.mode == mode &&
      other.parity == parity &&
      other.deint == deint &&
      other.reportOnly == reportOnly;

  @override
  int get hashCode => Object.hash(
        id,
        nameEn,
        nameZh,
        engine,
        mode,
        parity,
        deint,
        reportOnly,
      );
}

/// Compiles a verified FFmpeg 7.1.5 deinterlace filter expression.
///
/// Option order follows the filter help: `mode`, then `parity`, then
/// `deint`. Never emits blur or denoise filters.
String compileFilterExpression({
  required DeinterlaceEngine engine,
  required DeinterlaceMode mode,
  required DeinterlaceParity parity,
  required DeinterlaceDeint deint,
}) {
  _validateEngineMode(engine, mode);
  return '${engine.id}=mode=${mode.id}:parity=${parity.id}:deint=${deint.id}';
}

void _validateEngineMode(DeinterlaceEngine engine, DeinterlaceMode mode) {
  if (mode.yadifOnly && engine != DeinterlaceEngine.yadif) {
    throw DeinterlaceException(
      DeinterlaceErrorCode.unsupportedMode,
      'mode ${mode.id} is only valid for yadif, got ${engine.id}',
    );
  }
}
