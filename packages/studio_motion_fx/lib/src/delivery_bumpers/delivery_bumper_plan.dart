/// Compiled delivery-bumper plan, canonical JSON and Markdown.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'delivery_bumper_color.dart';
import 'delivery_bumper_enums.dart';
import 'delivery_bumper_exceptions.dart';
import 'delivery_bumper_json.dart';
import 'delivery_bumper_request.dart';

/// Schema version written into [DeliveryBumperPlan] JSON.
const int deliveryBumperPlanSchemaVersion = 1;

/// Axis-aligned rectangle in output pixels, plus normalized fractions
/// of the frame. Web-safe: no `dart:io`.
final class DeliveryBumperRect {
  /// Creates a rectangle after validating non-negative origin and
  /// positive size.
  factory DeliveryBumperRect({
    required int x,
    required int y,
    required int width,
    required int height,
    required int frameWidth,
    required int frameHeight,
  }) {
    requireNonNegativeInt(x, 'x');
    requireNonNegativeInt(y, 'y');
    requirePositiveInt(width, 'width');
    requirePositiveInt(height, 'height');
    requirePositiveInt(frameWidth, 'frameWidth');
    requirePositiveInt(frameHeight, 'frameHeight');
    if (x + width > frameWidth || y + height > frameHeight) {
      throw DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'rect ($x,$y ${width}x$height) overflows frame '
        '${frameWidth}x$frameHeight',
      );
    }
    return DeliveryBumperRect._(
      x: x,
      y: y,
      width: width,
      height: height,
      frameWidth: frameWidth,
      frameHeight: frameHeight,
      left: canonicalDouble(x / frameWidth, 'left'),
      top: canonicalDouble(y / frameHeight, 'top'),
      normalizedWidth: canonicalDouble(width / frameWidth, 'normalizedWidth'),
      normalizedHeight: canonicalDouble(
        height / frameHeight,
        'normalizedHeight',
      ),
    );
  }

  const DeliveryBumperRect._({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.frameWidth,
    required this.frameHeight,
    required this.left,
    required this.top,
    required this.normalizedWidth,
    required this.normalizedHeight,
  });

  /// Left edge in pixels.
  final int x;

  /// Top edge in pixels.
  final int y;

  /// Width in pixels.
  final int width;

  /// Height in pixels.
  final int height;

  /// Frame width used to derive the normalized edges.
  final int frameWidth;

  /// Frame height used to derive the normalized edges.
  final int frameHeight;

  /// [x] / [frameWidth].
  final double left;

  /// [y] / [frameHeight].
  final double top;

  /// [width] / [frameWidth].
  final double normalizedWidth;

  /// [height] / [frameHeight].
  final double normalizedHeight;

  /// Exclusive right edge in pixels.
  int get right => x + width;

  /// Exclusive bottom edge in pixels.
  int get bottom => y + height;

  /// Whether this rectangle lies entirely inside [bounds] (inclusive
  /// of [bounds] edges).
  bool isInside(DeliveryBumperRect bounds) {
    return x >= bounds.x &&
        y >= bounds.y &&
        right <= bounds.right &&
        bottom <= bounds.bottom;
  }

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'frameHeight': frameHeight,
    'frameWidth': frameWidth,
    'height': height,
    'left': left,
    'normalizedHeight': normalizedHeight,
    'normalizedWidth': normalizedWidth,
    'top': top,
    'width': width,
    'x': x,
    'y': y,
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a rectangle from JSON.
  factory DeliveryBumperRect.fromJson(Object? json, [String name = 'rect']) {
    final object = requireObject(json, name);
    return DeliveryBumperRect(
      x: requireInt(requireField(object, 'x'), '$name.x'),
      y: requireInt(requireField(object, 'y'), '$name.y'),
      width: requireInt(requireField(object, 'width'), '$name.width'),
      height: requireInt(requireField(object, 'height'), '$name.height'),
      frameWidth: requireInt(
        requireField(object, 'frameWidth'),
        '$name.frameWidth',
      ),
      frameHeight: requireInt(
        requireField(object, 'frameHeight'),
        '$name.frameHeight',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DeliveryBumperRect &&
      other.x == x &&
      other.y == y &&
      other.width == width &&
      other.height == height &&
      other.frameWidth == frameWidth &&
      other.frameHeight == frameHeight;

  @override
  int get hashCode => Object.hash(x, y, width, height, frameWidth, frameHeight);
}

/// A single typographic line laid out inside a segment plate.
final class DeliveryBumperTextLine {
  /// Creates a text line after validating [role], [text] and [fontSize].
  factory DeliveryBumperTextLine({
    required String role,
    required String text,
    required DeliveryBumperRect box,
    required DeliveryBumperRgb color,
    required int fontSize,
  }) {
    final trimmedRole = role.trim();
    if (trimmedRole.isEmpty) {
      throw const DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'role must be a non-empty string',
      );
    }
    final trimmedText = text.trim();
    if (trimmedText.isEmpty) {
      throw const DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'text must be a non-empty string',
      );
    }
    requireIntRange(fontSize, 'fontSize', 1, 512);
    return DeliveryBumperTextLine._(
      role: trimmedRole,
      text: trimmedText,
      box: box,
      color: color,
      fontSize: fontSize,
    );
  }

  const DeliveryBumperTextLine._({
    required this.role,
    required this.text,
    required this.box,
    required this.color,
    required this.fontSize,
  });

  /// Stable line role (`title`, `version`, `date`, `scene`, `take`,
  /// `production`, `tagline`, `speaker_name`, `speaker_title`, `label`).
  final String role;

  /// Glyphs to draw.
  final String text;

  /// Layout box (already inside the safe area).
  final DeliveryBumperRect box;

  /// Type color.
  final DeliveryBumperRgb color;

  /// Nominal font size in pixels.
  final int fontSize;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'box': box.toJson(),
    'color': color.toJson(),
    'fontSize': fontSize,
    'role': role,
    'text': text,
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a text line from JSON.
  factory DeliveryBumperTextLine.fromJson(
    Object? json, [
    String name = 'line',
  ]) {
    final object = requireObject(json, name);
    return DeliveryBumperTextLine(
      role: requireNonEmptyString(requireField(object, 'role'), '$name.role'),
      text: requireNonEmptyString(requireField(object, 'text'), '$name.text'),
      box: DeliveryBumperRect.fromJson(requireField(object, 'box'), '$name.box'),
      color: DeliveryBumperRgb.fromJson(
        requireField(object, 'color'),
        '$name.color',
      ),
      fontSize: requireInt(requireField(object, 'fontSize'), '$name.fontSize'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DeliveryBumperTextLine &&
      other.role == role &&
      other.text == text &&
      other.box == box &&
      other.color == color &&
      other.fontSize == fontSize;

  @override
  int get hashCode => Object.hash(role, text, box, color, fontSize);
}

/// One timed packaging layer: open bumper, lower third or end card.
///
/// [startMs] / [endMs] are the full enable window (half-open,
/// `[startMs, endMs)`), and may include a short fade margin.
/// [visibleStartMs] / [visibleEndMs] are the body-visible window
/// (also half-open). For `podcast_video` lower thirds the body
/// window equals the speaker appearance window. Web-safe: no
/// `dart:io`.
final class DeliveryBumperSegment {
  /// Creates a segment after validating timings and identifiers.
  factory DeliveryBumperSegment({
    required String id,
    required DeliveryBumperLayerRole role,
    required int startMs,
    required int endMs,
    required int visibleStartMs,
    required int visibleEndMs,
    String? speakerId,
    required DeliveryBumperRect plate,
    required DeliveryBumperRgb plateColor,
    DeliveryBumperRect? accentBar,
    DeliveryBumperRgb? accentColor,
    required List<DeliveryBumperTextLine> lines,
  }) {
    final trimmedId = id.trim();
    if (trimmedId.isEmpty) {
      throw const DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    final start = requireNonNegativeInt(startMs, 'startMs');
    final end = requirePositiveInt(endMs, 'endMs');
    if (end <= start) {
      throw DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'endMs must be > startMs, got start=$start end=$end',
      );
    }
    final visibleStart = requireNonNegativeInt(visibleStartMs, 'visibleStartMs');
    final visibleEnd = requirePositiveInt(visibleEndMs, 'visibleEndMs');
    if (visibleEnd <= visibleStart) {
      throw DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'visibleEndMs must be > visibleStartMs, got start=$visibleStart '
        'end=$visibleEnd',
      );
    }
    if (visibleStart < start || visibleEnd > end) {
      throw const DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'visible window must lie inside [startMs, endMs]',
      );
    }
    final trimmedSpeaker = speakerId?.trim();
    if (role == DeliveryBumperLayerRole.lowerThird &&
        (trimmedSpeaker == null || trimmedSpeaker.isEmpty)) {
      throw const DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'speakerId is required for a lower-third segment',
      );
    }
    if (accentBar != null && accentColor == null) {
      throw const DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'accentColor is required when accentBar is set',
      );
    }
    return DeliveryBumperSegment._(
      id: trimmedId,
      role: role,
      startMs: start,
      endMs: end,
      durationMs: end - start,
      visibleStartMs: visibleStart,
      visibleEndMs: visibleEnd,
      speakerId: (trimmedSpeaker == null || trimmedSpeaker.isEmpty)
          ? null
          : trimmedSpeaker,
      plate: plate,
      plateColor: plateColor,
      accentBar: accentBar,
      accentColor: accentColor,
      lines: unmodifiableList(lines),
    );
  }

  const DeliveryBumperSegment._({
    required this.id,
    required this.role,
    required this.startMs,
    required this.endMs,
    required this.durationMs,
    required this.visibleStartMs,
    required this.visibleEndMs,
    required this.speakerId,
    required this.plate,
    required this.plateColor,
    required this.accentBar,
    required this.accentColor,
    required this.lines,
  });

  /// Stable segment id (`open_bumper`, `end_card`, `lower_third_<id>`).
  final String id;

  /// Layer role.
  final DeliveryBumperLayerRole role;

  /// Inclusive enable-window start, in milliseconds (may include fade-in).
  final int startMs;

  /// Exclusive enable-window end, in milliseconds (may include fade-out).
  final int endMs;

  /// [endMs] − [startMs].
  final int durationMs;

  /// Inclusive body-visible start. For podcast lower thirds this equals
  /// the speaker appearance start.
  final int visibleStartMs;

  /// Exclusive body-visible end. For podcast lower thirds this equals
  /// the speaker appearance end.
  final int visibleEndMs;

  /// Speaker id for a lower third; otherwise `null`.
  final String? speakerId;

  /// Color plate rectangle (inside the safe area).
  final DeliveryBumperRect plate;

  /// Plate fill color.
  final DeliveryBumperRgb plateColor;

  /// Optional accent bar rectangle.
  final DeliveryBumperRect? accentBar;

  /// Accent bar color; non-null iff [accentBar] is non-null.
  final DeliveryBumperRgb? accentColor;

  /// Typographic lines drawn inside [plate].
  final List<DeliveryBumperTextLine> lines;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'accentBar': accentBar?.toJson(),
    'accentColor': accentColor?.toJson(),
    'durationMs': durationMs,
    'endMs': endMs,
    'id': id,
    'lines': [for (final line in lines) line.toJson()],
    'plate': plate.toJson(),
    'plateColor': plateColor.toJson(),
    'role': role.id,
    'speakerId': speakerId,
    'startMs': startMs,
    'visibleEndMs': visibleEndMs,
    'visibleStartMs': visibleStartMs,
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a segment from JSON.
  factory DeliveryBumperSegment.fromJson(
    Object? json, [
    String name = 'segment',
  ]) {
    final object = requireObject(json, name);
    final rawLines = requireList(requireField(object, 'lines'), '$name.lines');
    final rawAccentBar = optionalField(object, 'accentBar');
    final rawAccentColor = optionalField(object, 'accentColor');
    final rawSpeaker = optionalField(object, 'speakerId');
    return DeliveryBumperSegment(
      id: requireNonEmptyString(requireField(object, 'id'), '$name.id'),
      role: DeliveryBumperLayerRole.fromId(
        requireNonEmptyString(requireField(object, 'role'), '$name.role'),
      ),
      startMs: requireInt(requireField(object, 'startMs'), '$name.startMs'),
      endMs: requireInt(requireField(object, 'endMs'), '$name.endMs'),
      visibleStartMs: requireInt(
        requireField(object, 'visibleStartMs'),
        '$name.visibleStartMs',
      ),
      visibleEndMs: requireInt(
        requireField(object, 'visibleEndMs'),
        '$name.visibleEndMs',
      ),
      speakerId: rawSpeaker == null
          ? null
          : requireString(rawSpeaker, '$name.speakerId'),
      plate: DeliveryBumperRect.fromJson(
        requireField(object, 'plate'),
        '$name.plate',
      ),
      plateColor: DeliveryBumperRgb.fromJson(
        requireField(object, 'plateColor'),
        '$name.plateColor',
      ),
      accentBar: rawAccentBar == null
          ? null
          : DeliveryBumperRect.fromJson(rawAccentBar, '$name.accentBar'),
      accentColor: rawAccentColor == null
          ? null
          : DeliveryBumperRgb.fromJson(rawAccentColor, '$name.accentColor'),
      lines: [
        for (var i = 0; i < rawLines.length; i++)
          DeliveryBumperTextLine.fromJson(rawLines[i], '$name.lines[$i]'),
      ],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DeliveryBumperSegment &&
      other.id == id &&
      other.role == role &&
      other.startMs == startMs &&
      other.endMs == endMs &&
      other.durationMs == durationMs &&
      other.visibleStartMs == visibleStartMs &&
      other.visibleEndMs == visibleEndMs &&
      other.speakerId == speakerId &&
      other.plate == plate &&
      other.plateColor == plateColor &&
      other.accentBar == accentBar &&
      other.accentColor == accentColor &&
      listEquals(other.lines, lines);

  @override
  int get hashCode => Object.hash(
    id,
    role,
    startMs,
    endMs,
    durationMs,
    visibleStartMs,
    visibleEndMs,
    speakerId,
    plate,
    plateColor,
    accentBar,
    accentColor,
    Object.hashAll(lines),
  );
}

/// Deterministic delivery-bumper packaging plan.
///
/// Holds the timed segment list, preview and export FFmpeg graphs,
/// a companion ASS document, and a byte-stable Markdown rundown.
/// Web-safe: no `dart:io`.
final class DeliveryBumperPlan {
  /// Creates a plan after validating that graph strings are non-empty
  /// and the safe-zone rectangle sits inside the frame.
  factory DeliveryBumperPlan({
    required DeliveryBumperRequest request,
    required List<DeliveryBumperSegment> segments,
    required DeliveryBumperRect safeZone,
    required String filterGraph,
    required String exportFilterGraph,
    required String previewFilterGraph,
    required String assDocument,
    required String outputPixelFormat,
    required String exportPixelFormat,
    required String previewPixelFormat,
    required List<String> warnings,
  }) {
    _requireGraph(filterGraph, 'filterGraph');
    _requireGraph(exportFilterGraph, 'exportFilterGraph');
    _requireGraph(previewFilterGraph, 'previewFilterGraph');
    final ass = _requireToken(assDocument, 'assDocument');
    if (!ass.contains('[Script Info]') || !ass.contains('[Events]')) {
      throw const DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'assDocument must contain [Script Info] and [Events]',
      );
    }
    final outputFormat = _requireToken(outputPixelFormat, 'outputPixelFormat');
    final exportFormat = _requireToken(exportPixelFormat, 'exportPixelFormat');
    final previewFormat = _requireToken(
      previewPixelFormat,
      'previewPixelFormat',
    );
    return DeliveryBumperPlan._(
      request: request,
      segments: unmodifiableList(segments),
      safeZone: safeZone,
      filterGraph: filterGraph,
      exportFilterGraph: exportFilterGraph,
      previewFilterGraph: previewFilterGraph,
      assDocument: ass,
      outputPixelFormat: outputFormat,
      exportPixelFormat: exportFormat,
      previewPixelFormat: previewFormat,
      warnings: unmodifiableList(warnings),
    );
  }

  const DeliveryBumperPlan._({
    required this.request,
    required this.segments,
    required this.safeZone,
    required this.filterGraph,
    required this.exportFilterGraph,
    required this.previewFilterGraph,
    required this.assDocument,
    required this.outputPixelFormat,
    required this.exportPixelFormat,
    required this.previewPixelFormat,
    required this.warnings,
  });

  /// Request that produced this plan.
  final DeliveryBumperRequest request;

  /// Timed packaging segments, already in stable sort order.
  final List<DeliveryBumperSegment> segments;

  /// Inclusive safe-area rectangle in output pixels.
  final DeliveryBumperRect safeZone;

  /// Filter graph selected for [DeliveryBumperRequest.intent]. Ends in
  /// `[vout]`.
  final String filterGraph;

  /// Full export graph (`drawbox` / `drawtext`, `yuv420p`). Ends in
  /// `[vout]`.
  final String exportFilterGraph;

  /// Preview graph (`rgb24`, optional safe-zone guide). Ends in
  /// `[vout]`.
  final String previewFilterGraph;

  /// Deterministic ASS document (PlayRes matches the frame, `\fad`
  /// applied when the preset fade is non-zero).
  final String assDocument;

  /// Pixel format of [filterGraph].
  final String outputPixelFormat;

  /// Pixel format of [exportFilterGraph].
  final String exportPixelFormat;

  /// Pixel format of [previewFilterGraph].
  final String previewPixelFormat;

  /// Stable warning messages, already de-duplicated by the planner.
  final List<String> warnings;

  /// Open-bumper segment; never null on a valid plan.
  DeliveryBumperSegment get openBumper => segments.firstWhere(
    (segment) => segment.role == DeliveryBumperLayerRole.openBumper,
  );

  /// End-card segment; never null on a valid plan.
  DeliveryBumperSegment get endCard => segments.firstWhere(
    (segment) => segment.role == DeliveryBumperLayerRole.endCard,
  );

  /// Lower-third segments in stable order.
  List<DeliveryBumperSegment> get lowerThirds => [
    for (final segment in segments)
      if (segment.role == DeliveryBumperLayerRole.lowerThird) segment,
  ];

  /// Canonical JSON object with lexicographic keys and `version: 1`.
  Map<String, dynamic> toJson() => {
    'assDocument': assDocument,
    'exportFilterGraph': exportFilterGraph,
    'exportPixelFormat': exportPixelFormat,
    'filterGraph': filterGraph,
    'outputPixelFormat': outputPixelFormat,
    'previewFilterGraph': previewFilterGraph,
    'previewPixelFormat': previewPixelFormat,
    'request': request.toJson(),
    'safeZone': safeZone.toJson(),
    'segments': [for (final segment in segments) segment.toJson()],
    'version': deliveryBumperPlanSchemaVersion,
    'warnings': warnings,
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a plan from JSON. Unknown [version] values are rejected.
  factory DeliveryBumperPlan.fromJson(Object? json, [String name = 'plan']) {
    final object = requireObject(json, name);
    final version = requireInt(requireField(object, 'version'), '$name.version');
    if (version != deliveryBumperPlanSchemaVersion) {
      throw DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'Unsupported delivery-bumper plan version: $version',
      );
    }
    final rawWarnings = requireList(
      requireField(object, 'warnings'),
      '$name.warnings',
    );
    final rawSegments = requireList(
      requireField(object, 'segments'),
      '$name.segments',
    );
    return DeliveryBumperPlan(
      request: DeliveryBumperRequest.fromJson(
        requireField(object, 'request'),
        '$name.request',
      ),
      segments: [
        for (var i = 0; i < rawSegments.length; i++)
          DeliveryBumperSegment.fromJson(
            rawSegments[i],
            '$name.segments[$i]',
          ),
      ],
      safeZone: DeliveryBumperRect.fromJson(
        requireField(object, 'safeZone'),
        '$name.safeZone',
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
      assDocument: requireNonEmptyString(
        requireField(object, 'assDocument'),
        '$name.assDocument',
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
      warnings: [
        for (var i = 0; i < rawWarnings.length; i++)
          requireString(rawWarnings[i], '$name.warnings[$i]'),
      ],
    );
  }

  /// Byte-deterministic Markdown rundown. Repeated calls are identical.
  String toMarkdown() {
    final preset = request.preset;
    final buffer = StringBuffer();
    buffer.writeln('# Delivery Bumper Plan');
    buffer.writeln();
    buffer.writeln('## Program');
    buffer.writeln();
    buffer.writeln('- Preset: ${preset.nameEn} (`${preset.id}`)');
    buffer.writeln('- Title: ${request.title}');
    buffer.writeln('- Version: ${request.version}');
    buffer.writeln('- Date: ${request.date}');
    if (request.scene != null) {
      buffer.writeln('- Scene: ${request.scene}');
    }
    if (request.take != null) {
      buffer.writeln('- Take: ${request.take}');
    }
    if (request.production != null) {
      buffer.writeln('- Production: ${request.production}');
    }
    buffer.writeln(
      '- Output: ${request.sizeToken} ${request.orientation.id} @ '
      '${formatFilterDouble(request.frameRate)} fps, $outputPixelFormat',
    );
    buffer.writeln('- Duration: ${request.programDurationMs} ms');
    buffer.writeln(
      '- Safe zone: L=${formatFilterDouble(request.safeInsets.left)} '
      'R=${formatFilterDouble(request.safeInsets.right)} '
      'T=${formatFilterDouble(request.safeInsets.top)} '
      'B=${formatFilterDouble(request.safeInsets.bottom)} '
      '(px ${safeZone.x},${safeZone.y} ${safeZone.width}x${safeZone.height})',
    );
    buffer.writeln('- Intent: ${request.intent.id}');
    buffer.writeln('- Font: ${request.brandKit.fontFamily}');
    buffer.writeln();
    buffer.writeln('## Segments');
    buffer.writeln();
    buffer.writeln(
      '| id | role | startMs | endMs | visibleStartMs | '
      'visibleEndMs | text |',
    );
    buffer.writeln('| --- | --- | ---: | ---: | ---: | ---: | --- |');
    for (final segment in segments) {
      final text = [
        for (final line in segment.lines) line.text,
      ].join(' / ');
      buffer.writeln(
        '| ${segment.id} | ${segment.role.id} | ${segment.startMs} | '
        '${segment.endMs} | ${segment.visibleStartMs} | '
        '${segment.visibleEndMs} | $text |',
      );
    }
    buffer.writeln();
    buffer.writeln('## Export filter graph');
    buffer.writeln();
    buffer.writeln('```');
    buffer.writeln(exportFilterGraph);
    buffer.writeln('```');
    buffer.writeln();
    buffer.writeln('## ASS');
    buffer.writeln();
    buffer.writeln('```');
    buffer.writeln(assDocument);
    buffer.writeln('```');
    buffer.writeln();
    buffer.writeln('## Warnings');
    buffer.writeln();
    if (warnings.isEmpty) {
      buffer.writeln('- none');
    } else {
      for (final warning in warnings) {
        buffer.writeln('- $warning');
      }
    }
    return buffer.toString();
  }

  static void _requireGraph(String value, String name) {
    if (value.trim().isEmpty || !value.contains('[vout]')) {
      throw DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        '$name must be a non-empty FFmpeg graph ending in [vout]',
      );
    }
  }

  static String _requireToken(String value, String name) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      throw DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    return trimmed;
  }

  @override
  bool operator ==(Object other) =>
      other is DeliveryBumperPlan &&
      other.request == request &&
      listEquals(other.segments, segments) &&
      other.safeZone == safeZone &&
      other.filterGraph == filterGraph &&
      other.exportFilterGraph == exportFilterGraph &&
      other.previewFilterGraph == previewFilterGraph &&
      other.assDocument == assDocument &&
      other.outputPixelFormat == outputPixelFormat &&
      other.exportPixelFormat == exportPixelFormat &&
      other.previewPixelFormat == previewPixelFormat &&
      listEquals(other.warnings, warnings);

  @override
  int get hashCode => Object.hash(
    request,
    Object.hashAll(segments),
    safeZone,
    filterGraph,
    exportFilterGraph,
    previewFilterGraph,
    assDocument,
    outputPixelFormat,
    exportPixelFormat,
    previewPixelFormat,
    Object.hashAll(warnings),
  );
}
