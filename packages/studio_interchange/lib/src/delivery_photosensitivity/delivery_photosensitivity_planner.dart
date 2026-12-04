/// Deterministic FFmpeg delivery photosensitivity graph compiler.
/// Web-safe: no dart:io.
///
/// This planner only compiles a caller-declared `frames` /
/// `threshold` / `skip` triple (or a catalogued preset default). It
/// does not analyze frames, invent flash detection, emit a "judged
/// safe" conclusion, or substitute `deflicker`, `tblend`, `tmix`,
/// `eq`, `hqdn3d`, or exposure reduction. When no legal spec
/// remains, it returns
/// [DeliveryPhotosensitivityIssueCode.insufficientPhotosensitivitySpec]
/// and an empty filter graph — never a pass-through that could be
/// mistaken for a suppressed master.
///
/// Compiled filters were verified against FFmpeg 7.1.5
/// (`ffmpeg -h filter=photosensitivity` and Phase 30 plan §2). This
/// compiler never writes timeline `enable=` expressions or `bypass`.
/// The graph is the locked long-name form
/// `photosensitivity=frames=…:threshold=…:skip=…,format=yuv420p`.
/// The planner itself never launches FFmpeg.
library;

import 'delivery_photosensitivity_config.dart';
import 'delivery_photosensitivity_json.dart';
import 'delivery_photosensitivity_models.dart';
import 'delivery_photosensitivity_plan.dart';

/// Compiles a [DeliveryPhotosensitivityRequest] into a deterministic
/// [DeliveryPhotosensitivityPlan].
///
/// Repeated calls with equal input are byte-identical. The planner
/// never mutates its inputs, never reads the clock, never uses a
/// RNG, never imports `dart:io`, never analyzes frames, and never
/// invents a safety judgement.
final class DeliveryPhotosensitivityPlanner {
  /// Creates a stateless planner.
  const DeliveryPhotosensitivityPlanner();

  /// Plan a delivery photosensitivity graph from [request] (and an
  /// optional already-resolved [preset]; when omitted the request
  /// preset id is used).
  DeliveryPhotosensitivityPlan plan(
    DeliveryPhotosensitivityRequest request, {
    DeliveryPhotosensitivityPreset? preset,
  }) {
    final target =
        preset ?? DeliveryPhotosensitivityPreset.fromId(request.presetId);
    if (preset != null && preset.id != request.presetId) {
      throw ArgumentError.value(
        request.presetId,
        'request.presetId',
        'must match preset.id ${target.id}',
      );
    }
    final config = DeliveryPhotosensitivityConfig.fromPreset(target);
    final issues = <DeliveryPhotosensitivityIssue>[];

    final usedPresetFrames = request.frames == null;
    final usedPresetThreshold = request.threshold == null;
    final usedPresetSkip = request.skip == null;
    final frames = request.frames ?? target.defaultFrames;
    final threshold = request.threshold ?? target.defaultThreshold;
    final skip = request.skip ?? target.defaultSkip;
    if (frames == null || threshold == null || skip == null) {
      issues.add(
        DeliveryPhotosensitivityIssue(
          code: DeliveryPhotosensitivityIssueCode
              .insufficientPhotosensitivitySpec,
          severity: DeliveryPhotosensitivityIssueSeverity.error,
          message:
              'No legal photosensitivity frames/threshold/skip spec was '
              'provided. This planner does not analyze frames, invent '
              'flash detection, or emit a conclusion that the content '
              'is judged safe, and will not emit a pass-through graph '
              'that pretends flashes were suppressed for delivery.',
        ),
      );
      return DeliveryPhotosensitivityPlan(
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

    final fromPresetDefaults =
        usedPresetFrames || usedPresetThreshold || usedPresetSkip;
    final clampedFrames = deliveryPhotosensitivityClampInt(
      frames,
      deliveryPhotosensitivityMinFrames,
      deliveryPhotosensitivityMaxFrames,
    );
    final clampedThreshold = deliveryPhotosensitivityClampThreshold(threshold);
    final clampedSkip = deliveryPhotosensitivityClampInt(
      skip,
      deliveryPhotosensitivityMinSkip,
      deliveryPhotosensitivityMaxSkip,
    );
    final clamped =
        clampedFrames != frames ||
        clampedThreshold != threshold ||
        clampedSkip != skip;

    if (fromPresetDefaults) {
      issues.add(
        DeliveryPhotosensitivityIssue(
          code: DeliveryPhotosensitivityIssueCode
              .photosensitivityFromPresetDefaults,
          severity: DeliveryPhotosensitivityIssueSeverity.info,
          message:
              'Photosensitivity parameters were taken from preset '
              '"${target.id}" defaults and written into the plan.',
          details: <String, Object?>{
            'framesFromPreset': usedPresetFrames,
            'presetId': target.id,
            'skipFromPreset': usedPresetSkip,
            'thresholdFromPreset': usedPresetThreshold,
          },
        ),
      );
    }

    if (clamped) {
      issues.add(
        DeliveryPhotosensitivityIssue(
          code: DeliveryPhotosensitivityIssueCode
              .photosensitivityParametersClamped,
          severity: DeliveryPhotosensitivityIssueSeverity.info,
          message:
              'Photosensitivity parameters were clamped to the '
              'plan-verified FFmpeg 7.1.5 range '
              '(frames $deliveryPhotosensitivityMinFrames–'
              '$deliveryPhotosensitivityMaxFrames, threshold '
              '$deliveryPhotosensitivityMinThreshold–'
              '$deliveryPhotosensitivityMaxThreshold, skip '
              '$deliveryPhotosensitivityMinSkip–'
              '$deliveryPhotosensitivityMaxSkip).',
          details: <String, Object?>{
            'clampedFrames': clampedFrames,
            'clampedSkip': clampedSkip,
            'clampedThreshold': clampedThreshold,
            'requestedFrames': frames,
            'requestedSkip': skip,
            'requestedThreshold': threshold,
          },
        ),
      );
    }

    final token = deliveryPhotosensitivityFilterToken(
      frames: clampedFrames,
      threshold: clampedThreshold,
      skip: clampedSkip,
    );
    final applied = PlannedDeliveryPhotosensitivity(
      frames: clampedFrames,
      threshold: clampedThreshold,
      skip: clampedSkip,
      sourceWidth: request.width,
      sourceHeight: request.height,
      outputWidth: request.width,
      outputHeight: request.height,
      fromPresetDefaults: fromPresetDefaults,
      clamped: clamped,
      photosensitivityFilter: token,
    );

    if (!target.emitsPhotosensitivityGraph) {
      return DeliveryPhotosensitivityPlan(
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
    return DeliveryPhotosensitivityPlan(
      ok: true,
      request: request,
      config: config,
      filterGraph: graph,
      outputPixelFormat: request.outputPixelFormat,
      applied: applied,
      issues: issues,
      filterNames: const <String>['photosensitivity', 'format'],
    );
  }

  /// Convenience: plan one of the four catalogued presets by id.
  DeliveryPhotosensitivityPlan planPreset(
    DeliveryPhotosensitivityPreset preset, {
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    int? frames,
    double? threshold,
    int? skip,
    String outputPixelFormat = deliveryPhotosensitivityDefaultOutputPixelFormat,
  }) {
    return plan(
      DeliveryPhotosensitivityRequest(
        width: width,
        height: height,
        fps: fps,
        durationMs: durationMs,
        presetId: preset.id,
        frames: frames,
        threshold: threshold,
        skip: skip,
        outputPixelFormat: outputPixelFormat,
      ),
      preset: preset,
    );
  }
}
