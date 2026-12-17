/// Deterministic FFmpeg known-matte delivery-crop graph compiler.
/// Web-safe: no dart:io.
///
/// This planner only crops caller-provided geometry (or catalogued
/// preset inset ratios × frame size). It does not run `cropdetect`,
/// invent black-bar detection boxes, or substitute for `social_fit`,
/// safe-zone geometry, or auto-reframe windows. When no usable crop
/// remains, it returns [LetterboxCropIssueCode.insufficientCropGeometry]
/// and an empty filter graph — never a pass-through that could be
/// mistaken for a cropped master.
///
/// Compiled filters were verified against FFmpeg 7.1.5
/// (`ffmpeg -h filter=crop|scale|setsar`):
/// `crop=w:h:x:y`, optional even-edge snap, then `setsar=1`.
library;

import 'dart:math' as math;

import 'letterbox_crop_config.dart';
import 'letterbox_crop_models.dart';
import 'letterbox_crop_plan.dart';

/// Compiles a [LetterboxCropRequest] into a deterministic
/// [LetterboxCropPlan].
///
/// Repeated calls with equal input are byte-identical. The planner
/// never mutates its inputs, never reads the clock, never uses a
/// RNG, never imports `dart:io`, and never invents detector boxes.
final class LetterboxCropPlanner {
  /// Creates a stateless planner.
  const LetterboxCropPlanner();

  /// Plan a delivery crop from [request] (and an optional already-
  /// resolved [preset]; when omitted the request preset id is used).
  LetterboxCropPlan plan(
    LetterboxCropRequest request, {
    LetterboxCropPreset? preset,
  }) {
    final target = preset ?? LetterboxCropPreset.fromId(request.presetId);
    if (preset != null && preset.id != request.presetId) {
      throw ArgumentError.value(
        request.presetId,
        'request.presetId',
        'must match preset.id ${target.id}',
      );
    }
    final config = LetterboxCropConfig.fromPreset(target);
    final issues = <LetterboxCropIssue>[];
    final resolved = _resolveGeometry(
      request: request,
      config: config,
      issues: issues,
    );
    if (resolved == null) {
      issues.add(
        LetterboxCropIssue(
          code: LetterboxCropIssueCode.insufficientCropGeometry,
          severity: LetterboxCropIssueSeverity.error,
          message:
              'No usable crop geometry was provided. This planner does '
              'not run cropdetect or invent letterbox / pillarbox '
              'detection boxes, and will not emit a pass-through graph '
              'that pretends the picture was cropped for delivery.',
        ),
      );
      return LetterboxCropPlan(
        ok: false,
        request: request,
        config: config,
        filterGraph: '',
        outputPixelFormat: request.outputPixelFormat,
        appliedCrop: null,
        issues: issues,
        filterNames: const <String>[],
      );
    }

    if (resolved.clamped) {
      issues.add(
        LetterboxCropIssue(
          code: LetterboxCropIssueCode.geometryClamped,
          severity: LetterboxCropIssueSeverity.warning,
          message:
              'Crop geometry was clamped to the ${request.width}x'
              '${request.height} frame; applied size is never negative.',
          details: <String, Object?>{
            'height': resolved.height,
            'width': resolved.width,
            'x': resolved.x,
            'y': resolved.y,
          },
        ),
      );
    }
    if (resolved.inverted) {
      issues.add(
        LetterboxCropIssue(
          code: LetterboxCropIssueCode.geometryInverted,
          severity: LetterboxCropIssueSeverity.warning,
          message:
              'Crop rectangle had a negative width or height and was '
              'normalized before clamping.',
        ),
      );
    }
    if (resolved.snappedEven) {
      issues.add(
        LetterboxCropIssue(
          code: LetterboxCropIssueCode.geometrySnappedEven,
          severity: LetterboxCropIssueSeverity.warning,
          message:
              'Crop width/height were snapped to positive even integers '
              '(${resolved.width}x${resolved.height}).',
          details: <String, Object?>{
            'height': resolved.height,
            'width': resolved.width,
          },
        ),
      );
    }
    if (resolved.fromPresetDefaults) {
      issues.add(
        LetterboxCropIssue(
          code: LetterboxCropIssueCode.geometryFromPresetDefaults,
          severity: LetterboxCropIssueSeverity.info,
          message:
              'Crop geometry was derived from preset "${target.id}" '
              'default inset ratios × frame size and written into the '
              'plan.',
          details: <String, Object?>{
            'bottomRatio': config.defaultBottomRatio,
            'leftRatio': config.defaultLeftRatio,
            'rightRatio': config.defaultRightRatio,
            'topRatio': config.defaultTopRatio,
          },
        ),
      );
    }

    final cropFilter =
        'crop=${resolved.width}:${resolved.height}:${resolved.x}:${resolved.y}';
    final applied = PlannedLetterboxCrop(
      x: resolved.x,
      y: resolved.y,
      width: resolved.width,
      height: resolved.height,
      topInset: resolved.topInset,
      bottomInset: resolved.bottomInset,
      leftInset: resolved.leftInset,
      rightInset: resolved.rightInset,
      clampedGeometry: resolved.clamped,
      snappedEven: resolved.snappedEven,
      fromPresetDefaults: resolved.fromPresetDefaults,
      cropFilter: cropFilter,
    );

    if (!target.emitsCropGraph) {
      return LetterboxCropPlan(
        ok: true,
        request: request,
        config: config,
        filterGraph: '',
        outputPixelFormat: request.outputPixelFormat,
        appliedCrop: applied,
        issues: issues,
        filterNames: const <String>[],
      );
    }

    final parts = <String>[cropFilter];
    final names = <String>['crop'];
    if (config.appendSetSar) {
      parts.add('setsar=1');
      names.add('setsar');
    }
    parts.add('format=${request.outputPixelFormat}');
    names.add('format');
    final graph = '[0:v]${parts.join(',')}[vout]';
    return LetterboxCropPlan(
      ok: true,
      request: request,
      config: config,
      filterGraph: graph,
      outputPixelFormat: request.outputPixelFormat,
      appliedCrop: applied,
      issues: issues,
      filterNames: names,
    );
  }

  /// Convenience: plan one of the four catalogued presets by id.
  LetterboxCropPlan planPreset(
    LetterboxCropPreset preset, {
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    LetterboxCropRect? cropRect,
    LetterboxCropInsets? insets,
    double? topRatio,
    double? bottomRatio,
    double? leftRatio,
    double? rightRatio,
    String outputPixelFormat = letterboxCropDefaultOutputPixelFormat,
  }) {
    return plan(
      LetterboxCropRequest(
        width: width,
        height: height,
        fps: fps,
        durationMs: durationMs,
        presetId: preset.id,
        cropRect: cropRect,
        insets: insets,
        topRatio: topRatio,
        bottomRatio: bottomRatio,
        leftRatio: leftRatio,
        rightRatio: rightRatio,
        outputPixelFormat: outputPixelFormat,
      ),
      preset: preset,
    );
  }
}

final class _ResolvedGeometry {
  const _ResolvedGeometry({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.topInset,
    required this.bottomInset,
    required this.leftInset,
    required this.rightInset,
    required this.clamped,
    required this.snappedEven,
    required this.inverted,
    required this.fromPresetDefaults,
  });

  final int x;
  final int y;
  final int width;
  final int height;
  final int topInset;
  final int bottomInset;
  final int leftInset;
  final int rightInset;
  final bool clamped;
  final bool snappedEven;
  final bool inverted;
  final bool fromPresetDefaults;
}

_ResolvedGeometry? _resolveGeometry({
  required LetterboxCropRequest request,
  required LetterboxCropConfig config,
  required List<LetterboxCropIssue> issues,
}) {
  final frameW = request.width;
  final frameH = request.height;
  var fromPresetDefaults = false;
  var inverted = false;
  var insetClamped = false;
  double rawX;
  double rawY;
  double rawW;
  double rawH;

  if (request.cropRect != null) {
    final rect = request.cropRect!;
    rawX = rect.x;
    rawY = rect.y;
    rawW = rect.width;
    rawH = rect.height;
    if (rawW < 0 || rawH < 0) {
      inverted = true;
      if (rawW < 0) {
        rawX = rawX + rawW;
        rawW = -rawW;
      }
      if (rawH < 0) {
        rawY = rawY + rawH;
        rawH = -rawH;
      }
    }
  } else {
    final ratios = _resolveInsetRatios(
      request: request,
      config: config,
      fromPresetDefaults: () {
        fromPresetDefaults = true;
      },
    );
    final useInsets = request.insets != null;
    final rawTop = useInsets ? request.insets!.top : ratios.top * frameH;
    final rawBottom = useInsets
        ? request.insets!.bottom
        : ratios.bottom * frameH;
    final rawLeft = useInsets ? request.insets!.left : ratios.left * frameW;
    final rawRight = useInsets ? request.insets!.right : ratios.right * frameW;
    var t = rawTop;
    var b = rawBottom;
    var l = rawLeft;
    var r = rawRight;
    // Clamp each inset into the frame before deriving the content
    // window. Negative insets snap to 0; over-large insets snap so
    // the remaining content size is never computed via a negative
    // width/height that would invert into a false interior band.
    if (t < 0 || b < 0 || l < 0 || r < 0) {
      inverted = true; // negative inset treated as inverted geometry
    }
    t = t.clamp(0.0, frameH.toDouble());
    b = b.clamp(0.0, frameH.toDouble());
    l = l.clamp(0.0, frameW.toDouble());
    r = r.clamp(0.0, frameW.toDouble());
    if (t + b > frameH) {
      // Keep top, shrink bottom so the pair fits the frame; empty
      // content is then detected by the clamp below.
      b = math.max(0.0, frameH - t);
    }
    if (l + r > frameW) {
      r = math.max(0.0, frameW - l);
    }
    if (t != rawTop || b != rawBottom || l != rawLeft || r != rawRight) {
      insetClamped = true;
    }
    rawX = l;
    rawY = t;
    rawW = frameW - l - r;
    rawH = frameH - t - b;
  }

  final beforeX = rawX;
  final beforeY = rawY;
  final beforeW = rawW;
  final beforeH = rawH;

  var x0 = rawX;
  var y0 = rawY;
  var w0 = rawW;
  var h0 = rawH;
  if (w0 < 0) {
    x0 = x0 + w0;
    w0 = -w0;
    inverted = true;
  }
  if (h0 < 0) {
    y0 = y0 + h0;
    h0 = -h0;
    inverted = true;
  }

  final left = math.max(0.0, x0);
  final top = math.max(0.0, y0);
  final right = math.min(frameW.toDouble(), x0 + w0);
  final bottom = math.min(frameH.toDouble(), y0 + h0);
  var width = right - left;
  var height = bottom - top;
  if (width <= 0 || height <= 0) {
    issues.add(
      LetterboxCropIssue(
        code: LetterboxCropIssueCode.geometryClamped,
        severity: LetterboxCropIssueSeverity.warning,
        message:
            'Crop geometry collapsed to empty after clamping to the '
            '${frameW}x$frameH frame.',
        details: <String, Object?>{
          'height': beforeH,
          'width': beforeW,
          'x': beforeX,
          'y': beforeY,
        },
      ),
    );
    return null;
  }

  var xi = left.round();
  var yi = top.round();
  var wi = width.round();
  var hi = height.round();
  if (xi < 0) xi = 0;
  if (yi < 0) yi = 0;
  if (xi + wi > frameW) wi = frameW - xi;
  if (yi + hi > frameH) hi = frameH - yi;
  if (wi <= 0 || hi <= 0) {
    return null;
  }

  final clamped =
      left != beforeX ||
      top != beforeY ||
      width != beforeW ||
      height != beforeH ||
      xi.toDouble() != beforeX ||
      yi.toDouble() != beforeY ||
      wi.toDouble() != beforeW ||
      hi.toDouble() != beforeH ||
      beforeX < 0 ||
      beforeY < 0 ||
      beforeX + beforeW > frameW ||
      beforeY + beforeH > frameH;

  var snappedEven = false;
  if (config.ensureEvenEdges) {
    final evenW = wi - (wi % 2);
    final evenH = hi - (hi % 2);
    if (evenW != wi || evenH != hi) {
      snappedEven = true;
      final dx = wi - evenW;
      final dy = hi - evenH;
      xi += dx ~/ 2;
      yi += dy ~/ 2;
      wi = evenW;
      hi = evenH;
      if (xi < 0) xi = 0;
      if (yi < 0) yi = 0;
      if (xi + wi > frameW) xi = frameW - wi;
      if (yi + hi > frameH) yi = frameH - hi;
      if (xi < 0) xi = 0;
      if (yi < 0) yi = 0;
    }
  }

  if (wi < 2 || hi < 2) {
    return null;
  }

  // Reject a no-op full-frame crop so we never emit a pass-through
  // that pretends bars were removed.
  if (xi == 0 && yi == 0 && wi == frameW && hi == frameH) {
    issues.add(
      LetterboxCropIssue(
        code: LetterboxCropIssueCode.geometryNoOpFullFrame,
        severity: LetterboxCropIssueSeverity.warning,
        message:
            'Resolved crop equals the full ${frameW}x$frameH frame; '
            'refusing to emit a pass-through graph that pretends the '
            'picture was cropped for delivery.',
      ),
    );
    return null;
  }

  final topInset = yi;
  final leftInset = xi;
  final bottomInset = frameH - (yi + hi);
  final rightInset = frameW - (xi + wi);

  return _ResolvedGeometry(
    x: xi,
    y: yi,
    width: wi,
    height: hi,
    topInset: topInset,
    bottomInset: bottomInset,
    leftInset: leftInset,
    rightInset: rightInset,
    clamped: clamped || insetClamped,
    snappedEven: snappedEven,
    inverted: inverted,
    fromPresetDefaults: fromPresetDefaults,
  );
}

final class _InsetRatios {
  const _InsetRatios({
    required this.top,
    required this.bottom,
    required this.left,
    required this.right,
  });

  final double top;
  final double bottom;
  final double left;
  final double right;
}

_InsetRatios _resolveInsetRatios({
  required LetterboxCropRequest request,
  required LetterboxCropConfig config,
  required void Function() fromPresetDefaults,
}) {
  final hasRatio =
      request.topRatio != null ||
      request.bottomRatio != null ||
      request.leftRatio != null ||
      request.rightRatio != null;
  if (request.insets != null) {
    // Pixel insets provided; ratios unused (zeros kept for signature).
    return const _InsetRatios(top: 0, bottom: 0, left: 0, right: 0);
  }
  if (hasRatio) {
    return _InsetRatios(
      top: request.topRatio ?? 0.0,
      bottom: request.bottomRatio ?? 0.0,
      left: request.leftRatio ?? 0.0,
      right: request.rightRatio ?? 0.0,
    );
  }
  fromPresetDefaults();
  return _InsetRatios(
    top: config.defaultTopRatio,
    bottom: config.defaultBottomRatio,
    left: config.defaultLeftRatio,
    right: config.defaultRightRatio,
  );
}
