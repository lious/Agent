/// Deterministic FFmpeg single-stream rotate deskew graph compiler.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'dart:math' as math;

import 'deskew_rotate_enums.dart';
import 'deskew_rotate_exceptions.dart';
import 'deskew_rotate_json.dart';
import 'deskew_rotate_plan.dart';
import 'deskew_rotate_preset.dart';
import 'deskew_rotate_request.dart';

/// Compiles a [DeskewRotateRequest] into deterministic preview and
/// export FFmpeg filter graphs.
///
/// The compiler never launches FFmpeg, never invents a horizon or
/// EXIF/gravity detection, never changes playback rate, and never
/// emits `transpose`, `hflip`, `vflip`, `setpts` or `atempo`, or an
/// expanded output size, as a substitute for a same-size `rotate`.
/// Angles outside the inclusive `[-15, 15]` degree window are clamped
/// with a warning. A 0° request and `report_only` emit an empty graph
/// instead of a silent `rotate=a=0`.
///
/// Caller-facing angles (presets, request, plan summary) use the
/// mathematical / visual convention: positive = counterclockwise.
/// FFmpeg 7.1.5 `rotate` (verified against `/usr/bin/ffmpeg`
/// 7.1.5-0+deb13u1) treats a positive `a` as visual clockwise, so
/// the locked `a=` spelling is `PI*<ffmpeg_deg>/180` with
/// `ffmpeg_deg = -api_deg` (for example a +1° CCW deskew emits
/// `a=PI*-1/180`). Decimal radian literals are never mixed in.
/// Repeated calls with equal input are byte-identical. Web-safe:
/// no `dart:io`.
final class DeskewRotatePlanner {
  /// Creates a stateless planner.
  const DeskewRotatePlanner();

  /// Delivery pixel format written at the end of the export graph.
  static const exportPixelFormat = 'yuv420p';

  /// Preview working pixel format.
  static const previewPixelFormat = 'rgb24';

  /// Compiles [request] into a deterministic [DeskewRotatePlan].
  DeskewRotatePlan plan(DeskewRotateRequest request) {
    final warnings = <DeskewRotateWarning>[];
    final preset = request.preset;
    final requested = request.requestedAngleDegrees;
    final fillColor = request.requestedFillColor;
    final bilinear = request.requestedBilinear;
    final clamped = _clampAngle(requested, warnings);
    final direction = _directionFor(clamped);

    if (preset.reportOnly) {
      warnings.add(
        DeskewRotateWarning(
          code: DeskewRotateWarningCode.reportOnlyEmpty,
          message:
              'report_only emits an empty filter graph; pixels stay '
              'unchanged. Clamped angle summary: applied='
              '${_formatDegrees(clamped)}deg '
              '(${clamped == 0.0 ? 'empty' : lockedAngleExpression(clamped)}, '
              '${direction.id}), fill=$fillColor, '
              'bilinear=${bilinear ? 1 : 0}.',
        ),
      );
      return _emptyPlan(
        request: request,
        warnings: warnings,
        requestedAngleDegrees: requested,
        appliedAngleDegrees: clamped,
        fillColor: fillColor,
        bilinear: bilinear,
        direction: direction,
        reportOnly: true,
        ok: true,
        errorCode: null,
      );
    }

    if (clamped == 0.0) {
      warnings.add(
        DeskewRotateWarning(
          code: DeskewRotateWarningCode.zeroAngleEmpty,
          message:
              'A 0 degree request emits an empty filter graph instead '
              'of rotate=a=0, so a silent no-op cannot masquerade as a '
              'completed deskew. Clamped angle summary: applied=0deg, '
              'fill=$fillColor, bilinear=${bilinear ? 1 : 0}.',
        ),
      );
      return _emptyPlan(
        request: request,
        warnings: warnings,
        requestedAngleDegrees: requested,
        appliedAngleDegrees: 0.0,
        fillColor: fillColor,
        bilinear: bilinear,
        direction: DeskewRotateDirection.none,
        reportOnly: false,
        ok: true,
        errorCode: null,
      );
    }

    final core = compileDeskewRotateExpression(
      angleDegrees: clamped,
      fillColor: fillColor,
      bilinear: bilinear,
    );
    final exportGraph = '$core,format=$exportPixelFormat';
    final previewParts = <String>[core, 'format=$previewPixelFormat'];
    if (request.generatePreviewFrame) {
      previewParts.add('select=eq(n\\,${request.previewFrameIndex})');
    }
    final previewGraph = previewParts.join(',');
    final selected = request.intent == DeskewRotateOutputIntent.preview
        ? previewGraph
        : exportGraph;
    final outputFormat = request.intent == DeskewRotateOutputIntent.preview
        ? previewPixelFormat
        : exportPixelFormat;
    final names = <String>[
      'rotate',
      'format',
      if (request.intent == DeskewRotateOutputIntent.preview &&
          request.generatePreviewFrame)
        'select',
    ];

    return DeskewRotatePlan(
      request: request,
      coreFilter: core,
      filterGraph: selected,
      exportFilterGraph: exportGraph,
      previewFilterGraph: previewGraph,
      outputPixelFormat: outputFormat,
      exportPixelFormat: exportPixelFormat,
      previewPixelFormat: previewPixelFormat,
      sourceDurationSeconds: request.durationSeconds,
      outputDurationSeconds: request.durationSeconds,
      requestedAngleDegrees: requested,
      appliedAngleDegrees: clamped,
      appliedAngleRadians: _radiansFor(clamped),
      angleExpression: lockedAngleExpression(clamped),
      fillColor: fillColor,
      bilinear: bilinear,
      direction: direction,
      appliedFilter: true,
      reportOnly: false,
      pixelsUnchanged: false,
      ok: true,
      errorCode: null,
      filterNames: names,
      honesty: deskewRotateHonesty,
      warnings: warnings,
    );
  }

  /// Convenience: plan one of the four built-in presets by id.
  DeskewRotatePlan planPreset(
    String presetId, {
    required int width,
    required int height,
    double durationSeconds = 2.0,
    double frameRate = 30.0,
    double? angleDegrees,
    String? fillColor,
    bool? bilinear,
    DeskewRotateOutputIntent intent = DeskewRotateOutputIntent.export,
  }) {
    return plan(
      DeskewRotateRequest(
        preset: DeskewRotatePreset.byId(presetId),
        width: width,
        height: height,
        durationSeconds: durationSeconds,
        frameRate: frameRate,
        angleDegrees: angleDegrees,
        fillColor: fillColor,
        bilinear: bilinear,
        intent: intent,
      ),
    );
  }
}

/// Converts a caller-facing angle (positive = visual counterclockwise)
/// to the degree token used inside the locked `a=PI*<deg>/180`
/// spelling.
///
/// FFmpeg 7.1.5 `rotate` treats a positive `a` as visual clockwise
/// (verified on this machine against `/usr/bin/ffmpeg`
/// 7.1.5-0+deb13u1), so the token is the negated caller angle. A
/// +1° CCW deskew therefore emits `a=PI*-1/180`, and a -1° CW
/// deskew emits `a=PI*1/180`.
double ffmpegRotateDegrees(double apiAngleDegrees) {
  return canonicalDouble(-apiAngleDegrees, 'ffmpegRotateDegrees');
}

/// Locked FFmpeg `a=` spelling: `PI*<ffmpeg_deg>/180`.
///
/// [apiAngleDegrees] is the caller-facing angle (positive =
/// counterclockwise). This is the only permitted radians form;
/// decimal radian literals such as `a=0.017453292519943295` are
/// never emitted. The degree token is always
/// [ffmpegRotateDegrees], written as `PI*-1/180` rather than
/// `-PI*1/180`.
String lockedAngleExpression(double apiAngleDegrees) {
  final ffmpegDegrees = ffmpegRotateDegrees(apiAngleDegrees);
  return 'PI*${_formatDegrees(ffmpegDegrees)}/180';
}

/// Compiles a single-stream `rotate` expression with the locked
/// parameter order `a`, `ow`, `oh`, `c`, `bilinear`.
///
/// [angleDegrees] is the already-clamped caller-facing angle
/// (positive = counterclockwise). A 0° value returns an empty
/// string rather than `rotate=a=0`. The emitted `a=` token uses
/// [lockedAngleExpression], which negates the angle for FFmpeg.
String compileDeskewRotateExpression({
  required double angleDegrees,
  required String fillColor,
  required bool bilinear,
}) {
  final angle = canonicalDouble(angleDegrees, 'angleDegrees');
  if (angle == 0.0) {
    return '';
  }
  final color = requireFillColor(fillColor, 'fillColor');
  final expression = lockedAngleExpression(angle);
  return 'rotate=a=$expression:ow=iw:oh=ih:c=$color:'
      'bilinear=${bilinear ? 1 : 0}';
}

double _clampAngle(
  double requested,
  List<DeskewRotateWarning> warnings,
) {
  final finite = canonicalDouble(requested, 'angleDegrees');
  var clamped = finite;
  if (clamped < deskewRotateMinAngleDegrees) {
    clamped = deskewRotateMinAngleDegrees;
  } else if (clamped > deskewRotateMaxAngleDegrees) {
    clamped = deskewRotateMaxAngleDegrees;
  }
  clamped = canonicalDouble(clamped, 'appliedAngleDegrees');
  if (clamped != finite) {
    warnings.add(
      DeskewRotateWarning(
        code: DeskewRotateWarningCode.angleClamped,
        message:
            'angleDegrees clamped from ${_formatDegrees(finite)}deg to '
            '${_formatDegrees(clamped)}deg (inclusive window '
            '[$deskewRotateMinAngleDegrees, $deskewRotateMaxAngleDegrees] '
            'deg).',
      ),
    );
  }
  return clamped;
}

DeskewRotateDirection _directionFor(double angleDegrees) {
  if (angleDegrees > 0.0) {
    return DeskewRotateDirection.counterclockwise;
  }
  if (angleDegrees < 0.0) {
    return DeskewRotateDirection.clockwise;
  }
  return DeskewRotateDirection.none;
}

double _radiansFor(double angleDegrees) {
  return canonicalDouble(
    angleDegrees * math.pi / 180.0,
    'appliedAngleRadians',
  );
}

DeskewRotatePlan _emptyPlan({
  required DeskewRotateRequest request,
  required List<DeskewRotateWarning> warnings,
  required double requestedAngleDegrees,
  required double appliedAngleDegrees,
  required String fillColor,
  required bool bilinear,
  required DeskewRotateDirection direction,
  required bool reportOnly,
  required bool ok,
  required DeskewRotateErrorCode? errorCode,
}) {
  return DeskewRotatePlan(
    request: request,
    coreFilter: '',
    filterGraph: '',
    exportFilterGraph: '',
    previewFilterGraph: '',
    outputPixelFormat: request.intent == DeskewRotateOutputIntent.preview
        ? DeskewRotatePlanner.previewPixelFormat
        : DeskewRotatePlanner.exportPixelFormat,
    exportPixelFormat: DeskewRotatePlanner.exportPixelFormat,
    previewPixelFormat: DeskewRotatePlanner.previewPixelFormat,
    sourceDurationSeconds: request.durationSeconds,
    outputDurationSeconds: request.durationSeconds,
    requestedAngleDegrees: requestedAngleDegrees,
    appliedAngleDegrees: appliedAngleDegrees,
    appliedAngleRadians: _radiansFor(appliedAngleDegrees),
    angleExpression: '',
    fillColor: fillColor,
    bilinear: bilinear,
    direction: direction,
    appliedFilter: false,
    reportOnly: reportOnly,
    pixelsUnchanged: true,
    ok: ok,
    errorCode: errorCode,
    filterNames: const [],
    honesty: deskewRotateHonesty,
    warnings: warnings,
  );
}

/// Stable decimal formatting for degree tokens inside `PI*<deg>/180`.
String _formatDegrees(double value) {
  final finite = canonicalDouble(value, 'degrees');
  if (finite == finite.roundToDouble()) {
    return finite.toInt().toString();
  }
  var text = finite.toStringAsFixed(6);
  while (text.contains('.') && text.endsWith('0')) {
    text = text.substring(0, text.length - 1);
  }
  if (text.endsWith('.')) {
    text = text.substring(0, text.length - 1);
  }
  return text;
}
