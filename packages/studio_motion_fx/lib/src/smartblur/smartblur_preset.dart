/// Built-in and custom keep-edge soft blur presets.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'smartblur_exceptions.dart';
import 'smartblur_json.dart';

/// Built-in preset id for a mild keep-edge soft blur (workbench default).
const String smartblurMildId = 'smartblur_mild';

/// Built-in preset id for a stronger keep-edge soft blur.
const String smartblurStrongId = 'smartblur_strong';

/// Built-in preset id for report-only (empty filter graph).
///
/// Named distinctly from the other planners' `*ReportOnlyId`
/// constants so every planner can be imported from the package
/// barrel without a collision. The wire id remains `report_only`.
const String smartblurReportOnlyId = 'report_only';

/// Workbench default suggestion: the mild apply preset.
const String smartblurDefaultPresetId = smartblurMildId;

/// Locked `lr` for [SmartblurPreset.smartblurMild].
const double smartblurMildLumaRadius = 1.5;

/// Locked `ls` for [SmartblurPreset.smartblurMild].
const double smartblurMildLumaStrength = 0.75;

/// Locked `lt` for [SmartblurPreset.smartblurMild].
const int smartblurMildLumaThreshold = 0;

/// Locked `cr` for [SmartblurPreset.smartblurMild].
const double smartblurMildChromaRadius = 0.5;

/// Locked `cs` for [SmartblurPreset.smartblurMild].
const double smartblurMildChromaStrength = 0.5;

/// Locked `ct` for [SmartblurPreset.smartblurMild].
const int smartblurMildChromaThreshold = 0;

/// Locked `lr` for [SmartblurPreset.smartblurStrong].
const double smartblurStrongLumaRadius = 2.5;

/// Locked `ls` for [SmartblurPreset.smartblurStrong].
const double smartblurStrongLumaStrength = 1.0;

/// Locked `lt` for [SmartblurPreset.smartblurStrong].
const int smartblurStrongLumaThreshold = 0;

/// Locked `cr` for [SmartblurPreset.smartblurStrong].
const double smartblurStrongChromaRadius = 1.0;

/// Locked `cs` for [SmartblurPreset.smartblurStrong].
const double smartblurStrongChromaStrength = 0.8;

/// Locked `ct` for [SmartblurPreset.smartblurStrong].
const int smartblurStrongChromaThreshold = 0;

/// Inclusive lower bound for a declared `luma_radius` / `lr`.
const double smartblurLumaRadiusMin = 0.1;

/// Inclusive upper bound for a declared `luma_radius` / `lr`.
const double smartblurLumaRadiusMax = 5.0;

/// Inclusive lower bound for a declared `luma_strength` / `ls`.
const double smartblurLumaStrengthMin = -1.0;

/// Inclusive upper bound for a declared `luma_strength` / `ls`.
const double smartblurLumaStrengthMax = 1.0;

/// Inclusive lower bound for a declared `luma_threshold` / `lt`.
const int smartblurLumaThresholdMin = -30;

/// Inclusive upper bound for a declared `luma_threshold` / `lt`.
const int smartblurLumaThresholdMax = 30;

/// Inclusive lower bound for a declared `chroma_radius` / `cr`.
const double smartblurChromaRadiusMin = -0.9;

/// Inclusive upper bound for a declared `chroma_radius` / `cr`.
const double smartblurChromaRadiusMax = 5.0;

/// Inclusive lower bound for a declared `chroma_strength` / `cs`.
const double smartblurChromaStrengthMin = -2.0;

/// Inclusive upper bound for a declared `chroma_strength` / `cs`.
const double smartblurChromaStrengthMax = 1.0;

/// Inclusive lower bound for a declared `chroma_threshold` / `ct`.
const int smartblurChromaThresholdMin = -31;

/// Inclusive upper bound for a declared `chroma_threshold` / `ct`.
const int smartblurChromaThresholdMax = 30;

/// Default `lt` used when a custom preset omits luma threshold.
const int smartblurDefaultLumaThreshold = 0;

/// Default `cr` used when a custom preset omits chroma radius.
const double smartblurDefaultChromaRadius = 0.5;

/// Default `cs` used when a custom preset omits chroma strength.
const double smartblurDefaultChromaStrength = 0.5;

/// Default `ct` used when a custom preset omits chroma threshold.
const int smartblurDefaultChromaThreshold = 0;

/// Input pad written on applied graphs.
const String smartblurInputPad = '0:v';

/// Output pad written on applied graphs.
const String smartblurOutputPad = 'vout';

/// Locked export graph for [SmartblurPreset.smartblurMild].
const String smartblurMildExportGraph =
    '[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[vout]';

/// Locked export graph for [SmartblurPreset.smartblurStrong].
const String smartblurStrongExportGraph =
    '[0:v]smartblur=lr=2.5:ls=1:lt=0:cr=1:cs=0.8:ct=0,format=yuv420p[vout]';

/// Locked core expression for [SmartblurPreset.smartblurMild].
const String smartblurMildCore =
    'smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0';

/// Locked core expression for [SmartblurPreset.smartblurStrong].
const String smartblurStrongCore =
    'smartblur=lr=2.5:ls=1:lt=0:cr=1:cs=0.8:ct=0';

/// Formats a float option for a locked filter-graph option.
///
/// Exact integers are written without a decimal (so `ls=1` and
/// `cr=1`). Values that are exact at two decimal places keep
/// both digits (`lr=1.5`, `ls=0.75`, `cs=0.8`). Other finite values
/// use up to six decimals with trailing zeros stripped. `-0.0` is
/// folded to `0`.
String formatSmartblurNumber(double value, [String name = 'smartblur number']) {
  final finite = canonicalDouble(value, name);
  if (finite == finite.roundToDouble()) {
    return finite.toInt().toString();
  }
  final two = finite.toStringAsFixed(2);
  var text = double.parse(two) == finite ? two : finite.toStringAsFixed(6);
  while (text.contains('.') && (text.endsWith('0') || text.endsWith('.'))) {
    text = text.substring(0, text.length - 1);
  }
  return text;
}

/// Formats an integer threshold option (`lt` / `ct`).
String formatSmartblurInt(int value) => value.toString();

/// Immutable keep-edge soft blur settings: declared `lr` / `ls` /
/// `lt` / `cr` / `cs` / `ct` and whether this is a report-only preset.
///
/// Three built-in presets are exposed through [builtInPresets] and
/// [byId]:
/// - [smartblurMild] / `smartblur_mild`: locked mild graph (default)
/// - [smartblurStrong] / `smartblur_strong`: locked stronger graph
/// - [reportOnlyPreset] / `report_only`: empty graph, pixels unchanged
///
/// Out-of-range values are stored so the planner can return
/// `invalidSmartblurSpec` and an empty graph instead of clamping.
/// `NaN` / `Infinity` throw [ArgumentError] and `-0.0` is folded to
/// `0.0`. Web-safe: no `dart:io`.
final class SmartblurPreset {
  /// Creates a preset after applying the documented guard-rails.
  factory SmartblurPreset({
    required String id,
    required String nameEn,
    required String nameZh,
    required double lumaRadius,
    required double lumaStrength,
    int lumaThreshold = smartblurDefaultLumaThreshold,
    double chromaRadius = smartblurDefaultChromaRadius,
    double chromaStrength = smartblurDefaultChromaStrength,
    int chromaThreshold = smartblurDefaultChromaThreshold,
    bool reportOnly = false,
  }) {
    final trimmedId = id.trim();
    if (trimmedId.isEmpty) {
      throw const SmartblurException(
        SmartblurErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    final trimmedNameEn = nameEn.trim();
    if (trimmedNameEn.isEmpty) {
      throw const SmartblurException(
        SmartblurErrorCode.invalidField,
        'nameEn must be a non-empty string',
      );
    }
    final trimmedNameZh = nameZh.trim();
    if (trimmedNameZh.isEmpty) {
      throw const SmartblurException(
        SmartblurErrorCode.invalidField,
        'nameZh must be a non-empty string',
      );
    }
    return SmartblurPreset._(
      id: trimmedId,
      nameEn: trimmedNameEn,
      nameZh: trimmedNameZh,
      lumaRadius: canonicalDouble(lumaRadius, 'lumaRadius'),
      lumaStrength: canonicalDouble(lumaStrength, 'lumaStrength'),
      lumaThreshold: lumaThreshold,
      chromaRadius: canonicalDouble(chromaRadius, 'chromaRadius'),
      chromaStrength: canonicalDouble(chromaStrength, 'chromaStrength'),
      chromaThreshold: chromaThreshold,
      reportOnly: reportOnly,
    );
  }

  const SmartblurPreset._({
    required this.id,
    required this.nameEn,
    required this.nameZh,
    required this.lumaRadius,
    required this.lumaStrength,
    required this.lumaThreshold,
    required this.chromaRadius,
    required this.chromaStrength,
    required this.chromaThreshold,
    required this.reportOnly,
  });

  /// Mild keep-edge soft blur (workbench default).
  static const smartblurMild = SmartblurPreset._(
    id: smartblurMildId,
    nameEn: 'Mild Soft Blur',
    nameZh: '轻度保边柔化',
    lumaRadius: smartblurMildLumaRadius,
    lumaStrength: smartblurMildLumaStrength,
    lumaThreshold: smartblurMildLumaThreshold,
    chromaRadius: smartblurMildChromaRadius,
    chromaStrength: smartblurMildChromaStrength,
    chromaThreshold: smartblurMildChromaThreshold,
    reportOnly: false,
  );

  /// Stronger keep-edge soft blur.
  static const smartblurStrong = SmartblurPreset._(
    id: smartblurStrongId,
    nameEn: 'Strong Soft Blur',
    nameZh: '强保边柔化',
    lumaRadius: smartblurStrongLumaRadius,
    lumaStrength: smartblurStrongLumaStrength,
    lumaThreshold: smartblurStrongLumaThreshold,
    chromaRadius: smartblurStrongChromaRadius,
    chromaStrength: smartblurStrongChromaStrength,
    chromaThreshold: smartblurStrongChromaThreshold,
    reportOnly: false,
  );

  /// Measure / report only: never emit a pixel-changing filter.
  static const reportOnlyPreset = SmartblurPreset._(
    id: smartblurReportOnlyId,
    nameEn: 'Report Only',
    nameZh: '仅报告',
    lumaRadius: smartblurMildLumaRadius,
    lumaStrength: 0.0,
    lumaThreshold: smartblurDefaultLumaThreshold,
    chromaRadius: smartblurDefaultChromaRadius,
    chromaStrength: smartblurDefaultChromaStrength,
    chromaThreshold: smartblurDefaultChromaThreshold,
    reportOnly: true,
  );

  /// The three built-in presets, in documented order.
  static const builtInPresets = [
    smartblurMild,
    smartblurStrong,
    reportOnlyPreset,
  ];

  /// Looks up a built-in preset by [id], trimming surrounding whitespace.
  static SmartblurPreset byId(String id) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw const SmartblurException(
        SmartblurErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    for (final preset in builtInPresets) {
      if (preset.id == trimmed) {
        return preset;
      }
    }
    throw SmartblurException(
      SmartblurErrorCode.unknownPreset,
      'Unknown smartblur preset: $trimmed',
    );
  }

  /// Stable snake_case identifier.
  final String id;

  /// English display name.
  final String nameEn;

  /// Chinese display name.
  final String nameZh;

  /// Declared luma radius (`lr`).
  final double lumaRadius;

  /// Declared luma strength (`ls`).
  final double lumaStrength;

  /// Declared luma threshold (`lt`).
  final int lumaThreshold;

  /// Declared chroma radius (`cr`).
  final double chromaRadius;

  /// Declared chroma strength (`cs`).
  final double chromaStrength;

  /// Declared chroma threshold (`ct`).
  final int chromaThreshold;

  /// When true the planner never emits a pixel-changing filter.
  final bool reportOnly;

  /// Whether [lumaStrength] is zero (after folding `-0.0`).
  bool get hasZeroLumaStrength => lumaStrength == 0.0;

  /// Whether [lumaRadius] sits inside [0.1, 5].
  bool get hasInRangeLumaRadius =>
      lumaRadius >= smartblurLumaRadiusMin &&
      lumaRadius <= smartblurLumaRadiusMax;

  /// Whether [lumaStrength] sits inside [-1, 1].
  bool get hasInRangeLumaStrength =>
      lumaStrength >= smartblurLumaStrengthMin &&
      lumaStrength <= smartblurLumaStrengthMax;

  /// Whether [lumaThreshold] sits inside [-30, 30].
  bool get hasInRangeLumaThreshold =>
      lumaThreshold >= smartblurLumaThresholdMin &&
      lumaThreshold <= smartblurLumaThresholdMax;

  /// Whether [chromaRadius] sits inside [-0.9, 5].
  bool get hasInRangeChromaRadius =>
      chromaRadius >= smartblurChromaRadiusMin &&
      chromaRadius <= smartblurChromaRadiusMax;

  /// Whether [chromaStrength] sits inside [-2, 1].
  bool get hasInRangeChromaStrength =>
      chromaStrength >= smartblurChromaStrengthMin &&
      chromaStrength <= smartblurChromaStrengthMax;

  /// Whether [chromaThreshold] sits inside [-31, 30].
  bool get hasInRangeChromaThreshold =>
      chromaThreshold >= smartblurChromaThresholdMin &&
      chromaThreshold <= smartblurChromaThresholdMax;

  /// Whether every declared option sits inside its closed interval.
  bool get hasInRangeDeclaration =>
      hasInRangeLumaRadius &&
      hasInRangeLumaStrength &&
      hasInRangeLumaThreshold &&
      hasInRangeChromaRadius &&
      hasInRangeChromaStrength &&
      hasInRangeChromaThreshold;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
        'chromaRadius': chromaRadius,
        'chromaStrength': chromaStrength,
        'chromaThreshold': chromaThreshold,
        'id': id,
        'lumaRadius': lumaRadius,
        'lumaStrength': lumaStrength,
        'lumaThreshold': lumaThreshold,
        'nameEn': nameEn,
        'nameZh': nameZh,
        'reportOnly': reportOnly,
      };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a preset from JSON.
  ///
  /// Out-of-range numeric fields are preserved rather than thrown, so
  /// the planner can emit `invalidSmartblurSpec` and an empty graph
  /// instead of clamping.
  factory SmartblurPreset.fromJson(Object? json, [String name = 'preset']) {
    final object = requireObject(json, name);
    return SmartblurPreset(
      id: requireNonEmptyString(requireField(object, 'id'), '$name.id'),
      nameEn: requireNonEmptyString(
        requireField(object, 'nameEn'),
        '$name.nameEn',
      ),
      nameZh: requireNonEmptyString(
        requireField(object, 'nameZh'),
        '$name.nameZh',
      ),
      lumaRadius: requireFinite(
        requireField(object, 'lumaRadius'),
        '$name.lumaRadius',
      ),
      lumaStrength: requireFinite(
        requireField(object, 'lumaStrength'),
        '$name.lumaStrength',
      ),
      lumaThreshold: requireInt(
        requireField(object, 'lumaThreshold'),
        '$name.lumaThreshold',
      ),
      chromaRadius: requireFinite(
        requireField(object, 'chromaRadius'),
        '$name.chromaRadius',
      ),
      chromaStrength: requireFinite(
        requireField(object, 'chromaStrength'),
        '$name.chromaStrength',
      ),
      chromaThreshold: requireInt(
        requireField(object, 'chromaThreshold'),
        '$name.chromaThreshold',
      ),
      reportOnly: requireBool(
        requireField(object, 'reportOnly'),
        '$name.reportOnly',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SmartblurPreset &&
      other.id == id &&
      other.nameEn == nameEn &&
      other.nameZh == nameZh &&
      other.lumaRadius == lumaRadius &&
      other.lumaStrength == lumaStrength &&
      other.lumaThreshold == lumaThreshold &&
      other.chromaRadius == chromaRadius &&
      other.chromaStrength == chromaStrength &&
      other.chromaThreshold == chromaThreshold &&
      other.reportOnly == reportOnly;

  @override
  int get hashCode => Object.hash(
        id,
        nameEn,
        nameZh,
        lumaRadius,
        lumaStrength,
        lumaThreshold,
        chromaRadius,
        chromaStrength,
        chromaThreshold,
        reportOnly,
      );
}

/// Compiles the locked `smartblur` core expression with all six keys.
///
/// Option order follows this host's short names: `lr`, `ls`, `lt`,
/// `cr`, `cs`, `ct`.
String compileSmartblurCore({
  required double lumaRadius,
  required double lumaStrength,
  required int lumaThreshold,
  required double chromaRadius,
  required double chromaStrength,
  required int chromaThreshold,
}) {
  return 'smartblur=lr=${formatSmartblurNumber(lumaRadius, 'lumaRadius')}:'
      'ls=${formatSmartblurNumber(lumaStrength, 'lumaStrength')}:'
      'lt=${formatSmartblurInt(lumaThreshold)}:'
      'cr=${formatSmartblurNumber(chromaRadius, 'chromaRadius')}:'
      'cs=${formatSmartblurNumber(chromaStrength, 'chromaStrength')}:'
      'ct=${formatSmartblurInt(chromaThreshold)}';
}

/// Compiles a labeled single-stream keep-edge soft blur graph.
///
/// The graph always starts at `[0:v]` and ends at `[vout]`. It never
/// appends `gblur`, `dblur`, `boxblur`, `hqdn3d`, `avgblur`, or
/// `enable=`. All six `smartblur` keys are always written.
String compileSmartblurGraph({
  required double lumaRadius,
  required double lumaStrength,
  required int lumaThreshold,
  required double chromaRadius,
  required double chromaStrength,
  required int chromaThreshold,
  required String pixelFormat,
  bool selectPreviewFrame = false,
  int previewFrameIndex = 0,
}) {
  final format = pixelFormat.trim();
  if (format.isEmpty) {
    throw const SmartblurException(
      SmartblurErrorCode.invalidField,
      'pixelFormat must be a non-empty string',
    );
  }
  final parts = <String>[
    compileSmartblurCore(
      lumaRadius: lumaRadius,
      lumaStrength: lumaStrength,
      lumaThreshold: lumaThreshold,
      chromaRadius: chromaRadius,
      chromaStrength: chromaStrength,
      chromaThreshold: chromaThreshold,
    ),
    'format=$format',
    if (selectPreviewFrame) 'select=eq(n\\,$previewFrameIndex)',
  ];
  return '[$smartblurInputPad]${parts.join(',')}[$smartblurOutputPad]';
}
