/// Deterministic FFmpeg delivery mirror-flip graph compiler.
/// Web-safe: no dart:io.
///
/// This planner only flips a caller-declared flip enum (or a
/// catalogued preset default). It does not invent selfie-mirror
/// detection, read EXIF / orientation mirror flags, or substitute
/// for `delivery_orientation` `transpose` (including `clock,clock`
/// 180°), arbitrary `rotate`, `social_fit`, or `letterbox_crop`.
/// When no legal flip remains, it returns
/// [DeliveryFlipIssueCode.insufficientFlipSpec] and an empty filter
/// graph — never a pass-through that could be mistaken for a flipped
/// master.
///
/// Compiled filters were verified against FFmpeg 7.1.5
/// (`ffmpeg -h filter=hflip` / `vflip`): both filters have no
/// geometry parameters. This compiler never writes timeline
/// `enable=` expressions or `passthrough`. The both-axes preset
/// emits the locked chain `hflip,vflip,format=yuv420p`. Width and
/// height are never swapped. The planner itself never launches
/// FFmpeg.
library;

import 'delivery_flip_config.dart';
import 'delivery_flip_models.dart';
import 'delivery_flip_plan.dart';

/// Compiles a [DeliveryFlipRequest] into a deterministic
/// [DeliveryFlipPlan].
///
/// Repeated calls with equal input are byte-identical. The planner
/// never mutates its inputs, never reads the clock, never uses a
/// RNG, never imports `dart:io`, and never invents EXIF or
/// auto-detect results.
final class DeliveryFlipPlanner {
  /// Creates a stateless planner.
  const DeliveryFlipPlanner();

  /// Plan a delivery mirror flip from [request] (and an optional
  /// already-resolved [preset]; when omitted the request preset id
  /// is used).
  DeliveryFlipPlan plan(
    DeliveryFlipRequest request, {
    DeliveryFlipPreset? preset,
  }) {
    final target = preset ?? DeliveryFlipPreset.fromId(request.presetId);
    if (preset != null && preset.id != request.presetId) {
      throw ArgumentError.value(
        request.presetId,
        'request.presetId',
        'must match preset.id ${target.id}',
      );
    }
    final config = DeliveryFlipConfig.fromPreset(target);
    final issues = <DeliveryFlipIssue>[];

    final fromPresetDefaults =
        !request.hasExplicitFlip && target.defaultKind != null;
    final kind = request.flip ?? target.defaultKind;
    if (kind == null) {
      issues.add(
        DeliveryFlipIssue(
          code: DeliveryFlipIssueCode.insufficientFlipSpec,
          severity: DeliveryFlipIssueSeverity.error,
          message:
              'No legal flip enum was provided. This planner does '
              'not invent selfie-mirror detection or read EXIF / '
              'orientation mirror flags, and will not emit a '
              'pass-through graph that pretends the picture was '
              'flipped for delivery.',
        ),
      );
      return DeliveryFlipPlan(
        ok: false,
        request: request,
        config: config,
        filterGraph: '',
        outputPixelFormat: request.outputPixelFormat,
        appliedFlip: null,
        issues: issues,
        filterNames: const <String>[],
      );
    }

    if (fromPresetDefaults) {
      issues.add(
        DeliveryFlipIssue(
          code: DeliveryFlipIssueCode.flipFromPresetDefaults,
          severity: DeliveryFlipIssueSeverity.info,
          message:
              'Flip kind was taken from preset "${target.id}" '
              'default (${kind.id}) and written into the plan.',
          details: <String, Object?>{
            'kind': kind.toJson(),
            'presetId': target.id,
          },
        ),
      );
    }

    final applied = PlannedDeliveryFlip(
      kind: kind,
      hflip: kind.appliesHflip,
      vflip: kind.appliesVflip,
      sourceWidth: request.width,
      sourceHeight: request.height,
      outputWidth: request.width,
      outputHeight: request.height,
      swapsDimensions: false,
      fromPresetDefaults: fromPresetDefaults,
      flipFilter: kind.flipFilter,
    );

    if (!target.emitsFlipGraph) {
      return DeliveryFlipPlan(
        ok: true,
        request: request,
        config: config,
        filterGraph: '',
        outputPixelFormat: request.outputPixelFormat,
        appliedFlip: applied,
        issues: issues,
        filterNames: const <String>[],
      );
    }

    final tokens = <String>[
      ...kind.flipFilters,
      'format=${request.outputPixelFormat}',
    ];
    final names = <String>[...kind.flipFilters, 'format'];
    final graph = '[0:v]${tokens.join(',')}[vout]';
    return DeliveryFlipPlan(
      ok: true,
      request: request,
      config: config,
      filterGraph: graph,
      outputPixelFormat: request.outputPixelFormat,
      appliedFlip: applied,
      issues: issues,
      filterNames: names,
    );
  }

  /// Convenience: plan one of the four catalogued presets by id.
  DeliveryFlipPlan planPreset(
    DeliveryFlipPreset preset, {
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    String? flipId,
    String outputPixelFormat = deliveryFlipDefaultOutputPixelFormat,
  }) {
    return plan(
      DeliveryFlipRequest(
        width: width,
        height: height,
        fps: fps,
        durationMs: durationMs,
        presetId: preset.id,
        flipId: flipId,
        outputPixelFormat: outputPixelFormat,
      ),
      preset: preset,
    );
  }
}
