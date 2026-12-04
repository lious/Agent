/// Deterministic FFmpeg scale / crop / pad / boxblur graph compiler.
/// Web-safe pure Dart: no dart IO imports.
library;

import '../platform_safe_zone.dart';
import 'social_fit_enums.dart';
import 'social_fit_exceptions.dart';
import 'social_fit_json.dart';
import 'social_fit_plan.dart';
import 'social_fit_preset.dart';
import 'social_fit_request.dart';

/// Compiles a [SocialFitRequest] into deterministic preview and
/// export FFmpeg `-filter_complex` graphs.
///
/// Geometry is computed with integer arithmetic so the output size is
/// exact. The graph uses only filters verified against FFmpeg 7.1.5
/// (`scale`, `crop`, `pad`, `boxblur`, `split`, `overlay`, `format`,
/// and optional `select`). Duration is preserved: the compiler never
/// emits `trim`, `setpts` or `fps`. Repeated calls with equal input
/// are byte-identical. Web-safe: no `dart:io`.
final class SocialFitPlanner {
  /// Creates a stateless planner.
  const SocialFitPlanner();

  /// Delivery pixel format written at the end of the export graph.
  static const exportPixelFormat = 'yuv420p';

  /// Preview working pixel format.
  static const previewPixelFormat = 'rgb24';

  /// Verified FFmpeg 7.1.5 `scale` flags value (`bicubic`).
  static const scaleFlags = 'bicubic';

  /// Compiles [request] into a deterministic [SocialFitPlan].
  SocialFitPlan plan(SocialFitRequest request) {
    final warnings = <SocialFitWarning>[];
    final sourceCrop = _sourceCrop(request, warnings);
    final coverCrop = _coverCrop(sourceCrop, request.width, request.height);
    final SocialFitRect contentRect;
    if (request.preset.mode == SocialFitMode.centerCrop) {
      // Center-crop fills the target; pads stay zero.
      contentRect = SocialFitRect(
        x: 0,
        y: 0,
        width: request.width,
        height: request.height,
      );
    } else {
      final content = _containSize(
        sourceCrop.width,
        sourceCrop.height,
        request.width,
        request.height,
      );
      contentRect = SocialFitRect(
        x: (request.width - content.$1) ~/ 2,
        y: (request.height - content.$2) ~/ 2,
        width: content.$1,
        height: content.$2,
      );
    }
    final layout = SocialFitLayout(
      sourceCrop: sourceCrop,
      coverCrop: coverCrop,
      contentRect: contentRect,
      targetWidth: request.width,
      targetHeight: request.height,
      padLeft: contentRect.x,
      padRight: request.width - contentRect.x - contentRect.width,
      padTop: contentRect.y,
      padBottom: request.height - contentRect.y - contentRect.height,
      usedReframeWindow: request.hasReframeWindow,
    );

    final appliedRadius = _appliedBlurRadius(request, layout, warnings);
    final appliedPower =
        layout.hasPad && request.preset.mode == SocialFitMode.blurFill
        ? request.effectiveBlurLumaPower
        : 0;
    final exportGraph = _compileGraph(
      request: request,
      layout: layout,
      outputFormat: exportPixelFormat,
      previewSelect: false,
      blurRadius: appliedRadius,
      blurPower: appliedPower,
    );
    final previewGraph = _compileGraph(
      request: request,
      layout: layout,
      outputFormat: previewPixelFormat,
      previewSelect: request.generatePreviewFrame,
      blurRadius: appliedRadius,
      blurPower: appliedPower,
    );
    final isPreview = request.intent == SocialFitOutputIntent.preview;
    return SocialFitPlan(
      request: request,
      filterGraph: isPreview ? previewGraph : exportGraph,
      exportFilterGraph: exportGraph,
      previewFilterGraph: previewGraph,
      outputPixelFormat: isPreview ? previewPixelFormat : exportPixelFormat,
      exportPixelFormat: exportPixelFormat,
      previewPixelFormat: previewPixelFormat,
      outputDurationSeconds: request.durationSeconds,
      layout: layout,
      appliedBlurLumaRadius: appliedRadius,
      appliedBlurLumaPower: appliedPower,
      appliedPadColor: request.effectivePadColor,
      honesty: socialFitHonesty,
      outputSafeRect: _outputSafeRect(request, warnings),
      warnings: warnings,
    );
  }

  SocialFitRect _sourceCrop(
    SocialFitRequest request,
    List<SocialFitWarning> warnings,
  ) {
    final window = request.reframeWindow;
    if (window == null) {
      return SocialFitRect(
        x: 0,
        y: 0,
        width: request.sourceWidth,
        height: request.sourceHeight,
      );
    }
    final rawX = (window.x * request.sourceWidth).floor();
    final rawY = (window.y * request.sourceHeight).floor();
    final rawW = (window.width * request.sourceWidth).round();
    final rawH = (window.height * request.sourceHeight).round();
    var x = rawX;
    var y = rawY;
    var w = rawW;
    var h = rawH;
    if (x < 0) {
      w += x;
      x = 0;
    }
    if (y < 0) {
      h += y;
      y = 0;
    }
    if (x + w > request.sourceWidth) {
      w = request.sourceWidth - x;
    }
    if (y + h > request.sourceHeight) {
      h = request.sourceHeight - y;
    }
    if (x.isOdd) {
      x += 1;
      w -= 1;
    }
    if (y.isOdd) {
      y += 1;
      h -= 1;
    }
    if (w.isOdd) {
      w -= 1;
    }
    if (h.isOdd) {
      h -= 1;
    }
    if (w < socialFitMinDimension || h < socialFitMinDimension) {
      throw SocialFitException(
        SocialFitErrorCode.invalidReframeWindow,
        'Reframe window shrinks to ${w}x$h after clamping; need at least '
        '${socialFitMinDimension}x$socialFitMinDimension',
      );
    }
    if (x != rawX || y != rawY || w != rawW || h != rawH) {
      warnings.add(
        SocialFitWarning(
          code: SocialFitWarningCode.reframeWindowClamped,
          message:
              'Reframe window clamped from ${rawW}x$rawH at ($rawX, $rawY) '
              'to ${w}x$h at ($x, $y) so the crop stays inside the even '
              'source frame.',
        ),
      );
    }
    return SocialFitRect(x: x, y: y, width: w, height: h);
  }

  /// Largest target-aspect rectangle centered inside [roi].
  SocialFitRect _coverCrop(SocialFitRect roi, int targetW, int targetH) {
    late int cropW;
    late int cropH;
    if (roi.width * targetH >= roi.height * targetW) {
      cropH = _snapEvenDown(roi.height, 'coverCrop.height');
      cropW = _snapEvenDown(
        (roi.height * targetW) ~/ targetH,
        'coverCrop.width',
      );
      if (cropW > roi.width) {
        cropW = _snapEvenDown(roi.width, 'coverCrop.width');
      }
    } else {
      cropW = _snapEvenDown(roi.width, 'coverCrop.width');
      cropH = _snapEvenDown(
        (roi.width * targetH) ~/ targetW,
        'coverCrop.height',
      );
      if (cropH > roi.height) {
        cropH = _snapEvenDown(roi.height, 'coverCrop.height');
      }
    }
    if (cropW < socialFitMinDimension) {
      cropW = socialFitMinDimension;
    }
    if (cropH < socialFitMinDimension) {
      cropH = socialFitMinDimension;
    }
    var x = roi.x + (roi.width - cropW) ~/ 2;
    var y = roi.y + (roi.height - cropH) ~/ 2;
    if (x.isOdd) {
      x += 1;
    }
    if (y.isOdd) {
      y += 1;
    }
    if (x + cropW > roi.x + roi.width) {
      x = roi.x + roi.width - cropW;
      if (x < roi.x) {
        x = roi.x;
      }
      if (x.isOdd && x + 1 + cropW <= roi.x + roi.width) {
        x += 1;
      }
    }
    if (y + cropH > roi.y + roi.height) {
      y = roi.y + roi.height - cropH;
      if (y < roi.y) {
        y = roi.y;
      }
      if (y.isOdd && y + 1 + cropH <= roi.y + roi.height) {
        y += 1;
      }
    }
    if (x < 0) {
      x = 0;
    }
    if (y < 0) {
      y = 0;
    }
    return SocialFitRect(x: x, y: y, width: cropW, height: cropH);
  }

  /// Largest even size that fits in the target and preserves [srcW]:[srcH].
  (int, int) _containSize(int srcW, int srcH, int dstW, int dstH) {
    late int width;
    late int height;
    if (srcW * dstH <= srcH * dstW) {
      height = dstH;
      width = _snapEvenDown((srcW * dstH) ~/ srcH, 'content.width');
      if (width > dstW) {
        width = dstW;
      }
    } else {
      width = dstW;
      height = _snapEvenDown((srcH * dstW) ~/ srcW, 'content.height');
      if (height > dstH) {
        height = dstH;
      }
    }
    if (width < socialFitMinDimension) {
      width = socialFitMinDimension;
    }
    if (height < socialFitMinDimension) {
      height = socialFitMinDimension;
    }
    return (width, height);
  }

  int _appliedBlurRadius(
    SocialFitRequest request,
    SocialFitLayout layout,
    List<SocialFitWarning> warnings,
  ) {
    if (request.preset.mode != SocialFitMode.blurFill || !layout.hasPad) {
      return 0;
    }
    final requested = request.effectiveBlurLumaRadius;
    final shortSide = request.width < request.height
        ? request.width
        : request.height;
    // boxblur radius must stay strictly below half the short side.
    final maxRadius = (shortSide ~/ 2) - 1;
    final cap = maxRadius < socialFitMinBlurRadius
        ? socialFitMinBlurRadius
        : (maxRadius > socialFitMaxBlurRadius
              ? socialFitMaxBlurRadius
              : maxRadius);
    if (requested <= cap) {
      return requested;
    }
    warnings.add(
      SocialFitWarning(
        code: SocialFitWarningCode.blurRadiusClamped,
        message:
            'boxblur luma_radius clamped from $requested to $cap so it '
            'stays below half of the ${shortSide}px short side.',
      ),
    );
    return cap;
  }

  NormalizedRect? _outputSafeRect(
    SocialFitRequest request,
    List<SocialFitWarning> warnings,
  ) {
    final id = request.safeZonePlatformId;
    if (id == null) {
      return null;
    }
    final spec = PlatformSafeZoneSpec.of(id);
    if (spec.targetAspectWidth * request.height !=
        spec.targetAspectHeight * request.width) {
      warnings.add(
        SocialFitWarning(
          code: SocialFitWarningCode.safeZoneAspectMismatch,
          message:
              'Platform safe zone `${id.name}` is '
              '${spec.targetAspectWidth}:${spec.targetAspectHeight}, '
              'which does not match output ${request.targetAspect.id}; '
              'the rect is omitted.',
        ),
      );
      return null;
    }
    return spec.insets.safeRect;
  }

  String _compileGraph({
    required SocialFitRequest request,
    required SocialFitLayout layout,
    required String outputFormat,
    required bool previewSelect,
    required int blurRadius,
    required int blurPower,
  }) {
    final suffix = _formatSuffix(
      outputFormat: outputFormat,
      previewSelect: previewSelect,
      previewFrameIndex: request.previewFrameIndex,
    );
    switch (request.preset.mode) {
      case SocialFitMode.letterbox:
        return _appendSuffix(_letterboxChain(request, layout), suffix);
      case SocialFitMode.centerCrop:
        return _appendSuffix(_centerCropChain(request, layout), suffix);
      case SocialFitMode.blurFill:
        if (!layout.hasPad) {
          return _appendSuffix(_centerCropChain(request, layout), suffix);
        }
        return _blurFillGraph(
          request: request,
          layout: layout,
          suffix: ',$suffix',
          blurRadius: blurRadius,
          blurPower: blurPower,
        );
    }
  }

  String _formatSuffix({
    required String outputFormat,
    required bool previewSelect,
    required int previewFrameIndex,
  }) {
    final suffix = StringBuffer('format=$outputFormat');
    if (previewSelect) {
      suffix.write(",select='eq(n,$previewFrameIndex)'");
    }
    return suffix.toString();
  }

  /// Appends `format` / optional `select` and the `[vout]` label.
  ///
  /// A chain that is only an input pad (`[0:v]`) must not insert an
  /// empty filter (a comma) between the pad and the first filter.
  String _appendSuffix(String chain, String suffix) {
    if (chain.endsWith(']')) {
      return '$chain$suffix[vout]';
    }
    return '$chain,$suffix[vout]';
  }

  String _letterboxChain(SocialFitRequest request, SocialFitLayout layout) {
    final parts = <String>['[0:v]'];
    parts.add(
      _maybeCrop(layout.sourceCrop, request.sourceWidth, request.sourceHeight),
    );
    final content = layout.contentRect;
    if (content.width != layout.sourceCrop.width ||
        content.height != layout.sourceCrop.height) {
      parts.add('scale=${content.width}:${content.height}:flags=$scaleFlags');
    }
    if (layout.hasPad) {
      parts.add(
        'pad=${layout.targetWidth}:${layout.targetHeight}:'
        '${content.x}:${content.y}:color=${request.effectivePadColor.ffmpegColor}',
      );
    }
    return _joinChain(parts);
  }

  String _centerCropChain(SocialFitRequest request, SocialFitLayout layout) {
    final parts = <String>['[0:v]'];
    parts.add(
      _maybeCrop(layout.coverCrop, request.sourceWidth, request.sourceHeight),
    );
    if (layout.coverCrop.width != request.width ||
        layout.coverCrop.height != request.height) {
      parts.add('scale=${request.width}:${request.height}:flags=$scaleFlags');
    }
    return _joinChain(parts);
  }

  String _blurFillGraph({
    required SocialFitRequest request,
    required SocialFitLayout layout,
    required String suffix,
    required int blurRadius,
    required int blurPower,
  }) {
    // Cover crop is already in source-frame coordinates and is contained
    // in the reframe ROI, so the background must not be cropped twice.
    final cover =
        'crop=${layout.coverCrop.width}:${layout.coverCrop.height}:'
        '${layout.coverCrop.x}:${layout.coverCrop.y}';
    final coverScale =
        layout.coverCrop.width != layout.targetWidth ||
            layout.coverCrop.height != layout.targetHeight
        ? ',scale=${layout.targetWidth}:${layout.targetHeight}:flags=$scaleFlags'
        : '';
    final fgCrop = _maybeCrop(
      layout.sourceCrop,
      request.sourceWidth,
      request.sourceHeight,
    );
    final fgPrefix = fgCrop.isEmpty ? '' : '$fgCrop,';
    final content = layout.contentRect;
    return '[0:v]split=2[fg][bg];'
        '[bg]$cover$coverScale,'
        'boxblur=luma_radius=$blurRadius:luma_power=$blurPower:'
        'chroma_radius=$blurRadius:chroma_power=$blurPower[bgblur];'
        '[fg]$fgPrefix'
        'scale=${content.width}:${content.height}:flags=$scaleFlags[fgfit];'
        '[bgblur][fgfit]overlay=${content.x}:${content.y}$suffix[vout]';
  }

  /// Returns a `crop=w:h:x:y` token, or empty when the crop is the
  /// full source frame.
  String _maybeCrop(SocialFitRect crop, int sourceW, int sourceH) {
    if (crop.x == 0 &&
        crop.y == 0 &&
        crop.width == sourceW &&
        crop.height == sourceH) {
      return '';
    }
    return 'crop=${crop.width}:${crop.height}:${crop.x}:${crop.y}';
  }

  String _joinChain(List<String> parts) {
    final buffer = StringBuffer(parts.first);
    var pendingComma = parts.first == '[0:v]';
    for (var i = 1; i < parts.length; i++) {
      final part = parts[i];
      if (part.isEmpty) {
        continue;
      }
      if (pendingComma) {
        buffer.write(part);
        pendingComma = false;
      } else {
        buffer.write(',$part');
      }
    }
    return buffer.toString();
  }

  int _snapEvenDown(int value, String name) {
    var snapped = value.isOdd ? value - 1 : value;
    if (snapped < socialFitMinDimension) {
      snapped = socialFitMinDimension;
    }
    return requirePositiveInt(snapped, name);
  }
}
