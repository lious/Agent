/// Deterministic FFmpeg single-stream expand-rotate graph compiler.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'dart:math' as math;

import 'expand_rotate_enums.dart';
import 'expand_rotate_exceptions.dart';
import 'expand_rotate_json.dart';
import 'expand_rotate_plan.dart';
import 'expand_rotate_preset.dart';
import 'expand_rotate_request.dart';

/// Compiles a [ExpandRotateRequest] into deterministic preview and
/// export FFmpeg filter graphs.
///
/// The compiler never launches FFmpeg, never invents a horizon or
/// EXIF/gravity detection, never changes playback rate, and never
/// emits `transpose`, `hflip`, `vflip`, `setpts` or `atempo`,
/// `rotw` / `roth`, or a same-size `ow=iw:oh=ih` cut-corner deskew,
/// as a substitute for an expanding `rotate`. Only finite non-zero
/// angles inside the open interval `(-90, 90)` degrees are applied.
/// A 0° request and `report_only` emit an empty graph instead of a
/// silent `rotate=a=0`. An absolute angle of 90° or more emits an
/// empty graph and `right_angle_use_orientation_or_flip`.
///
/// Caller-facing angles (presets, request, plan summary) use the
/// mathematical / visual convention: positive = counterclockwise.
/// FFmpeg 7.1.5 `rotate` (verified against `/usr/bin/ffmpeg`
/// 7.1.5-0+deb13u1) treats a positive `a` as visual clockwise, so
/// the locked `a=` spelling is `PI*<ffmpeg_deg>/180` with
/// `ffmpeg_deg = -api_deg` (for example a +30° CCW expand-rotate
/// emits `a=PI*-30/180`). `ow` / `oh` are even decimal integer
/// literals from [expandRotateBoundingBox]. Decimal radian literals
/// are never mixed in. Repeated calls with equal input are
/// byte-identical. Web-safe: no `dart:io`.
final class ExpandRotatePlanner {
  /// Creates a stateless planner.
  const ExpandRotatePlanner();

  /// Delivery pixel format written at the end of the export graph.
  static const exportPixelFormat = 'yuv420p';

  /// Preview working pixel format.
  static const previewPixelFormat = 'rgb24';

  /// Compiles [request] into a deterministic [ExpandRotatePlan].
  ExpandRotatePlan plan(ExpandRotateRequest request) {
    final warnings = <ExpandRotateWarning>[];
    final preset = request.preset;
    final requested = request.requestedAngleDegrees;
    final fillColor = request.requestedFillColor;
    final bilinear = request.requestedBilinear;

    if (!_isFiniteAngle(requested)) {
      warnings.add(
        ExpandRotateWarning(
          code: ExpandRotateWarningCode.rightAngleUseOrientationOrFlip,
          message:
              'angleDegrees must be a finite number inside the open '
              'interval ($expandRotateMinOpenAngleDegrees, '
              '$expandRotateMaxOpenAngleDegrees) deg; got a non-finite '
              'value. The graph is empty; use delivery_orientation or '
              'delivery_flip for 90-degree-class turns.',
        ),
      );
      return _emptyPlan(
        request: request,
        warnings: warnings,
        requestedAngleDegrees: 0.0,
        appliedAngleDegrees: 0.0,
        fillColor: fillColor,
        bilinear: bilinear,
        direction: ExpandRotateDirection.none,
        outputWidth: request.width,
        outputHeight: request.height,
        reportOnly: preset.reportOnly,
        ok: false,
        errorCode: ExpandRotateErrorCode.rightAngleUseOrientationOrFlip,
      );
    }

    final accepted = _acceptAngle(requested, warnings);
    final plannedSize = accepted == 0.0
        ? (width: request.width, height: request.height)
        : expandRotateBoundingBox(
            width: request.width,
            height: request.height,
            angleDegrees: accepted,
          );
    final direction = _directionFor(accepted);

    if (preset.reportOnly) {
      warnings.add(
        ExpandRotateWarning(
          code: ExpandRotateWarningCode.reportOnlyEmpty,
          message:
              'report_only emits an empty filter graph; pixels and the '
              'rendered frame stay unchanged. Echoed angle / planned '
              'output summary: applied=${_formatDegrees(accepted)}deg '
              '(${accepted == 0.0 ? 'empty' : expandRotateLockedAngleExpression(accepted)}, '
              '${direction.id}), planned ${plannedSize.width}x'
              '${plannedSize.height}, fill=$fillColor, '
              'bilinear=${bilinear ? 1 : 0}.',
        ),
      );
      return _emptyPlan(
        request: request,
        warnings: warnings,
        requestedAngleDegrees: requested,
        appliedAngleDegrees: accepted,
        fillColor: fillColor,
        bilinear: bilinear,
        direction: direction,
        outputWidth: plannedSize.width,
        outputHeight: plannedSize.height,
        reportOnly: true,
        ok: true,
        errorCode: null,
      );
    }

    if (accepted == 0.0 &&
        warnings.any((item) {
          return item.code ==
              ExpandRotateWarningCode.rightAngleUseOrientationOrFlip;
        })) {
      return _emptyPlan(
        request: request,
        warnings: warnings,
        requestedAngleDegrees: requested,
        appliedAngleDegrees: 0.0,
        fillColor: fillColor,
        bilinear: bilinear,
        direction: ExpandRotateDirection.none,
        outputWidth: request.width,
        outputHeight: request.height,
        reportOnly: false,
        ok: false,
        errorCode: ExpandRotateErrorCode.rightAngleUseOrientationOrFlip,
      );
    }

    if (accepted == 0.0) {
      warnings.add(
        ExpandRotateWarning(
          code: ExpandRotateWarningCode.zeroAngleEmpty,
          message:
              'A 0 degree request emits an empty filter graph instead '
              'of rotate=a=0, so a silent no-op cannot masquerade as a '
              'completed expand-rotate. Echoed angle summary: '
              'applied=0deg, planned ${request.width}x${request.height}, '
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
        direction: ExpandRotateDirection.none,
        outputWidth: request.width,
        outputHeight: request.height,
        reportOnly: false,
        ok: true,
        errorCode: null,
      );
    }

    final core = compileExpandRotateExpression(
      angleDegrees: accepted,
      outputWidth: plannedSize.width,
      outputHeight: plannedSize.height,
      fillColor: fillColor,
      bilinear: bilinear,
    );
    final exportGraph = '$core,format=$exportPixelFormat';
    final previewParts = <String>[core, 'format=$previewPixelFormat'];
    if (request.generatePreviewFrame) {
      previewParts.add('select=eq(n\\,${request.previewFrameIndex})');
    }
    final previewGraph = previewParts.join(',');
    final selected = request.intent == ExpandRotateOutputIntent.preview
        ? previewGraph
        : exportGraph;
    final outputFormat = request.intent == ExpandRotateOutputIntent.preview
        ? previewPixelFormat
        : exportPixelFormat;
    final names = <String>[
      'rotate',
      'format',
      if (request.intent == ExpandRotateOutputIntent.preview &&
          request.generatePreviewFrame)
        'select',
    ];

    return ExpandRotatePlan(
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
      sourceWidth: request.width,
      sourceHeight: request.height,
      outputWidth: plannedSize.width,
      outputHeight: plannedSize.height,
      requestedAngleDegrees: requested,
      appliedAngleDegrees: accepted,
      appliedAngleRadians: _radiansFor(accepted),
      angleExpression: expandRotateLockedAngleExpression(accepted),
      fillColor: fillColor,
      bilinear: bilinear,
      direction: direction,
      appliedFilter: true,
      reportOnly: false,
      pixelsUnchanged: false,
      ok: true,
      errorCode: null,
      filterNames: names,
      honesty: expandRotateHonesty,
      warnings: warnings,
    );
  }

  /// Convenience: plan one of the four built-in presets by id.
  ExpandRotatePlan planPreset(
    String presetId, {
    required int width,
    required int height,
    double durationSeconds = 2.0,
    double frameRate = 30.0,
    double? angleDegrees,
    String? fillColor,
    bool? bilinear,
    ExpandRotateOutputIntent intent = ExpandRotateOutputIntent.export,
  }) {
    return plan(
      ExpandRotateRequest(
        preset: ExpandRotatePreset.byId(presetId),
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

/// Phase 30 §2 `evenCeil`: ceil first, then add 1 when the result is
/// odd, so the planned output width and height are even integers.
int expandRotateEvenCeil(double value) {
  final finite = canonicalDouble(value, 'evenCeil');
  if (finite < 0.0) {
    throw ExpandRotateException(
      ExpandRotateErrorCode.invalidField,
      'evenCeil requires a non-negative value, got $value',
    );
  }
  final ceiled = finite.ceil();
  if (ceiled.isOdd) {
    return ceiled + 1;
  }
  return ceiled;
}

/// Phase 30 §2 axis-aligned bounding box for a rotation of [angleDegrees].
///
/// `ow = evenCeil(iw*|cos θ| + ih*|sin θ|)` and
/// `oh = evenCeil(iw*|sin θ| + ih*|cos θ|)`, where `θ` is the absolute
/// angle in radians. Used only for finite non-zero angles inside
/// `(-90, 90)` degrees.
({int width, int height}) expandRotateBoundingBox({
  required int width,
  required int height,
  required double angleDegrees,
}) {
  requireIntRange(
    width,
    'width',
    expandRotateMinDimension,
    expandRotateMaxDimension,
  );
  requireIntRange(
    height,
    'height',
    expandRotateMinDimension,
    expandRotateMaxDimension,
  );
  final angle = canonicalDouble(angleDegrees, 'angleDegrees');
  final absolute = angle.abs();
  if (absolute == 0.0 || absolute >= expandRotateMaxOpenAngleDegrees) {
    throw ExpandRotateException(
      ExpandRotateErrorCode.invalidField,
      'bounding box is defined only for finite non-zero angles inside '
      '($expandRotateMinOpenAngleDegrees, $expandRotateMaxOpenAngleDegrees) '
      'deg, got $angleDegrees',
    );
  }
  final theta = absolute * math.pi / 180.0;
  final cosT = math.cos(theta).abs();
  final sinT = math.sin(theta).abs();
  final outWidth = expandRotateEvenCeil(width * cosT + height * sinT);
  final outHeight = expandRotateEvenCeil(width * sinT + height * cosT);
  requireIntRange(
    outWidth,
    'outputWidth',
    expandRotateMinDimension,
    expandRotateMaxOutputDimension,
  );
  requireIntRange(
    outHeight,
    'outputHeight',
    expandRotateMinDimension,
    expandRotateMaxOutputDimension,
  );
  if (outWidth.isOdd || outHeight.isOdd) {
    throw const ExpandRotateException(
      ExpandRotateErrorCode.invalidField,
      'planned output width and height must be even',
    );
  }
  return (width: outWidth, height: outHeight);
}

/// Converts a caller-facing angle (positive = visual counterclockwise)
/// to the degree token used inside the locked `a=PI*<deg>/180`
/// spelling.
///
/// FFmpeg 7.1.5 `rotate` treats a positive `a` as visual clockwise
/// (verified on this machine against `/usr/bin/ffmpeg`
/// 7.1.5-0+deb13u1), so the token is the negated caller angle. A
/// +30° CCW expand-rotate therefore emits `a=PI*-30/180`, and a
/// -30° CW expand-rotate emits `a=PI*30/180`.
double expandRotateFfmpegDegrees(double apiAngleDegrees) {
  return canonicalDouble(-apiAngleDegrees, 'expandRotateFfmpegDegrees');
}

/// Locked FFmpeg `a=` spelling: `PI*<ffmpeg_deg>/180`.
///
/// [apiAngleDegrees] is the caller-facing angle (positive =
/// counterclockwise). This is the only permitted radians form;
/// decimal radian literals such as `a=0.5235987755982988` are
/// never emitted. The degree token is always
/// [expandRotateFfmpegDegrees], written as `PI*-30/180` rather than
/// `-PI*30/180`.
String expandRotateLockedAngleExpression(double apiAngleDegrees) {
  final ffmpegDegrees = expandRotateFfmpegDegrees(apiAngleDegrees);
  return 'PI*${_formatDegrees(ffmpegDegrees)}/180';
}

/// Compiles a single-stream `rotate` expression with the locked
/// parameter order `a`, `ow`, `oh`, `c`, `bilinear`.
///
/// [angleDegrees] is the already-accepted caller-facing angle
/// (positive = counterclockwise). A 0° value returns an empty
/// string rather than `rotate=a=0`. [outputWidth] and [outputHeight]
/// must be even decimal integer literals already computed by
/// [expandRotateBoundingBox]. The emitted `a=` token uses
/// [expandRotateLockedAngleExpression], which negates the angle for
/// FFmpeg.
String compileExpandRotateExpression({
  required double angleDegrees,
  required int outputWidth,
  required int outputHeight,
  required String fillColor,
  required bool bilinear,
}) {
  final angle = canonicalDouble(angleDegrees, 'angleDegrees');
  if (angle == 0.0) {
    return '';
  }
  if (angle.abs() >= expandRotateMaxOpenAngleDegrees) {
    return '';
  }
  requireIntRange(
    outputWidth,
    'outputWidth',
    expandRotateMinDimension,
    expandRotateMaxOutputDimension,
  );
  requireIntRange(
    outputHeight,
    'outputHeight',
    expandRotateMinDimension,
    expandRotateMaxOutputDimension,
  );
  if (outputWidth.isOdd || outputHeight.isOdd) {
    throw ExpandRotateException(
      ExpandRotateErrorCode.invalidField,
      'outputWidth and outputHeight must be even, got '
      '${outputWidth}x$outputHeight',
    );
  }
  final color = requireExpandRotateFillColor(fillColor, 'fillColor');
  final expression = expandRotateLockedAngleExpression(angle);
  return 'rotate=a=$expression:ow=$outputWidth:oh=$outputHeight:'
      'c=$color:bilinear=${bilinear ? 1 : 0}';
}

bool _isFiniteAngle(double value) {
  return !value.isNaN && !value.isInfinite;
}

/// Returns the accepted applied angle, or `0.0` when the request must
/// not emit a rotate filter. A right-angle (or larger) request
/// appends [ExpandRotateWarningCode.rightAngleUseOrientationOrFlip].
double _acceptAngle(double requested, List<ExpandRotateWarning> warnings) {
  final finite = canonicalDouble(requested, 'angleDegrees');
  if (finite.abs() >= expandRotateMaxOpenAngleDegrees) {
    warnings.add(
      ExpandRotateWarning(
        code: ExpandRotateWarningCode.rightAngleUseOrientationOrFlip,
        message:
            'angleDegrees ${_formatDegrees(finite)}deg is outside the '
            'open interval ($expandRotateMinOpenAngleDegrees, '
            '$expandRotateMaxOpenAngleDegrees) deg. The graph is empty; '
            'do not clamp to 89deg and do not emit a 90-degree-class '
            'swapped frame. Use delivery_orientation or delivery_flip.',
      ),
    );
    return 0.0;
  }
  return finite;
}

ExpandRotateDirection _directionFor(double angleDegrees) {
  if (angleDegrees > 0.0) {
    return ExpandRotateDirection.counterclockwise;
  }
  if (angleDegrees < 0.0) {
    return ExpandRotateDirection.clockwise;
  }
  return ExpandRotateDirection.none;
}

double _radiansFor(double angleDegrees) {
  return canonicalDouble(angleDegrees * math.pi / 180.0, 'appliedAngleRadians');
}

ExpandRotatePlan _emptyPlan({
  required ExpandRotateRequest request,
  required List<ExpandRotateWarning> warnings,
  required double requestedAngleDegrees,
  required double appliedAngleDegrees,
  required String fillColor,
  required bool bilinear,
  required ExpandRotateDirection direction,
  required int outputWidth,
  required int outputHeight,
  required bool reportOnly,
  required bool ok,
  required ExpandRotateErrorCode? errorCode,
}) {
  return ExpandRotatePlan(
    request: request,
    coreFilter: '',
    filterGraph: '',
    exportFilterGraph: '',
    previewFilterGraph: '',
    outputPixelFormat: request.intent == ExpandRotateOutputIntent.preview
        ? ExpandRotatePlanner.previewPixelFormat
        : ExpandRotatePlanner.exportPixelFormat,
    exportPixelFormat: ExpandRotatePlanner.exportPixelFormat,
    previewPixelFormat: ExpandRotatePlanner.previewPixelFormat,
    sourceDurationSeconds: request.durationSeconds,
    outputDurationSeconds: request.durationSeconds,
    sourceWidth: request.width,
    sourceHeight: request.height,
    outputWidth: outputWidth,
    outputHeight: outputHeight,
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
    honesty: expandRotateHonesty,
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
