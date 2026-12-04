/// Deterministic FFmpeg delivery orientation-correction graph
/// compiler. Web-safe: no dart:io.
///
/// This planner only transposes a caller-declared orientation enum
/// (or a catalogued preset default). It does not invent automatic
/// landscape / portrait detection, read EXIF / gravity metadata, or
/// substitute for `social_fit`, `letterbox_crop`, arbitrary `rotate`,
/// or bumper orientation enums. When no legal orientation remains, it
/// returns [DeliveryOrientationIssueCode.insufficientOrientationSpec]
/// and an empty filter graph — never a pass-through that could be
/// mistaken for a corrected master.
///
/// Compiled filters were verified against FFmpeg 7.1.5
/// (`ffmpeg -h filter=transpose`):
/// `dir` `cclock_flip`|`clock`|`cclock`|`clock_flip` (0–3);
/// `passthrough` `none`|`portrait`|`landscape`. This compiler never
/// writes `passthrough=none`. The 180° preset emits
/// `transpose=dir=clock,transpose=dir=clock` (two swaps; source size
/// restored). A `clock_flip` pair is a no-op on this FFmpeg and is
/// not used. The planner itself never launches FFmpeg.
library;

import 'delivery_orientation_config.dart';
import 'delivery_orientation_models.dart';
import 'delivery_orientation_plan.dart';

/// Compiles a [DeliveryOrientationRequest] into a deterministic
/// [DeliveryOrientationPlan].
///
/// Repeated calls with equal input are byte-identical. The planner
/// never mutates its inputs, never reads the clock, never uses a
/// RNG, never imports `dart:io`, and never invents EXIF or
/// auto-detect results.
final class DeliveryOrientationPlanner {
  /// Creates a stateless planner.
  const DeliveryOrientationPlanner();

  /// Plan a delivery orientation correction from [request] (and an
  /// optional already-resolved [preset]; when omitted the request
  /// preset id is used).
  DeliveryOrientationPlan plan(
    DeliveryOrientationRequest request, {
    DeliveryOrientationPreset? preset,
  }) {
    final target = preset ?? DeliveryOrientationPreset.fromId(request.presetId);
    if (preset != null && preset.id != request.presetId) {
      throw ArgumentError.value(
        request.presetId,
        'request.presetId',
        'must match preset.id ${target.id}',
      );
    }
    final config = DeliveryOrientationConfig.fromPreset(target);
    final issues = <DeliveryOrientationIssue>[];

    final fromPresetDefaults =
        !request.hasExplicitOrientation && target.defaultKind != null;
    final kind = request.orientation ?? target.defaultKind;
    if (kind == null) {
      issues.add(
        DeliveryOrientationIssue(
          code: DeliveryOrientationIssueCode.insufficientOrientationSpec,
          severity: DeliveryOrientationIssueSeverity.error,
          message:
              'No legal orientation enum was provided. This planner '
              'does not invent automatic landscape / portrait '
              'detection or read EXIF / gravity metadata, and will '
              'not emit a pass-through graph that pretends the '
              'picture was orientation-corrected for delivery.',
        ),
      );
      return DeliveryOrientationPlan(
        ok: false,
        request: request,
        config: config,
        filterGraph: '',
        outputPixelFormat: request.outputPixelFormat,
        appliedOrientation: null,
        issues: issues,
        filterNames: const <String>[],
      );
    }

    if (fromPresetDefaults) {
      issues.add(
        DeliveryOrientationIssue(
          code: DeliveryOrientationIssueCode.orientationFromPresetDefaults,
          severity: DeliveryOrientationIssueSeverity.info,
          message:
              'Orientation kind was taken from preset "${target.id}" '
              'default (${kind.id}) and written into the plan.',
          details: <String, Object?>{
            'kind': kind.toJson(),
            'presetId': target.id,
          },
        ),
      );
    }

    final dirs = kind.transposeDirs;
    final requestedPassthrough = request.passthrough;
    var emittedPassthrough = requestedPassthrough;
    if (kind.is180Chain && requestedPassthrough != null) {
      emittedPassthrough = null;
      issues.add(
        DeliveryOrientationIssue(
          code: DeliveryOrientationIssueCode.passthroughIgnoredFor180,
          severity: DeliveryOrientationIssueSeverity.warning,
          message:
              'passthrough=${requestedPassthrough.id} is not emitted '
              'on the documented 180° clock,clock chain: each step '
              'could independently skip and leave the picture '
              'unrotated. The chain is applied unconditionally.',
          details: <String, Object?>{
            'ignoredPassthrough': requestedPassthrough.toJson(),
          },
        ),
      );
    }

    final wouldSkip =
        emittedPassthrough != null &&
        _passthroughWouldSkip(
          width: request.width,
          height: request.height,
          passthrough: emittedPassthrough,
        );
    if (wouldSkip) {
      issues.add(
        DeliveryOrientationIssue(
          code: DeliveryOrientationIssueCode.passthroughWouldSkip,
          severity: DeliveryOrientationIssueSeverity.info,
          message:
              'passthrough=${emittedPassthrough.id} would skip the '
              'transpose because the ${request.width}x'
              '${request.height} source already matches that '
              'geometry; planned output size stays '
              '${request.width}x${request.height}.',
          details: <String, Object?>{
            'height': request.height,
            'passthrough': emittedPassthrough.id,
            'width': request.width,
          },
        ),
      );
    }

    final swaps = kind.swapsDimensions && !wouldSkip;
    final outputWidth = swaps ? request.height : request.width;
    final outputHeight = swaps ? request.width : request.height;

    final tokens = <String>[
      for (final dir in dirs)
        _transposeToken(dir, passthrough: emittedPassthrough),
    ];
    final transposeFilter = tokens.join(',');
    final applied = PlannedDeliveryOrientation(
      kind: kind,
      dirs: dirs,
      sourceWidth: request.width,
      sourceHeight: request.height,
      outputWidth: outputWidth,
      outputHeight: outputHeight,
      swapsDimensions: swaps,
      passthrough: emittedPassthrough,
      passthroughWouldSkip: wouldSkip,
      fromPresetDefaults: fromPresetDefaults,
      transposeFilter: transposeFilter,
    );

    if (!target.emitsTransposeGraph) {
      return DeliveryOrientationPlan(
        ok: true,
        request: request,
        config: config,
        filterGraph: '',
        outputPixelFormat: request.outputPixelFormat,
        appliedOrientation: applied,
        issues: issues,
        filterNames: const <String>[],
      );
    }

    final parts = <String>[...tokens, 'format=${request.outputPixelFormat}'];
    final names = <String>[for (final _ in dirs) 'transpose', 'format'];
    final graph = '[0:v]${parts.join(',')}[vout]';
    return DeliveryOrientationPlan(
      ok: true,
      request: request,
      config: config,
      filterGraph: graph,
      outputPixelFormat: request.outputPixelFormat,
      appliedOrientation: applied,
      issues: issues,
      filterNames: names,
    );
  }

  /// Convenience: plan one of the four catalogued presets by id.
  DeliveryOrientationPlan planPreset(
    DeliveryOrientationPreset preset, {
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    String? orientationId,
    DeliveryOrientationPassthrough? passthrough,
    String outputPixelFormat = deliveryOrientationDefaultOutputPixelFormat,
  }) {
    return plan(
      DeliveryOrientationRequest(
        width: width,
        height: height,
        fps: fps,
        durationMs: durationMs,
        presetId: preset.id,
        orientationId: orientationId,
        passthrough: passthrough,
        outputPixelFormat: outputPixelFormat,
      ),
      preset: preset,
    );
  }
}

/// FFmpeg 7.1.5 passthrough skip rule: landscape skips when
/// `width >= height`; portrait skips when `width <= height`.
bool _passthroughWouldSkip({
  required int width,
  required int height,
  required DeliveryOrientationPassthrough passthrough,
}) {
  switch (passthrough) {
    case DeliveryOrientationPassthrough.landscape:
      return width >= height;
    case DeliveryOrientationPassthrough.portrait:
      return width <= height;
  }
}

String _transposeToken(
  DeliveryOrientationDir dir, {
  required DeliveryOrientationPassthrough? passthrough,
}) {
  if (passthrough == null) {
    return dir.transposeFilter;
  }
  return '${dir.transposeFilter}:passthrough=${passthrough.id}';
}
