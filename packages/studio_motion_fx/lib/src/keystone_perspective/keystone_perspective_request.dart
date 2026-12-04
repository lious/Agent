/// Planning request: frame size, rate, duration and four source corners.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'keystone_perspective_enums.dart';
import 'keystone_perspective_exceptions.dart';
import 'keystone_perspective_json.dart';
import 'keystone_perspective_preset.dart';

/// Maximum accepted source frame width or height (8K inclusive).
const int keystonePerspectiveMaxDimension = 7680;

/// Minimum accepted even source frame width or height.
const int keystonePerspectiveMinDimension = 2;

/// Minimum accepted frame rate, in frames per second.
const double keystonePerspectiveMinFrameRate = 0.1;

/// Maximum accepted frame rate, in frames per second.
const double keystonePerspectiveMaxFrameRate = 240.0;

/// Inclusive lower bound for a source duration, in seconds.
const double keystonePerspectiveMinDurationSeconds = 0.001;

/// Inclusive upper bound for a source or output duration, in seconds
/// (24 hours).
const double keystonePerspectiveMaxDurationSeconds = 86400.0;

/// Maximum accepted preview frame index.
const int keystonePerspectiveMaxPreviewFrameIndex = 1000000;

/// Locked FFmpeg `sense=` token. The caller supplies source locations
/// that should land on the output corners.
const String keystonePerspectiveSense = 'source';

/// Locked FFmpeg `eval=` token. Expressions are evaluated once.
const String keystonePerspectiveEval = 'init';

/// Four source corners that should land on the output corners under
/// `sense=source`.
///
/// FFmpeg order is top-left `(x0,y0)`, top-right `(x1,y1)`,
/// bottom-left `(x2,y2)`, bottom-right `(x3,y3)`. The matching output
/// corners are `(0,0)`, `(width,0)`, `(0,height)`, `(width,height)`
/// using the source width / height literals, never `width-1` /
/// `height-1`. Coordinates are finite decimal values inside the
/// dart2js-safe range; `-0.0` is folded to `0.0`. Web-safe: no
/// `dart:io`.
final class KeystoneQuad {
  /// Creates a quad after rejecting non-finite or out-of-range values.
  factory KeystoneQuad({
    required double x0,
    required double y0,
    required double x1,
    required double y1,
    required double x2,
    required double y2,
    required double x3,
    required double y3,
  }) {
    return KeystoneQuad._(
      x0: requireSafeFinite(x0, 'x0'),
      y0: requireSafeFinite(y0, 'y0'),
      x1: requireSafeFinite(x1, 'x1'),
      y1: requireSafeFinite(y1, 'y1'),
      x2: requireSafeFinite(x2, 'x2'),
      y2: requireSafeFinite(y2, 'y2'),
      x3: requireSafeFinite(x3, 'x3'),
      y3: requireSafeFinite(y3, 'y3'),
    );
  }

  const KeystoneQuad._({
    required this.x0,
    required this.y0,
    required this.x1,
    required this.y1,
    required this.x2,
    required this.y2,
    required this.x3,
    required this.y3,
  });

  /// Identity quad for a `[width]×[height]` frame: `(0,0)`,
  /// `(width,0)`, `(0,height)`, `(width,height)`. Uses the source
  /// width / height literals, not `width-1` / `height-1`.
  factory KeystoneQuad.identity({required int width, required int height}) {
    requireIntRange(
      width,
      'width',
      keystonePerspectiveMinDimension,
      keystonePerspectiveMaxDimension,
    );
    requireIntRange(
      height,
      'height',
      keystonePerspectiveMinDimension,
      keystonePerspectiveMaxDimension,
    );
    return KeystoneQuad(
      x0: 0.0,
      y0: 0.0,
      x1: width.toDouble(),
      y1: 0.0,
      x2: 0.0,
      y2: height.toDouble(),
      x3: width.toDouble(),
      y3: height.toDouble(),
    );
  }

  /// Top-left source x (lands on output `(0,0)`).
  final double x0;

  /// Top-left source y.
  final double y0;

  /// Top-right source x (lands on output `(width,0)`).
  final double x1;

  /// Top-right source y.
  final double y1;

  /// Bottom-left source x (lands on output `(0,height)`).
  final double x2;

  /// Bottom-left source y.
  final double y2;

  /// Bottom-right source x (lands on output `(width,height)`).
  final double x3;

  /// Bottom-right source y.
  final double y3;

  /// Whether every coordinate is a whole number.
  bool get isIntegral =>
      x0 == x0.roundToDouble() &&
      y0 == y0.roundToDouble() &&
      x1 == x1.roundToDouble() &&
      y1 == y1.roundToDouble() &&
      x2 == x2.roundToDouble() &&
      y2 == y2.roundToDouble() &&
      x3 == x3.roundToDouble() &&
      y3 == y3.roundToDouble();

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'x0': x0,
    'x1': x1,
    'x2': x2,
    'x3': x3,
    'y0': y0,
    'y1': y1,
    'y2': y2,
    'y3': y3,
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a quad from JSON. All eight coordinates are required.
  factory KeystoneQuad.fromJson(Object? json, [String name = 'corners']) {
    final object = requireObject(json, name);
    return KeystoneQuad(
      x0: requireFinite(requireField(object, 'x0'), '$name.x0'),
      y0: requireFinite(requireField(object, 'y0'), '$name.y0'),
      x1: requireFinite(requireField(object, 'x1'), '$name.x1'),
      y1: requireFinite(requireField(object, 'y1'), '$name.y1'),
      x2: requireFinite(requireField(object, 'x2'), '$name.x2'),
      y2: requireFinite(requireField(object, 'y2'), '$name.y2'),
      x3: requireFinite(requireField(object, 'x3'), '$name.x3'),
      y3: requireFinite(requireField(object, 'y3'), '$name.y3'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is KeystoneQuad &&
      other.x0 == x0 &&
      other.y0 == y0 &&
      other.x1 == x1 &&
      other.y1 == y1 &&
      other.x2 == x2 &&
      other.y2 == y2 &&
      other.x3 == x3 &&
      other.y3 == y3;

  @override
  int get hashCode => Object.hash(x0, y0, x1, y1, x2, y2, x3, y3);
}

/// Scales a documented inset from [keystoneInsetReferenceWidth] onto
/// [frameWidth].
double keystonePerspectiveScaledInset(double documentedPx, int frameWidth) {
  final inset = requireSafeFinite(documentedPx, 'documentedPx');
  requireIntRange(
    frameWidth,
    'frameWidth',
    keystonePerspectiveMinDimension,
    keystonePerspectiveMaxDimension,
  );
  if (inset < 0.0) {
    throw const KeystonePerspectiveException(
      KeystonePerspectiveErrorCode.invalidField,
      'documentedPx must be >= 0',
    );
  }
  return canonicalDouble(
    inset * frameWidth / keystoneInsetReferenceWidth,
    'scaledInset',
  );
}

/// Documented-inset source quad for a `[width]×[height]` frame.
///
/// Horizontal insets are the 640-wide documented amounts, scaled by
/// `width / 640`. Vertical coordinates use the source height literal
/// (not `height-1`) on the bottom edge and `0` on the top edge.
KeystoneQuad keystonePerspectiveInsetQuad({
  required int width,
  required int height,
  required double topInsetPx,
  required double bottomInsetPx,
}) {
  requireIntRange(
    width,
    'width',
    keystonePerspectiveMinDimension,
    keystonePerspectiveMaxDimension,
  );
  requireIntRange(
    height,
    'height',
    keystonePerspectiveMinDimension,
    keystonePerspectiveMaxDimension,
  );
  final top = keystonePerspectiveScaledInset(topInsetPx, width);
  final bottom = keystonePerspectiveScaledInset(bottomInsetPx, width);
  return KeystoneQuad(
    x0: top,
    y0: 0.0,
    x1: canonicalDouble(width - top, 'x1'),
    y1: 0.0,
    x2: bottom,
    y2: height.toDouble(),
    x3: canonicalDouble(width - bottom, 'x3'),
    y3: height.toDouble(),
  );
}

/// Immutable planner input. Web-safe: no `dart:io`.
///
/// Optional [corners] and [interpolation] override the preset when
/// non-null. The request itself only rejects non-finite or unsafe
/// coordinates so a missing / crossed quad can be reported on the
/// plan (empty graph, structured error) rather than thrown.
final class KeystonePerspectiveRequest {
  /// Creates a request after applying geometry and override guard-rails.
  factory KeystonePerspectiveRequest({
    required KeystonePerspectivePreset preset,
    required int width,
    required int height,
    double durationSeconds = 2.0,
    double frameRate = 30.0,
    KeystoneQuad? corners,
    KeystonePerspectiveInterpolation? interpolation,
    KeystonePerspectiveOutputIntent intent =
        KeystonePerspectiveOutputIntent.export,
    bool generatePreviewFrame = false,
    int previewFrameIndex = 0,
  }) {
    return KeystonePerspectiveRequest._(
      preset: preset,
      width: _requireEvenDimension(width, 'width'),
      height: _requireEvenDimension(height, 'height'),
      durationSeconds: requireRange(
        durationSeconds,
        'durationSeconds',
        keystonePerspectiveMinDurationSeconds,
        keystonePerspectiveMaxDurationSeconds,
      ),
      frameRate: requireRange(
        frameRate,
        'frameRate',
        keystonePerspectiveMinFrameRate,
        keystonePerspectiveMaxFrameRate,
      ),
      corners: corners,
      interpolation: interpolation,
      intent: intent,
      generatePreviewFrame: generatePreviewFrame,
      previewFrameIndex: requireIntRange(
        previewFrameIndex,
        'previewFrameIndex',
        0,
        keystonePerspectiveMaxPreviewFrameIndex,
      ),
    );
  }

  const KeystonePerspectiveRequest._({
    required this.preset,
    required this.width,
    required this.height,
    required this.durationSeconds,
    required this.frameRate,
    required this.corners,
    required this.interpolation,
    required this.intent,
    required this.generatePreviewFrame,
    required this.previewFrameIndex,
  });

  /// Selected built-in or custom preset.
  final KeystonePerspectivePreset preset;

  /// Source width in pixels (even). Output width equals the source.
  final int width;

  /// Source height in pixels (even). Output height equals the source.
  final int height;

  /// Source duration in seconds (unchanged by perspective).
  final double durationSeconds;

  /// Source frame rate in frames per second.
  final double frameRate;

  /// Optional caller-supplied source corners. When null the preset
  /// insets are used (unless the preset requires caller corners).
  final KeystoneQuad? corners;

  /// Optional interpolation override. When null the preset is used.
  final KeystonePerspectiveInterpolation? interpolation;

  /// Whether [KeystonePerspectivePlan.filterGraph] is export or preview.
  final KeystonePerspectiveOutputIntent intent;

  /// When true and [intent] is preview, emit a single `select` frame.
  final bool generatePreviewFrame;

  /// Zero-based frame index for [generatePreviewFrame].
  final int previewFrameIndex;

  /// `widthxheight` token for logs and Markdown.
  String get sizeToken => '${width}x$height';

  /// Effective interpolation before planning.
  KeystonePerspectiveInterpolation get requestedInterpolation =>
      interpolation ?? preset.interpolation;

  /// Corners the planner will try to apply: the override, otherwise
  /// the documented-inset quad when the preset has insets, otherwise
  /// `null` (insufficient spec).
  KeystoneQuad? get requestedCorners {
    if (corners != null) {
      return corners;
    }
    if (preset.hasDocumentedInsets) {
      return keystonePerspectiveInsetQuad(
        width: width,
        height: height,
        topInsetPx: preset.topInsetPx,
        bottomInsetPx: preset.bottomInsetPx,
      );
    }
    return null;
  }

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'corners': corners?.toJson(),
    'durationSeconds': durationSeconds,
    'frameRate': frameRate,
    'generatePreviewFrame': generatePreviewFrame,
    'height': height,
    'intent': intent.id,
    'interpolation': interpolation?.id,
    'preset': preset.toJson(),
    'previewFrameIndex': previewFrameIndex,
    'width': width,
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a request from JSON.
  factory KeystonePerspectiveRequest.fromJson(
    Object? json, [
    String name = 'request',
  ]) {
    final object = requireObject(json, name);
    final cornersJson = object['corners'];
    final interpolationJson = object['interpolation'];
    return KeystonePerspectiveRequest(
      preset: KeystonePerspectivePreset.fromJson(
        requireField(object, 'preset'),
        '$name.preset',
      ),
      width: requireInt(requireField(object, 'width'), '$name.width'),
      height: requireInt(requireField(object, 'height'), '$name.height'),
      durationSeconds: requireFinite(
        requireField(object, 'durationSeconds'),
        '$name.durationSeconds',
      ),
      frameRate: requireFinite(
        requireField(object, 'frameRate'),
        '$name.frameRate',
      ),
      corners: cornersJson == null
          ? null
          : KeystoneQuad.fromJson(cornersJson, '$name.corners'),
      interpolation: interpolationJson == null
          ? null
          : KeystonePerspectiveInterpolation.fromId(
              requireNonEmptyString(interpolationJson, '$name.interpolation'),
              '$name.interpolation',
            ),
      intent: KeystonePerspectiveOutputIntent.fromId(
        requireNonEmptyString(requireField(object, 'intent'), '$name.intent'),
        '$name.intent',
      ),
      generatePreviewFrame: requireBool(
        requireField(object, 'generatePreviewFrame'),
        '$name.generatePreviewFrame',
      ),
      previewFrameIndex: requireInt(
        requireField(object, 'previewFrameIndex'),
        '$name.previewFrameIndex',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is KeystonePerspectiveRequest &&
      other.preset == preset &&
      other.width == width &&
      other.height == height &&
      other.durationSeconds == durationSeconds &&
      other.frameRate == frameRate &&
      other.corners == corners &&
      other.interpolation == interpolation &&
      other.intent == intent &&
      other.generatePreviewFrame == generatePreviewFrame &&
      other.previewFrameIndex == previewFrameIndex;

  @override
  int get hashCode => Object.hash(
    preset,
    width,
    height,
    durationSeconds,
    frameRate,
    corners,
    interpolation,
    intent,
    generatePreviewFrame,
    previewFrameIndex,
  );
}

/// Rejects a non-even dimension outside `[2, 7680]`.
int _requireEvenDimension(int value, String name) {
  requireIntRange(
    value,
    name,
    keystonePerspectiveMinDimension,
    keystonePerspectiveMaxDimension,
  );
  if (value.isOdd) {
    throw KeystonePerspectiveException(
      KeystonePerspectiveErrorCode.invalidField,
      '$name must be even, got $value',
    );
  }
  return value;
}

/// Stable decimal formatting for corner tokens inside the locked
/// `perspective` expression. Whole numbers are emitted as integers
/// (`16`, not `16.0`); other values use a trimmed fixed-point form.
/// Scientific notation is never used.
String formatKeystoneCoordinate(double value) {
  final finite = requireSafeFinite(value, 'coordinate');
  if (finite == finite.roundToDouble()) {
    return finite.toInt().toString();
  }
  var text = finite.toStringAsFixed(6);
  while (text.contains('.') && text.endsWith('0')) {
    text = text.substring(0, text.length - 1);
  }
  if (text.endsWith('.')) {
    text = text.substring(0, text.length - 1);
  }
  return text;
}

/// Locked `x0=…,y0=…,…` summary used in logs, Markdown and warnings.
String keystonePerspectiveCornerSummary(KeystoneQuad corners) {
  return 'x0=${formatKeystoneCoordinate(corners.x0)},'
      'y0=${formatKeystoneCoordinate(corners.y0)},'
      'x1=${formatKeystoneCoordinate(corners.x1)},'
      'y1=${formatKeystoneCoordinate(corners.y1)},'
      'x2=${formatKeystoneCoordinate(corners.x2)},'
      'y2=${formatKeystoneCoordinate(corners.y2)},'
      'x3=${formatKeystoneCoordinate(corners.x3)},'
      'y3=${formatKeystoneCoordinate(corners.y3)}';
}
