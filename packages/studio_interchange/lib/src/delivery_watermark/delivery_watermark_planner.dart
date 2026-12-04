/// Deterministic FFmpeg persistent delivery-watermark graph compiler.
/// Web-safe: no dart:io.
///
/// This planner only burns caller-provided text and/or logo geometry
/// (or catalogued preset defaults). It does not invent logo detection
/// boxes, auto-find corner bugs, or substitute for `delivery_bumpers`
/// timed cards / `caption_burnin` ASS. When no usable payload remains,
/// it returns [DeliveryWatermarkIssueCode.insufficientWatermarkPayload]
/// and an empty filter graph — never a pass-through that could be
/// mistaken for a watermarked master.
///
/// Compiled filters were verified against FFmpeg 7.1.5
/// (`ffmpeg -h filter=drawtext|overlay`):
/// `drawtext` text / font / fontsize / fontcolor / x / y / alpha /
/// box options; `overlay` x / y expressions with `format=yuv420`.
library;

import 'dart:math' as math;

import 'delivery_watermark_config.dart';
import 'delivery_watermark_json.dart';
import 'delivery_watermark_models.dart';
import 'delivery_watermark_plan.dart';

/// Compiles a [DeliveryWatermarkRequest] into a deterministic
/// [DeliveryWatermarkPlan].
///
/// Repeated calls with equal input are byte-identical. The planner
/// never mutates its inputs, never reads the clock, never uses a
/// RNG, never imports `dart:io`, and never invents detector boxes.
final class DeliveryWatermarkPlanner {
  /// Creates a stateless planner.
  const DeliveryWatermarkPlanner();

  /// Plan a delivery watermark from [request] (and an optional already-
  /// resolved [preset]; when omitted the request preset id is used).
  DeliveryWatermarkPlan plan(
    DeliveryWatermarkRequest request, {
    DeliveryWatermarkPreset? preset,
  }) {
    final target = preset ?? DeliveryWatermarkPreset.fromId(request.presetId);
    if (preset != null && preset.id != request.presetId) {
      throw ArgumentError.value(
        request.presetId,
        'request.presetId',
        'must match preset.id ${target.id}',
      );
    }
    final config = DeliveryWatermarkConfig.fromPreset(target);
    final issues = <DeliveryWatermarkIssue>[];

    final appliedText = _resolveText(
      request: request,
      config: config,
      issues: issues,
    );
    final appliedLogo = _resolveLogo(
      request: request,
      config: config,
      issues: issues,
    );

    if (appliedText == null && appliedLogo == null) {
      issues.add(
        DeliveryWatermarkIssue(
          code: DeliveryWatermarkIssueCode.insufficientWatermarkPayload,
          severity: DeliveryWatermarkIssueSeverity.error,
          message:
              'No usable watermark text and no usable logo geometry were '
              'provided. This planner does not invent logo detection '
              'boxes or auto-find corner bugs, and will not emit a '
              'pass-through graph that pretends a watermark was burned '
              'into the master. It also does not substitute '
              'delivery_bumpers timed cards or caption_burnin ASS for a '
              'persistent watermark.',
        ),
      );
      return DeliveryWatermarkPlan(
        ok: false,
        request: request,
        config: config,
        filterGraph: '',
        outputPixelFormat: request.outputPixelFormat,
        appliedText: null,
        appliedLogo: null,
        issues: issues,
        filterNames: const <String>[],
      );
    }

    if (!target.emitsWatermarkGraph) {
      return DeliveryWatermarkPlan(
        ok: true,
        request: request,
        config: config,
        filterGraph: '',
        outputPixelFormat: request.outputPixelFormat,
        appliedText: appliedText,
        appliedLogo: appliedLogo,
        issues: issues,
        filterNames: const <String>[],
      );
    }

    final compiled = _compileGraph(
      text: appliedText,
      logo: appliedLogo,
      outputPixelFormat: request.outputPixelFormat,
    );
    return DeliveryWatermarkPlan(
      ok: true,
      request: request,
      config: config,
      filterGraph: compiled.graph,
      outputPixelFormat: request.outputPixelFormat,
      appliedText: appliedText,
      appliedLogo: appliedLogo,
      issues: issues,
      filterNames: compiled.names,
    );
  }

  /// Convenience: plan one of the four catalogued presets by id.
  DeliveryWatermarkPlan planPreset(
    DeliveryWatermarkPreset preset, {
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    DeliveryWatermarkTextPayload? text,
    DeliveryWatermarkLogoGeometry? logo,
    String outputPixelFormat = deliveryWatermarkDefaultOutputPixelFormat,
  }) {
    return plan(
      DeliveryWatermarkRequest(
        width: width,
        height: height,
        fps: fps,
        durationMs: durationMs,
        presetId: preset.id,
        text: text,
        logo: logo,
        outputPixelFormat: outputPixelFormat,
      ),
      preset: preset,
    );
  }
}

final class _CompiledGraph {
  const _CompiledGraph({required this.graph, required this.names});
  final String graph;
  final List<String> names;
}

_CompiledGraph _compileGraph({
  required PlannedDeliveryWatermarkText? text,
  required PlannedDeliveryWatermarkLogo? logo,
  required String outputPixelFormat,
}) {
  final names = <String>[];
  if (text != null && logo != null) {
    names.addAll(['drawtext', 'overlay']);
    final graph =
        '[0:v]${text.drawtextFilter}[wm_txt];'
        '[wm_txt][${logo.padName}]${logo.overlayFilter}[vout]';
    return _CompiledGraph(graph: graph, names: names);
  }
  if (text != null) {
    names.addAll(['drawtext', 'format']);
    final graph =
        '[0:v]${text.drawtextFilter},format=$outputPixelFormat[vout]';
    return _CompiledGraph(graph: graph, names: names);
  }
  // logo only
  names.add('overlay');
  final graph = '[0:v][${logo!.padName}]${logo.overlayFilter}[vout]';
  return _CompiledGraph(graph: graph, names: names);
}

PlannedDeliveryWatermarkText? _resolveText({
  required DeliveryWatermarkRequest request,
  required DeliveryWatermarkConfig config,
  required List<DeliveryWatermarkIssue> issues,
}) {
  final explicit = request.text;
  var fromPresetDefaults = false;
  String text;
  DeliveryWatermarkAnchor anchor;
  int fontSize;
  String fontColor;
  double alpha;
  String font;
  String? fontfile;
  bool drawBox;
  String boxColor;
  int boxBorderW;
  final marginX = config.marginX;
  final marginY = config.marginY;

  if (explicit != null) {
    if (!explicit.hasUsableText) {
      // Explicit empty text is not usable; do not invent copy.
      return null;
    }
    text = explicit.text;
    anchor = explicit.anchor ?? config.defaultAnchor;
    fontSize = explicit.fontSize ?? config.defaultFontSize;
    fontColor = explicit.fontColor ?? config.defaultFontColor;
    alpha = explicit.alpha ?? config.defaultAlpha;
    font = explicit.font ?? config.defaultFont;
    fontfile = explicit.fontfile;
    drawBox = explicit.drawBox ?? config.defaultDrawBox;
    boxColor = explicit.boxColor ?? config.defaultBoxColor;
    boxBorderW = explicit.boxBorderW ?? config.defaultBoxBorderW;
  } else if (config.preset.suppliesTextDefaults) {
    fromPresetDefaults = true;
    text = config.defaultText;
    anchor = config.defaultAnchor;
    fontSize = config.defaultFontSize;
    fontColor = config.defaultFontColor;
    alpha = config.defaultAlpha;
    font = config.defaultFont;
    fontfile = null;
    drawBox = config.defaultDrawBox;
    boxColor = config.defaultBoxColor;
    boxBorderW = config.defaultBoxBorderW;
    issues.add(
      DeliveryWatermarkIssue(
        code: DeliveryWatermarkIssueCode.payloadFromPresetDefaults,
        severity: DeliveryWatermarkIssueSeverity.info,
        message:
            'Text watermark payload was derived from preset '
            '"${config.preset.id}" defaults and written into the plan.',
        details: <String, Object?>{
          'alpha': alpha,
          'anchor': anchor.id,
          'fontSize': fontSize,
          'text': text,
        },
      ),
    );
  } else {
    return null;
  }

  final xy = _anchorExpressions(
    anchor: anchor,
    marginX: marginX,
    marginY: marginY,
  );
  final drawtext = _buildDrawtextFilter(
    text: text,
    font: font,
    fontfile: fontfile,
    fontSize: fontSize,
    fontColor: fontColor,
    alpha: alpha,
    xExpr: xy.xExpr,
    yExpr: xy.yExpr,
    drawBox: drawBox,
    boxColor: boxColor,
    boxBorderW: boxBorderW,
  );
  return PlannedDeliveryWatermarkText(
    text: text,
    anchor: anchor,
    fontSize: fontSize,
    fontColor: fontColor,
    alpha: alpha,
    font: font,
    fontfile: fontfile,
    drawBox: drawBox,
    boxColor: boxColor,
    boxBorderW: boxBorderW,
    marginX: marginX,
    marginY: marginY,
    xExpr: xy.xExpr,
    yExpr: xy.yExpr,
    drawtextFilter: drawtext,
    fromPresetDefaults: fromPresetDefaults,
  );
}

final class _AnchorExprs {
  const _AnchorExprs({required this.xExpr, required this.yExpr});
  final String xExpr;
  final String yExpr;
}

_AnchorExprs _anchorExpressions({
  required DeliveryWatermarkAnchor anchor,
  required int marginX,
  required int marginY,
}) {
  switch (anchor) {
    case DeliveryWatermarkAnchor.lowerRight:
      return _AnchorExprs(
        xExpr: 'w-tw-$marginX',
        yExpr: 'h-th-$marginY',
      );
    case DeliveryWatermarkAnchor.center:
      return const _AnchorExprs(
        xExpr: '(w-text_w)/2',
        yExpr: '(h-text_h)/2',
      );
    case DeliveryWatermarkAnchor.lowerLeft:
      return _AnchorExprs(
        xExpr: '$marginX',
        yExpr: 'h-th-$marginY',
      );
    case DeliveryWatermarkAnchor.upperRight:
      return _AnchorExprs(
        xExpr: 'w-tw-$marginX',
        yExpr: '$marginY',
      );
    case DeliveryWatermarkAnchor.upperLeft:
      return _AnchorExprs(
        xExpr: '$marginX',
        yExpr: '$marginY',
      );
  }
}

String _buildDrawtextFilter({
  required String text,
  required String font,
  required String? fontfile,
  required int fontSize,
  required String fontColor,
  required double alpha,
  required String xExpr,
  required String yExpr,
  required bool drawBox,
  required String boxColor,
  required int boxBorderW,
}) {
  final parts = <String>[];
  if (fontfile != null && fontfile.isNotEmpty) {
    parts.add("fontfile='${deliveryWatermarkEscapeDrawtext(fontfile)}'");
  } else {
    parts.add("font='${deliveryWatermarkEscapeDrawtext(font)}'");
  }
  parts.add("text='${deliveryWatermarkEscapeDrawtext(text)}'");
  parts.add('fontsize=$fontSize');
  parts.add('fontcolor=$fontColor');
  parts.add('x=$xExpr');
  parts.add('y=$yExpr');
  parts.add('alpha=${deliveryWatermarkFormatCanonicalDouble(alpha)}');
  if (drawBox) {
    parts.add('box=1');
    parts.add('boxcolor=$boxColor');
    parts.add('boxborderw=$boxBorderW');
  }
  return 'drawtext=${parts.join(':')}';
}

PlannedDeliveryWatermarkLogo? _resolveLogo({
  required DeliveryWatermarkRequest request,
  required DeliveryWatermarkConfig config,
  required List<DeliveryWatermarkIssue> issues,
}) {
  final explicit = request.logo;
  var fromPresetDefaults = false;
  DeliveryWatermarkLogoGeometry geometry;

  if (explicit != null) {
    geometry = explicit;
  } else if (config.preset.suppliesLogoDefaults) {
    fromPresetDefaults = true;
    geometry = DeliveryWatermarkLogoGeometry.inset(
      rightInset: config.defaultLogoRightInset.toDouble(),
      bottomInset: config.defaultLogoBottomInset.toDouble(),
      padName: config.defaultLogoPadName,
    );
    issues.add(
      DeliveryWatermarkIssue(
        code: DeliveryWatermarkIssueCode.geometryFromPresetDefaults,
        severity: DeliveryWatermarkIssueSeverity.info,
        message:
            'Logo geometry was derived from preset "${config.preset.id}" '
            'default insets and written into the plan.',
        details: <String, Object?>{
          'bottomInset': config.defaultLogoBottomInset,
          'padName': config.defaultLogoPadName,
          'rightInset': config.defaultLogoRightInset,
        },
      ),
    );
  } else {
    return null;
  }

  return _clampLogoGeometry(
    geometry: geometry,
    frameW: request.width,
    frameH: request.height,
    fromPresetDefaults: fromPresetDefaults,
    issues: issues,
  );
}

PlannedDeliveryWatermarkLogo? _clampLogoGeometry({
  required DeliveryWatermarkLogoGeometry geometry,
  required int frameW,
  required int frameH,
  required bool fromPresetDefaults,
  required List<DeliveryWatermarkIssue> issues,
}) {
  var clamped = false;
  var snappedEven = false;
  var inverted = false;
  final padName = geometry.padName;

  switch (geometry.placementKind) {
    case DeliveryWatermarkLogoPlacementKind.inset:
      var left = geometry.leftInset.round();
      var right = geometry.rightInset.round();
      var top = geometry.topInset.round();
      var bottom = geometry.bottomInset.round();
      if (geometry.leftInset != left ||
          geometry.rightInset != right ||
          geometry.topInset != top ||
          geometry.bottomInset != bottom) {
        clamped = true;
      }
      if (left < 0) {
        left = 0;
        clamped = true;
      }
      if (right < 0) {
        right = 0;
        clamped = true;
      }
      if (top < 0) {
        top = 0;
        clamped = true;
      }
      if (bottom < 0) {
        bottom = 0;
        clamped = true;
      }
      if (left + right >= frameW || top + bottom >= frameH) {
        // Collapsed placement — no room for a logo.
        if (clamped) {
          issues.add(
            DeliveryWatermarkIssue(
              code: DeliveryWatermarkIssueCode.geometryClamped,
              severity: DeliveryWatermarkIssueSeverity.warning,
              message:
                  'Logo insets were clamped but still left no room inside '
                  'the ${frameW}x$frameH frame.',
            ),
          );
        }
        return null;
      }
      final useRight = right > 0 || left == 0;
      final useBottom = bottom > 0 || top == 0;
      final xExpr = useRight
          ? 'main_w-overlay_w-$right'
          : '$left';
      final yExpr = useBottom
          ? 'main_h-overlay_h-$bottom'
          : '$top';
      if (clamped) {
        issues.add(
          DeliveryWatermarkIssue(
            code: DeliveryWatermarkIssueCode.geometryClamped,
            severity: DeliveryWatermarkIssueSeverity.warning,
            message:
                'Logo insets were clamped to the ${frameW}x$frameH frame; '
                'applied sizes are never negative.',
            details: <String, Object?>{
              'bottomInset': bottom,
              'leftInset': left,
              'rightInset': right,
              'topInset': top,
            },
          ),
        );
      }
      final overlay =
          'overlay=x=$xExpr:y=$yExpr:format=yuv420';
      return PlannedDeliveryWatermarkLogo(
        placementKind: DeliveryWatermarkLogoPlacementKind.inset,
        padName: padName,
        xExpr: xExpr,
        yExpr: yExpr,
        x: null,
        y: null,
        width: null,
        height: null,
        leftInset: left,
        rightInset: right,
        topInset: top,
        bottomInset: bottom,
        clampedGeometry: clamped,
        snappedEven: false,
        fromPresetDefaults: fromPresetDefaults,
        overlayFilter: overlay,
      );

    case DeliveryWatermarkLogoPlacementKind.normalized:
    case DeliveryWatermarkLogoPlacementKind.pixel:
      var rawX = geometry.placementKind ==
              DeliveryWatermarkLogoPlacementKind.normalized
          ? geometry.x * frameW
          : geometry.x;
      var rawY = geometry.placementKind ==
              DeliveryWatermarkLogoPlacementKind.normalized
          ? geometry.y * frameH
          : geometry.y;
      var rawW = geometry.placementKind ==
              DeliveryWatermarkLogoPlacementKind.normalized
          ? geometry.width * frameW
          : geometry.width;
      var rawH = geometry.placementKind ==
              DeliveryWatermarkLogoPlacementKind.normalized
          ? geometry.height * frameH
          : geometry.height;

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

      var xi = rawX.round();
      var yi = rawY.round();
      var wi = rawW.round();
      var hi = rawH.round();

      if (xi < 0) {
        xi = 0;
        clamped = true;
      }
      if (yi < 0) {
        yi = 0;
        clamped = true;
      }
      if (xi >= frameW || yi >= frameH) {
        if (clamped || inverted) {
          issues.add(
            DeliveryWatermarkIssue(
              code: DeliveryWatermarkIssueCode.geometryClamped,
              severity: DeliveryWatermarkIssueSeverity.warning,
              message:
                  'Logo origin lay outside the ${frameW}x$frameH frame '
                  'after clamping.',
            ),
          );
        }
        return null;
      }

      // Reported size is optional; when provided, clamp + even-snap.
      int? outW;
      int? outH;
      if (wi > 0 && hi > 0) {
        final maxW = frameW - xi;
        final maxH = frameH - yi;
        if (wi > maxW) {
          wi = maxW;
          clamped = true;
        }
        if (hi > maxH) {
          hi = maxH;
          clamped = true;
        }
        if (wi <= 0 || hi <= 0) {
          return null;
        }
        if (wi.isOdd) {
          wi = math.max(2, wi - 1);
          snappedEven = true;
        }
        if (hi.isOdd) {
          hi = math.max(2, hi - 1);
          snappedEven = true;
        }
        outW = wi;
        outH = hi;
      }

      if (inverted) {
        issues.add(
          DeliveryWatermarkIssue(
            code: DeliveryWatermarkIssueCode.geometryInverted,
            severity: DeliveryWatermarkIssueSeverity.warning,
            message:
                'Logo rectangle had a negative width or height and was '
                'normalized before clamping.',
          ),
        );
      }
      if (clamped) {
        issues.add(
          DeliveryWatermarkIssue(
            code: DeliveryWatermarkIssueCode.geometryClamped,
            severity: DeliveryWatermarkIssueSeverity.warning,
            message:
                'Logo geometry was clamped to the ${frameW}x$frameH frame; '
                'applied sizes are never negative.',
            details: <String, Object?>{
              'height': ?outH,
              'width': ?outW,
              'x': xi,
              'y': yi,
            },
          ),
        );
      }
      if (snappedEven) {
        issues.add(
          DeliveryWatermarkIssue(
            code: DeliveryWatermarkIssueCode.geometrySnappedEven,
            severity: DeliveryWatermarkIssueSeverity.warning,
            message:
                'Logo reported width/height were snapped to positive even '
                'integers (${outW}x$outH).',
            details: <String, Object?>{
              'height': outH,
              'width': outW,
            },
          ),
        );
      }

      final xExpr = '$xi';
      final yExpr = '$yi';
      final overlay = 'overlay=x=$xExpr:y=$yExpr:format=yuv420';
      final leftInset = xi;
      final topInset = yi;
      final rightInset = outW == null ? 0 : math.max(0, frameW - (xi + outW));
      final bottomInset =
          outH == null ? 0 : math.max(0, frameH - (yi + outH));
      return PlannedDeliveryWatermarkLogo(
        placementKind: geometry.placementKind,
        padName: padName,
        xExpr: xExpr,
        yExpr: yExpr,
        x: xi,
        y: yi,
        width: outW,
        height: outH,
        leftInset: leftInset,
        rightInset: rightInset,
        topInset: topInset,
        bottomInset: bottomInset,
        clampedGeometry: clamped,
        snappedEven: snappedEven,
        fromPresetDefaults: fromPresetDefaults,
        overlayFilter: overlay,
      );
  }
}
