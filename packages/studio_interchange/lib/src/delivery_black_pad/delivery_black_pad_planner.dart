/// Deterministic FFmpeg delivery black-frame pad graph compiler.
/// Web-safe: no dart:io.
///
/// This planner only compiles a caller-declared positive
/// `stop_duration` (seconds) and pad color (or a catalogued
/// apply-preset duration and color). It does not invent a pad
/// duration, emit `stop_mode=clone`, modify freeze_hold, or
/// substitute `loop` / `fade` for a black pad. When no positive
/// legal pad remains, it returns
/// [DeliveryBlackPadIssueCode.insufficientBlackPadSpec] or
/// [DeliveryBlackPadIssueCode.invalidBlackPadSpec] and an empty
/// filter graph — never a bare `tpad` that could be mistaken for a
/// padded master.
///
/// Compiled filters were verified against FFmpeg 7.1.5
/// (`ffmpeg -h filter=tpad` and Phase 35 plan §35.02). This
/// compiler always writes
/// `tpad=stop_mode=add:stop_duration=…:color=…` with that key
/// order, never writes `enable=`, `start_mode`, `start_duration`,
/// or `clone`, and never launches FFmpeg.
library;

import 'delivery_black_pad_config.dart';
import 'delivery_black_pad_models.dart';
import 'delivery_black_pad_plan.dart';

/// Compiles a [DeliveryBlackPadRequest] into a deterministic
/// [DeliveryBlackPadPlan].
///
/// Repeated calls with equal input are byte-identical. The planner
/// never mutates its inputs, never reads the clock, never uses a
/// RNG, never imports `dart:io`, never invents a pad duration, and
/// never launches FFmpeg.
final class DeliveryBlackPadPlanner {
  /// Creates a stateless planner.
  const DeliveryBlackPadPlanner();

  /// Plan a delivery black-frame pad graph from [request] (and an
  /// optional already-resolved [preset]; when omitted the request
  /// preset id is used).
  DeliveryBlackPadPlan plan(
    DeliveryBlackPadRequest request, {
    DeliveryBlackPadPreset? preset,
  }) {
    final target = preset ?? DeliveryBlackPadPreset.fromId(request.presetId);
    if (preset != null && preset.id != request.presetId) {
      throw ArgumentError.value(
        request.presetId,
        'request.presetId',
        'must match preset.id ${target.id}',
      );
    }
    final config = DeliveryBlackPadConfig.fromPreset(target);
    final issues = <DeliveryBlackPadIssue>[];

    if (request.stopMode != deliveryBlackPadStopModeAdd) {
      issues.add(
        _invalid(
          'stop_mode="${request.stopMode}" is not allowed. This '
          'planner only emits stop_mode=$deliveryBlackPadStopModeAdd '
          'with an explicit color pad and will not emit '
          'stop_mode=$deliveryBlackPadStopModeClone (freeze_hold '
          'territory), start_mode, start_duration, enable=, or a '
          'bare tpad that pretends the timeline was padded.',
          details: <String, Object?>{
            'presetId': target.id,
            'requestedStopMode': request.stopMode,
            'reason': 'stop_mode must be $deliveryBlackPadStopModeAdd',
          },
        ),
      );
      return _rejected(request, config, issues);
    }

    final usedPresetDuration = !request.hasExplicitStopDuration;
    final rawStop = request.stopDuration ?? target.defaultStopDuration;

    if (rawStop == null) {
      issues.add(
        _insufficient(
          'No positive stop_duration was provided. This planner '
          'does not invent a pad duration, does not treat bare '
          'tpad or stop_duration=0 as a successful pad, and will '
          'not emit a tpad graph that pretends the timeline was '
          'padded for delivery.',
          details: <String, Object?>{'presetId': target.id},
        ),
      );
      return _rejected(request, config, issues);
    }

    if (!rawStop.isFinite) {
      issues.add(
        _invalid(
          'stop_duration must be a finite number of seconds. This '
          'planner does not clamp a non-finite pad duration and '
          'will not emit a bare tpad that pretends the timeline '
          'was padded for delivery.',
          details: <String, Object?>{
            'presetId': target.id,
            'reason': 'stop_duration is not finite',
            'stopDuration': null,
          },
        ),
      );
      return _rejected(request, config, issues);
    }

    if (rawStop < 0.0) {
      issues.add(
        _invalid(
          'stop_duration must be > 0. This planner does not clamp '
          'a negative pad duration and will not emit a bare tpad '
          'that pretends the timeline was padded for delivery.',
          details: <String, Object?>{
            'presetId': target.id,
            'reason': 'stop_duration is negative',
            'stopDuration': rawStop,
          },
        ),
      );
      return _rejected(request, config, issues);
    }

    if (rawStop == 0.0) {
      issues.add(
        _insufficient(
          'stop_duration=0 keeps the source frame count and SHA '
          '(identity, same as bare tpad) and must not count as a '
          'successful black pad. Declare a positive stop_duration '
          'or use an apply preset that supplies one.',
          details: <String, Object?>{
            'presetId': target.id,
            'reason': 'stop_duration is zero (identity)',
            'stopDuration': 0.0,
          },
        ),
      );
      return _rejected(request, config, issues);
    }

    if (rawStop > deliveryBlackPadMaxDurationSeconds) {
      issues.add(
        _invalid(
          'stop_duration must be <= '
          '$deliveryBlackPadMaxDurationSeconds seconds. This '
          'planner does not clamp an oversized pad duration and '
          'will not emit a bare tpad that pretends the timeline '
          'was padded for delivery.',
          details: <String, Object?>{
            'presetId': target.id,
            'reason': 'stop_duration exceeds max',
            'stopDuration': rawStop,
          },
        ),
      );
      return _rejected(request, config, issues);
    }

    final resolvedColor = request.color ??
        target.defaultColor ??
        deliveryBlackPadDefaultColor;
    if (resolvedColor.isEmpty) {
      issues.add(
        _invalid(
          'pad color must be a non-empty string. This planner does '
          'not invent a color and will not emit a bare tpad that '
          'pretends the timeline was padded for delivery.',
          details: <String, Object?>{
            'presetId': target.id,
            'reason': 'color is empty',
          },
        ),
      );
      return _rejected(request, config, issues);
    }

    if (usedPresetDuration) {
      issues.add(
        DeliveryBlackPadIssue(
          code: DeliveryBlackPadIssueCode.blackPadFromPresetDefaults,
          severity: DeliveryBlackPadIssueSeverity.info,
          message:
              'The delivery black pad stop_duration was taken from '
              'preset "${target.id}" locked defaults '
              '(stop_duration=${target.defaultStopDuration}, '
              'color=${target.defaultColor}) and written into the '
              'plan.',
          details: <String, Object?>{
            'defaultColor': resolvedColor,
            'defaultStopDuration': rawStop,
            'presetId': target.id,
          },
        ),
      );
    }

    final token = !target.emitsBlackPadGraph
        ? ''
        : deliveryBlackPadFilterToken(
            stopDuration: rawStop,
            color: resolvedColor,
          );

    // Output duration: apply presets add the pad; report_only keeps
    // the source duration (frames are not changed). Milliseconds
    // are rounded from the canonical stop_duration so 1.0 s -> 1000.
    final padMs = (rawStop * 1000.0).round();
    final outputDurationMs = target.emitsBlackPadGraph
        ? request.durationMs + padMs
        : request.durationMs;

    final applied = PlannedDeliveryBlackPad(
      sourceWidth: request.width,
      sourceHeight: request.height,
      sourceDurationMs: request.durationMs,
      stopDuration: rawStop,
      color: resolvedColor,
      stopMode: deliveryBlackPadStopModeAdd,
      outputDurationMs: outputDurationMs,
      fromPresetDefaults: usedPresetDuration,
      tpadFilter: token,
    );

    if (!target.emitsBlackPadGraph) {
      return DeliveryBlackPadPlan(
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
        '[0:v]$token,format=${request.outputPixelFormat}[vout]';
    return DeliveryBlackPadPlan(
      ok: true,
      request: request,
      config: config,
      filterGraph: graph,
      outputPixelFormat: request.outputPixelFormat,
      applied: applied,
      issues: issues,
      filterNames: const <String>['tpad', 'format'],
    );
  }

  /// Convenience: plan one of the catalogued presets by id.
  DeliveryBlackPadPlan planPreset(
    DeliveryBlackPadPreset preset, {
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    num? stopDuration,
    String? color,
    String stopMode = deliveryBlackPadStopModeAdd,
    String outputPixelFormat = deliveryBlackPadDefaultOutputPixelFormat,
  }) {
    return plan(
      DeliveryBlackPadRequest(
        width: width,
        height: height,
        fps: fps,
        durationMs: durationMs,
        presetId: preset.id,
        stopDuration: stopDuration,
        color: color,
        stopMode: stopMode,
        outputPixelFormat: outputPixelFormat,
      ),
      preset: preset,
    );
  }

  DeliveryBlackPadIssue _insufficient(
    String message, {
    Map<String, Object?> details = const <String, Object?>{},
  }) {
    return DeliveryBlackPadIssue(
      code: DeliveryBlackPadIssueCode.insufficientBlackPadSpec,
      severity: DeliveryBlackPadIssueSeverity.error,
      message: message,
      details: details,
    );
  }

  DeliveryBlackPadIssue _invalid(
    String message, {
    Map<String, Object?> details = const <String, Object?>{},
  }) {
    return DeliveryBlackPadIssue(
      code: DeliveryBlackPadIssueCode.invalidBlackPadSpec,
      severity: DeliveryBlackPadIssueSeverity.error,
      message: message,
      details: details,
    );
  }

  DeliveryBlackPadPlan _rejected(
    DeliveryBlackPadRequest request,
    DeliveryBlackPadConfig config,
    List<DeliveryBlackPadIssue> issues,
  ) {
    return DeliveryBlackPadPlan(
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
