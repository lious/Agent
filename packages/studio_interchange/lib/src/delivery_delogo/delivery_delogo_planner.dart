/// Deterministic FFmpeg delivery delogo graph compiler.
/// Web-safe: no dart:io.
///
/// This planner only compiles a caller-declared `x` / `y` / `w` /
/// `h` rectangle (or a catalogued fixture default). It does not
/// analyze frames, invent logo or bug detection, read a cover
/// bitmap, or substitute `cover_rect`, privacy `boxblur` / `geq`,
/// solid `drawbox` fill, or `fillborders`. When no legal rectangle
/// remains, it returns
/// [DeliveryDelogoIssueCode.insufficientDelogoSpec] and an empty
/// filter graph — never a pass-through that could be mistaken for
/// a delogo'd master, and never the FFmpeg default sentinel
/// `x=-1`.
///
/// Compiled filters were verified against FFmpeg 7.1.5
/// (`ffmpeg -h filter=delogo` and Phase 31 plan §2). This compiler
/// never writes `show=1` or timeline `enable=` expressions. The
/// graph is the locked long-name form
/// `delogo=x=…:y=…:w=…:h=…,format=yuv420p`. Padding presets expand
/// a legal source rectangle by 2 or 4 px on all four sides and
/// then clamp the expanded rectangle to the frame. The planner
/// itself never launches FFmpeg.
library;

import 'delivery_delogo_config.dart';
import 'delivery_delogo_models.dart';
import 'delivery_delogo_plan.dart';

/// Compiles a [DeliveryDelogoRequest] into a deterministic
/// [DeliveryDelogoPlan].
///
/// Repeated calls with equal input are byte-identical. The planner
/// never mutates its inputs, never reads the clock, never uses a
/// RNG, never imports `dart:io`, never analyzes frames, and never
/// invents a logo location.
final class DeliveryDelogoPlanner {
  /// Creates a stateless planner.
  const DeliveryDelogoPlanner();

  /// Plan a delivery delogo graph from [request] (and an optional
  /// already-resolved [preset]; when omitted the request preset id
  /// is used).
  DeliveryDelogoPlan plan(
    DeliveryDelogoRequest request, {
    DeliveryDelogoPreset? preset,
  }) {
    final target = preset ?? DeliveryDelogoPreset.fromId(request.presetId);
    if (preset != null && preset.id != request.presetId) {
      throw ArgumentError.value(
        request.presetId,
        'request.presetId',
        'must match preset.id ${target.id}',
      );
    }
    final config = DeliveryDelogoConfig.fromPreset(target);
    final issues = <DeliveryDelogoIssue>[];

    final usedPresetRect = !request.hasExplicitRect;
    if (usedPresetRect && request.hasAnyExplicitRectField) {
      issues.add(
        _insufficient(
          'A partial delogo rectangle was provided. This planner '
          'does not fill missing x/y/w/h fields by inventing logo '
          'detection, reading a cover bitmap, or mixing a fixture '
          'default with an incomplete caller rectangle, and will not '
          'emit a pass-through graph that pretends the logo was '
          'removed for delivery.',
          details: <String, Object?>{
            'hasH': request.h != null,
            'hasW': request.w != null,
            'hasX': request.x != null,
            'hasY': request.y != null,
            'presetId': target.id,
          },
        ),
      );
      return _rejected(request, config, issues);
    }

    final x = request.x ?? target.defaultX;
    final y = request.y ?? target.defaultY;
    final w = request.w ?? target.defaultW;
    final h = request.h ?? target.defaultH;
    if (x == null || y == null || w == null || h == null) {
      issues.add(
        _insufficient(
          'No legal delogo x/y/w/h rectangle was provided. This '
          'planner does not analyze frames, invent logo or bug '
          'detection, or read a cover bitmap, and will not emit a '
          'pass-through graph that pretends the logo was removed '
          'for delivery.',
          details: <String, Object?>{'presetId': target.id},
        ),
      );
      return _rejected(request, config, issues);
    }

    final reason = deliveryDelogoIllegalRectReason(
      x: x,
      y: y,
      w: w,
      h: h,
      frameWidth: request.width,
      frameHeight: request.height,
    );
    if (reason != null) {
      issues.add(
        _insufficient(
          '$reason. This planner does not analyze frames, invent '
          'logo detection, or read a cover bitmap, will not hand '
          'FFmpeg the default sentinel x=-1, and will not emit a '
          'pass-through graph that pretends the logo was removed '
          'for delivery.',
          details: <String, Object?>{
            'frameHeight': request.height,
            'frameWidth': request.width,
            'h': h,
            'presetId': target.id,
            'reason': reason,
            'w': w,
            'x': x,
            'y': y,
          },
        ),
      );
      return _rejected(request, config, issues);
    }

    final padPx = target.padPx;
    final expanded = deliveryDelogoExpandAndClamp(
      x: x,
      y: y,
      w: w,
      h: h,
      padPx: padPx,
      frameWidth: request.width,
      frameHeight: request.height,
    );
    if (expanded.w <= 0 || expanded.h <= 0) {
      issues.add(
        _insufficient(
          'The padded delogo rectangle was empty after clamping to '
          'the source frame. This planner will not emit a '
          'pass-through graph that pretends the logo was removed '
          'for delivery.',
          details: <String, Object?>{
            'clampedH': expanded.h,
            'clampedW': expanded.w,
            'clampedX': expanded.x,
            'clampedY': expanded.y,
            'frameHeight': request.height,
            'frameWidth': request.width,
            'padPx': padPx,
          },
        ),
      );
      return _rejected(request, config, issues);
    }

    if (usedPresetRect) {
      issues.add(
        DeliveryDelogoIssue(
          code: DeliveryDelogoIssueCode.delogoFromPresetDefaults,
          severity: DeliveryDelogoIssueSeverity.info,
          message:
              'The delogo rectangle was taken from preset "${target.id}" '
              'fixture defaults (x=$deliveryDelogoFixtureX, '
              'y=$deliveryDelogoFixtureY, w=$deliveryDelogoFixtureW, '
              'h=$deliveryDelogoFixtureH on the documented 320×180 '
              'board) and written into the plan.',
          details: <String, Object?>{
            'defaultH': h,
            'defaultW': w,
            'defaultX': x,
            'defaultY': y,
            'presetId': target.id,
          },
        ),
      );
    }

    final padded = padPx > 0;
    if (padded) {
      issues.add(
        DeliveryDelogoIssue(
          code: DeliveryDelogoIssueCode.delogoRectanglePadded,
          severity: DeliveryDelogoIssueSeverity.info,
          message:
              'The legal source rectangle was expanded by $padPx px on '
              'all four sides; any overflow of the expanded rectangle '
              'was then clamped to the source frame.',
          details: <String, Object?>{
            'appliedH': expanded.h,
            'appliedW': expanded.w,
            'appliedX': expanded.x,
            'appliedY': expanded.y,
            'padPx': padPx,
            'sourceH': h,
            'sourceW': w,
            'sourceX': x,
            'sourceY': y,
          },
        ),
      );
    }

    if (expanded.clamped) {
      issues.add(
        DeliveryDelogoIssue(
          code: DeliveryDelogoIssueCode.delogoRectangleClamped,
          severity: DeliveryDelogoIssueSeverity.info,
          message:
              'Padding overflowed the source frame; the expanded '
              'rectangle was clamped to the frame rather than '
              'rejected, because the source rectangle was already '
              'legal.',
          details: <String, Object?>{
            'appliedH': expanded.h,
            'appliedW': expanded.w,
            'appliedX': expanded.x,
            'appliedY': expanded.y,
            'frameHeight': request.height,
            'frameWidth': request.width,
            'padPx': padPx,
            'sourceH': h,
            'sourceW': w,
            'sourceX': x,
            'sourceY': y,
          },
        ),
      );
    }

    final sourceRect = DeliveryDelogoRect(x: x, y: y, w: w, h: h);
    final appliedRect = DeliveryDelogoRect(
      x: expanded.x,
      y: expanded.y,
      w: expanded.w,
      h: expanded.h,
    );
    final token = deliveryDelogoFilterToken(
      x: appliedRect.x,
      y: appliedRect.y,
      w: appliedRect.w,
      h: appliedRect.h,
    );
    final applied = PlannedDeliveryDelogo(
      sourceRect: sourceRect,
      appliedRect: appliedRect,
      padPx: padPx,
      sourceWidth: request.width,
      sourceHeight: request.height,
      outputWidth: request.width,
      outputHeight: request.height,
      fromPresetDefaults: usedPresetRect,
      padded: padded,
      clamped: expanded.clamped,
      delogoFilter: token,
    );

    if (!target.emitsDelogoGraph) {
      return DeliveryDelogoPlan(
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
    return DeliveryDelogoPlan(
      ok: true,
      request: request,
      config: config,
      filterGraph: graph,
      outputPixelFormat: request.outputPixelFormat,
      applied: applied,
      issues: issues,
      filterNames: const <String>['delogo', 'format'],
    );
  }

  /// Convenience: plan one of the four catalogued presets by id.
  DeliveryDelogoPlan planPreset(
    DeliveryDelogoPreset preset, {
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    int? x,
    int? y,
    int? w,
    int? h,
    String outputPixelFormat = deliveryDelogoDefaultOutputPixelFormat,
  }) {
    return plan(
      DeliveryDelogoRequest(
        width: width,
        height: height,
        fps: fps,
        durationMs: durationMs,
        presetId: preset.id,
        x: x,
        y: y,
        w: w,
        h: h,
        outputPixelFormat: outputPixelFormat,
      ),
      preset: preset,
    );
  }

  DeliveryDelogoIssue _insufficient(
    String message, {
    Map<String, Object?> details = const <String, Object?>{},
  }) {
    return DeliveryDelogoIssue(
      code: DeliveryDelogoIssueCode.insufficientDelogoSpec,
      severity: DeliveryDelogoIssueSeverity.error,
      message: message,
      details: details,
    );
  }

  DeliveryDelogoPlan _rejected(
    DeliveryDelogoRequest request,
    DeliveryDelogoConfig config,
    List<DeliveryDelogoIssue> issues,
  ) {
    return DeliveryDelogoPlan(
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
