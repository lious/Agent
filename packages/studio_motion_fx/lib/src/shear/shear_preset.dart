/// Built-in and custom keep-size shear presets.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'shear_enums.dart';
import 'shear_exceptions.dart';
import 'shear_json.dart';

/// Built-in preset id for a horizontal keep-size shear (`shx=0.15`).
const String shearHorizontalId = 'shear_horizontal';

/// Built-in preset id for a vertical keep-size shear (`shy=0.10`).
const String shearVerticalId = 'shear_vertical';

/// Built-in preset id for report-only (empty filter graph).
///
/// Named distinctly from the other planners' `*ReportOnlyId`
/// constants so every planner can be imported from the package
/// barrel without a collision. The wire id remains `report_only`.
const String shearReportOnlyId = 'report_only';

/// Locked horizontal `shx` for [ShearPreset.shearHorizontal].
const double shearHorizontalShx = 0.15;

/// Locked horizontal `shy` for [ShearPreset.shearHorizontal].
const double shearHorizontalShy = 0.0;

/// Locked vertical `shx` for [ShearPreset.shearVertical].
const double shearVerticalShx = 0.0;

/// Locked vertical `shy` for [ShearPreset.shearVertical].
const double shearVerticalShy = 0.10;

/// Inclusive lower bound for a declared `shx` / `shy` factor.
const double shearFactorMin = -2.0;

/// Inclusive upper bound for a declared `shx` / `shy` factor.
const double shearFactorMax = 2.0;

/// Locked FFmpeg `fillcolor` written on built-in apply graphs.
const String shearLockedFillColor = 'black';

/// Locked FFmpeg `interp` written on built-in apply graphs.
const ShearInterpolation shearLockedInterpolation = ShearInterpolation.bilinear;

/// Input pad written on applied graphs.
const String shearInputPad = '0:v';

/// Output pad written on applied graphs.
const String shearOutputPad = 'vout';

/// Locked export graph for [ShearPreset.shearHorizontal].
const String shearHorizontalExportGraph =
    '[0:v]shear=shx=0.15:shy=0:fillcolor=black:interp=bilinear,format=yuv420p[vout]';

/// Locked export graph for [ShearPreset.shearVertical].
const String shearVerticalExportGraph =
    '[0:v]shear=shx=0:shy=0.10:fillcolor=black:interp=bilinear,format=yuv420p[vout]';

/// Locked core expression for [ShearPreset.shearHorizontal].
const String shearHorizontalCore =
    'shear=shx=0.15:shy=0:fillcolor=black:interp=bilinear';

/// Locked core expression for [ShearPreset.shearVertical].
const String shearVerticalCore =
    'shear=shx=0:shy=0.10:fillcolor=black:interp=bilinear';

/// Pattern accepted as an FFmpeg `fillcolor` token that will not
/// break a `shear` filter-graph option list.
final RegExp shearFillColorPattern = RegExp(
  r'^(?:0x|#)?[0-9A-Fa-f]{6,8}$|^[A-Za-z][A-Za-z0-9_@.-]*$',
);

/// Returns true when [value] is a legal FFmpeg `shear` `fillcolor`.
bool isLegalShearFillColor(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) {
    return false;
  }
  return shearFillColorPattern.hasMatch(trimmed);
}

/// Formats a shear factor for a locked filter-graph option.
///
/// Exact integers are written without a decimal (so `shy=0`). Values
/// that are exact at two decimal places keep both digits (so
/// `shy=0.10` and `shx=0.15`). Other finite values use up to six
/// decimals with trailing zeros stripped. `-0.0` is folded to `0`.
String formatShearFactor(double value) {
  final finite = canonicalDouble(value, 'shear factor');
  if (finite == finite.roundToDouble()) {
    return finite.toInt().toString();
  }
  final two = finite.toStringAsFixed(2);
  if (double.parse(two) == finite) {
    return two;
  }
  var text = finite.toStringAsFixed(6);
  while (text.contains('.') && (text.endsWith('0') || text.endsWith('.'))) {
    text = text.substring(0, text.length - 1);
  }
  return text;
}

/// Immutable keep-size shear settings: declared `shx` / `shy`,
/// `fillcolor`, `interp`, and whether this is a report-only preset.
///
/// Three built-in presets are exposed through [builtInPresets] and
/// [byId]:
/// - [shearHorizontal] / `shear_horizontal`: locked horizontal graph
/// - [shearVertical] / `shear_vertical`: locked vertical graph
/// - [reportOnlyPreset] / `report_only`: empty graph, pixels unchanged
///
/// Out-of-range factors and illegal `interp` / `fillcolor` are stored
/// so the planner can return `invalidShearSpec` and an empty graph
/// instead of clamping. `NaN` / `Infinity` throw [ArgumentError] and
/// `-0.0` is folded to `0.0`. Web-safe: no `dart:io`.
final class ShearPreset {
  /// Creates a preset after applying the documented guard-rails.
  factory ShearPreset({
    required String id,
    required String nameEn,
    required String nameZh,
    required double shx,
    required double shy,
    String fillColor = shearLockedFillColor,
    String interpolation = 'bilinear',
    bool reportOnly = false,
  }) {
    final trimmedId = id.trim();
    if (trimmedId.isEmpty) {
      throw const ShearException(
        ShearErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    final trimmedNameEn = nameEn.trim();
    if (trimmedNameEn.isEmpty) {
      throw const ShearException(
        ShearErrorCode.invalidField,
        'nameEn must be a non-empty string',
      );
    }
    final trimmedNameZh = nameZh.trim();
    if (trimmedNameZh.isEmpty) {
      throw const ShearException(
        ShearErrorCode.invalidField,
        'nameZh must be a non-empty string',
      );
    }
    final rawFill = fillColor.trim();
    final rawInterp = interpolation.trim();
    final parsedInterp = ShearInterpolation.tryFromId(rawInterp);
    return ShearPreset._(
      id: trimmedId,
      nameEn: trimmedNameEn,
      nameZh: trimmedNameZh,
      shx: canonicalDouble(shx, 'shx'),
      shy: canonicalDouble(shy, 'shy'),
      fillColor: rawFill.isEmpty ? fillColor : rawFill,
      interpolation: parsedInterp,
      interpolationToken: rawInterp.isEmpty ? interpolation : rawInterp,
      reportOnly: reportOnly,
    );
  }

  const ShearPreset._({
    required this.id,
    required this.nameEn,
    required this.nameZh,
    required this.shx,
    required this.shy,
    required this.fillColor,
    required this.interpolation,
    required this.interpolationToken,
    required this.reportOnly,
  });

  /// Horizontal keep-size shear (`shx=0.15`, `shy=0`).
  static const shearHorizontal = ShearPreset._(
    id: shearHorizontalId,
    nameEn: 'Horizontal Shear',
    nameZh: '水平错切',
    shx: shearHorizontalShx,
    shy: shearHorizontalShy,
    fillColor: shearLockedFillColor,
    interpolation: shearLockedInterpolation,
    interpolationToken: 'bilinear',
    reportOnly: false,
  );

  /// Vertical keep-size shear (`shx=0`, `shy=0.10`).
  static const shearVertical = ShearPreset._(
    id: shearVerticalId,
    nameEn: 'Vertical Shear',
    nameZh: '垂直错切',
    shx: shearVerticalShx,
    shy: shearVerticalShy,
    fillColor: shearLockedFillColor,
    interpolation: shearLockedInterpolation,
    interpolationToken: 'bilinear',
    reportOnly: false,
  );

  /// Measure / report only: never emit a pixel-changing filter.
  static const reportOnlyPreset = ShearPreset._(
    id: shearReportOnlyId,
    nameEn: 'Report Only',
    nameZh: '仅报告',
    shx: 0.0,
    shy: 0.0,
    fillColor: shearLockedFillColor,
    interpolation: shearLockedInterpolation,
    interpolationToken: 'bilinear',
    reportOnly: true,
  );

  /// The three built-in presets, in documented order.
  static const builtInPresets = [
    shearHorizontal,
    shearVertical,
    reportOnlyPreset,
  ];

  /// Looks up a built-in preset by [id], trimming surrounding whitespace.
  static ShearPreset byId(String id) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw const ShearException(
        ShearErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    for (final preset in builtInPresets) {
      if (preset.id == trimmed) {
        return preset;
      }
    }
    throw ShearException(
      ShearErrorCode.unknownPreset,
      'Unknown shear preset: $trimmed',
    );
  }

  /// Stable snake_case identifier.
  final String id;

  /// English display name.
  final String nameEn;

  /// Chinese display name.
  final String nameZh;

  /// Declared horizontal shear factor.
  final double shx;

  /// Declared vertical shear factor.
  final double shy;

  /// Declared FFmpeg `fillcolor` (may be illegal; the planner decides).
  final String fillColor;

  /// Parsed interpolation, or `null` when [interpolationToken] is illegal.
  final ShearInterpolation? interpolation;

  /// Raw `interp=` token as declared by the caller.
  final String interpolationToken;

  /// When true the planner never emits a pixel-changing filter.
  final bool reportOnly;

  /// Whether both factors are zero (after folding `-0.0`).
  bool get hasZeroFactors => shx == 0.0 && shy == 0.0;

  /// Whether [shx] and [shy] sit inside the closed interval [-2, 2].
  bool get hasInRangeFactors =>
      shx >= shearFactorMin &&
      shx <= shearFactorMax &&
      shy >= shearFactorMin &&
      shy <= shearFactorMax;

  /// Whether [fillColor] is a legal FFmpeg `shear` fill color.
  bool get hasLegalFillColor => isLegalShearFillColor(fillColor);

  /// Whether [interpolationToken] is `bilinear` or `nearest`.
  bool get hasLegalInterpolation => interpolation != null;

  /// Canonical FFmpeg core expression for this preset (empty when
  /// [reportOnly] is true, the factors are incomplete or out of
  /// range, or `interp` / `fillcolor` is illegal).
  String get filterExpression {
    if (reportOnly ||
        hasZeroFactors ||
        !hasInRangeFactors ||
        !hasLegalFillColor ||
        !hasLegalInterpolation) {
      return '';
    }
    return compileShearCore(
      shx: shx,
      shy: shy,
      fillColor: fillColor,
      interpolation: interpolation!,
    );
  }

  /// Canonical export graph for this preset, or empty.
  String get exportFilterGraph {
    if (id == shearHorizontalId) {
      return shearHorizontalExportGraph;
    }
    if (id == shearVerticalId) {
      return shearVerticalExportGraph;
    }
    if (reportOnly ||
        hasZeroFactors ||
        !hasInRangeFactors ||
        !hasLegalFillColor ||
        !hasLegalInterpolation) {
      return '';
    }
    return compileShearGraph(
      shx: shx,
      shy: shy,
      fillColor: fillColor,
      interpolation: interpolation!,
      pixelFormat: 'yuv420p',
    );
  }

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'fillColor': fillColor,
    'id': id,
    'interpolation': interpolationToken,
    'nameEn': nameEn,
    'nameZh': nameZh,
    'reportOnly': reportOnly,
    'shx': shx,
    'shy': shy,
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a preset from JSON. Built-in ids resolve to the shared
  /// const instances; other ids become custom presets. Illegal
  /// `interpolation` / `fillColor` tokens are preserved so the
  /// planner can emit `invalidShearSpec` and an empty graph.
  factory ShearPreset.fromJson(Object? json, [String name = 'preset']) {
    final object = requireObject(json, name);
    final id = requireNonEmptyString(requireField(object, 'id'), '$name.id');
    for (final preset in builtInPresets) {
      if (preset.id == id) {
        return preset;
      }
    }
    return ShearPreset(
      id: id,
      nameEn: requireNonEmptyString(
        requireField(object, 'nameEn'),
        '$name.nameEn',
      ),
      nameZh: requireNonEmptyString(
        requireField(object, 'nameZh'),
        '$name.nameZh',
      ),
      shx: requireFinite(requireField(object, 'shx'), '$name.shx'),
      shy: requireFinite(requireField(object, 'shy'), '$name.shy'),
      fillColor: requireString(
        requireField(object, 'fillColor'),
        '$name.fillColor',
      ),
      interpolation: requireString(
        requireField(object, 'interpolation'),
        '$name.interpolation',
      ),
      reportOnly: requireBool(
        requireField(object, 'reportOnly'),
        '$name.reportOnly',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ShearPreset &&
      other.id == id &&
      other.nameEn == nameEn &&
      other.nameZh == nameZh &&
      other.shx == shx &&
      other.shy == shy &&
      other.fillColor == fillColor &&
      other.interpolation == interpolation &&
      other.interpolationToken == interpolationToken &&
      other.reportOnly == reportOnly;

  @override
  int get hashCode => Object.hash(
    id,
    nameEn,
    nameZh,
    shx,
    shy,
    fillColor,
    interpolation,
    interpolationToken,
    reportOnly,
  );
}

/// Compiles the locked `shear` core expression with all four keys.
///
/// Option order follows the filter help: `shx`, `shy`, `fillcolor`,
/// `interp`. The `c` alias is never written.
String compileShearCore({
  required double shx,
  required double shy,
  required String fillColor,
  required ShearInterpolation interpolation,
}) {
  return 'shear=shx=${formatShearFactor(shx)}:shy=${formatShearFactor(shy)}:'
      'fillcolor=$fillColor:interp=${interpolation.id}';
}

/// Compiles a labeled single-stream keep-size shear graph.
///
/// The graph always starts at `[0:v]` and ends at `[vout]`. It never
/// appends `rotate`, `perspective`, `pad`, `crop`, `setsar`, or
/// `enable=`. All four `shear` keys are always written.
String compileShearGraph({
  required double shx,
  required double shy,
  required String fillColor,
  required ShearInterpolation interpolation,
  required String pixelFormat,
  bool selectPreviewFrame = false,
  int previewFrameIndex = 0,
}) {
  final format = pixelFormat.trim();
  if (format.isEmpty) {
    throw const ShearException(
      ShearErrorCode.invalidField,
      'pixelFormat must be a non-empty string',
    );
  }
  final parts = <String>[
    compileShearCore(
      shx: shx,
      shy: shy,
      fillColor: fillColor,
      interpolation: interpolation,
    ),
    'format=$format',
    if (selectPreviewFrame) 'select=eq(n\\,$previewFrameIndex)',
  ];
  return '[$shearInputPad]${parts.join(',')}[$shearOutputPad]';
}
