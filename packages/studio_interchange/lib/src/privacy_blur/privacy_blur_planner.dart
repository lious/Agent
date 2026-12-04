/// Deterministic FFmpeg privacy-cover graph compiler.
/// Web-safe: no dart:io.
///
/// This planner only covers caller-provided rectangles and time
/// windows. It does not detect faces, license plates, or any other
/// objects, and never invents regions. When no usable region remains,
/// it returns [PrivacyBlurIssueCode.insufficientPrivacyRegions] and
/// an empty filter graph — never a pass-through that could be
/// mistaken for a covered picture.
///
/// Compiled filters were verified against FFmpeg 7.1.5
/// (`ffmpeg -h filter=crop|boxblur|geq|overlay|color|drawbox`):
/// `crop` + `boxblur` or `geq`, then `overlay` with `enable` to
/// limit the time window. `solid_bar` uses a constant-RGB `geq`.
library;

import 'dart:math' as math;

import 'privacy_blur_config.dart';
import 'privacy_blur_json.dart';
import 'privacy_blur_models.dart';
import 'privacy_blur_plan.dart';

/// Compiles a [PrivacyBlurRequest] into a deterministic
/// [PrivacyBlurPlan].
///
/// Repeated calls with equal input are byte-identical. The planner
/// never mutates its inputs, never reads the clock, never uses a
/// RNG, and never imports `dart:io`.
final class PrivacyBlurPlanner {
  /// Creates a stateless planner.
  const PrivacyBlurPlanner();

  /// Plan cover from [request] (and an optional already-resolved
  /// [preset]; when omitted the request preset id is used).
  PrivacyBlurPlan plan(
    PrivacyBlurRequest request, {
    PrivacyBlurPreset? preset,
  }) {
    final target = preset ?? PrivacyBlurPreset.fromId(request.presetId);
    if (preset != null && preset.id != request.presetId) {
      throw ArgumentError.value(
        request.presetId,
        'request.presetId',
        'must match preset.id ${target.id}',
      );
    }
    final config = PrivacyBlurConfig.fromPreset(
      target,
      barRed: request.barRed,
      barGreen: request.barGreen,
      barBlue: request.barBlue,
    );
    final issues = <PrivacyBlurIssue>[];
    final applied = <PlannedPrivacyBlurRegion>[];
    for (final region in request.regions) {
      final planned = _planRegion(
        request: request,
        config: config,
        region: region,
        issues: issues,
      );
      if (planned != null) {
        applied.add(planned);
      }
    }
    if (applied.isEmpty) {
      issues.add(
        PrivacyBlurIssue(
          code: PrivacyBlurIssueCode.insufficientPrivacyRegions,
          severity: PrivacyBlurIssueSeverity.error,
          message:
              'No usable privacy regions were provided. This planner '
              'does not detect faces, license plates, or other objects, '
              'and will not emit a pass-through graph that pretends the '
              'picture was covered.',
        ),
      );
      return PrivacyBlurPlan(
        ok: false,
        request: request,
        config: config,
        filterGraph: '',
        outputPixelFormat: request.outputPixelFormat,
        workingPixelFormat: privacyBlurWorkingPixelFormat,
        appliedRegions: const <PlannedPrivacyBlurRegion>[],
        issues: issues,
        filterNames: const <String>[],
      );
    }
    final compiled = _compileGraph(
      request: request,
      config: config,
      applied: applied,
    );
    return PrivacyBlurPlan(
      ok: true,
      request: request,
      config: config,
      filterGraph: compiled.filterGraph,
      outputPixelFormat: request.outputPixelFormat,
      workingPixelFormat: privacyBlurWorkingPixelFormat,
      appliedRegions: applied,
      issues: issues,
      filterNames: compiled.filterNames,
    );
  }

  /// Convenience: plan one of the four catalogued presets by id.
  PrivacyBlurPlan planPreset(
    PrivacyBlurPreset preset, {
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    List<PrivacyBlurRegion> regions = const <PrivacyBlurRegion>[],
    int? barRed,
    int? barGreen,
    int? barBlue,
    String outputPixelFormat = privacyBlurDefaultOutputPixelFormat,
  }) {
    return plan(
      PrivacyBlurRequest(
        width: width,
        height: height,
        fps: fps,
        durationMs: durationMs,
        presetId: preset.id,
        regions: regions,
        barRed: barRed,
        barGreen: barGreen,
        barBlue: barBlue,
        outputPixelFormat: outputPixelFormat,
      ),
      preset: preset,
    );
  }
}

final class _CompiledGraph {
  const _CompiledGraph({required this.filterGraph, required this.filterNames});

  final String filterGraph;
  final List<String> filterNames;
}

final class _PixelBox {
  const _PixelBox({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.clamped,
    required this.inverted,
  });

  final int x;
  final int y;
  final int width;
  final int height;
  final bool clamped;
  final bool inverted;
}

final class _TimeWindow {
  const _TimeWindow({
    required this.startMs,
    required this.endMs,
    required this.clamped,
    required this.inverted,
  });

  final int startMs;
  final int endMs;
  final bool clamped;
  final bool inverted;
}

PlannedPrivacyBlurRegion? _planRegion({
  required PrivacyBlurRequest request,
  required PrivacyBlurConfig config,
  required PrivacyBlurRegion region,
  required List<PrivacyBlurIssue> issues,
}) {
  final window = _resolveTimeWindow(
    region: region,
    durationMs: request.durationMs,
  );
  if (window == null) {
    final inverted = region.endMs < region.startMs;
    if (inverted) {
      issues.add(
        PrivacyBlurIssue(
          code: PrivacyBlurIssueCode.timeWindowInverted,
          severity: PrivacyBlurIssueSeverity.warning,
          message:
              'Region "${region.id}" time window was inverted '
              '(${region.startMs}ms..${region.endMs}ms) and swapped.',
          regionId: region.id,
          details: <String, Object?>{
            'endMs': region.endMs,
            'startMs': region.startMs,
          },
        ),
      );
    }
    issues.add(
      PrivacyBlurIssue(
        code: PrivacyBlurIssueCode.timeWindowDroppedEmpty,
        severity: PrivacyBlurIssueSeverity.warning,
        message:
            'Region "${region.id}" time window is empty after clamping '
            'to 0..${request.durationMs}ms and was dropped.',
        regionId: region.id,
        details: <String, Object?>{
          'durationMs': request.durationMs,
          'endMs': region.endMs,
          'startMs': region.startMs,
        },
      ),
    );
    return null;
  }
  if (window.inverted) {
    issues.add(
      PrivacyBlurIssue(
        code: PrivacyBlurIssueCode.timeWindowInverted,
        severity: PrivacyBlurIssueSeverity.warning,
        message:
            'Region "${region.id}" time window was inverted '
            '(${region.startMs}ms..${region.endMs}ms) and swapped.',
        regionId: region.id,
        details: <String, Object?>{
          'endMs': region.endMs,
          'startMs': region.startMs,
        },
      ),
    );
  }
  if (window.clamped) {
    issues.add(
      PrivacyBlurIssue(
        code: PrivacyBlurIssueCode.timeWindowClamped,
        severity: PrivacyBlurIssueSeverity.warning,
        message:
            'Region "${region.id}" time window was clamped to '
            '${window.startMs}..${window.endMs}ms.',
        regionId: region.id,
        details: <String, Object?>{
          'clampedEndMs': window.endMs,
          'clampedStartMs': window.startMs,
          'endMs': region.endMs,
          'startMs': region.startMs,
        },
      ),
    );
  }

  final box = _resolvePixelBox(
    region: region,
    frameWidth: request.width,
    frameHeight: request.height,
  );
  if (box == null) {
    if (_isInvertedRect(region.rect)) {
      issues.add(
        PrivacyBlurIssue(
          code: PrivacyBlurIssueCode.regionInverted,
          severity: PrivacyBlurIssueSeverity.warning,
          message:
              'Region "${region.id}" rectangle had a negative size and '
              'was normalized before clamping.',
          regionId: region.id,
          details: <String, Object?>{'rect': region.rect.toJson()},
        ),
      );
    }
    issues.add(
      PrivacyBlurIssue(
        code: PrivacyBlurIssueCode.regionDroppedEmpty,
        severity: PrivacyBlurIssueSeverity.warning,
        message:
            'Region "${region.id}" rectangle is empty after clamping '
            'to the ${request.width}x${request.height} frame and was '
            'dropped. Applied sizes are never negative.',
        regionId: region.id,
        details: <String, Object?>{
          'coordinateSpace': region.coordinateSpace.toJson(),
          'frameHeight': request.height,
          'frameWidth': request.width,
          'rect': region.rect.toJson(),
        },
      ),
    );
    return null;
  }
  if (box.inverted) {
    issues.add(
      PrivacyBlurIssue(
        code: PrivacyBlurIssueCode.regionInverted,
        severity: PrivacyBlurIssueSeverity.warning,
        message:
            'Region "${region.id}" rectangle had a negative size and '
            'was normalized before clamping.',
        regionId: region.id,
        details: <String, Object?>{'rect': region.rect.toJson()},
      ),
    );
  }
  if (box.clamped) {
    issues.add(
      PrivacyBlurIssue(
        code: PrivacyBlurIssueCode.regionClamped,
        severity: PrivacyBlurIssueSeverity.warning,
        message:
            'Region "${region.id}" rectangle was clamped to '
            '${box.x},${box.y} ${box.width}x${box.height} inside the '
            '${request.width}x${request.height} frame.',
        regionId: region.id,
        details: <String, Object?>{
          'clampedHeight': box.height,
          'clampedWidth': box.width,
          'clampedX': box.x,
          'clampedY': box.y,
          'coordinateSpace': region.coordinateSpace.toJson(),
          'rect': region.rect.toJson(),
        },
      ),
    );
  }

  var radius = config.boxblurRadius;
  var block = config.mosaicBlockSize;
  var clampedEffect = false;
  if (config.effectKind == PrivacyBlurEffectKind.boxblur) {
    final maxRadius = _maxBoxblurRadius(box.width, box.height);
    if (maxRadius <= 0) {
      issues.add(
        PrivacyBlurIssue(
          code: PrivacyBlurIssueCode.regionDroppedEmpty,
          severity: PrivacyBlurIssueSeverity.warning,
          message:
              'Region "${region.id}" is ${box.width}x${box.height}, '
              'too small for a non-zero boxblur radius, and was dropped.',
          regionId: region.id,
          details: <String, Object?>{
            'height': box.height,
            'maxRadius': maxRadius,
            'width': box.width,
          },
        ),
      );
      return null;
    }
    if (radius > maxRadius) {
      issues.add(
        PrivacyBlurIssue(
          code: PrivacyBlurIssueCode.boxblurRadiusClamped,
          severity: PrivacyBlurIssueSeverity.warning,
          message:
              'Region "${region.id}" boxblur radius $radius was '
              'clamped to $maxRadius (min(w,h)/2).',
          regionId: region.id,
          details: <String, Object?>{
            'configuredRadius': radius,
            'height': box.height,
            'maxRadius': maxRadius,
            'width': box.width,
          },
        ),
      );
      radius = maxRadius;
      clampedEffect = true;
    }
  } else if (config.effectKind == PrivacyBlurEffectKind.mosaic) {
    final maxBlock = math.min(box.width, box.height);
    if (block > maxBlock) {
      issues.add(
        PrivacyBlurIssue(
          code: PrivacyBlurIssueCode.mosaicBlockClamped,
          severity: PrivacyBlurIssueSeverity.warning,
          message:
              'Region "${region.id}" mosaic block $block was clamped '
              'to $maxBlock so it fits the rectangle.',
          regionId: region.id,
          details: <String, Object?>{
            'configuredBlockSize': block,
            'height': box.height,
            'maxBlockSize': maxBlock,
            'width': box.width,
          },
        ),
      );
      block = maxBlock;
      clampedEffect = true;
    }
  }

  final enableExpr =
      "between(t,${formatSecondsFromMs(window.startMs)},"
      "${formatSecondsFromMs(window.endMs)})";
  final coverFilter = _coverFilter(
    config: config,
    box: box,
    radius: radius,
    block: block,
  );
  return PlannedPrivacyBlurRegion(
    id: region.id,
    x: box.x,
    y: box.y,
    width: box.width,
    height: box.height,
    startMs: window.startMs,
    endMs: window.endMs,
    clampedGeometry: box.clamped || box.inverted,
    clampedTime: window.clamped || window.inverted,
    clampedEffect: clampedEffect,
    boxblurRadius: radius,
    boxblurPower: config.boxblurPower,
    mosaicBlockSize: block,
    coverFilter: coverFilter,
    enableExpr: enableExpr,
  );
}

bool _isInvertedRect(PrivacyBlurRect rect) =>
    rect.width < 0.0 || rect.height < 0.0;

/// FFmpeg 7.1.5 `boxblur` rejects a radius when
/// `2 * radius > min(w, h)`, so the inclusive maximum is
/// `min(w, h) ~/ 2`.
int _maxBoxblurRadius(int width, int height) {
  final minEdge = math.min(width, height);
  if (minEdge <= 0) return 0;
  return minEdge ~/ 2;
}

_TimeWindow? _resolveTimeWindow({
  required PrivacyBlurRegion region,
  required int durationMs,
}) {
  var start = region.startMs;
  var end = region.endMs;
  final inverted = end < start;
  if (inverted) {
    final tmp = start;
    start = end;
    end = tmp;
  }
  final clampedStart = start < 0
      ? 0
      : (start > durationMs ? durationMs : start);
  final clampedEnd = end < 0 ? 0 : (end > durationMs ? durationMs : end);
  if (clampedEnd <= clampedStart) return null;
  final clamped = clampedStart != start || clampedEnd != end;
  return _TimeWindow(
    startMs: clampedStart,
    endMs: clampedEnd,
    clamped: clamped,
    inverted: inverted,
  );
}

_PixelBox? _resolvePixelBox({
  required PrivacyBlurRegion region,
  required int frameWidth,
  required int frameHeight,
}) {
  final rect = region.rect;
  late double left;
  late double top;
  late double right;
  late double bottom;
  if (region.coordinateSpace == PrivacyBlurCoordinateSpace.normalized) {
    left = rect.x * frameWidth;
    top = rect.y * frameHeight;
    right = rect.right * frameWidth;
    bottom = rect.bottom * frameHeight;
  } else {
    left = rect.x;
    top = rect.y;
    right = rect.right;
    bottom = rect.bottom;
  }
  final inverted = right < left || bottom < top;
  if (right < left) {
    final tmp = left;
    left = right;
    right = tmp;
  }
  if (bottom < top) {
    final tmp = top;
    top = bottom;
    bottom = tmp;
  }

  final clampedLeft = _clampDouble(left, 0.0, frameWidth.toDouble());
  final clampedTop = _clampDouble(top, 0.0, frameHeight.toDouble());
  final clampedRight = _clampDouble(right, 0.0, frameWidth.toDouble());
  final clampedBottom = _clampDouble(bottom, 0.0, frameHeight.toDouble());

  // Round edges (not floor/ceil) so exact fractions such as 80/640
  // survive a 8-decimal canonical double without expanding by a
  // pixel. Out-of-bounds values are clamped afterwards.
  var x = clampedLeft.round();
  var y = clampedTop.round();
  var x1 = clampedRight.round();
  var y1 = clampedBottom.round();
  if (x < 0) x = 0;
  if (y < 0) y = 0;
  if (x > frameWidth) x = frameWidth;
  if (y > frameHeight) y = frameHeight;
  if (x1 < 0) x1 = 0;
  if (y1 < 0) y1 = 0;
  if (x1 > frameWidth) x1 = frameWidth;
  if (y1 > frameHeight) y1 = frameHeight;
  final width = x1 - x;
  final height = y1 - y;
  if (width <= 0 || height <= 0) return null;

  final geometryChanged =
      x.toDouble() != left ||
      y.toDouble() != top ||
      x1.toDouble() != right ||
      y1.toDouble() != bottom;
  return _PixelBox(
    x: x,
    y: y,
    width: width,
    height: height,
    clamped: geometryChanged,
    inverted: inverted,
  );
}

double _clampDouble(double value, double min, double max) {
  if (value < min) return min;
  if (value > max) return max;
  return value;
}

String _coverFilter({
  required PrivacyBlurConfig config,
  required _PixelBox box,
  required int radius,
  required int block,
}) {
  final crop = 'crop=${box.width}:${box.height}:${box.x}:${box.y}';
  switch (config.effectKind) {
    case PrivacyBlurEffectKind.boxblur:
      return '$crop,boxblur=lr=$radius:lp=${config.boxblurPower}'
          ':cr=$radius:cp=${config.boxblurPower}';
    case PrivacyBlurEffectKind.mosaic:
      // Commas inside the geq expressions are escaped for the
      // filtergraph parser. interpolation=nearest is verified on
      // FFmpeg 7.1.5 `geq`.
      final expr = "trunc(X/$block)*$block\\,trunc(Y/$block)*$block";
      return '$crop,geq=r=\'r($expr)\':g=\'g($expr)\':'
          'b=\'b($expr)\':interpolation=nearest';
    case PrivacyBlurEffectKind.solidBar:
      return '$crop,geq=r=${config.barRed}:g=${config.barGreen}'
          ':b=${config.barBlue}:interpolation=nearest';
  }
}

_CompiledGraph _compileGraph({
  required PrivacyBlurRequest request,
  required PrivacyBlurConfig config,
  required List<PlannedPrivacyBlurRegion> applied,
}) {
  final chunks = <String>[];
  final names = <String>[];
  void addName(String name) {
    if (!names.contains(name)) names.add(name);
  }

  // Keep the main branch in the source format so that disabled
  // overlays (outside each region's time window) do not force a
  // full-frame working-format round-trip. Only the cropped cover
  // branch is converted to gbrp.
  final splitCount = applied.length + 1;
  chunks.add('[0:v]split=$splitCount[pb_base]');
  addName('split');
  for (var i = 0; i < applied.length; i++) {
    chunks.add('[pb_s$i]');
  }
  for (var i = 0; i < applied.length; i++) {
    final region = applied[i];
    chunks.add(
      ';[pb_s$i]format=$privacyBlurWorkingPixelFormat,'
      '${region.coverFilter}[pb_b$i]',
    );
    addName('format');
    addName('crop');
    switch (config.effectKind) {
      case PrivacyBlurEffectKind.boxblur:
        addName('boxblur');
      case PrivacyBlurEffectKind.mosaic:
      case PrivacyBlurEffectKind.solidBar:
        addName('geq');
    }
  }

  var current = 'pb_base';
  for (var i = 0; i < applied.length; i++) {
    final region = applied[i];
    final next = i == applied.length - 1 ? 'pb_preout' : 'pb_o$i';
    chunks.add(
      ';[$current][pb_b$i]overlay=x=${region.x}:y=${region.y}'
      ":enable='${region.enableExpr}':format=auto[$next]",
    );
    addName('overlay');
    current = next;
  }
  chunks.add(';[$current]format=${request.outputPixelFormat}[vout]');
  addName('format');
  return _CompiledGraph(filterGraph: chunks.join(), filterNames: names);
}
