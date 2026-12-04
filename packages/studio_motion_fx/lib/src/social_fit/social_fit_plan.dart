/// Compiled social-frame fit plan, canonical JSON and Markdown.
/// Web-safe pure Dart: no dart IO imports.
library;

import '../platform_safe_zone.dart';
import 'social_fit_color.dart';
import 'social_fit_enums.dart';
import 'social_fit_exceptions.dart';
import 'social_fit_json.dart';
import 'social_fit_preset.dart';
import 'social_fit_request.dart';

/// Schema version written into [SocialFitPlan] JSON.
const int socialFitPlanSchemaVersion = 1;

/// Honesty statement attached to every plan: the planner never invents
/// a tracked subject window.
const String socialFitHonesty =
    'Centered crop, contain-and-pad or blur-fill from the full source '
    'frame, or from an optional caller-supplied reframe window. This '
    'planner does not perform subject tracking and does not invent a '
    'tracking window.';

/// A single structured warning attached to a plan.
final class SocialFitWarning {
  /// Creates a warning with a stable [code] and human-readable [message].
  factory SocialFitWarning({
    required SocialFitWarningCode code,
    required String message,
  }) {
    final trimmed = message.trim();
    if (trimmed.isEmpty) {
      throw const SocialFitException(
        SocialFitErrorCode.invalidField,
        'message must be a non-empty string',
      );
    }
    return SocialFitWarning._(code: code, message: trimmed);
  }

  const SocialFitWarning._({required this.code, required this.message});

  /// Machine-readable reason.
  final SocialFitWarningCode code;

  /// Human-readable explanation. Not localized.
  final String message;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {'code': code.id, 'message': message};

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a warning from JSON.
  factory SocialFitWarning.fromJson(Object? json, [String name = 'warning']) {
    final object = requireObject(json, name);
    return SocialFitWarning(
      code: SocialFitWarningCode.fromId(
        requireNonEmptyString(requireField(object, 'code'), '$name.code'),
      ),
      message: requireNonEmptyString(
        requireField(object, 'message'),
        '$name.message',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SocialFitWarning &&
      other.code == code &&
      other.message == message;

  @override
  int get hashCode => Object.hash(code, message);
}

/// Integer pixel rectangle used in source or output space.
final class SocialFitRect {
  /// Creates a rectangle after validating non-negative origin and
  /// positive even-or-any extent (width/height must be > 0).
  factory SocialFitRect({
    required int x,
    required int y,
    required int width,
    required int height,
  }) {
    requireNonNegativeInt(x, 'x');
    requireNonNegativeInt(y, 'y');
    requirePositiveInt(width, 'width');
    requirePositiveInt(height, 'height');
    return SocialFitRect._(x: x, y: y, width: width, height: height);
  }

  const SocialFitRect._({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });

  /// Left origin, in pixels.
  final int x;

  /// Top origin, in pixels.
  final int y;

  /// Width in pixels.
  final int width;

  /// Height in pixels.
  final int height;

  /// Exclusive right edge.
  int get right => x + width;

  /// Exclusive bottom edge.
  int get bottom => y + height;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'height': height,
    'width': width,
    'x': x,
    'y': y,
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a rectangle from JSON.
  factory SocialFitRect.fromJson(Object? json, [String name = 'rect']) {
    final object = requireObject(json, name);
    return SocialFitRect(
      x: requireInt(requireField(object, 'x'), '$name.x'),
      y: requireInt(requireField(object, 'y'), '$name.y'),
      width: requireInt(requireField(object, 'width'), '$name.width'),
      height: requireInt(requireField(object, 'height'), '$name.height'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SocialFitRect &&
      other.x == x &&
      other.y == y &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(x, y, width, height);

  @override
  String toString() => 'SocialFitRect($x,$y ${width}x$height)';
}

/// Deterministic layout computed from the request: source ROI, cover
/// crop, and the sharp content placement on the output frame.
final class SocialFitLayout {
  /// Creates a layout after validating the three rectangles and pads.
  factory SocialFitLayout({
    required SocialFitRect sourceCrop,
    required SocialFitRect coverCrop,
    required SocialFitRect contentRect,
    required int targetWidth,
    required int targetHeight,
    required int padLeft,
    required int padRight,
    required int padTop,
    required int padBottom,
    required bool usedReframeWindow,
  }) {
    requireEvenDimension(targetWidth, 'targetWidth');
    requireEvenDimension(targetHeight, 'targetHeight');
    requireNonNegativeInt(padLeft, 'padLeft');
    requireNonNegativeInt(padRight, 'padRight');
    requireNonNegativeInt(padTop, 'padTop');
    requireNonNegativeInt(padBottom, 'padBottom');
    if (contentRect.x != padLeft || contentRect.y != padTop) {
      throw const SocialFitException(
        SocialFitErrorCode.invalidField,
        'contentRect origin must match padLeft/padTop',
      );
    }
    if (padLeft + contentRect.width + padRight != targetWidth ||
        padTop + contentRect.height + padBottom != targetHeight) {
      throw const SocialFitException(
        SocialFitErrorCode.invalidField,
        'pads plus contentRect must equal the target size',
      );
    }
    return SocialFitLayout._(
      sourceCrop: sourceCrop,
      coverCrop: coverCrop,
      contentRect: contentRect,
      targetWidth: targetWidth,
      targetHeight: targetHeight,
      padLeft: padLeft,
      padRight: padRight,
      padTop: padTop,
      padBottom: padBottom,
      usedReframeWindow: usedReframeWindow,
    );
  }

  const SocialFitLayout._({
    required this.sourceCrop,
    required this.coverCrop,
    required this.contentRect,
    required this.targetWidth,
    required this.targetHeight,
    required this.padLeft,
    required this.padRight,
    required this.padTop,
    required this.padBottom,
    required this.usedReframeWindow,
  });

  /// Source-space crop applied before fitting (full frame, or the
  /// pixel projection of a caller-supplied reframe window).
  final SocialFitRect sourceCrop;

  /// Source-space cover crop used by center-crop and blur-fill
  /// backgrounds (target aspect, centered in [sourceCrop]).
  final SocialFitRect coverCrop;

  /// Sharp content rectangle on the output frame.
  final SocialFitRect contentRect;

  /// Output width in pixels.
  final int targetWidth;

  /// Output height in pixels.
  final int targetHeight;

  /// Left pad / crop overflow in output pixels.
  final int padLeft;

  /// Right pad / crop overflow in output pixels.
  final int padRight;

  /// Top pad in output pixels (0 for a full-bleed crop).
  final int padTop;

  /// Bottom pad in output pixels (0 for a full-bleed crop).
  final int padBottom;

  /// Whether [sourceCrop] came from a caller-supplied reframe window.
  final bool usedReframeWindow;

  /// Whether the sharp content is inset (letterbox, pillarbox or blur
  /// fill bars).
  bool get hasPad => padLeft > 0 || padRight > 0 || padTop > 0 || padBottom > 0;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'contentRect': contentRect.toJson(),
    'coverCrop': coverCrop.toJson(),
    'padBottom': padBottom,
    'padLeft': padLeft,
    'padRight': padRight,
    'padTop': padTop,
    'sourceCrop': sourceCrop.toJson(),
    'targetHeight': targetHeight,
    'targetWidth': targetWidth,
    'usedReframeWindow': usedReframeWindow,
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a layout from JSON.
  factory SocialFitLayout.fromJson(Object? json, [String name = 'layout']) {
    final object = requireObject(json, name);
    return SocialFitLayout(
      sourceCrop: SocialFitRect.fromJson(
        requireField(object, 'sourceCrop'),
        '$name.sourceCrop',
      ),
      coverCrop: SocialFitRect.fromJson(
        requireField(object, 'coverCrop'),
        '$name.coverCrop',
      ),
      contentRect: SocialFitRect.fromJson(
        requireField(object, 'contentRect'),
        '$name.contentRect',
      ),
      targetWidth: requireInt(
        requireField(object, 'targetWidth'),
        '$name.targetWidth',
      ),
      targetHeight: requireInt(
        requireField(object, 'targetHeight'),
        '$name.targetHeight',
      ),
      padLeft: requireInt(requireField(object, 'padLeft'), '$name.padLeft'),
      padRight: requireInt(requireField(object, 'padRight'), '$name.padRight'),
      padTop: requireInt(requireField(object, 'padTop'), '$name.padTop'),
      padBottom: requireInt(
        requireField(object, 'padBottom'),
        '$name.padBottom',
      ),
      usedReframeWindow: requireBool(
        requireField(object, 'usedReframeWindow'),
        '$name.usedReframeWindow',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SocialFitLayout &&
      other.sourceCrop == sourceCrop &&
      other.coverCrop == coverCrop &&
      other.contentRect == contentRect &&
      other.targetWidth == targetWidth &&
      other.targetHeight == targetHeight &&
      other.padLeft == padLeft &&
      other.padRight == padRight &&
      other.padTop == padTop &&
      other.padBottom == padBottom &&
      other.usedReframeWindow == usedReframeWindow;

  @override
  int get hashCode => Object.hash(
    sourceCrop,
    coverCrop,
    contentRect,
    targetWidth,
    targetHeight,
    padLeft,
    padRight,
    padTop,
    padBottom,
    usedReframeWindow,
  );
}

/// Compiled, deterministic social-fit render plan.
final class SocialFitPlan {
  /// Creates a plan after validating graphs, layout and duration.
  factory SocialFitPlan({
    required SocialFitRequest request,
    required String filterGraph,
    required String exportFilterGraph,
    required String previewFilterGraph,
    required String outputPixelFormat,
    required String exportPixelFormat,
    required String previewPixelFormat,
    required double outputDurationSeconds,
    required SocialFitLayout layout,
    required int appliedBlurLumaRadius,
    required int appliedBlurLumaPower,
    required SocialFitRgb appliedPadColor,
    required String honesty,
    NormalizedRect? outputSafeRect,
    required List<SocialFitWarning> warnings,
  }) {
    _requireGraph(filterGraph, 'filterGraph');
    _requireGraph(exportFilterGraph, 'exportFilterGraph');
    _requireGraph(previewFilterGraph, 'previewFilterGraph');
    final exportFmt = _requireToken(exportPixelFormat, 'exportPixelFormat');
    final previewFmt = _requireToken(previewPixelFormat, 'previewPixelFormat');
    final outputFmt = _requireToken(outputPixelFormat, 'outputPixelFormat');
    final honestyText = _requireToken(honesty, 'honesty');
    return SocialFitPlan._(
      request: request,
      filterGraph: filterGraph,
      exportFilterGraph: exportFilterGraph,
      previewFilterGraph: previewFilterGraph,
      outputPixelFormat: outputFmt,
      exportPixelFormat: exportFmt,
      previewPixelFormat: previewFmt,
      outputDurationSeconds: requireRange(
        outputDurationSeconds,
        'outputDurationSeconds',
        socialFitMinDurationSeconds,
        socialFitMaxDurationSeconds,
      ),
      layout: layout,
      appliedBlurLumaRadius: requireIntRange(
        appliedBlurLumaRadius,
        'appliedBlurLumaRadius',
        0,
        socialFitMaxBlurRadius,
      ),
      appliedBlurLumaPower: requireIntRange(
        appliedBlurLumaPower,
        'appliedBlurLumaPower',
        0,
        socialFitMaxBlurPower,
      ),
      appliedPadColor: appliedPadColor,
      honesty: honestyText,
      outputSafeRect: outputSafeRect,
      warnings: unmodifiableList(warnings),
    );
  }

  const SocialFitPlan._({
    required this.request,
    required this.filterGraph,
    required this.exportFilterGraph,
    required this.previewFilterGraph,
    required this.outputPixelFormat,
    required this.exportPixelFormat,
    required this.previewPixelFormat,
    required this.outputDurationSeconds,
    required this.layout,
    required this.appliedBlurLumaRadius,
    required this.appliedBlurLumaPower,
    required this.appliedPadColor,
    required this.honesty,
    required this.outputSafeRect,
    required this.warnings,
  });

  /// Request that produced this plan.
  final SocialFitRequest request;

  /// Filter graph selected by [SocialFitRequest.intent].
  final String filterGraph;

  /// Export `-filter_complex` graph ending in `yuv420p` / `[vout]`.
  final String exportFilterGraph;

  /// Preview `-filter_complex` graph ending in `rgb24` / `[vout]`.
  final String previewFilterGraph;

  /// Pixel format of [filterGraph].
  final String outputPixelFormat;

  /// Delivery pixel format (`yuv420p`).
  final String exportPixelFormat;

  /// Preview pixel format (`rgb24`).
  final String previewPixelFormat;

  /// Output duration, always equal to the source duration.
  final double outputDurationSeconds;

  /// Computed source / output geometry.
  final SocialFitLayout layout;

  /// `boxblur` radius actually written into a blur-fill graph (0 if unused).
  final int appliedBlurLumaRadius;

  /// `boxblur` power actually written into a blur-fill graph (0 if unused).
  final int appliedBlurLumaPower;

  /// Pad color written into a letterbox graph.
  final SocialFitRgb appliedPadColor;

  /// Fixed honesty statement: no invented subject tracking.
  final String honesty;

  /// Optional platform safe-zone rectangle, normalized to the output
  /// frame, when the requested platform aspect matches the target.
  final NormalizedRect? outputSafeRect;

  /// Structured warnings, possibly empty.
  final List<SocialFitWarning> warnings;

  /// Effective fit mode copied from the preset.
  SocialFitMode get mode => request.preset.mode;

  /// Output width in pixels.
  int get width => request.width;

  /// Output height in pixels.
  int get height => request.height;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'appliedBlurLumaPower': appliedBlurLumaPower,
    'appliedBlurLumaRadius': appliedBlurLumaRadius,
    'appliedPadColor': appliedPadColor.toJson(),
    'exportFilterGraph': exportFilterGraph,
    'exportPixelFormat': exportPixelFormat,
    'filterGraph': filterGraph,
    'honesty': honesty,
    'layout': layout.toJson(),
    'outputDurationSeconds': outputDurationSeconds,
    'outputPixelFormat': outputPixelFormat,
    'outputSafeRect': outputSafeRect == null
        ? null
        : {
            'height': canonicalDouble(outputSafeRect!.height, 'safe.height'),
            'width': canonicalDouble(outputSafeRect!.width, 'safe.width'),
            'x': canonicalDouble(outputSafeRect!.x, 'safe.x'),
            'y': canonicalDouble(outputSafeRect!.y, 'safe.y'),
          },
    'previewFilterGraph': previewFilterGraph,
    'previewPixelFormat': previewPixelFormat,
    'request': request.toJson(),
    'version': socialFitPlanSchemaVersion,
    'warnings': [for (final warning in warnings) warning.toJson()],
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a plan from JSON.
  factory SocialFitPlan.fromJson(Object? json, [String name = 'plan']) {
    final object = requireObject(json, name);
    final version = requireInt(
      requireField(object, 'version'),
      '$name.version',
    );
    if (version != socialFitPlanSchemaVersion) {
      throw SocialFitException(
        SocialFitErrorCode.invalidField,
        '$name.version must be $socialFitPlanSchemaVersion, got $version',
      );
    }
    return SocialFitPlan(
      request: SocialFitRequest.fromJson(
        requireField(object, 'request'),
        '$name.request',
      ),
      filterGraph: requireNonEmptyString(
        requireField(object, 'filterGraph'),
        '$name.filterGraph',
      ),
      exportFilterGraph: requireNonEmptyString(
        requireField(object, 'exportFilterGraph'),
        '$name.exportFilterGraph',
      ),
      previewFilterGraph: requireNonEmptyString(
        requireField(object, 'previewFilterGraph'),
        '$name.previewFilterGraph',
      ),
      outputPixelFormat: requireNonEmptyString(
        requireField(object, 'outputPixelFormat'),
        '$name.outputPixelFormat',
      ),
      exportPixelFormat: requireNonEmptyString(
        requireField(object, 'exportPixelFormat'),
        '$name.exportPixelFormat',
      ),
      previewPixelFormat: requireNonEmptyString(
        requireField(object, 'previewPixelFormat'),
        '$name.previewPixelFormat',
      ),
      outputDurationSeconds: requireFinite(
        requireField(object, 'outputDurationSeconds'),
        '$name.outputDurationSeconds',
      ),
      layout: SocialFitLayout.fromJson(
        requireField(object, 'layout'),
        '$name.layout',
      ),
      appliedBlurLumaRadius: requireInt(
        requireField(object, 'appliedBlurLumaRadius'),
        '$name.appliedBlurLumaRadius',
      ),
      appliedBlurLumaPower: requireInt(
        requireField(object, 'appliedBlurLumaPower'),
        '$name.appliedBlurLumaPower',
      ),
      appliedPadColor: SocialFitRgb.fromJson(
        requireField(object, 'appliedPadColor'),
        '$name.appliedPadColor',
      ),
      honesty: requireNonEmptyString(
        requireField(object, 'honesty'),
        '$name.honesty',
      ),
      outputSafeRect: _safeRectFromJson(
        object['outputSafeRect'],
        '$name.outputSafeRect',
      ),
      warnings: [
        for (final item in requireList(
          requireField(object, 'warnings'),
          '$name.warnings',
        ))
          SocialFitWarning.fromJson(item, '$name.warnings[]'),
      ],
    );
  }

  /// Human-readable Markdown rundown of the compiled plan.
  String toMarkdown() {
    final preset = request.preset;
    final buffer = StringBuffer();
    buffer.writeln('# Social Fit Plan');
    buffer.writeln();
    buffer.writeln('## Input');
    buffer.writeln();
    buffer.writeln('- Preset: ${preset.nameEn} (`${preset.id}`)');
    buffer.writeln('- Mode: `${mode.id}`');
    buffer.writeln('- Target aspect: `${request.targetAspect.id}`');
    buffer.writeln('- Source: ${request.sourceSizeToken}');
    buffer.writeln(
      '- Output: ${request.sizeToken} @ '
      '${formatFilterDouble(request.frameRate)} fps, '
      '$outputPixelFormat, ${formatFilterDouble(outputDurationSeconds)}s',
    );
    buffer.writeln('- Intent: ${request.intent.id}');
    buffer.writeln(
      '- Reframe window: ${layout.usedReframeWindow ? 'caller-supplied' : 'none (centered fallback)'}',
    );
    buffer.writeln('- Honesty: $honesty');
    buffer.writeln();
    buffer.writeln('## Layout');
    buffer.writeln();
    buffer.writeln(
      '- Source crop: ${layout.sourceCrop.width}x${layout.sourceCrop.height} '
      'at (${layout.sourceCrop.x}, ${layout.sourceCrop.y})',
    );
    buffer.writeln(
      '- Cover crop: ${layout.coverCrop.width}x${layout.coverCrop.height} '
      'at (${layout.coverCrop.x}, ${layout.coverCrop.y})',
    );
    buffer.writeln(
      '- Content rect: ${layout.contentRect.width}x${layout.contentRect.height} '
      'at (${layout.contentRect.x}, ${layout.contentRect.y})',
    );
    buffer.writeln(
      '- Pads: left=${layout.padLeft} top=${layout.padTop} '
      'right=${layout.padRight} bottom=${layout.padBottom} '
      '(color ${appliedPadColor.ffmpegColor})',
    );
    if (mode == SocialFitMode.blurFill && appliedBlurLumaRadius > 0) {
      buffer.writeln(
        '- Blur: boxblur luma_radius=$appliedBlurLumaRadius '
        'luma_power=$appliedBlurLumaPower',
      );
    }
    if (outputSafeRect != null) {
      buffer.writeln(
        '- Output safe rect: x=${formatFilterDouble(outputSafeRect!.x)} '
        'y=${formatFilterDouble(outputSafeRect!.y)} '
        'w=${formatFilterDouble(outputSafeRect!.width)} '
        'h=${formatFilterDouble(outputSafeRect!.height)}',
      );
    }
    buffer.writeln();
    buffer.writeln('## Export filter graph');
    buffer.writeln();
    buffer.writeln('```');
    buffer.writeln(exportFilterGraph);
    buffer.writeln('```');
    buffer.writeln();
    buffer.writeln('## Preview filter graph');
    buffer.writeln();
    buffer.writeln('```');
    buffer.writeln(previewFilterGraph);
    buffer.writeln('```');
    buffer.writeln();
    buffer.writeln('## Warnings');
    buffer.writeln();
    if (warnings.isEmpty) {
      buffer.writeln('- none');
    } else {
      for (final warning in warnings) {
        buffer.writeln('- `${warning.code.id}`: ${warning.message}');
      }
    }
    return buffer.toString();
  }

  static void _requireGraph(String value, String name) {
    if (value.trim().isEmpty || !value.contains('[vout]')) {
      throw SocialFitException(
        SocialFitErrorCode.invalidField,
        '$name must be a non-empty FFmpeg graph ending in [vout]',
      );
    }
  }

  static String _requireToken(String value, String name) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      throw SocialFitException(
        SocialFitErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    return trimmed;
  }

  static NormalizedRect? _safeRectFromJson(Object? json, String name) {
    if (json == null) {
      return null;
    }
    final object = requireObject(json, name);
    return NormalizedRect(
      requireFinite(requireField(object, 'x'), '$name.x'),
      requireFinite(requireField(object, 'y'), '$name.y'),
      requireFinite(requireField(object, 'width'), '$name.width'),
      requireFinite(requireField(object, 'height'), '$name.height'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SocialFitPlan &&
      other.request == request &&
      other.filterGraph == filterGraph &&
      other.exportFilterGraph == exportFilterGraph &&
      other.previewFilterGraph == previewFilterGraph &&
      other.outputPixelFormat == outputPixelFormat &&
      other.exportPixelFormat == exportPixelFormat &&
      other.previewPixelFormat == previewPixelFormat &&
      other.outputDurationSeconds == outputDurationSeconds &&
      other.layout == layout &&
      other.appliedBlurLumaRadius == appliedBlurLumaRadius &&
      other.appliedBlurLumaPower == appliedBlurLumaPower &&
      other.appliedPadColor == appliedPadColor &&
      other.honesty == honesty &&
      _normalizedRectEquals(other.outputSafeRect, outputSafeRect) &&
      listEquals(other.warnings, warnings);

  @override
  int get hashCode => Object.hash(
    request,
    filterGraph,
    exportFilterGraph,
    previewFilterGraph,
    outputPixelFormat,
    exportPixelFormat,
    previewPixelFormat,
    outputDurationSeconds,
    layout,
    appliedBlurLumaRadius,
    appliedBlurLumaPower,
    appliedPadColor,
    honesty,
    outputSafeRect == null
        ? null
        : Object.hash(
            outputSafeRect!.x,
            outputSafeRect!.y,
            outputSafeRect!.width,
            outputSafeRect!.height,
          ),
    Object.hashAll(warnings),
  );
}

bool _normalizedRectEquals(NormalizedRect? a, NormalizedRect? b) {
  if (identical(a, b)) {
    return true;
  }
  if (a == null || b == null) {
    return false;
  }
  return a.x == b.x && a.y == b.y && a.width == b.width && a.height == b.height;
}
