/// Request models and structured issues for the Increment 37.01
/// export bake apply contract. Web-safe: no dart:io.
///
/// This module validates already-baked Phase 36 filter graphs for
/// export apply. It does not invent `smartblur=` / `colorhold=` /
/// `tpad=` / `dynaudnorm=` / `apad=` semantics.
library;

import '../export_preset.dart';
import 'export_bake_apply_json.dart';

/// Severity of an [ExportBakeApplyIssue].
enum ExportBakeApplyIssueSeverity {
  info,
  warning,
  error;

  static ExportBakeApplyIssueSeverity fromId(String id) {
    for (final value in ExportBakeApplyIssueSeverity.values) {
      if (value.name == id) return value;
    }
    throw ArgumentError.value(id, 'severity', 'unknown issue severity');
  }

  String toJson() => name;
}

/// Stable issue codes for export bake apply validation.
///
/// [invalidExportBakeSpec] is required when a supplied non-empty
/// graph contains a forbidden token (`stop_mode=clone`, bare
/// `apad`, `loudnorm`, or `enable=`). The plan is not OK and no
/// `-filter_complex` argv fragment is produced.
///
/// [insufficientExportBakeSpec] is required when a supplied
/// non-empty graph has unparseable pads or does not end at the
/// required terminal (`[vout]` for video, `[aout]` for audio). The
/// plan is not OK and no `-filter_complex` argv fragment is
/// produced. Empty / report_only / all-skip inputs are legal and
/// never emit this code.
enum ExportBakeApplyIssueCode {
  /// Forbidden token or bare `apad` in a supplied bake graph.
  invalidExportBakeSpec('invalidExportBakeSpec'),

  /// Non-empty graph is missing a usable terminal pad or has
  /// unparseable pad labels.
  insufficientExportBakeSpec('insufficientExportBakeSpec');

  const ExportBakeApplyIssueCode(this.id);
  final String id;

  static ExportBakeApplyIssueCode fromId(String id) {
    for (final value in ExportBakeApplyIssueCode.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(
      id,
      'code',
      'unknown export bake apply issue code',
    );
  }

  String toJson() => id;
}

/// Structured apply-validation issue.
final class ExportBakeApplyIssue {
  factory ExportBakeApplyIssue({
    required ExportBakeApplyIssueCode code,
    required ExportBakeApplyIssueSeverity severity,
    required String message,
    Map<String, Object?> details = const <String, Object?>{},
  }) {
    exportBakeApplyRequireNonEmptyString(message, 'message');
    return ExportBakeApplyIssue._(
      code: code,
      severity: severity,
      message: message,
      details: exportBakeApplyUnmodifiableMap(details),
    );
  }

  const ExportBakeApplyIssue._({
    required this.code,
    required this.severity,
    required this.message,
    required this.details,
  });

  factory ExportBakeApplyIssue.fromJson(Map<String, Object?> json) {
    return ExportBakeApplyIssue(
      code: ExportBakeApplyIssueCode.fromId(
        exportBakeApplyRequireJsonString(json, 'code'),
      ),
      severity: ExportBakeApplyIssueSeverity.fromId(
        exportBakeApplyRequireJsonString(json, 'severity'),
      ),
      message: exportBakeApplyRequireJsonString(json, 'message'),
      details: json.containsKey('details') && json['details'] != null
          ? exportBakeApplyRequireJsonMap(json, 'details')
          : const <String, Object?>{},
    );
  }

  final ExportBakeApplyIssueCode code;
  final ExportBakeApplyIssueSeverity severity;
  final String message;
  final Map<String, Object?> details;

  Map<String, Object?> toJson() => <String, Object?>{
        'code': code.toJson(),
        if (details.isNotEmpty) 'details': details,
        'message': message,
        'severity': severity.toJson(),
      };

  String toCanonicalJsonString() =>
      exportBakeApplyEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is ExportBakeApplyIssue &&
      other.code == code &&
      other.severity == severity &&
      other.message == message &&
      exportBakeApplyMapEquals(other.details, details);

  @override
  int get hashCode => Object.hash(code, severity, message, details.length);
}

/// Nested / stand-alone bake apply graphs carried on a render
/// request. Defaults are empty (no `-filter_complex`).
final class ExportBakeApplySpec {
  factory ExportBakeApplySpec({
    String videoFilterComplex = '',
    String audioFilterComplex = '',
  }) {
    return ExportBakeApplySpec._(
      videoFilterComplex:
          exportBakeApplyNormalizeFilterComplex(videoFilterComplex),
      audioFilterComplex:
          exportBakeApplyNormalizeFilterComplex(audioFilterComplex),
    );
  }

  const ExportBakeApplySpec._({
    required this.videoFilterComplex,
    required this.audioFilterComplex,
  });

  factory ExportBakeApplySpec.fromJson(Map<String, Object?> json) {
    return ExportBakeApplySpec(
      videoFilterComplex: json.containsKey('videoFilterComplex')
          ? exportBakeApplyRequireJsonString(json, 'videoFilterComplex')
          : '',
      audioFilterComplex: json.containsKey('audioFilterComplex')
          ? exportBakeApplyRequireJsonString(json, 'audioFilterComplex')
          : '',
    );
  }

  /// Phase 36 baked video `filter_complex`, or empty.
  final String videoFilterComplex;

  /// Phase 36 baked audio `filter_complex`, or empty.
  final String audioFilterComplex;

  /// True when both graphs are empty (report_only / all-skip /
  /// unplanned).
  bool get isEmpty =>
      videoFilterComplex.isEmpty && audioFilterComplex.isEmpty;

  Map<String, Object?> toJson() => <String, Object?>{
        'audioFilterComplex': audioFilterComplex,
        'videoFilterComplex': videoFilterComplex,
      };

  String toCanonicalJsonString() =>
      exportBakeApplyEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is ExportBakeApplySpec &&
      other.videoFilterComplex == videoFilterComplex &&
      other.audioFilterComplex == audioFilterComplex;

  @override
  int get hashCode => Object.hash(videoFilterComplex, audioFilterComplex);
}

/// Caller request: export preset plus already-baked graphs.
///
/// Inputs must be provided by the caller. Empty graphs are legal
/// and mean "do not hang `-filter_complex`". Invalid graphs never
/// pass the source through as a successful apply.
final class ExportBakeApplyRequest {
  factory ExportBakeApplyRequest({
    required ExportPreset preset,
    String videoFilterComplex = '',
    String audioFilterComplex = '',
  }) {
    return ExportBakeApplyRequest._(
      preset: preset,
      spec: ExportBakeApplySpec(
        videoFilterComplex: videoFilterComplex,
        audioFilterComplex: audioFilterComplex,
      ),
    );
  }

  factory ExportBakeApplyRequest.fromSpec({
    required ExportPreset preset,
    required ExportBakeApplySpec spec,
  }) {
    return ExportBakeApplyRequest._(preset: preset, spec: spec);
  }

  const ExportBakeApplyRequest._({
    required this.preset,
    required this.spec,
  });

  factory ExportBakeApplyRequest.fromJson(Map<String, Object?> json) {
    final presetRaw = exportBakeApplyRequireJsonString(json, 'presetId');
    ExportPreset? matched;
    for (final preset in ExportPreset.builtins) {
      if (preset.id.name == presetRaw) {
        matched = preset;
        break;
      }
    }
    if (matched == null) {
      throw ArgumentError.value(presetRaw, 'presetId', 'unknown export preset');
    }
    final specJson = json.containsKey('spec') && json['spec'] != null
        ? exportBakeApplyRequireJsonMap(json, 'spec')
        : <String, Object?>{
            if (json.containsKey('videoFilterComplex'))
              'videoFilterComplex': json['videoFilterComplex'],
            if (json.containsKey('audioFilterComplex'))
              'audioFilterComplex': json['audioFilterComplex'],
          };
    return ExportBakeApplyRequest.fromSpec(
      preset: matched,
      spec: ExportBakeApplySpec.fromJson(specJson),
    );
  }

  final ExportPreset preset;
  final ExportBakeApplySpec spec;

  String get videoFilterComplex => spec.videoFilterComplex;
  String get audioFilterComplex => spec.audioFilterComplex;

  Map<String, Object?> toJson() => <String, Object?>{
        'audioFilterComplex': audioFilterComplex,
        'presetId': preset.id.name,
        'spec': spec.toJson(),
        'videoFilterComplex': videoFilterComplex,
      };

  String toCanonicalJsonString() =>
      exportBakeApplyEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is ExportBakeApplyRequest &&
      other.preset == preset &&
      other.spec == spec;

  @override
  int get hashCode => Object.hash(preset, spec);
}
