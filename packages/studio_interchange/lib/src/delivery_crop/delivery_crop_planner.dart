/// Deterministic FFmpeg delivery even-crop graph compiler.
/// Web-safe: no dart:io.
///
/// This planner only compiles a caller-declared even target width
/// and height plus an optional origin `x` / `y` (or a catalogued
/// apply-preset size and origin). It does not invent a target
/// size, auto-fit a delivery platform, detect a letterbox, or
/// substitute `scale` / `pad` / `letterbox_crop` / `social_fit`
/// for a crop. When no complete legal even target remains, it
/// returns [DeliveryCropIssueCode.insufficientCropSpec] or
/// [DeliveryCropIssueCode.invalidCropSpec] and an empty filter
/// graph — never a bare `crop` or a `crop=W:H` token without
/// `X:Y` that could be mistaken for a cropped master.
///
/// Compiled filters were verified against FFmpeg 7.1.5
/// (`ffmpeg -h filter=crop` and Phase 34 plan §34.02). This
/// compiler always writes integer-literal `crop=W:H:X:Y`, never
/// writes expressions such as `iw` / `ih` / `(in_w-out_w)/2`,
/// never writes `keep_aspect=1` or timeline `enable=`
/// expressions, and never relies on FFmpeg to reject odd windows
/// (`crop=161:91` silently becomes 160×90) or oversized crops
/// (`crop=640:360` fails filter init). The planner itself never
/// launches FFmpeg.
library;

import 'delivery_crop_config.dart';
import 'delivery_crop_models.dart';
import 'delivery_crop_plan.dart';

/// Compiles a [DeliveryCropRequest] into a deterministic
/// [DeliveryCropPlan].
///
/// Repeated calls with equal input are byte-identical. The planner
/// never mutates its inputs, never reads the clock, never uses a
/// RNG, never imports `dart:io`, never invents a target size, and
/// never launches FFmpeg.
final class DeliveryCropPlanner {
  /// Creates a stateless planner.
  const DeliveryCropPlanner();

  /// Plan a delivery even-crop graph from [request] (and an
  /// optional already-resolved [preset]; when omitted the request
  /// preset id is used).
  DeliveryCropPlan plan(
    DeliveryCropRequest request, {
    DeliveryCropPreset? preset,
  }) {
    final target = preset ?? DeliveryCropPreset.fromId(request.presetId);
    if (preset != null && preset.id != request.presetId) {
      throw ArgumentError.value(
        request.presetId,
        'request.presetId',
        'must match preset.id ${target.id}',
      );
    }
    final config = DeliveryCropConfig.fromPreset(target);
    final issues = <DeliveryCropIssue>[];

    final usedPresetSize = !request.hasExplicitTarget;
    if (usedPresetSize && request.hasAnyExplicitTarget) {
      issues.add(
        _insufficient(
          'A partial delivery crop target was provided. This '
          'planner does not invent a missing width or height, does '
          'not invent a centered target, does not auto-fit a '
          'delivery platform, does not mix a preset size with an '
          'incomplete caller target, and will not emit a bare crop '
          'graph that pretends the frame was cropped for delivery.',
          details: <String, Object?>{
            'hasTargetHeight': request.targetHeight != null,
            'hasTargetWidth': request.targetWidth != null,
            'presetId': target.id,
          },
        ),
      );
      return _rejected(request, config, issues);
    }

    final rawWidth = request.targetWidth ?? target.defaultWidth;
    final rawHeight = request.targetHeight ?? target.defaultHeight;
    if (rawWidth == null || rawHeight == null) {
      issues.add(
        _insufficient(
          'No legal even crop width and height were provided. '
          'This planner does not invent a target size, does not '
          'invent a centered target, does not auto-fit a delivery '
          'platform, and will not emit a bare crop graph that '
          'pretends the frame was cropped for delivery.',
          details: <String, Object?>{'presetId': target.id},
        ),
      );
      return _rejected(request, config, issues);
    }

    final targetKind = deliveryCropIllegalTargetKind(
      width: rawWidth,
      height: rawHeight,
      sourceWidth: request.width,
      sourceHeight: request.height,
    );
    if (targetKind != null) {
      final reason = deliveryCropIllegalTargetReason(
        width: rawWidth,
        height: rawHeight,
        sourceWidth: request.width,
        sourceHeight: request.height,
      )!;
      if (targetKind == 'insufficient') {
        issues.add(
          _insufficient(
            '$reason. This planner does not invent a target size, '
            'does not invent a centered target, and will not emit '
            'a bare crop graph that pretends the frame was cropped '
            'for delivery.',
            details: _windowDetails(
              width: rawWidth,
              height: rawHeight,
              x: request.x,
              y: request.y,
              sourceWidth: request.width,
              sourceHeight: request.height,
              presetId: target.id,
              reason: reason,
            ),
          ),
        );
      } else {
        issues.add(
          _invalid(
            '$reason. This planner does not clamp an odd, '
            'non-positive, non-integer, or out-of-bounds crop, '
            'does not rely on FFmpeg to silently shrink odd '
            'crop=161:91 into 160x90, and will not emit a bare '
            'crop graph that pretends the frame was cropped for '
            'delivery.',
            details: _windowDetails(
              width: rawWidth,
              height: rawHeight,
              x: request.x,
              y: request.y,
              sourceWidth: request.width,
              sourceHeight: request.height,
              presetId: target.id,
              reason: reason,
            ),
          ),
        );
      }
      return _rejected(request, config, issues);
    }

    final cropWidth = rawWidth.toInt();
    final cropHeight = rawHeight.toInt();

    if (request.hasAnyExplicitOrigin && !request.hasExplicitOrigin) {
      issues.add(
        _insufficient(
          'A partial delivery crop origin was provided. This '
          'planner does not invent a missing x or y, does not mix '
          'a preset or centered origin with an incomplete caller '
          'origin, and will not emit a bare crop or crop=W:H token '
          'that pretends the origin was locked.',
          details: <String, Object?>{
            'hasX': request.x != null,
            'hasY': request.y != null,
            'presetId': target.id,
          },
        ),
      );
      return _rejected(request, config, issues);
    }

    final num resolvedX;
    final num resolvedY;
    if (request.hasExplicitOrigin) {
      resolvedX = request.x!;
      resolvedY = request.y!;
    } else if (target.suppliesOriginDefaults) {
      resolvedX = target.defaultX!;
      resolvedY = target.defaultY!;
    } else {
      resolvedX = deliveryCropCenteredOrigin(
        source: request.width,
        crop: cropWidth,
      );
      resolvedY = deliveryCropCenteredOrigin(
        source: request.height,
        crop: cropHeight,
      );
    }

    final originKind = deliveryCropIllegalOriginKind(
      x: resolvedX,
      y: resolvedY,
      width: cropWidth,
      height: cropHeight,
      sourceWidth: request.width,
      sourceHeight: request.height,
    );
    if (originKind != null) {
      final reason = deliveryCropIllegalOriginReason(
        x: resolvedX,
        y: resolvedY,
        width: cropWidth,
        height: cropHeight,
        sourceWidth: request.width,
        sourceHeight: request.height,
      )!;
      if (originKind == 'insufficient') {
        issues.add(
          _insufficient(
            '$reason. This planner does not invent a missing '
            'origin and will not emit a bare crop or crop=W:H '
            'token that pretends the origin was locked.',
            details: _windowDetails(
              width: cropWidth,
              height: cropHeight,
              x: resolvedX,
              y: resolvedY,
              sourceWidth: request.width,
              sourceHeight: request.height,
              presetId: target.id,
              reason: reason,
            ),
          ),
        );
      } else {
        issues.add(
          _invalid(
            '$reason. This planner does not clamp a negative, '
            'non-integer, or out-of-bounds origin and will not '
            'emit a bare crop or crop=W:H token that pretends the '
            'origin was locked.',
            details: _windowDetails(
              width: cropWidth,
              height: cropHeight,
              x: resolvedX,
              y: resolvedY,
              sourceWidth: request.width,
              sourceHeight: request.height,
              presetId: target.id,
              reason: reason,
            ),
          ),
        );
      }
      return _rejected(request, config, issues);
    }

    if (usedPresetSize) {
      issues.add(
        DeliveryCropIssue(
          code: DeliveryCropIssueCode.cropFromPresetDefaults,
          severity: DeliveryCropIssueSeverity.info,
          message:
              'The delivery crop window was taken from preset '
              '"${target.id}" locked defaults (width=${target.defaultWidth}, '
              'height=${target.defaultHeight}'
              '${target.suppliesOriginDefaults ? ', x=${target.defaultX}, y=${target.defaultY}' : ''}) '
              'and written into the plan.',
          details: <String, Object?>{
            'defaultHeight': cropHeight,
            'defaultWidth': cropWidth,
            if (target.defaultX != null) 'defaultX': target.defaultX,
            if (target.defaultY != null) 'defaultY': target.defaultY,
            'presetId': target.id,
          },
        ),
      );
    }

    final originX = resolvedX.toInt();
    final originY = resolvedY.toInt();
    final token = !target.emitsCropGraph
        ? ''
        : deliveryCropFilterToken(
            width: cropWidth,
            height: cropHeight,
            x: originX,
            y: originY,
          );
    final applied = PlannedDeliveryCrop(
      sourceWidth: request.width,
      sourceHeight: request.height,
      targetWidth: cropWidth,
      targetHeight: cropHeight,
      x: originX,
      y: originY,
      outputWidth: target.emitsCropGraph ? cropWidth : request.width,
      outputHeight: target.emitsCropGraph ? cropHeight : request.height,
      fromPresetDefaults: usedPresetSize,
      cropFilter: token,
    );

    if (!target.emitsCropGraph) {
      return DeliveryCropPlan(
        ok: true,
        request: request,
        config: config,
        filterGraph: '',
        outputPixelFormat: request.outputPixelFormat,
        applied: applied,
        issues: issues,
        filterNames: const <String>[],
      );
    }

    final graph = '[0:v]$token,format=${request.outputPixelFormat}[vout]';
    return DeliveryCropPlan(
      ok: true,
      request: request,
      config: config,
      filterGraph: graph,
      outputPixelFormat: request.outputPixelFormat,
      applied: applied,
      issues: issues,
      filterNames: const <String>['crop', 'format'],
    );
  }

  /// Convenience: plan one of the catalogued presets by id.
  DeliveryCropPlan planPreset(
    DeliveryCropPreset preset, {
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    num? targetWidth,
    num? targetHeight,
    num? x,
    num? y,
    String outputPixelFormat = deliveryCropDefaultOutputPixelFormat,
  }) {
    return plan(
      DeliveryCropRequest(
        width: width,
        height: height,
        fps: fps,
        durationMs: durationMs,
        presetId: preset.id,
        targetWidth: targetWidth,
        targetHeight: targetHeight,
        x: x,
        y: y,
        outputPixelFormat: outputPixelFormat,
      ),
      preset: preset,
    );
  }

  Map<String, Object?> _windowDetails({
    required num width,
    required num height,
    required num? x,
    required num? y,
    required int sourceWidth,
    required int sourceHeight,
    required String presetId,
    required String reason,
  }) {
    return <String, Object?>{
      'presetId': presetId,
      'reason': reason,
      'sourceHeight': sourceHeight,
      'sourceWidth': sourceWidth,
      'targetHeight': height,
      'targetWidth': width,
      'x': ?x,
      'y': ?y,
    };
  }

  DeliveryCropIssue _insufficient(
    String message, {
    Map<String, Object?> details = const <String, Object?>{},
  }) {
    return DeliveryCropIssue(
      code: DeliveryCropIssueCode.insufficientCropSpec,
      severity: DeliveryCropIssueSeverity.error,
      message: message,
      details: details,
    );
  }

  DeliveryCropIssue _invalid(
    String message, {
    Map<String, Object?> details = const <String, Object?>{},
  }) {
    return DeliveryCropIssue(
      code: DeliveryCropIssueCode.invalidCropSpec,
      severity: DeliveryCropIssueSeverity.error,
      message: message,
      details: details,
    );
  }

  DeliveryCropPlan _rejected(
    DeliveryCropRequest request,
    DeliveryCropConfig config,
    List<DeliveryCropIssue> issues,
  ) {
    return DeliveryCropPlan(
      ok: false,
      request: request,
      config: config,
      filterGraph: '',
      outputPixelFormat: request.outputPixelFormat,
      applied: null,
      issues: issues,
      filterNames: const <String>[],
    );
  }
}
