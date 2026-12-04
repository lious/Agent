/// Deterministic FFmpeg single-stream keystone-perspective graph compiler.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'keystone_perspective_enums.dart';
import 'keystone_perspective_exceptions.dart';
import 'keystone_perspective_plan.dart';
import 'keystone_perspective_preset.dart';
import 'keystone_perspective_request.dart';

/// Compiles a [KeystonePerspectiveRequest] into deterministic preview
/// and export FFmpeg filter graphs.
///
/// The compiler never launches FFmpeg, never invents corner
/// detection, never reads EXIF / gravity / gyroscope metadata, and
/// never emits `rotate`, `transpose`, `pad`, `crop`,
/// `lenscorrection`, or titles `perspectiveDepth`, as a substitute
/// for a keystone `perspective`. Locked options are `sense=source`
/// and `eval=init`. Corner tokens are decimal numeric literals
/// (never `W` / `H` or `W-1` / `H-1` expressions). The output-frame
/// corners correspond to `(0,0)`, `(width,0)`, `(0,height)`,
/// `(width,height)` using the source width / height literals.
///
/// A missing or incomplete quad and `report_only` emit an empty
/// graph so a silent identity `perspective` cannot masquerade as a
/// completed correction. A crossed or degenerate quad is likewise
/// an empty graph with `invalidKeystoneSpec`. Repeated calls with
/// equal input are byte-identical. Web-safe: no `dart:io`.
final class KeystonePerspectivePlanner {
  /// Creates a stateless planner.
  const KeystonePerspectivePlanner();

  /// Delivery pixel format written at the end of the export graph.
  static const exportPixelFormat = 'yuv420p';

  /// Preview working pixel format.
  static const previewPixelFormat = 'rgb24';

  /// Compiles [request] into a deterministic [KeystonePerspectivePlan].
  KeystonePerspectivePlan plan(KeystonePerspectiveRequest request) {
    final warnings = <KeystonePerspectiveWarning>[];
    final preset = request.preset;
    final interpolation = request.requestedInterpolation;
    final identity = KeystoneQuad.identity(
      width: request.width,
      height: request.height,
    );

    if (preset.reportOnly) {
      final echoed = request.requestedCorners ?? identity;
      warnings.add(
        KeystonePerspectiveWarning(
          code: KeystonePerspectiveWarningCode.reportOnlyEmpty,
          message:
              'report_only emits an empty filter graph; pixels, the '
              'frame size and the duration stay unchanged. Echoed '
              'clamped corner / frame summary: '
              '${keystonePerspectiveCornerSummary(echoed)} on '
              '${request.sizeToken}, interpolation=${interpolation.id}, '
              'sense=$keystonePerspectiveSense, '
              'eval=$keystonePerspectiveEval.',
        ),
      );
      return _emptyPlan(
        request: request,
        warnings: warnings,
        requestedCorners: request.requestedCorners,
        appliedCorners: echoed,
        interpolation: interpolation,
        reportOnly: true,
        ok: true,
        errorCode: null,
      );
    }

    final corners = request.requestedCorners;
    if (corners == null) {
      warnings.add(
        KeystonePerspectiveWarning(
          code: KeystonePerspectiveWarningCode.insufficientKeystoneSpec,
          message:
              'A complete legal four-corner specification is required. '
              'The graph is empty; a default identity perspective is '
              'not emitted, so a silent no-op cannot masquerade as a '
              'completed keystone correction. Echoed frame: '
              '${request.sizeToken}.',
        ),
      );
      return _emptyPlan(
        request: request,
        warnings: warnings,
        requestedCorners: null,
        appliedCorners: identity,
        interpolation: interpolation,
        reportOnly: false,
        ok: false,
        errorCode: KeystonePerspectiveErrorCode.insufficientKeystoneSpec,
      );
    }

    final legality = keystonePerspectiveQuadLegality(corners);
    if (legality != null) {
      warnings.add(
        KeystonePerspectiveWarning(
          code: KeystonePerspectiveWarningCode.invalidKeystoneSpec,
          message:
              'The four source corners are not a legal quad ($legality). '
              'The graph is empty; a degenerate perspective is not '
              'emitted. Echoed corners: '
              '${keystonePerspectiveCornerSummary(corners)} on '
              '${request.sizeToken}.',
        ),
      );
      return _emptyPlan(
        request: request,
        warnings: warnings,
        requestedCorners: corners,
        appliedCorners: corners,
        interpolation: interpolation,
        reportOnly: false,
        ok: false,
        errorCode: KeystonePerspectiveErrorCode.invalidKeystoneSpec,
      );
    }

    final core = compileKeystonePerspectiveExpression(
      corners: corners,
      interpolation: interpolation,
    );
    final exportGraph = '$core,format=$exportPixelFormat';
    final previewParts = <String>[core, 'format=$previewPixelFormat'];
    if (request.generatePreviewFrame) {
      previewParts.add('select=eq(n\\,${request.previewFrameIndex})');
    }
    final previewGraph = previewParts.join(',');
    final selected = request.intent == KeystonePerspectiveOutputIntent.preview
        ? previewGraph
        : exportGraph;
    final outputFormat =
        request.intent == KeystonePerspectiveOutputIntent.preview
        ? previewPixelFormat
        : exportPixelFormat;
    final names = <String>[
      'perspective',
      'format',
      if (request.intent == KeystonePerspectiveOutputIntent.preview &&
          request.generatePreviewFrame)
        'select',
    ];

    return KeystonePerspectivePlan(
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
      outputWidth: request.width,
      outputHeight: request.height,
      requestedCorners: corners,
      appliedCorners: corners,
      interpolation: interpolation,
      sense: keystonePerspectiveSense,
      eval: keystonePerspectiveEval,
      appliedFilter: true,
      reportOnly: false,
      pixelsUnchanged: false,
      ok: true,
      errorCode: null,
      filterNames: names,
      honesty: keystonePerspectiveHonesty,
      warnings: warnings,
    );
  }

  /// Convenience: plan one of the four built-in presets by id.
  KeystonePerspectivePlan planPreset(
    String presetId, {
    required int width,
    required int height,
    double durationSeconds = 2.0,
    double frameRate = 30.0,
    KeystoneQuad? corners,
    KeystonePerspectiveInterpolation? interpolation,
    KeystonePerspectiveOutputIntent intent =
        KeystonePerspectiveOutputIntent.export,
  }) {
    return plan(
      KeystonePerspectiveRequest(
        preset: KeystonePerspectivePreset.byId(presetId),
        width: width,
        height: height,
        durationSeconds: durationSeconds,
        frameRate: frameRate,
        corners: corners,
        interpolation: interpolation,
        intent: intent,
      ),
    );
  }
}

/// Compiles a single-stream `perspective` expression with the locked
/// parameter order `x0:y0:x1:y1:x2:y2:x3:y3:interpolation:sense:eval`.
///
/// Corner values are decimal numeric literals (never `W` / `H`).
/// [sense] is always `source` and [eval] is always `init`.
String compileKeystonePerspectiveExpression({
  required KeystoneQuad corners,
  required KeystonePerspectiveInterpolation interpolation,
}) {
  return 'perspective='
      'x0=${formatKeystoneCoordinate(corners.x0)}:'
      'y0=${formatKeystoneCoordinate(corners.y0)}:'
      'x1=${formatKeystoneCoordinate(corners.x1)}:'
      'y1=${formatKeystoneCoordinate(corners.y1)}:'
      'x2=${formatKeystoneCoordinate(corners.x2)}:'
      'y2=${formatKeystoneCoordinate(corners.y2)}:'
      'x3=${formatKeystoneCoordinate(corners.x3)}:'
      'y3=${formatKeystoneCoordinate(corners.y3)}:'
      'interpolation=${interpolation.id}:'
      'sense=$keystonePerspectiveSense:'
      'eval=$keystonePerspectiveEval';
}

/// Returns `null` when [corners] is a legal, simple (non-crossing)
/// source quad, or a short reason when it is not.
///
/// A legal quad has strictly positive top and bottom edge widths,
/// strictly positive left and right edge heights, and no bow-tie
/// (the two diagonals are the only crossing allowed, which is
/// equivalent to the two side edges and the two horizontal edges
/// not intersecting).
String? keystonePerspectiveQuadLegality(KeystoneQuad corners) {
  final topWidth = corners.x1 - corners.x0;
  final bottomWidth = corners.x3 - corners.x2;
  final leftHeight = corners.y2 - corners.y0;
  final rightHeight = corners.y3 - corners.y1;
  if (topWidth <= 0.0) {
    return 'top edge has non-positive width';
  }
  if (bottomWidth <= 0.0) {
    return 'bottom edge has non-positive width';
  }
  if (leftHeight <= 0.0) {
    return 'left edge has non-positive height';
  }
  if (rightHeight <= 0.0) {
    return 'right edge has non-positive height';
  }
  if (_segmentsIntersect(
        corners.x0,
        corners.y0,
        corners.x1,
        corners.y1,
        corners.x2,
        corners.y2,
        corners.x3,
        corners.y3,
      ) ||
      _segmentsIntersect(
        corners.x0,
        corners.y0,
        corners.x2,
        corners.y2,
        corners.x1,
        corners.y1,
        corners.x3,
        corners.y3,
      )) {
    return 'corners form a self-intersecting (bow-tie) quad';
  }
  return null;
}

bool _segmentsIntersect(
  double ax,
  double ay,
  double bx,
  double by,
  double cx,
  double cy,
  double dx,
  double dy,
) {
  final d1 = _cross(bx - ax, by - ay, cx - ax, cy - ay);
  final d2 = _cross(bx - ax, by - ay, dx - ax, dy - ay);
  final d3 = _cross(dx - cx, dy - cy, ax - cx, ay - cy);
  final d4 = _cross(dx - cx, dy - cy, bx - cx, by - cy);
  return _oppositeSigns(d1, d2) && _oppositeSigns(d3, d4);
}

double _cross(double ax, double ay, double bx, double by) => ax * by - ay * bx;

bool _oppositeSigns(double a, double b) {
  if (a == 0.0 || b == 0.0) {
    return false;
  }
  return (a > 0.0 && b < 0.0) || (a < 0.0 && b > 0.0);
}

KeystonePerspectivePlan _emptyPlan({
  required KeystonePerspectiveRequest request,
  required List<KeystonePerspectiveWarning> warnings,
  required KeystoneQuad? requestedCorners,
  required KeystoneQuad appliedCorners,
  required KeystonePerspectiveInterpolation interpolation,
  required bool reportOnly,
  required bool ok,
  required KeystonePerspectiveErrorCode? errorCode,
}) {
  return KeystonePerspectivePlan(
    request: request,
    coreFilter: '',
    filterGraph: '',
    exportFilterGraph: '',
    previewFilterGraph: '',
    outputPixelFormat: request.intent == KeystonePerspectiveOutputIntent.preview
        ? KeystonePerspectivePlanner.previewPixelFormat
        : KeystonePerspectivePlanner.exportPixelFormat,
    exportPixelFormat: KeystonePerspectivePlanner.exportPixelFormat,
    previewPixelFormat: KeystonePerspectivePlanner.previewPixelFormat,
    sourceDurationSeconds: request.durationSeconds,
    outputDurationSeconds: request.durationSeconds,
    sourceWidth: request.width,
    sourceHeight: request.height,
    outputWidth: request.width,
    outputHeight: request.height,
    requestedCorners: requestedCorners,
    appliedCorners: appliedCorners,
    interpolation: interpolation,
    sense: keystonePerspectiveSense,
    eval: keystonePerspectiveEval,
    appliedFilter: false,
    reportOnly: reportOnly,
    pixelsUnchanged: true,
    ok: ok,
    errorCode: errorCode,
    filterNames: const [],
    honesty: keystonePerspectiveHonesty,
    warnings: warnings,
  );
}
