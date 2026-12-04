part of 'caption_burnin.dart';

/// Three typographic states a word can take at a given playhead time.
enum CaptionWordPaintState {
  /// The playhead is still before [CaptionWordCue.startMs].
  unread,

  /// The playhead is inside the word's `[startMs, endMs)` interval.
  highlight,

  /// The playhead has passed [CaptionWordCue.endMs].
  read,
}

/// Severity of a planner diagnostic.
enum CaptionIssueSeverity { error, warning, info }

/// sRGB 8-bit color used by style presets and the ASS style table.
final class CaptionRgbColor {
  /// Creates a channel-clamped sRGB color. Channels must be in `0..255`.
  CaptionRgbColor(this.r, this.g, this.b) {
    if (r < 0 || r > 255 || g < 0 || g > 255 || b < 0 || b > 255) {
      throw CaptionBurninException(
        CaptionBurninCodes.invalidStructure,
        path: 'color',
        message: 'channel outside 0–255',
      );
    }
  }

  /// Parses `#RRGGBB` or `RRGGBB` (case-insensitive).
  factory CaptionRgbColor.fromHex(String hex) {
    final cleaned = hex.trim().replaceFirst('#', '').replaceFirst('0x', '');
    if (cleaned.length != 6 || !RegExp(r'^[0-9A-Fa-f]{6}$').hasMatch(cleaned)) {
      throw CaptionBurninException(
        CaptionBurninCodes.invalidStructure,
        path: 'color',
        message: 'invalid hex color: $hex',
      );
    }
    final value = int.parse(cleaned, radix: 16);
    return CaptionRgbColor(
      (value >> 16) & 0xff,
      (value >> 8) & 0xff,
      value & 0xff,
    );
  }

  /// Parses a `#RRGGBB` string or a 3-int list.
  factory CaptionRgbColor.fromJson(Object? json, [String path = 'color']) {
    if (json is String) return CaptionRgbColor.fromHex(json);
    final list = _requireList(json, path);
    if (list.length != 3) {
      throw CaptionBurninException(
        CaptionBurninCodes.invalidStructure,
        path: path,
        message: 'expected 3 channels',
      );
    }
    return CaptionRgbColor(
      _requireInt(list[0], '$path[0]'),
      _requireInt(list[1], '$path[1]'),
      _requireInt(list[2], '$path[2]'),
    );
  }

  /// Red channel, 0–255.
  final int r;

  /// Green channel, 0–255.
  final int g;

  /// Blue channel, 0–255.
  final int b;

  /// Lowercase `#rrggbb` form used in canonical JSON.
  String toHex() =>
      '#${r.toRadixString(16).padLeft(2, '0')}'
      '${g.toRadixString(16).padLeft(2, '0')}'
      '${b.toRadixString(16).padLeft(2, '0')}';

  /// ASS `&HAABBGGRR` primary colour with opaque alpha (`00`).
  String toAssColour() {
    String ch(int v) => v.toRadixString(16).padLeft(2, '0').toUpperCase();
    return '&H00${ch(b)}${ch(g)}${ch(r)}';
  }

  /// Canonical JSON is the lowercase hex string.
  String toJson() => toHex();

  @override
  bool operator ==(Object other) =>
      other is CaptionRgbColor && other.r == r && other.g == g && other.b == b;

  @override
  int get hashCode => Object.hash(r, g, b);

  @override
  String toString() => 'CaptionRgbColor(${toHex()})';
}

/// Target output frame in pixels.
final class CaptionFrameSize {
  /// Creates a frame size inside the planner's accepted bounds.
  CaptionFrameSize({required this.width, required this.height}) {
    _validateEdge(width, 'width');
    _validateEdge(height, 'height');
  }

  /// Parses `{width, height}`.
  factory CaptionFrameSize.fromJson(Object? json, [String path = 'frame']) {
    final map = _requireMap(json, path);
    return CaptionFrameSize(
      width: _requireInt(map['width'], '$path.width'),
      height: _requireInt(map['height'], '$path.height'),
    );
  }

  /// Width in pixels.
  final int width;

  /// Height in pixels.
  final int height;

  static void _validateEdge(int value, String name) {
    if (value < captionBurninMinFrameEdge ||
        value > captionBurninMaxFrameEdge) {
      throw CaptionBurninException(
        CaptionBurninCodes.invalidFrame,
        path: name,
        message:
            'must be in $captionBurninMinFrameEdge..$captionBurninMaxFrameEdge, '
            'got $value',
      );
    }
  }

  /// Canonical JSON object with fixed key order.
  Map<String, Object?> toJson() => {'height': height, 'width': width};

  @override
  bool operator ==(Object other) =>
      other is CaptionFrameSize &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(width, height);
}

/// Normalized (0–1) anti-occlusion insets of the *target* frame.
///
/// Values for the TikTok and Reels presets recites
/// `PlatformSafeZoneSpec` (that module is not modified). Landscape
/// YouTube open captions and square audiograms use documented
/// conservative reserves defined alongside the presets.
final class CaptionSafeInsets {
  /// Creates insets that leave a strictly positive safe rectangle.
  CaptionSafeInsets({
    required this.top,
    required this.bottom,
    required this.left,
    required this.right,
  }) {
    for (final entry in {
      'top': top,
      'bottom': bottom,
      'left': left,
      'right': right,
    }.entries) {
      _finite(entry.value, entry.key);
      if (entry.value < 0 || entry.value >= 1) {
        throw CaptionBurninException(
          CaptionBurninCodes.invalidStructure,
          path: entry.key,
          message: 'inset outside [0, 1)',
        );
      }
    }
    if (top + bottom >= 1 || left + right >= 1) {
      throw CaptionBurninException(
        CaptionBurninCodes.invalidStructure,
        path: 'insets',
        message: 'insets leave no safe rectangle',
      );
    }
  }

  /// Parses `{top, bottom, left, right}`.
  factory CaptionSafeInsets.fromJson(
    Object? json, [
    String path = 'safeInsets',
  ]) {
    final map = _requireMap(json, path);
    return CaptionSafeInsets(
      bottom: _requireFinite(map['bottom'], '$path.bottom'),
      left: _requireFinite(map['left'], '$path.left'),
      right: _requireFinite(map['right'], '$path.right'),
      top: _requireFinite(map['top'], '$path.top'),
    );
  }

  /// Top inset as a fraction of frame height.
  final double top;

  /// Bottom inset as a fraction of frame height.
  final double bottom;

  /// Left inset as a fraction of frame width.
  final double left;

  /// Right inset as a fraction of frame width.
  final double right;

  /// Inclusive pixel rectangle `[x, y, width, height]` for [frame].
  CaptionPixelRect pixelRect(CaptionFrameSize frame) {
    final x = (left * frame.width).floor();
    final y = (top * frame.height).floor();
    final rightPx = frame.width - (right * frame.width).floor();
    final bottomPx = frame.height - (bottom * frame.height).floor();
    return CaptionPixelRect(
      x: x,
      y: y,
      width: math.max(0, rightPx - x),
      height: math.max(0, bottomPx - y),
    );
  }

  /// Canonical JSON object with fixed key order.
  Map<String, Object?> toJson() => {
    'bottom': _finite(bottom, 'bottom'),
    'left': _finite(left, 'left'),
    'right': _finite(right, 'right'),
    'top': _finite(top, 'top'),
  };
}

/// Inclusive axis-aligned pixel rectangle.
final class CaptionPixelRect {
  /// Creates a non-negative rectangle. Width/height may be zero.
  CaptionPixelRect({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  }) {
    if (width < 0 || height < 0) {
      throw CaptionBurninException(
        CaptionBurninCodes.invalidStructure,
        path: 'rect',
        message: 'negative size',
      );
    }
  }

  /// Parses `{x, y, width, height}`.
  factory CaptionPixelRect.fromJson(Object? json, [String path = 'rect']) {
    final map = _requireMap(json, path);
    return CaptionPixelRect(
      height: _requireInt(map['height'], '$path.height'),
      width: _requireInt(map['width'], '$path.width'),
      x: _requireInt(map['x'], '$path.x'),
      y: _requireInt(map['y'], '$path.y'),
    );
  }

  /// Left edge, in pixels.
  final int x;

  /// Top edge, in pixels.
  final int y;

  /// Width, in pixels.
  final int width;

  /// Height, in pixels.
  final int height;

  /// Exclusive right edge.
  int get right => x + width;

  /// Exclusive bottom edge.
  int get bottom => y + height;

  /// Horizontal centre, in pixels (may be half-pixel as a double).
  double get centerX => x + width / 2.0;

  /// Vertical centre, in pixels.
  double get centerY => y + height / 2.0;

  /// Whether [other] lies entirely inside this rectangle.
  bool contains(CaptionPixelRect other) =>
      other.x >= x &&
      other.y >= y &&
      other.right <= right &&
      other.bottom <= bottom;

  /// Canonical JSON object with fixed key order.
  Map<String, Object?> toJson() => {
    'height': height,
    'width': width,
    'x': x,
    'y': y,
  };

  @override
  bool operator ==(Object other) =>
      other is CaptionPixelRect &&
      other.x == x &&
      other.y == y &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(x, y, width, height);
}

/// One word-level cue on the timeline.
final class CaptionWordCue {
  /// Creates an immutable word cue. Timing is validated by the planner
  /// so callers can construct raw input before running checks.
  CaptionWordCue({
    required this.text,
    required this.startMs,
    required this.endMs,
    this.lineId,
  });

  /// Parses a cue object. [lineId] may be omitted.
  factory CaptionWordCue.fromJson(Object? json, [String path = 'cue']) {
    final map = _requireMap(json, path);
    return CaptionWordCue(
      endMs: _requireInt(map['endMs'], '$path.endMs'),
      lineId: map.containsKey('lineId') && map['lineId'] != null
          ? _requireString(map['lineId'], '$path.lineId')
          : null,
      startMs: _requireInt(map['startMs'], '$path.startMs'),
      text: _requireString(map['text'], '$path.text'),
    );
  }

  /// Visible word (or short token) text, without wrapping newlines.
  final String text;

  /// Inclusive start of the highlight window, in milliseconds.
  final int startMs;

  /// Exclusive end of the highlight window, in milliseconds.
  final int endMs;

  /// Optional line / cue group id. Cues that share an id stay on the
  /// same rendered line (subject to width wrapping).
  final String? lineId;

  /// Paint state at [timeMs] using half-open `[startMs, endMs)`.
  CaptionWordPaintState stateAt(int timeMs) {
    if (timeMs < startMs) return CaptionWordPaintState.unread;
    if (timeMs < endMs) return CaptionWordPaintState.highlight;
    return CaptionWordPaintState.read;
  }

  /// Canonical JSON object with fixed key order. Null [lineId] is omitted.
  Map<String, Object?> toJson() {
    if (lineId != null) {
      return {
        'endMs': endMs,
        'lineId': lineId,
        'startMs': startMs,
        'text': text,
      };
    }
    return {'endMs': endMs, 'startMs': startMs, 'text': text};
  }
}

/// One word as laid out in the burn-in plan, with a pixel box and colours.
final class CaptionWordLayout {
  /// Creates a laid-out word snapshot.
  CaptionWordLayout({
    required this.index,
    required this.text,
    required this.startMs,
    required this.endMs,
    required this.lineIndex,
    this.lineId,
    required this.box,
    required this.posX,
    required this.posY,
    required this.unreadColor,
    required this.highlightColor,
    required this.readColor,
  });

  /// Parses a layout object from a plan.
  factory CaptionWordLayout.fromJson(Object? json, [String path = 'word']) {
    final map = _requireMap(json, path);
    return CaptionWordLayout(
      box: CaptionPixelRect.fromJson(map['box'], '$path.box'),
      endMs: _requireInt(map['endMs'], '$path.endMs'),
      highlightColor: CaptionRgbColor.fromJson(
        map['highlightColor'],
        '$path.highlightColor',
      ),
      index: _requireInt(map['index'], '$path.index'),
      lineId: map.containsKey('lineId') && map['lineId'] != null
          ? _requireString(map['lineId'], '$path.lineId')
          : null,
      lineIndex: _requireInt(map['lineIndex'], '$path.lineIndex'),
      posX: _requireFinite(map['posX'], '$path.posX'),
      posY: _requireFinite(map['posY'], '$path.posY'),
      readColor: CaptionRgbColor.fromJson(map['readColor'], '$path.readColor'),
      startMs: _requireInt(map['startMs'], '$path.startMs'),
      text: _requireString(map['text'], '$path.text'),
      unreadColor: CaptionRgbColor.fromJson(
        map['unreadColor'],
        '$path.unreadColor',
      ),
    );
  }

  /// Zero-based index in the request cue list (after planner sort? keep
  /// original input order).
  final int index;

  /// Word text.
  final String text;

  /// Inclusive highlight start, in milliseconds.
  final int startMs;

  /// Exclusive highlight end, in milliseconds.
  final int endMs;

  /// Zero-based packed line index in the laid-out block.
  final int lineIndex;

  /// Optional group id copied from the cue.
  final String? lineId;

  /// Conservative pixel bounding box, including outline.
  final CaptionPixelRect box;

  /// ASS `\pos` X (alignment 5 = box centre), in PlayRes pixels.
  final double posX;

  /// ASS `\pos` Y (alignment 5 = box centre), in PlayRes pixels.
  final double posY;

  /// Colour used before [startMs].
  final CaptionRgbColor unreadColor;

  /// Colour used while the word is current.
  final CaptionRgbColor highlightColor;

  /// Colour used after [endMs].
  final CaptionRgbColor readColor;

  /// Paint state at [timeMs].
  CaptionWordPaintState stateAt(int timeMs) {
    if (timeMs < startMs) return CaptionWordPaintState.unread;
    if (timeMs < endMs) return CaptionWordPaintState.highlight;
    return CaptionWordPaintState.read;
  }

  /// Canonical JSON object with fixed key order.
  Map<String, Object?> toJson() {
    final json = <String, Object?>{
      'box': box.toJson(),
      'endMs': endMs,
      'highlightColor': highlightColor.toJson(),
      'index': index,
      if (lineId != null) 'lineId': lineId,
      'lineIndex': lineIndex,
      'posX': _finite(posX, 'posX'),
      'posY': _finite(posY, 'posY'),
      'readColor': readColor.toJson(),
      'startMs': startMs,
      'text': text,
      'unreadColor': unreadColor.toJson(),
    };
    return json;
  }
}

/// One planner diagnostic (validation, overlap, or safe-zone warning).
final class CaptionBurninIssue {
  /// Creates a diagnostic record.
  const CaptionBurninIssue({
    required this.code,
    required this.severity,
    required this.message,
    this.path = '',
  });

  /// Parses a diagnostic object.
  factory CaptionBurninIssue.fromJson(Object? json, [String path = 'issue']) {
    final map = _requireMap(json, path);
    return CaptionBurninIssue(
      code: _requireString(map['code'], '$path.code'),
      message: _requireString(map['message'], '$path.message'),
      path: map.containsKey('path') && map['path'] != null
          ? _requireString(map['path'], '$path.path')
          : '',
      severity: CaptionIssueSeverity.values.byName(
        _requireString(map['severity'], '$path.severity'),
      ),
    );
  }

  /// Stable code from [CaptionBurninCodes].
  final String code;

  /// Issue severity.
  final CaptionIssueSeverity severity;

  /// Human-readable detail.
  final String message;

  /// Optional path to the cue or field.
  final String path;

  /// Canonical JSON object with fixed key order.
  Map<String, Object?> toJson() => {
    'code': code,
    'message': message,
    'path': path,
    'severity': severity.name,
  };
}

/// Input contract for [CaptionBurninPlanner.plan].
final class CaptionBurninRequest {
  /// Creates a burn-in request. [safeInsets] overrides the preset
  /// reserve when non-null.
  CaptionBurninRequest({
    required this.words,
    required this.presetId,
    this.frame,
    this.safeInsets,
  });

  /// Parses a request object.
  factory CaptionBurninRequest.fromJson(
    Object? json, [
    String path = 'request',
  ]) {
    final map = _requireMap(json, path);
    final rawWords = _requireList(map['words'], '$path.words');
    return CaptionBurninRequest(
      frame: map.containsKey('frame') && map['frame'] != null
          ? CaptionFrameSize.fromJson(map['frame'], '$path.frame')
          : null,
      presetId: _requireString(map['presetId'], '$path.presetId'),
      safeInsets: map.containsKey('safeInsets') && map['safeInsets'] != null
          ? CaptionSafeInsets.fromJson(map['safeInsets'], '$path.safeInsets')
          : null,
      words: [
        for (var i = 0; i < rawWords.length; i++)
          CaptionWordCue.fromJson(rawWords[i], '$path.words[$i]'),
      ],
    );
  }

  /// Word-level cues in input order.
  final List<CaptionWordCue> words;

  /// Style preset id (`tiktok_center`, `reels_bottom`, …).
  final String presetId;

  /// Optional output frame; defaults to the preset's reference frame.
  final CaptionFrameSize? frame;

  /// Optional inset override; defaults to the preset's reserved area.
  final CaptionSafeInsets? safeInsets;

  /// Canonical JSON object with fixed key order.
  Map<String, Object?> toJson() => {
    if (frame != null) 'frame': frame!.toJson(),
    'presetId': presetId,
    if (safeInsets != null) 'safeInsets': safeInsets!.toJson(),
    'words': [for (final word in words) word.toJson()],
  };
}

/// Typography snapshot written into a burn-in plan.
final class CaptionTypographySpec {
  /// Creates a typography snapshot.
  const CaptionTypographySpec({
    required this.fontFamily,
    required this.fontSizePx,
    required this.bold,
    required this.outlinePx,
    required this.unreadColor,
    required this.highlightColor,
    required this.readColor,
    required this.outlineColor,
  });

  /// Parses typography from a plan.
  factory CaptionTypographySpec.fromJson(
    Object? json, [
    String path = 'typography',
  ]) {
    final map = _requireMap(json, path);
    return CaptionTypographySpec(
      bold: _requireBool(map['bold'], '$path.bold'),
      fontFamily: _requireString(map['fontFamily'], '$path.fontFamily'),
      fontSizePx: _requireInt(map['fontSizePx'], '$path.fontSizePx'),
      highlightColor: CaptionRgbColor.fromJson(
        map['highlightColor'],
        '$path.highlightColor',
      ),
      outlineColor: CaptionRgbColor.fromJson(
        map['outlineColor'],
        '$path.outlineColor',
      ),
      outlinePx: _requireInt(map['outlinePx'], '$path.outlinePx'),
      readColor: CaptionRgbColor.fromJson(map['readColor'], '$path.readColor'),
      unreadColor: CaptionRgbColor.fromJson(
        map['unreadColor'],
        '$path.unreadColor',
      ),
    );
  }

  /// Font family name written into the ASS style table.
  final String fontFamily;

  /// Font size in PlayRes pixels.
  final int fontSizePx;

  /// Whether the style is bold.
  final bool bold;

  /// Outline (border) width in PlayRes pixels.
  final int outlinePx;

  /// Unread / not-yet-played colour.
  final CaptionRgbColor unreadColor;

  /// Current-word highlight colour.
  final CaptionRgbColor highlightColor;

  /// Already-played colour.
  final CaptionRgbColor readColor;

  /// Outline / border colour.
  final CaptionRgbColor outlineColor;

  /// Canonical JSON object with fixed key order.
  Map<String, Object?> toJson() => {
    'bold': bold,
    'fontFamily': fontFamily,
    'fontSizePx': fontSizePx,
    'highlightColor': highlightColor.toJson(),
    'outlineColor': outlineColor.toJson(),
    'outlinePx': outlinePx,
    'readColor': readColor.toJson(),
    'unreadColor': unreadColor.toJson(),
  };
}

/// Deterministic burn-in plan: layout, colours, ASS document, diagnostics.
final class CaptionBurninPlan {
  /// Creates a plan. Prefer [CaptionBurninPlanner.plan] over calling
  /// this directly.
  CaptionBurninPlan({
    required this.presetId,
    required this.frame,
    required this.safeInsets,
    required this.safeRectPx,
    required this.typography,
    required this.words,
    required this.ass,
    required this.ffmpegFilter,
    required this.issues,
  });

  /// Parses a previously encoded plan and re-validates [canonicalHash].
  factory CaptionBurninPlan.fromJson(Object? json, [String path = 'plan']) {
    final map = _requireMap(json, path);
    final version = _requireInt(map['version'], '$path.version');
    if (version != 1) {
      throw CaptionBurninException(
        CaptionBurninCodes.invalidStructure,
        path: '$path.version',
        message: 'unsupported version: $version',
      );
    }
    final schema = _requireString(map['schema'], '$path.schema');
    if (schema != captionBurninSchemaVersion) {
      throw CaptionBurninException(
        CaptionBurninCodes.invalidStructure,
        path: '$path.schema',
        message: 'unsupported schema: $schema',
      );
    }
    final rawWords = _requireList(map['words'], '$path.words');
    final rawIssues = _requireList(map['issues'], '$path.issues');
    final plan = CaptionBurninPlan(
      ass: _requireString(map['ass'], '$path.ass'),
      ffmpegFilter: _requireString(map['ffmpegFilter'], '$path.ffmpegFilter'),
      frame: CaptionFrameSize.fromJson(map['frame'], '$path.frame'),
      issues: [
        for (var i = 0; i < rawIssues.length; i++)
          CaptionBurninIssue.fromJson(rawIssues[i], '$path.issues[$i]'),
      ],
      presetId: _requireString(map['presetId'], '$path.presetId'),
      safeInsets: CaptionSafeInsets.fromJson(
        map['safeInsets'],
        '$path.safeInsets',
      ),
      safeRectPx: CaptionPixelRect.fromJson(
        map['safeRectPx'],
        '$path.safeRectPx',
      ),
      typography: CaptionTypographySpec.fromJson(
        map['typography'],
        '$path.typography',
      ),
      words: [
        for (var i = 0; i < rawWords.length; i++)
          CaptionWordLayout.fromJson(rawWords[i], '$path.words[$i]'),
      ],
    );
    final expected = _requireString(
      map['canonicalHash'],
      '$path.canonicalHash',
    );
    if (expected != plan.canonicalHash) {
      throw CaptionBurninException(
        CaptionBurninCodes.invalidStructure,
        path: '$path.canonicalHash',
        message: 'hash mismatch',
      );
    }
    return plan;
  }

  /// Preset id used to build this plan.
  final String presetId;

  /// Target frame.
  final CaptionFrameSize frame;

  /// Insets that produced [safeRectPx].
  final CaptionSafeInsets safeInsets;

  /// Safe rectangle in pixels.
  final CaptionPixelRect safeRectPx;

  /// Font / colour snapshot.
  final CaptionTypographySpec typography;

  /// Laid-out words in original input order.
  final List<CaptionWordLayout> words;

  /// Deterministic ASS document (v4.00+).
  final String ass;

  /// FFmpeg `ass=` filter string (file name `captions.ass`).
  final String ffmpegFilter;

  /// Validation and layout diagnostics, stably sorted.
  final List<CaptionBurninIssue> issues;

  /// JSON body without [canonicalHash], used as the hash input.
  Map<String, Object?> toJsonWithoutHash() => {
    'ass': ass,
    'ffmpegFilter': ffmpegFilter,
    'frame': frame.toJson(),
    'issues': [for (final issue in issues) issue.toJson()],
    'presetId': presetId,
    'safeInsets': safeInsets.toJson(),
    'safeRectPx': safeRectPx.toJson(),
    'schema': captionBurninSchemaVersion,
    'typography': typography.toJson(),
    'version': 1,
    'words': [for (final word in words) word.toJson()],
  };

  /// Canonical JSON object with fixed key order, hash last.
  Map<String, Object?> toJson() => {
    ...toJsonWithoutHash(),
    'canonicalHash': canonicalHash,
  };

  /// Compact canonical JSON encoding of [toJson].
  String get canonicalJson => captionCanonicalEncode(toJson());

  /// `sha256:` digest of the canonical encoding of [toJsonWithoutHash].
  String get canonicalHash => captionCanonicalHash(toJsonWithoutHash());

  /// Word paint states at [timeMs], in plan order.
  List<CaptionWordPaintState> statesAt(int timeMs) => [
    for (final word in words) word.stateAt(timeMs),
  ];
}
