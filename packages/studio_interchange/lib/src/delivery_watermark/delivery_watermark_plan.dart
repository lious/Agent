/// Compiled persistent delivery-watermark plan and canonical JSON.
/// Web-safe: no dart:io.
///
/// This module only plans watermark burn-in for caller-provided text
/// and/or logo geometry (or catalogued preset defaults). It does not
/// invent logo detection boxes. When [ok] is false, [filterGraph] is
/// empty: the planner never emits a pass-through that could be
/// mistaken for a watermarked master. [DeliveryWatermarkPreset.reportOnly]
/// may be OK with an empty filter graph while still echoing clamped
/// geometry / text summary.
library;

import 'delivery_watermark_config.dart';
import 'delivery_watermark_json.dart';
import 'delivery_watermark_models.dart';

/// Resolved text watermark that survived default fill / clamping.
final class PlannedDeliveryWatermarkText {
  factory PlannedDeliveryWatermarkText({
    required String text,
    required DeliveryWatermarkAnchor anchor,
    required int fontSize,
    required String fontColor,
    required double alpha,
    required String font,
    required String? fontfile,
    required bool drawBox,
    required String boxColor,
    required int boxBorderW,
    required int marginX,
    required int marginY,
    required String xExpr,
    required String yExpr,
    required String drawtextFilter,
    required bool fromPresetDefaults,
  }) {
    deliveryWatermarkRequireNonEmptyString(text, 'text');
    deliveryWatermarkRequireSafePositiveInt(fontSize, 'fontSize');
    deliveryWatermarkRequireNonEmptyString(fontColor, 'fontColor');
    deliveryWatermarkRequireUnitInterval(alpha, 'alpha');
    deliveryWatermarkRequireNonEmptyString(font, 'font');
    if (fontfile != null) {
      deliveryWatermarkRequireNonEmptyString(fontfile, 'fontfile');
    }
    deliveryWatermarkRequireNonEmptyString(boxColor, 'boxColor');
    deliveryWatermarkRequireSafeNonNegativeInt(boxBorderW, 'boxBorderW');
    deliveryWatermarkRequireSafeNonNegativeInt(marginX, 'marginX');
    deliveryWatermarkRequireSafeNonNegativeInt(marginY, 'marginY');
    deliveryWatermarkRequireNonEmptyString(xExpr, 'xExpr');
    deliveryWatermarkRequireNonEmptyString(yExpr, 'yExpr');
    deliveryWatermarkRequireNonEmptyString(drawtextFilter, 'drawtextFilter');
    return PlannedDeliveryWatermarkText._(
      text: text,
      anchor: anchor,
      fontSize: fontSize,
      fontColor: fontColor,
      alpha: deliveryWatermarkCanonicalDouble(alpha, 'alpha'),
      font: font,
      fontfile: fontfile,
      drawBox: drawBox,
      boxColor: boxColor,
      boxBorderW: boxBorderW,
      marginX: marginX,
      marginY: marginY,
      xExpr: xExpr,
      yExpr: yExpr,
      drawtextFilter: drawtextFilter,
      fromPresetDefaults: fromPresetDefaults,
    );
  }

  const PlannedDeliveryWatermarkText._({
    required this.text,
    required this.anchor,
    required this.fontSize,
    required this.fontColor,
    required this.alpha,
    required this.font,
    required this.fontfile,
    required this.drawBox,
    required this.boxColor,
    required this.boxBorderW,
    required this.marginX,
    required this.marginY,
    required this.xExpr,
    required this.yExpr,
    required this.drawtextFilter,
    required this.fromPresetDefaults,
  });

  factory PlannedDeliveryWatermarkText.fromJson(Map<String, Object?> json) {
    return PlannedDeliveryWatermarkText(
      text: deliveryWatermarkRequireJsonString(json, 'text'),
      anchor: DeliveryWatermarkAnchor.fromJson(json['anchor']),
      fontSize: deliveryWatermarkRequireJsonInt(json, 'fontSize'),
      fontColor: deliveryWatermarkRequireJsonString(json, 'fontColor'),
      alpha: deliveryWatermarkRequireJsonFinite(json, 'alpha'),
      font: deliveryWatermarkRequireJsonString(json, 'font'),
      fontfile: deliveryWatermarkOptionalJsonString(json, 'fontfile'),
      drawBox: deliveryWatermarkRequireJsonBool(json, 'drawBox'),
      boxColor: deliveryWatermarkRequireJsonString(json, 'boxColor'),
      boxBorderW: deliveryWatermarkRequireJsonInt(json, 'boxBorderW'),
      marginX: deliveryWatermarkRequireJsonInt(json, 'marginX'),
      marginY: deliveryWatermarkRequireJsonInt(json, 'marginY'),
      xExpr: deliveryWatermarkRequireJsonString(json, 'xExpr'),
      yExpr: deliveryWatermarkRequireJsonString(json, 'yExpr'),
      drawtextFilter: deliveryWatermarkRequireJsonString(json, 'drawtextFilter'),
      fromPresetDefaults: deliveryWatermarkRequireJsonBool(
        json,
        'fromPresetDefaults',
      ),
    );
  }

  final String text;
  final DeliveryWatermarkAnchor anchor;
  final int fontSize;
  final String fontColor;
  final double alpha;
  final String font;
  final String? fontfile;
  final bool drawBox;
  final String boxColor;
  final int boxBorderW;
  final int marginX;
  final int marginY;
  final String xExpr;
  final String yExpr;

  /// `drawtext=...` token (no graph labels).
  final String drawtextFilter;
  final bool fromPresetDefaults;

  Map<String, Object?> toJson() => <String, Object?>{
        'alpha': alpha,
        'anchor': anchor.toJson(),
        'boxBorderW': boxBorderW,
        'boxColor': boxColor,
        'drawBox': drawBox,
        'drawtextFilter': drawtextFilter,
        'font': font,
        'fontColor': fontColor,
        'fontSize': fontSize,
        if (fontfile != null) 'fontfile': fontfile,
        'fromPresetDefaults': fromPresetDefaults,
        'marginX': marginX,
        'marginY': marginY,
        'text': text,
        'xExpr': xExpr,
        'yExpr': yExpr,
      };

  String toCanonicalJsonString() =>
      deliveryWatermarkEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is PlannedDeliveryWatermarkText &&
      other.text == text &&
      other.anchor == anchor &&
      other.fontSize == fontSize &&
      other.fontColor == fontColor &&
      other.alpha == alpha &&
      other.font == font &&
      other.fontfile == fontfile &&
      other.drawBox == drawBox &&
      other.boxColor == boxColor &&
      other.boxBorderW == boxBorderW &&
      other.marginX == marginX &&
      other.marginY == marginY &&
      other.xExpr == xExpr &&
      other.yExpr == yExpr &&
      other.drawtextFilter == drawtextFilter &&
      other.fromPresetDefaults == fromPresetDefaults;

  @override
  int get hashCode => Object.hash(
        text,
        anchor,
        fontSize,
        fontColor,
        alpha,
        font,
        fontfile,
        drawBox,
        boxColor,
        boxBorderW,
        marginX,
        marginY,
        xExpr,
        yExpr,
        drawtextFilter,
        fromPresetDefaults,
      );
}

/// Resolved logo overlay placement that survived clamping.
final class PlannedDeliveryWatermarkLogo {
  factory PlannedDeliveryWatermarkLogo({
    required DeliveryWatermarkLogoPlacementKind placementKind,
    required String padName,
    required String xExpr,
    required String yExpr,
    required int? x,
    required int? y,
    required int? width,
    required int? height,
    required int leftInset,
    required int rightInset,
    required int topInset,
    required int bottomInset,
    required bool clampedGeometry,
    required bool snappedEven,
    required bool fromPresetDefaults,
    required String overlayFilter,
  }) {
    deliveryWatermarkRequireNonEmptyString(padName, 'padName');
    deliveryWatermarkRequireNonEmptyString(xExpr, 'xExpr');
    deliveryWatermarkRequireNonEmptyString(yExpr, 'yExpr');
    if (x != null) deliveryWatermarkRequireSafeNonNegativeInt(x, 'x');
    if (y != null) deliveryWatermarkRequireSafeNonNegativeInt(y, 'y');
    if (width != null) {
      deliveryWatermarkRequireSafePositiveInt(width, 'width');
    }
    if (height != null) {
      deliveryWatermarkRequireSafePositiveInt(height, 'height');
    }
    deliveryWatermarkRequireSafeNonNegativeInt(leftInset, 'leftInset');
    deliveryWatermarkRequireSafeNonNegativeInt(rightInset, 'rightInset');
    deliveryWatermarkRequireSafeNonNegativeInt(topInset, 'topInset');
    deliveryWatermarkRequireSafeNonNegativeInt(bottomInset, 'bottomInset');
    deliveryWatermarkRequireNonEmptyString(overlayFilter, 'overlayFilter');
    return PlannedDeliveryWatermarkLogo._(
      placementKind: placementKind,
      padName: padName,
      xExpr: xExpr,
      yExpr: yExpr,
      x: x,
      y: y,
      width: width,
      height: height,
      leftInset: leftInset,
      rightInset: rightInset,
      topInset: topInset,
      bottomInset: bottomInset,
      clampedGeometry: clampedGeometry,
      snappedEven: snappedEven,
      fromPresetDefaults: fromPresetDefaults,
      overlayFilter: overlayFilter,
    );
  }

  const PlannedDeliveryWatermarkLogo._({
    required this.placementKind,
    required this.padName,
    required this.xExpr,
    required this.yExpr,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.leftInset,
    required this.rightInset,
    required this.topInset,
    required this.bottomInset,
    required this.clampedGeometry,
    required this.snappedEven,
    required this.fromPresetDefaults,
    required this.overlayFilter,
  });

  factory PlannedDeliveryWatermarkLogo.fromJson(Map<String, Object?> json) {
    return PlannedDeliveryWatermarkLogo(
      placementKind: DeliveryWatermarkLogoPlacementKind.fromId(
        deliveryWatermarkRequireJsonString(json, 'placementKind'),
      ),
      padName: deliveryWatermarkRequireJsonString(json, 'padName'),
      xExpr: deliveryWatermarkRequireJsonString(json, 'xExpr'),
      yExpr: deliveryWatermarkRequireJsonString(json, 'yExpr'),
      x: deliveryWatermarkOptionalJsonInt(json, 'x'),
      y: deliveryWatermarkOptionalJsonInt(json, 'y'),
      width: deliveryWatermarkOptionalJsonInt(json, 'width'),
      height: deliveryWatermarkOptionalJsonInt(json, 'height'),
      leftInset: deliveryWatermarkRequireJsonInt(json, 'leftInset'),
      rightInset: deliveryWatermarkRequireJsonInt(json, 'rightInset'),
      topInset: deliveryWatermarkRequireJsonInt(json, 'topInset'),
      bottomInset: deliveryWatermarkRequireJsonInt(json, 'bottomInset'),
      clampedGeometry: deliveryWatermarkRequireJsonBool(
        json,
        'clampedGeometry',
      ),
      snappedEven: deliveryWatermarkRequireJsonBool(json, 'snappedEven'),
      fromPresetDefaults: deliveryWatermarkRequireJsonBool(
        json,
        'fromPresetDefaults',
      ),
      overlayFilter: deliveryWatermarkRequireJsonString(json, 'overlayFilter'),
    );
  }

  final DeliveryWatermarkLogoPlacementKind placementKind;
  final String padName;
  final String xExpr;
  final String yExpr;

  /// Absolute pixel origin when known (normalized / pixel modes).
  final int? x;
  final int? y;

  /// Reported logo size when known (optional; not required for inset
  /// expression placement).
  final int? width;
  final int? height;
  final int leftInset;
  final int rightInset;
  final int topInset;
  final int bottomInset;
  final bool clampedGeometry;
  final bool snappedEven;
  final bool fromPresetDefaults;

  /// `overlay=x=...:y=...:format=yuv420` token (no pad labels).
  final String overlayFilter;

  Map<String, Object?> toJson() => <String, Object?>{
        'bottomInset': bottomInset,
        'clampedGeometry': clampedGeometry,
        'fromPresetDefaults': fromPresetDefaults,
        if (height != null) 'height': height,
        'leftInset': leftInset,
        'overlayFilter': overlayFilter,
        'padName': padName,
        'placementKind': placementKind.toJson(),
        'rightInset': rightInset,
        'snappedEven': snappedEven,
        'topInset': topInset,
        if (width != null) 'width': width,
        if (x != null) 'x': x,
        'xExpr': xExpr,
        if (y != null) 'y': y,
        'yExpr': yExpr,
      };

  String toCanonicalJsonString() =>
      deliveryWatermarkEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is PlannedDeliveryWatermarkLogo &&
      other.placementKind == placementKind &&
      other.padName == padName &&
      other.xExpr == xExpr &&
      other.yExpr == yExpr &&
      other.x == x &&
      other.y == y &&
      other.width == width &&
      other.height == height &&
      other.leftInset == leftInset &&
      other.rightInset == rightInset &&
      other.topInset == topInset &&
      other.bottomInset == bottomInset &&
      other.clampedGeometry == clampedGeometry &&
      other.snappedEven == snappedEven &&
      other.fromPresetDefaults == fromPresetDefaults &&
      other.overlayFilter == overlayFilter;

  @override
  int get hashCode => Object.hash(
        placementKind,
        padName,
        xExpr,
        yExpr,
        x,
        y,
        width,
        height,
        leftInset,
        rightInset,
        topInset,
        bottomInset,
        clampedGeometry,
        snappedEven,
        fromPresetDefaults,
        overlayFilter,
      );
}

/// Deterministic persistent delivery-watermark plan.
///
/// When [ok] is false, [filterGraph] is empty. When the preset is
/// [DeliveryWatermarkPreset.reportOnly] and payload resolved, [ok] is
/// true with an empty [filterGraph] so callers can inspect clamped
/// geometry / text without applying a burn-in. This plan never
/// contains invented logo detection boxes, bumper cards, or ASS.
final class DeliveryWatermarkPlan {
  factory DeliveryWatermarkPlan({
    required bool ok,
    required DeliveryWatermarkRequest request,
    required DeliveryWatermarkConfig config,
    required String filterGraph,
    required String outputPixelFormat,
    required PlannedDeliveryWatermarkText? appliedText,
    required PlannedDeliveryWatermarkLogo? appliedLogo,
    required List<DeliveryWatermarkIssue> issues,
    required List<String> filterNames,
    String schemaVersion = deliveryWatermarkSchemaVersion,
  }) {
    deliveryWatermarkRequireNonEmptyString(
      outputPixelFormat,
      'outputPixelFormat',
    );
    deliveryWatermarkRequireNonEmptyString(schemaVersion, 'schemaVersion');
    final issueList = deliveryWatermarkUnmodifiableList(issues);
    final names = deliveryWatermarkUnmodifiableList(filterNames);
    if (ok) {
      if (appliedText == null && appliedLogo == null) {
        throw ArgumentError(
          'an OK delivery watermark plan must include applied text '
          'and/or logo',
        );
      }
      if (config.preset.emitsWatermarkGraph && filterGraph.isEmpty) {
        throw ArgumentError(
          'an OK watermark preset plan must include a filter graph',
        );
      }
      if (!config.preset.emitsWatermarkGraph && filterGraph.isNotEmpty) {
        throw ArgumentError(
          'a report_only plan must not include a filter graph',
        );
      }
    } else if (filterGraph.isNotEmpty) {
      throw ArgumentError(
        'a rejected delivery watermark plan must not include a '
        'filter graph',
      );
    }
    return DeliveryWatermarkPlan._(
      ok: ok,
      request: request,
      config: config,
      filterGraph: filterGraph,
      outputPixelFormat: outputPixelFormat,
      appliedText: appliedText,
      appliedLogo: appliedLogo,
      issues: issueList,
      filterNames: names,
      schemaVersion: schemaVersion,
    );
  }

  const DeliveryWatermarkPlan._({
    required this.ok,
    required this.request,
    required this.config,
    required this.filterGraph,
    required this.outputPixelFormat,
    required this.appliedText,
    required this.appliedLogo,
    required this.issues,
    required this.filterNames,
    required this.schemaVersion,
  });

  factory DeliveryWatermarkPlan.fromJson(Map<String, Object?> json) {
    return DeliveryWatermarkPlan(
      ok: deliveryWatermarkRequireJsonBool(json, 'ok'),
      request: DeliveryWatermarkRequest.fromJson(
        deliveryWatermarkRequireJsonMap(json, 'request'),
      ),
      config: DeliveryWatermarkConfig.fromJson(
        deliveryWatermarkRequireJsonMap(json, 'config'),
      ),
      filterGraph: deliveryWatermarkRequireJsonString(json, 'filterGraph'),
      outputPixelFormat: deliveryWatermarkRequireJsonString(
        json,
        'outputPixelFormat',
      ),
      appliedText:
          json.containsKey('appliedText') && json['appliedText'] != null
              ? PlannedDeliveryWatermarkText.fromJson(
                  deliveryWatermarkRequireJsonMap(json, 'appliedText'),
                )
              : null,
      appliedLogo:
          json.containsKey('appliedLogo') && json['appliedLogo'] != null
              ? PlannedDeliveryWatermarkLogo.fromJson(
                  deliveryWatermarkRequireJsonMap(json, 'appliedLogo'),
                )
              : null,
      issues: [
        for (final item in deliveryWatermarkRequireJsonList(json, 'issues'))
          DeliveryWatermarkIssue.fromJson(
            deliveryWatermarkAsJsonMap(item, 'issues[]'),
          ),
      ],
      filterNames: [
        for (final item
            in deliveryWatermarkRequireJsonList(json, 'filterNames'))
          switch (item) {
            final String value => value,
            _ => throw ArgumentError.value(
                item,
                'filterNames[]',
                'must be a string',
              ),
          },
      ],
      schemaVersion: deliveryWatermarkRequireJsonString(json, 'schemaVersion'),
    );
  }

  /// Whether usable watermark payload was produced. False when no text
  /// and no logo remain.
  final bool ok;

  final DeliveryWatermarkRequest request;
  final DeliveryWatermarkConfig config;

  /// FFmpeg `-filter_complex` graph ending in `[vout]`, or empty when
  /// [ok] is false or the preset is [DeliveryWatermarkPreset.reportOnly].
  final String filterGraph;

  final String outputPixelFormat;
  final PlannedDeliveryWatermarkText? appliedText;
  final PlannedDeliveryWatermarkLogo? appliedLogo;
  final List<DeliveryWatermarkIssue> issues;
  final List<String> filterNames;
  final String schemaVersion;

  DeliveryWatermarkPreset get preset => config.preset;

  bool get hasErrors => issues.any(
        (issue) => issue.severity == DeliveryWatermarkIssueSeverity.error,
      );

  DeliveryWatermarkIssue? get insufficientPayloadIssue {
    for (final issue in issues) {
      if (issue.code ==
          DeliveryWatermarkIssueCode.insufficientWatermarkPayload) {
        return issue;
      }
    }
    return null;
  }

  Map<String, Object?> toJson() => <String, Object?>{
        if (appliedLogo != null) 'appliedLogo': appliedLogo!.toJson(),
        if (appliedText != null) 'appliedText': appliedText!.toJson(),
        'config': config.toJson(),
        'filterGraph': filterGraph,
        'filterNames': filterNames,
        'issues': [for (final issue in issues) issue.toJson()],
        'ok': ok,
        'outputPixelFormat': outputPixelFormat,
        'request': request.toJson(),
        'schemaVersion': schemaVersion,
      };

  String toCanonicalJsonString() =>
      deliveryWatermarkEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryWatermarkPlan &&
      other.ok == ok &&
      other.request == request &&
      other.config == config &&
      other.filterGraph == filterGraph &&
      other.outputPixelFormat == outputPixelFormat &&
      other.appliedText == appliedText &&
      other.appliedLogo == appliedLogo &&
      deliveryWatermarkListEquals(other.issues, issues) &&
      deliveryWatermarkListEquals(other.filterNames, filterNames) &&
      other.schemaVersion == schemaVersion;

  @override
  int get hashCode => Object.hash(
        ok,
        request,
        config,
        filterGraph,
        outputPixelFormat,
        appliedText,
        appliedLogo,
        Object.hashAll(issues),
        Object.hashAll(filterNames),
        schemaVersion,
      );
}
