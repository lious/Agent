/// Deterministic FFmpeg delivery even-scale graph compiler.
/// Web-safe: no dart:io.
///
/// This planner only compiles a caller-declared even target width
/// and height (or a catalogued apply-preset size) plus allowed
/// libswscale flags. It does not invent a target size, auto-fit a
/// delivery platform, change SAR and claim that pixels changed, or
/// substitute `crop` / `pad` / `zoompan` for a stretch. When no
/// complete legal even target remains, it returns
/// [DeliveryScaleIssueCode.insufficientScaleSpec] or
/// [DeliveryScaleIssueCode.invalidScaleSpec] and an empty filter
/// graph — never a bare `scale` or a `scale=W:H` token without
/// `flags=` that could be mistaken for a stretched master.
///
/// Compiled filters were verified against FFmpeg 7.1.5
/// (`ffmpeg -h filter=scale`, `ffmpeg -h filter=setsar`, and
/// Phase 33 plan §33.02). This compiler always writes `flags=` and
/// `setsar=1`, never writes `force_original_aspect_ratio`,
/// timeline `enable=` expressions, `fps=`, `setpts`, or
/// `zoompan`, and never relies on FFmpeg to reject odd
/// `yuv420p`. The planner itself never launches FFmpeg.
library;

import 'delivery_scale_config.dart';
import 'delivery_scale_models.dart';
import 'delivery_scale_plan.dart';

/// Compiles a [DeliveryScaleRequest] into a deterministic
/// [DeliveryScalePlan].
///
/// Repeated calls with equal input are byte-identical. The planner
/// never mutates its inputs, never reads the clock, never uses a
/// RNG, never imports `dart:io`, never invents a target size, and
/// never launches FFmpeg.
final class DeliveryScalePlanner {
  /// Creates a stateless planner.
  const DeliveryScalePlanner();

  /// Plan a delivery even-scale graph from [request] (and an
  /// optional already-resolved [preset]; when omitted the request
  /// preset id is used).
  DeliveryScalePlan plan(
    DeliveryScaleRequest request, {
    DeliveryScalePreset? preset,
  }) {
    final target = preset ?? DeliveryScalePreset.fromId(request.presetId);
    if (preset != null && preset.id != request.presetId) {
      throw ArgumentError.value(
        request.presetId,
        'request.presetId',
        'must match preset.id ${target.id}',
      );
    }
    final config = DeliveryScaleConfig.fromPreset(target);
    final issues = <DeliveryScaleIssue>[];

    final usedPresetSize = !request.hasExplicitTarget;
    if (usedPresetSize && request.hasAnyExplicitTarget) {
      issues.add(
        _insufficient(
          'A partial delivery scale target was provided. This '
          'planner does not invent a missing width or height, does '
          'not auto-fit a delivery platform, does not mix a preset '
          'size with an incomplete caller target, and will not emit '
          'a bare scale graph that pretends the frame was stretched '
          'for delivery.',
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
          'No legal even target width and height were provided. '
          'This planner does not invent a target size or auto-fit a '
          'delivery platform, and will not emit a bare scale graph '
          'that pretends the frame was stretched for delivery.',
          details: <String, Object?>{'presetId': target.id},
        ),
      );
      return _rejected(request, config, issues);
    }

    final kind = deliveryScaleIllegalTargetKind(
      width: rawWidth,
      height: rawHeight,
    );
    if (kind != null) {
      final reason = deliveryScaleIllegalTargetReason(
        width: rawWidth,
        height: rawHeight,
      )!;
      if (kind == 'insufficient') {
        issues.add(
          _insufficient(
            '$reason. This planner does not invent a target size or '
            'auto-fit a delivery platform, and will not emit a bare '
            'scale graph that pretends the frame was stretched for '
            'delivery.',
            details: _targetDetails(
              width: rawWidth,
              height: rawHeight,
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
            'non-positive, or non-integer target, does not rely on '
            'FFmpeg to reject odd yuv420p, and will not emit a bare '
            'scale graph that pretends the frame was stretched for '
            'delivery.',
            details: _targetDetails(
              width: rawWidth,
              height: rawHeight,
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

    final resolvedFlags = request.flags != null
        ? DeliveryScaleFlags.fromId(request.flags!)
        : target.flags;

    if (target.emitsScaleGraph && resolvedFlags == null) {
      issues.add(
        _invalid(
          'An apply scale preset requires catalogued flags '
          '(lanczos, bilinear, or bicubic). This planner will not '
          'emit a bare scale or scale=W:H token without flags= that '
          'pretends lanczos was used.',
          details: <String, Object?>{'presetId': target.id},
        ),
      );
      return _rejected(request, config, issues);
    }

    if (usedPresetSize) {
      issues.add(
        DeliveryScaleIssue(
          code: DeliveryScaleIssueCode.scaleFromPresetDefaults,
          severity: DeliveryScaleIssueSeverity.info,
          message:
              'The delivery scale target was taken from preset '
              '"${target.id}" locked defaults (width=${target.defaultWidth}, '
              'height=${target.defaultHeight}, '
              'flags=${target.flags?.id}) and written into the plan.',
          details: <String, Object?>{
            'defaultHeight': rawHeight,
            'defaultWidth': rawWidth,
            'flags': resolvedFlags?.id,
            'presetId': target.id,
          },
        ),
      );
    }

    final targetWidth = rawWidth.toInt();
    final targetHeight = rawHeight.toInt();
    final token = (!target.emitsScaleGraph || resolvedFlags == null)
        ? ''
        : deliveryScaleFilterToken(
            width: targetWidth,
            height: targetHeight,
            flags: resolvedFlags.id,
          );
    final applied = PlannedDeliveryScale(
      sourceWidth: request.width,
      sourceHeight: request.height,
      targetWidth: targetWidth,
      targetHeight: targetHeight,
      outputWidth: target.emitsScaleGraph ? targetWidth : request.width,
      outputHeight: target.emitsScaleGraph ? targetHeight : request.height,
      fromPresetDefaults: usedPresetSize,
      flags: resolvedFlags,
      scaleFilter: token,
    );

    if (!target.emitsScaleGraph) {
      return DeliveryScalePlan(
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

    final graph =
        '[0:v]$token,$deliveryScaleSetsarFilter,format=${request.outputPixelFormat}[vout]';
    return DeliveryScalePlan(
      ok: true,
      request: request,
      config: config,
      filterGraph: graph,
      outputPixelFormat: request.outputPixelFormat,
      applied: applied,
      issues: issues,
      filterNames: const <String>['scale', 'setsar', 'format'],
    );
  }

  /// Convenience: plan one of the catalogued presets by id.
  DeliveryScalePlan planPreset(
    DeliveryScalePreset preset, {
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    num? targetWidth,
    num? targetHeight,
    String? flags,
    String outputPixelFormat = deliveryScaleDefaultOutputPixelFormat,
  }) {
    return plan(
      DeliveryScaleRequest(
        width: width,
        height: height,
        fps: fps,
        durationMs: durationMs,
        presetId: preset.id,
        targetWidth: targetWidth,
        targetHeight: targetHeight,
        flags: flags,
        outputPixelFormat: outputPixelFormat,
      ),
      preset: preset,
    );
  }

  Map<String, Object?> _targetDetails({
    required num width,
    required num height,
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
    };
  }

  DeliveryScaleIssue _insufficient(
    String message, {
    Map<String, Object?> details = const <String, Object?>{},
  }) {
    return DeliveryScaleIssue(
      code: DeliveryScaleIssueCode.insufficientScaleSpec,
      severity: DeliveryScaleIssueSeverity.error,
      message: message,
      details: details,
    );
  }

  DeliveryScaleIssue _invalid(
    String message, {
    Map<String, Object?> details = const <String, Object?>{},
  }) {
    return DeliveryScaleIssue(
      code: DeliveryScaleIssueCode.invalidScaleSpec,
      severity: DeliveryScaleIssueSeverity.error,
      message: message,
      details: details,
    );
  }

  DeliveryScalePlan _rejected(
    DeliveryScaleRequest request,
    DeliveryScaleConfig config,
    List<DeliveryScaleIssue> issues,
  ) {
    return DeliveryScalePlan(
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
