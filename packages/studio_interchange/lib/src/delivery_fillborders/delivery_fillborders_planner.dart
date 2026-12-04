/// Deterministic FFmpeg delivery fillborders graph compiler.
/// Web-safe: no dart:io.
///
/// This planner only compiles caller-declared `left` / `right` /
/// `top` / `bottom` pixel widths (or a catalogued fixture
/// default) plus a catalogued mode. It does not analyze frames,
/// invent dirty-edge or overscan detection, or substitute `crop`
/// / `letterbox_crop`, `delogo`, `pad`, privacy `boxblur` / `geq`,
/// solid `drawbox` fill, or `cover_rect`. When no complete legal
/// border remains, it returns
/// [DeliveryFillbordersIssueCode.insufficientFillbordersSpec] or
/// [DeliveryFillbordersIssueCode.invalidFillbordersSpec] and an
/// empty filter graph — never a bare `fillborders` that could be
/// mistaken for a filled master.
///
/// Compiled filters were verified against FFmpeg 7.1.5
/// (`ffmpeg -h filter=fillborders` and Phase 32 plan §2). This
/// compiler never writes timeline `enable=` expressions, and it
/// never emits `wrap`, `fade`, `reflect`, or `margins`. The graph
/// is the locked long-name form
/// `fillborders=left=…:right=…:top=…:bottom=…:mode=…` with
/// `:color=black` for fixed presets, then `format=yuv420p`. The
/// planner itself never launches FFmpeg.
library;

import 'delivery_fillborders_config.dart';
import 'delivery_fillborders_models.dart';
import 'delivery_fillborders_plan.dart';

/// Compiles a [DeliveryFillbordersRequest] into a deterministic
/// [DeliveryFillbordersPlan].
///
/// Repeated calls with equal input are byte-identical. The planner
/// never mutates its inputs, never reads the clock, never uses a
/// RNG, never imports `dart:io`, never analyzes frames, and never
/// invents a dirty-edge location.
final class DeliveryFillbordersPlanner {
  /// Creates a stateless planner.
  const DeliveryFillbordersPlanner();

  /// Plan a delivery fillborders graph from [request] (and an
  /// optional already-resolved [preset]; when omitted the request
  /// preset id is used).
  DeliveryFillbordersPlan plan(
    DeliveryFillbordersRequest request, {
    DeliveryFillbordersPreset? preset,
  }) {
    final target = preset ?? DeliveryFillbordersPreset.fromId(request.presetId);
    if (preset != null && preset.id != request.presetId) {
      throw ArgumentError.value(
        request.presetId,
        'request.presetId',
        'must match preset.id ${target.id}',
      );
    }
    final config = DeliveryFillbordersConfig.fromPreset(target);
    final issues = <DeliveryFillbordersIssue>[];

    final usedPresetSides = !request.hasExplicitSides;
    if (usedPresetSides && request.hasAnyExplicitSide) {
      issues.add(
        _insufficient(
          'A partial fillborders border was provided. This planner '
          'does not fill missing left/right/top/bottom fields by '
          'inventing dirty-edge or overscan detection, or by mixing '
          'a fixture default with an incomplete caller border, and '
          'will not emit a bare fillborders graph that pretends the '
          'edges were filled for delivery.',
          details: <String, Object?>{
            'hasBottom': request.bottom != null,
            'hasLeft': request.left != null,
            'hasRight': request.right != null,
            'hasTop': request.top != null,
            'presetId': target.id,
          },
        ),
      );
      return _rejected(request, config, issues);
    }

    final left = request.left ?? target.defaultLeft;
    final right = request.right ?? target.defaultRight;
    final top = request.top ?? target.defaultTop;
    final bottom = request.bottom ?? target.defaultBottom;
    if (left == null || right == null || top == null || bottom == null) {
      issues.add(
        _insufficient(
          'No legal fillborders left/right/top/bottom widths were '
          'provided. This planner does not analyze frames or invent '
          'dirty-edge or overscan detection, and will not emit a '
          'bare fillborders graph that pretends the edges were '
          'filled for delivery.',
          details: <String, Object?>{'presetId': target.id},
        ),
      );
      return _rejected(request, config, issues);
    }

    final kind = deliveryFillbordersIllegalSidesKind(
      left: left,
      right: right,
      top: top,
      bottom: bottom,
      frameWidth: request.width,
      frameHeight: request.height,
    );
    if (kind != null) {
      final reason = deliveryFillbordersIllegalSidesReason(
        left: left,
        right: right,
        top: top,
        bottom: bottom,
        frameWidth: request.width,
        frameHeight: request.height,
      )!;
      if (kind == 'insufficient') {
        issues.add(
          _insufficient(
            '$reason. This planner does not analyze frames or invent '
            'dirty-edge detection, and will not emit a bare '
            'fillborders graph that pretends the edges were filled '
            'for delivery.',
            details: _sideDetails(
              left: left,
              right: right,
              top: top,
              bottom: bottom,
              frameWidth: request.width,
              frameHeight: request.height,
              presetId: target.id,
              reason: reason,
            ),
          ),
        );
      } else {
        issues.add(
          _invalid(
            '$reason. This planner does not analyze frames or invent '
            'dirty-edge detection, will not hand FFmpeg a negative '
            'or overflowing border, and will not emit a bare '
            'fillborders graph that pretends the edges were filled '
            'for delivery.',
            details: _sideDetails(
              left: left,
              right: right,
              top: top,
              bottom: bottom,
              frameWidth: request.width,
              frameHeight: request.height,
              presetId: target.id,
              reason: reason,
            ),
          ),
        );
      }
      return _rejected(request, config, issues);
    }

    final resolvedMode = request.modeId != null
        ? DeliveryFillbordersMode.fromId(request.modeId!)
        : target.mode;
    final resolvedColor = (resolvedMode != null && resolvedMode.writesColor)
        ? deliveryFillbordersFixedColor
        : null;

    if (target.emitsFillbordersGraph && resolvedMode == null) {
      issues.add(
        _invalid(
          'An apply fillborders preset requires a catalogued mode '
          '(smear, mirror, or fixed). This planner will not emit '
          'wrap, fade, reflect, or margins, and will not emit a '
          'bare fillborders graph that pretends the edges were '
          'filled for delivery.',
          details: <String, Object?>{'presetId': target.id},
        ),
      );
      return _rejected(request, config, issues);
    }

    if (usedPresetSides) {
      issues.add(
        DeliveryFillbordersIssue(
          code: DeliveryFillbordersIssueCode.fillbordersFromPresetDefaults,
          severity: DeliveryFillbordersIssueSeverity.info,
          message:
              'The fillborders widths were taken from preset '
              '"${target.id}" fixture defaults (left='
              '$deliveryFillbordersFixtureWidth, right='
              '$deliveryFillbordersFixtureWidth, top='
              '$deliveryFillbordersFixtureWidth, bottom='
              '$deliveryFillbordersFixtureWidth on the documented '
              '320×180 board) and written into the plan.',
          details: <String, Object?>{
            'defaultBottom': bottom,
            'defaultLeft': left,
            'defaultRight': right,
            'defaultTop': top,
            'presetId': target.id,
          },
        ),
      );
    }

    final sides = DeliveryFillbordersSides(
      left: left,
      right: right,
      top: top,
      bottom: bottom,
    );
    final token = resolvedMode == null
        ? ''
        : deliveryFillbordersFilterToken(
            left: sides.left,
            right: sides.right,
            top: sides.top,
            bottom: sides.bottom,
            mode: resolvedMode.id,
            color: resolvedColor,
          );
    final applied = PlannedDeliveryFillborders(
      sides: sides,
      sourceWidth: request.width,
      sourceHeight: request.height,
      outputWidth: request.width,
      outputHeight: request.height,
      fromPresetDefaults: usedPresetSides,
      mode: resolvedMode,
      color: resolvedColor,
      fillbordersFilter: token,
    );

    if (!target.emitsFillbordersGraph) {
      return DeliveryFillbordersPlan(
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
    return DeliveryFillbordersPlan(
      ok: true,
      request: request,
      config: config,
      filterGraph: graph,
      outputPixelFormat: request.outputPixelFormat,
      applied: applied,
      issues: issues,
      filterNames: const <String>['fillborders', 'format'],
    );
  }

  /// Convenience: plan one of the four catalogued presets by id.
  DeliveryFillbordersPlan planPreset(
    DeliveryFillbordersPreset preset, {
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    int? left,
    int? right,
    int? top,
    int? bottom,
    String? modeId,
    String outputPixelFormat = deliveryFillbordersDefaultOutputPixelFormat,
  }) {
    return plan(
      DeliveryFillbordersRequest(
        width: width,
        height: height,
        fps: fps,
        durationMs: durationMs,
        presetId: preset.id,
        left: left,
        right: right,
        top: top,
        bottom: bottom,
        modeId: modeId,
        outputPixelFormat: outputPixelFormat,
      ),
      preset: preset,
    );
  }

  Map<String, Object?> _sideDetails({
    required int left,
    required int right,
    required int top,
    required int bottom,
    required int frameWidth,
    required int frameHeight,
    required String presetId,
    required String reason,
  }) {
    return <String, Object?>{
      'bottom': bottom,
      'frameHeight': frameHeight,
      'frameWidth': frameWidth,
      'left': left,
      'presetId': presetId,
      'reason': reason,
      'right': right,
      'top': top,
    };
  }

  DeliveryFillbordersIssue _insufficient(
    String message, {
    Map<String, Object?> details = const <String, Object?>{},
  }) {
    return DeliveryFillbordersIssue(
      code: DeliveryFillbordersIssueCode.insufficientFillbordersSpec,
      severity: DeliveryFillbordersIssueSeverity.error,
      message: message,
      details: details,
    );
  }

  DeliveryFillbordersIssue _invalid(
    String message, {
    Map<String, Object?> details = const <String, Object?>{},
  }) {
    return DeliveryFillbordersIssue(
      code: DeliveryFillbordersIssueCode.invalidFillbordersSpec,
      severity: DeliveryFillbordersIssueSeverity.error,
      message: message,
      details: details,
    );
  }

  DeliveryFillbordersPlan _rejected(
    DeliveryFillbordersRequest request,
    DeliveryFillbordersConfig config,
    List<DeliveryFillbordersIssue> issues,
  ) {
    return DeliveryFillbordersPlan(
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
