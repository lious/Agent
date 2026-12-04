part of 'caption_burnin.dart';

/// Deterministic karaoke / word-highlight open-caption burn-in planner.
///
/// Produces a laid-out [CaptionBurninPlan] and a complete ASS document.
/// The planner is pure Dart and does not touch the filesystem.
final class CaptionBurninPlanner {
  /// Creates a planner. The implementation is stateless.
  const CaptionBurninPlanner();

  /// Builds a deterministic plan for [request].
  ///
  /// Structural problems (empty cues, invalid times, unknown preset,
  /// empty text) throw [CaptionBurninException]. Overlaps and safe-zone
  /// overflows are reported as warnings on the plan; the layout is
  /// clamped into the safe rectangle whenever a word can still fit.
  CaptionBurninPlan plan(CaptionBurninRequest request) {
    final preset = CaptionStylePreset.byId(request.presetId);
    final frame = request.frame ?? preset.referenceFrame;
    final insets = request.safeInsets ?? preset.safeInsets;
    final safeRect = insets.pixelRect(frame);
    final issues = <CaptionBurninIssue>[];

    if (request.words.isEmpty) {
      throw const CaptionBurninException(
        CaptionBurninCodes.emptyCues,
        path: 'words',
        message: 'at least one word cue is required',
      );
    }
    if (request.words.length > captionBurninMaxWordCount) {
      throw CaptionBurninException(
        CaptionBurninCodes.tooManyCues,
        path: 'words',
        message:
            'at most $captionBurninMaxWordCount cues, '
            'got ${request.words.length}',
      );
    }

    for (var i = 0; i < request.words.length; i++) {
      _validateCue(request.words[i], i, issues);
    }

    final typography = _scaleTypography(preset, frame);
    final layouts = _layoutWords(
      cues: request.words,
      frame: frame,
      safeRect: safeRect,
      typography: typography,
      anchor: preset.verticalAnchor,
      issues: issues,
    );
    final ass = _buildAss(frame: frame, typography: typography, words: layouts);
    issues.sort((a, b) {
      final byCode = a.code.compareTo(b.code);
      if (byCode != 0) return byCode;
      final byPath = a.path.compareTo(b.path);
      if (byPath != 0) return byPath;
      return a.message.compareTo(b.message);
    });
    return CaptionBurninPlan(
      ass: ass,
      ffmpegFilter: 'ass=captions.ass',
      frame: frame,
      issues: List<CaptionBurninIssue>.unmodifiable(issues),
      presetId: preset.id,
      safeInsets: insets,
      safeRectPx: safeRect,
      typography: typography,
      words: List<CaptionWordLayout>.unmodifiable(layouts),
    );
  }

  static void _validateCue(
    CaptionWordCue cue,
    int index,
    List<CaptionBurninIssue> issues,
  ) {
    final path = 'words[$index]';
    final trimmed = cue.text.trim();
    if (cue.text.isEmpty || trimmed.isEmpty) {
      throw CaptionBurninException(
        CaptionBurninCodes.emptyText,
        path: path,
        message: 'word text must not be empty',
      );
    }
    if (cue.text.length > captionBurninMaxWordChars) {
      throw CaptionBurninException(
        CaptionBurninCodes.textTooLong,
        path: path,
        message: 'word text exceeds $captionBurninMaxWordChars characters',
      );
    }
    if (cue.startMs < 0 || cue.endMs < 0) {
      throw CaptionBurninException(
        CaptionBurninCodes.negativeTime,
        path: path,
        message:
            'startMs/endMs must be >= 0 (got ${cue.startMs}..${cue.endMs})',
      );
    }
    if (cue.startMs >= cue.endMs) {
      throw CaptionBurninException(
        CaptionBurninCodes.invalidTiming,
        path: path,
        message: 'startMs must be < endMs (got ${cue.startMs}..${cue.endMs})',
      );
    }
    if (cue.endMs - cue.startMs < 10) {
      issues.add(
        CaptionBurninIssue(
          code: CaptionBurninCodes.wordTooShort,
          severity: CaptionIssueSeverity.info,
          path: path,
          message:
              'word duration ${cue.endMs - cue.startMs}ms is shorter than '
              'one ASS centisecond (10ms); the event will be stretched '
              'to 1 cs',
        ),
      );
    }
  }

  static CaptionTypographySpec _scaleTypography(
    CaptionStylePreset preset,
    CaptionFrameSize frame,
  ) {
    final scaleW = frame.width / preset.referenceFrame.width;
    final scaleH = frame.height / preset.referenceFrame.height;
    final scale = math.min(scaleW, scaleH);
    int scaled(int value, int min) {
      final next = (value * scale).round();
      if (next < min) return min;
      if (next > 512) return 512;
      return next;
    }

    return CaptionTypographySpec(
      bold: preset.bold,
      fontFamily: preset.fontFamily,
      fontSizePx: scaled(preset.fontSizePx, 12),
      highlightColor: preset.highlightColor,
      outlineColor: preset.outlineColor,
      outlinePx: scaled(preset.outlinePx, 1),
      readColor: preset.readColor,
      unreadColor: preset.unreadColor,
    );
  }

  static List<CaptionWordLayout> _layoutWords({
    required List<CaptionWordCue> cues,
    required CaptionFrameSize frame,
    required CaptionPixelRect safeRect,
    required CaptionTypographySpec typography,
    required CaptionVerticalAnchor anchor,
    required List<CaptionBurninIssue> issues,
  }) {
    final pad = typography.outlinePx + 2;
    final content = CaptionPixelRect(
      x: safeRect.x + pad,
      y: safeRect.y + pad,
      width: math.max(0, safeRect.width - pad * 2),
      height: math.max(0, safeRect.height - pad * 2),
    );
    final fontSize = typography.fontSizePx.toDouble();
    final gap = _advanceEm(0x20) * fontSize; // space width
    final lineHeight = fontSize * 1.35;

    for (var i = 0; i < cues.length; i++) {
      for (var j = i + 1; j < cues.length; j++) {
        if (_timesOverlap(cues[i], cues[j])) {
          issues.add(
            CaptionBurninIssue(
              code: CaptionBurninCodes.wordOverlap,
              severity: CaptionIssueSeverity.warning,
              path: 'words[$i]|words[$j]',
              message:
                  'cues "${cues[i].text}" and "${cues[j].text}" overlap '
                  'in time',
            ),
          );
        }
      }
    }

    final lines = _packLines(
      cues: cues,
      contentWidth: content.width.toDouble(),
      fontSize: fontSize,
      gap: gap,
    );

    final blockHeight = lines.length * lineHeight;
    var blockTop = switch (anchor) {
      CaptionVerticalAnchor.center => content.centerY - blockHeight / 2.0,
      CaptionVerticalAnchor.bottom => content.bottom - blockHeight,
    };
    if (blockTop < content.y) blockTop = content.y.toDouble();
    if (blockTop + blockHeight > content.bottom) {
      blockTop = content.bottom - blockHeight;
    }

    final byIndex = List<CaptionWordLayout?>.filled(cues.length, null);
    for (var lineIndex = 0; lineIndex < lines.length; lineIndex++) {
      final line = lines[lineIndex];
      final lineWidth = _lineWidth(line, cues, fontSize, gap);
      var cursor = content.centerX - lineWidth / 2.0;
      if (cursor < content.x) cursor = content.x.toDouble();
      if (cursor + lineWidth > content.right) {
        cursor = content.right - lineWidth;
      }
      final lineCenterY = blockTop + (lineIndex + 0.5) * lineHeight;
      for (final index in line) {
        final cue = cues[index];
        final textWidth = _measureText(cue.text, fontSize);
        final boxWidth = (textWidth + typography.outlinePx * 2).ceil();
        final boxHeight = (fontSize + typography.outlinePx * 2).ceil();
        var boxX = (cursor - typography.outlinePx).round();
        var boxY = (lineCenterY - boxHeight / 2.0).round();
        final overflows =
            boxX < safeRect.x ||
            boxY < safeRect.y ||
            boxX + boxWidth > safeRect.right ||
            boxY + boxHeight > safeRect.bottom;
        if (overflows) {
          if (boxX < safeRect.x) boxX = safeRect.x;
          if (boxY < safeRect.y) boxY = safeRect.y;
          if (boxX + boxWidth > safeRect.right) {
            boxX = math.max(safeRect.x, safeRect.right - boxWidth);
          }
          if (boxY + boxHeight > safeRect.bottom) {
            boxY = math.max(safeRect.y, safeRect.bottom - boxHeight);
          }
          issues.add(
            CaptionBurninIssue(
              code: CaptionBurninCodes.safeZoneOverflow,
              severity: CaptionIssueSeverity.warning,
              path: 'words[$index]',
              message:
                  'word "${cue.text}" was clamped to stay inside the '
                  'preset safe rectangle',
            ),
          );
        }
        final box = CaptionPixelRect(
          x: boxX,
          y: boxY,
          width: boxWidth,
          height: boxHeight,
        );
        // If the word is still wider/taller than the safe rect, flag it.
        if (!safeRect.contains(box)) {
          final already = issues.any(
            (issue) =>
                issue.code == CaptionBurninCodes.safeZoneOverflow &&
                issue.path == 'words[$index]',
          );
          if (!already) {
            issues.add(
              CaptionBurninIssue(
                code: CaptionBurninCodes.safeZoneOverflow,
                severity: CaptionIssueSeverity.warning,
                path: 'words[$index]',
                message: 'word "${cue.text}" is larger than the safe rectangle',
              ),
            );
          }
        }
        byIndex[index] = CaptionWordLayout(
          box: box,
          endMs: cue.endMs,
          highlightColor: typography.highlightColor,
          index: index,
          lineId: cue.lineId,
          lineIndex: lineIndex,
          posX: box.centerX,
          posY: box.centerY,
          readColor: typography.readColor,
          startMs: cue.startMs,
          text: cue.text,
          unreadColor: typography.unreadColor,
        );
        cursor += textWidth + gap;
      }
    }
    return [for (final layout in byIndex) layout!];
  }

  static bool _timesOverlap(CaptionWordCue a, CaptionWordCue b) =>
      a.startMs < b.endMs && b.startMs < a.endMs;

  static List<List<int>> _packLines({
    required List<CaptionWordCue> cues,
    required double contentWidth,
    required double fontSize,
    required double gap,
  }) {
    // Pack in input order. A change of non-null lineId forces a new
    // line so explicit groups stay together; cues with a null lineId
    // continue the current line subject to width wrapping.
    final lines = <List<int>>[];
    var current = <int>[];
    var used = 0.0;
    String? currentId;
    var hasId = false;

    void flush() {
      if (current.isEmpty) return;
      lines.add(current);
      current = <int>[];
      used = 0.0;
    }

    for (var i = 0; i < cues.length; i++) {
      final id = cues[i].lineId;
      final width = _measureText(cues[i].text, fontSize);
      final forceBreak = hasId && id != null && id != currentId;
      final extra = current.isEmpty ? width : width + gap;
      if (forceBreak || (current.isNotEmpty && used + extra > contentWidth)) {
        flush();
      }
      current.add(i);
      used += current.length == 1 ? width : extra;
      if (id != null) {
        currentId = id;
        hasId = true;
      }
    }
    flush();
    return lines;
  }

  static double _lineWidth(
    List<int> line,
    List<CaptionWordCue> cues,
    double fontSize,
    double gap,
  ) {
    var width = 0.0;
    for (var i = 0; i < line.length; i++) {
      if (i > 0) width += gap;
      width += _measureText(cues[line[i]].text, fontSize);
    }
    return width;
  }

  /// Deterministic advance-width estimate, in pixels.
  ///
  /// ASCII letters use a DejaVu Sans Bold thousandths-of-em table so
  /// layout is stable without loading a font (web-safe). CJK code
  /// points use 1.0 em. Unknown glyphs use 0.62 em.
  static double _measureText(String text, double fontSize) {
    var width = 0.0;
    for (final rune in text.runes) {
      width += _advanceEm(rune) * fontSize;
    }
    return width;
  }

  static double _advanceEm(int rune) {
    if (rune <= 0x7F) {
      final units = _latinAdvance[rune];
      return (units ?? 620) / 1000.0;
    }
    // CJK unified ideographs and kana / hangul / fullwidth forms.
    if ((rune >= 0x1100 && rune <= 0x11FF) ||
        (rune >= 0x2E80 && rune <= 0x9FFF) ||
        (rune >= 0xA960 && rune <= 0xA97F) ||
        (rune >= 0xAC00 && rune <= 0xD7AF) ||
        (rune >= 0xF900 && rune <= 0xFAFF) ||
        (rune >= 0xFE10 && rune <= 0xFE1F) ||
        (rune >= 0xFE30 && rune <= 0xFE4F) ||
        (rune >= 0xFF00 && rune <= 0xFF60) ||
        (rune >= 0xFFE0 && rune <= 0xFFE6) ||
        (rune >= 0x20000 && rune <= 0x2FA1F)) {
      return 1.0;
    }
    return 0.62;
  }

  static String _buildAss({
    required CaptionFrameSize frame,
    required CaptionTypographySpec typography,
    required List<CaptionWordLayout> words,
  }) {
    final buf = StringBuffer();
    buf.writeln('[Script Info]');
    buf.writeln('Title: studio.captionBurnin.v1');
    buf.writeln('ScriptType: v4.00+');
    buf.writeln('WrapStyle: 0');
    buf.writeln('ScaledBorderAndShadow: yes');
    buf.writeln('YCbCr Matrix: TV.709');
    buf.writeln('PlayResX: ${frame.width}');
    buf.writeln('PlayResY: ${frame.height}');
    buf.writeln();
    buf.writeln('[V4+ Styles]');
    buf.writeln(
      'Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, '
      'OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, '
      'ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, '
      'Alignment, MarginL, MarginR, MarginV, Encoding',
    );
    String style(String name, CaptionRgbColor primary) {
      final bold = typography.bold ? '-1' : '0';
      return 'Style: $name,${typography.fontFamily},${typography.fontSizePx},'
          '${primary.toAssColour()},&H00000000,'
          '${typography.outlineColor.toAssColour()},&H00000000,'
          '$bold,0,0,0,100,100,0,0,1,${typography.outlinePx},0,5,0,0,0,1';
    }

    buf.writeln(style('Unread', typography.unreadColor));
    buf.writeln(style('Highlight', typography.highlightColor));
    buf.writeln(style('Read', typography.readColor));
    buf.writeln();
    buf.writeln('[Events]');
    buf.writeln(
      'Format: Layer, Start, End, Style, Name, MarginL, MarginR, '
      'MarginV, Effect, Text',
    );

    // Group visibility by packed line so wrapped lines can appear
    // independently once any of their words starts, but a line stays
    // up for the whole line span (typical karaoke).
    final lineSpan = <int, (int, int)>{};
    for (final word in words) {
      final span = lineSpan[word.lineIndex];
      if (span == null) {
        lineSpan[word.lineIndex] = (word.startMs, word.endMs);
      } else {
        lineSpan[word.lineIndex] = (
          math.min(span.$1, word.startMs),
          math.max(span.$2, word.endMs),
        );
      }
    }

    void event({
      required int layer,
      required int startMs,
      required int endMs,
      required String styleName,
      required CaptionWordLayout word,
    }) {
      if (endMs <= startMs) return;
      final start = _assTime(startMs);
      final end = _assTime(endMs, minExclusiveOf: startMs);
      final text = _escapeAss(word.text);
      final posX = _formatPos(word.posX);
      final posY = _formatPos(word.posY);
      buf.writeln(
        'Dialogue: $layer,$start,$end,$styleName,,0,0,0,,'
        '{\\pos($posX,$posY)}$text',
      );
    }

    // Original input order, then unread / highlight / read so the
    // document is deterministic.
    final ordered = List<CaptionWordLayout>.from(words)
      ..sort((a, b) => a.index.compareTo(b.index));
    for (final word in ordered) {
      final span = lineSpan[word.lineIndex]!;
      event(
        layer: 0,
        startMs: span.$1,
        endMs: word.startMs,
        styleName: 'Unread',
        word: word,
      );
      event(
        layer: 1,
        startMs: word.startMs,
        endMs: word.endMs,
        styleName: 'Highlight',
        word: word,
      );
      event(
        layer: 0,
        startMs: word.endMs,
        endMs: span.$2,
        styleName: 'Read',
        word: word,
      );
    }
    return buf.toString();
  }

  static String _escapeAss(String text) => text
      .replaceAll('\\', '\\\\')
      .replaceAll('{', '\\{')
      .replaceAll('}', '\\}')
      .replaceAll('\n', ' ')
      .replaceAll('\r', ' ');

  static String _formatPos(double value) {
    final finite = _finite(value, 'pos');
    if (finite == finite.roundToDouble()) return finite.toInt().toString();
    var text = finite.toStringAsFixed(3);
    while (text.contains('.') && (text.endsWith('0') || text.endsWith('.'))) {
      text = text.substring(0, text.length - 1);
    }
    return text;
  }

  /// ASS timestamp `H:MM:SS.CC`. When [minExclusiveOf] is set, the
  /// rounded end is forced at least one centisecond after the start.
  static String _assTime(int ms, {int? minExclusiveOf}) {
    var cs = ms < 0 ? 0 : (ms + 5) ~/ 10; // nearest centisecond
    if (minExclusiveOf != null) {
      final startCs = minExclusiveOf < 0 ? 0 : (minExclusiveOf + 5) ~/ 10;
      if (cs <= startCs) cs = startCs + 1;
    }
    final hours = cs ~/ 360000;
    final minutes = (cs % 360000) ~/ 6000;
    final seconds = (cs % 6000) ~/ 100;
    final cents = cs % 100;
    String two(int value) => value.toString().padLeft(2, '0');
    return '$hours:${two(minutes)}:${two(seconds)}.${two(cents)}';
  }
}

/// DejaVu Sans Bold glyph advances, in thousandths of an em, for the
/// ASCII range used by typical Latin karaoke. Values were measured
/// from `/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf`
/// (UPM 2048) and are rounded to the nearest thousandth.
const Map<int, int> _latinAdvance = {
  0x20: 348, // space
  0x21: 456, // !
  0x27: 306, // '
  0x2C: 380, // ,
  0x2D: 415, // -
  0x2E: 380, // .
  0x3F: 580, // ?
  0x30: 696, 0x31: 696, 0x32: 696, 0x33: 696, 0x34: 696,
  0x35: 696, 0x36: 696, 0x37: 696, 0x38: 696, 0x39: 696,
  0x41: 774, 0x42: 762, 0x43: 734, 0x44: 830, 0x45: 683,
  0x46: 683, 0x47: 821, 0x48: 837, 0x49: 372, 0x4A: 372,
  0x4B: 775, 0x4C: 637, 0x4D: 995, 0x4E: 837, 0x4F: 850,
  0x50: 733, 0x51: 850, 0x52: 770, 0x53: 720, 0x54: 682,
  0x55: 812, 0x56: 774, 0x57: 1103, 0x58: 771, 0x59: 724,
  0x5A: 725,
  0x61: 675, 0x62: 716, 0x63: 593, 0x64: 716, 0x65: 678,
  0x66: 435, 0x67: 716, 0x68: 712, 0x69: 343, 0x6A: 343,
  0x6B: 665, 0x6C: 343, 0x6D: 1042, 0x6E: 712, 0x6F: 687,
  0x70: 716, 0x71: 716, 0x72: 493, 0x73: 595, 0x74: 478,
  0x75: 712, 0x76: 652, 0x77: 924, 0x78: 645, 0x79: 652,
  0x7A: 582,
};
