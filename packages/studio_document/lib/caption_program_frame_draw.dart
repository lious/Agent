import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'caption_delivery_frame.dart';
import 'caption_motion.dart';
import 'dynamic_captions.dart';
import 'program_compositor_contract.dart';
import 'program_frame_pixels.dart';
import 'time.dart';

/// Project extension key for per-caption word-level timestamps (caption-local ms).
const String kCaptionWordsExtensionKey = 'studio.caption_words.v1';

/// Schema string for [kCaptionWordsExtensionKey].
const String kCaptionWordsSchemaV1 = 'studio.captionWords.v1';

final RegExp _kHexColorRe = RegExp(r'^#([0-9A-Fa-f]{6}|[0-9A-Fa-f]{8})$');

List<double> _parseHexRgba(Object? raw, String field) {
  if (raw is! String || !_kHexColorRe.hasMatch(raw)) {
    throw StudioException('TEXT_STYLE_INVALID', field);
  }
  final hex = raw.substring(1);
  final r = int.parse(hex.substring(0, 2), radix: 16) / 255.0;
  final g = int.parse(hex.substring(2, 4), radix: 16) / 255.0;
  final b = int.parse(hex.substring(4, 6), radix: 16) / 255.0;
  final a = hex.length == 8
      ? int.parse(hex.substring(6, 8), radix: 16) / 255.0
      : 1.0;
  return List<double>.unmodifiable([r, g, b, a]);
}

double _parseFiniteRange(Object? raw, String field, double min, double max) {
  if (raw is! num || !raw.isFinite) {
    throw StudioException('TEXT_STYLE_INVALID', field);
  }
  final v = raw.toDouble();
  if (v < min || v > max) {
    throw StudioException('TEXT_STYLE_INVALID', field);
  }
  return v;
}

/// Normalized pure-Dart caption style for compositor rasterization.
/// Parsed from `extensions['studio.caption_style.v1'].byCaptionId[captionId]`.
final class CaptionProgramStyleSpec {
  const CaptionProgramStyleSpec({
    this.fontRef,
    this.fontSizePx,
    this.textColorRgba = const [1.0, 1.0, 1.0, 1.0],
    this.highlightColorRgba = const [1.0, 224.0 / 255.0, 71.0 / 255.0, 1.0],
    this.unreadColorRgba = const [1.0, 1.0, 1.0, 0.6],
    this.outlineWidthPx = 0.0,
    this.outlineColorRgba = const [0.0, 0.0, 0.0, 1.0],
    this.backgroundColorRgba = const [0.0, 0.0, 0.0, 0.0],
    this.bold = false,
  });

  const CaptionProgramStyleSpec.defaults() : this();

  factory CaptionProgramStyleSpec.fromStyleEntry(Map<String, dynamic>? entry) {
    if (entry == null) return const CaptionProgramStyleSpec.defaults();
    final enabledRaw = entry['enabled'];
    if (enabledRaw != null && enabledRaw is! bool) {
      throw const StudioException('TEXT_STYLE_INVALID', 'enabled');
    }
    if (enabledRaw == false) {
      return const CaptionProgramStyleSpec.defaults();
    }
    final paramsRaw = entry['parameters'];
    if (paramsRaw != null && paramsRaw is! Map) {
      throw const StudioException('TEXT_STYLE_INVALID', 'parameters');
    }
    final params = paramsRaw is Map
        ? Map<String, dynamic>.from(paramsRaw)
        : const <String, dynamic>{};

    String? fontRef;
    if (params.containsKey('fontRef') && params['fontRef'] != null) {
      final rawFontRef = params['fontRef'];
      if (rawFontRef is! String || rawFontRef.isEmpty) {
        throw const StudioException('TEXT_STYLE_INVALID', 'fontRef');
      }
      fontRef = rawFontRef;
    }

    double? fontSizePx;
    if (params.containsKey('fontSize') && params['fontSize'] != null) {
      fontSizePx = _parseFiniteRange(params['fontSize'], 'fontSize', 6.0, 1024.0);
    }

    final textColorRgba =
        params.containsKey('textColor') && params['textColor'] != null
            ? _parseHexRgba(params['textColor'], 'textColor')
            : const [1.0, 1.0, 1.0, 1.0];

    final highlightColorRgba =
        params.containsKey('highlightColor') && params['highlightColor'] != null
            ? _parseHexRgba(params['highlightColor'], 'highlightColor')
            : const [1.0, 224.0 / 255.0, 71.0 / 255.0, 1.0];

    final unreadColorRgba =
        params.containsKey('unreadColor') && params['unreadColor'] != null
            ? _parseHexRgba(params['unreadColor'], 'unreadColor')
            : List<double>.unmodifiable([
                textColorRgba[0],
                textColorRgba[1],
                textColorRgba[2],
                textColorRgba[3] * 0.6,
              ]);

    final outlineWidthPx =
        params.containsKey('outlineWidth') && params['outlineWidth'] != null
            ? _parseFiniteRange(params['outlineWidth'], 'outlineWidth', 0.0, 32.0)
            : 0.0;

    final outlineColorRgba =
        params.containsKey('outlineColor') && params['outlineColor'] != null
            ? _parseHexRgba(params['outlineColor'], 'outlineColor')
            : const [0.0, 0.0, 0.0, 1.0];

    final double bgOpacity = params.containsKey('backgroundOpacity') &&
            params['backgroundOpacity'] != null
        ? _parseFiniteRange(
            params['backgroundOpacity'],
            'backgroundOpacity',
            0.0,
            1.0,
          )
        : 0.0;

    List<double>? parsedBgColor;
    if (params.containsKey('backgroundColor') &&
        params['backgroundColor'] != null) {
      parsedBgColor = _parseHexRgba(params['backgroundColor'], 'backgroundColor');
    }

    final backgroundColorRgba = bgOpacity <= 0.0
        ? const [0.0, 0.0, 0.0, 0.0]
        : List<double>.unmodifiable([
            parsedBgColor?[0] ?? 0.0,
            parsedBgColor?[1] ?? 0.0,
            parsedBgColor?[2] ?? 0.0,
            bgOpacity,
          ]);

    var bold = false;
    if (params.containsKey('bold') && params['bold'] != null) {
      final b = params['bold'];
      if (b is! bool) {
        throw const StudioException('TEXT_STYLE_INVALID', 'bold');
      }
      bold = b;
    }

    return CaptionProgramStyleSpec(
      fontRef: fontRef,
      fontSizePx: fontSizePx,
      textColorRgba: textColorRgba,
      highlightColorRgba: highlightColorRgba,
      unreadColorRgba: unreadColorRgba,
      outlineWidthPx: outlineWidthPx,
      outlineColorRgba: outlineColorRgba,
      backgroundColorRgba: backgroundColorRgba,
      bold: bold,
    );
  }

  final String? fontRef;
  final double? fontSizePx;
  final List<double> textColorRgba;
  final List<double> highlightColorRgba;
  final List<double> unreadColorRgba;
  final double outlineWidthPx;
  final List<double> outlineColorRgba;
  final List<double> backgroundColorRgba;
  final bool bold;
}

/// Validate and parse a JSON list of caption-local [TimedWord] maps.
List<TimedWord> parseCaptionWordsList(Object? raw, {String path = ''}) {
  if (raw is! List) {
    throw StudioException(kCaptionMotionInvalid, path);
  }
  final out = <TimedWord>[];
  for (var i = 0; i < raw.length; i++) {
    final item = raw[i];
    final itemPath = path.isEmpty ? '[$i]' : '$path[$i]';
    if (item is! Map) {
      throw StudioException(kCaptionMotionInvalid, itemPath);
    }
    final text = item['text'];
    final startMs = item['startMs'];
    final endMs = item['endMs'];
    final idx = item['index'];
    if (text is! String) {
      throw StudioException(kCaptionMotionInvalid, '$itemPath.text');
    }
    if (startMs is! int || startMs < 0) {
      throw StudioException(kCaptionMotionInvalid, '$itemPath.startMs');
    }
    if (endMs is! int || endMs < startMs) {
      throw StudioException(kCaptionMotionInvalid, '$itemPath.endMs');
    }
    if (idx != null && (idx is! int || idx < 0)) {
      throw StudioException(kCaptionMotionInvalid, '$itemPath.index');
    }
    out.add(
      TimedWord(
        text: text,
        startMs: startMs,
        endMs: endMs,
        index: idx is int ? idx : i,
      ),
    );
  }
  return List<TimedWord>.unmodifiable(out);
}

/// Read `extensions['studio.caption_words.v1']` (caption-local ms).
Map<String, List<TimedWord>> readProjectCaptionWords(
  Map<String, dynamic> docJson,
) {
  final ext = docJson['extensions'];
  if (ext is! Map) return const {};
  final raw = ext[kCaptionWordsExtensionKey];
  if (raw == null) return const {};
  if (raw is! Map) {
    throw const StudioException(kCaptionMotionInvalid, kCaptionWordsExtensionKey);
  }
  if (raw['schema'] != kCaptionWordsSchemaV1) {
    throw const StudioException(
      kCaptionMotionInvalid,
      '$kCaptionWordsExtensionKey.schema',
    );
  }
  final byId = raw['byCaptionId'];
  if (byId is! Map) {
    throw const StudioException(
      kCaptionMotionInvalid,
      '$kCaptionWordsExtensionKey.byCaptionId',
    );
  }
  final out = <String, List<TimedWord>>{};
  for (final e in byId.entries) {
    if (e.key is! String || (e.key as String).isEmpty) {
      throw const StudioException(
        kCaptionMotionInvalid,
        '$kCaptionWordsExtensionKey.byCaptionId',
      );
    }
    final key = e.key as String;
    out[key] = parseCaptionWordsList(
      e.value,
      path: '$kCaptionWordsExtensionKey.byCaptionId.$key',
    );
  }
  return Map<String, List<TimedWord>>.unmodifiable(out);
}

/// Convert [TimedWord] map to JSON-serializable map of word lists.
Map<String, List<Map<String, dynamic>>> captionWordsJsonByCaptionId(
  Map<String, List<TimedWord>> byCaptionId,
) {
  return {
    for (final e in byCaptionId.entries)
      e.key: [
        for (var i = 0; i < e.value.length; i++)
          {
            'text': e.value[i].text,
            'startMs': e.value[i].startMs,
            'endMs': e.value[i].endMs,
            'index': e.value[i].index,
          },
      ],
  };
}

/// Write `extensions['studio.caption_words.v1']` on a shallow copy of [docJson].
/// Removes the extension key when [byCaptionId] is empty.
Map<String, dynamic> writeProjectCaptionWords(
  Map<String, dynamic> docJson,
  Map<String, List<TimedWord>> byCaptionId,
) {
  final next = Map<String, dynamic>.from(docJson);
  final ext = Map<String, dynamic>.from(
    (docJson['extensions'] as Map?) ?? const {},
  );
  final nonEmpty = <String, List<TimedWord>>{
    for (final e in byCaptionId.entries)
      if (e.value.isNotEmpty) e.key: e.value,
  };
  if (nonEmpty.isEmpty) {
    ext.remove(kCaptionWordsExtensionKey);
  } else {
    ext[kCaptionWordsExtensionKey] = {
      'schema': kCaptionWordsSchemaV1,
      'byCaptionId': captionWordsJsonByCaptionId(nonEmpty),
    };
  }
  next['extensions'] = ext;
  return next;
}

/// One rasterized glyph coverage mask ready to composite into a program frame.
final class CaptionGlyphCoverage {
  const CaptionGlyphCoverage({
    required this.coverage,
    required this.width,
    required this.height,
    required this.originX,
    required this.originY,
    required this.fillR,
    required this.fillG,
    required this.fillB,
    this.rgba,
    this.isSkippedEmpty = false,
  });

  /// Legal empty frame (e.g. typewriter frame 0 or slid completely off-canvas).
  factory CaptionGlyphCoverage.skippedEmpty() => CaptionGlyphCoverage(
        coverage: Uint8List(0),
        width: 0,
        height: 0,
        originX: 0,
        originY: 0,
        fillR: 0,
        fillG: 0,
        fillB: 0,
        isSkippedEmpty: true,
      );

  final Uint8List coverage;
  final int width;
  final int height;
  final int originX;
  final int originY;
  final int fillR;
  final int fillG;
  final int fillB;

  /// Optional non-premultiplied RGBA buffer (`width * height * 4`, 0..255).
  /// When non-null, [blitGlyphCoverageIntoProgramFrame] composites per-pixel
  /// RGBA (plate + outline + normal/highlight text) via Porter-Duff source-over.
  final Uint8List? rgba;

  /// True when the cue legally has zero visible pixels on this frame.
  final bool isSkippedEmpty;
}

/// Caption entry for compositor-side draw (rational timeline range + motion + style + words).
final class CaptionProgramDrawEntry {
  const CaptionProgramDrawEntry({
    required this.id,
    required this.start,
    required this.end,
    required this.text,
    required this.motion,
    this.style = const CaptionProgramStyleSpec.defaults(),
    this.words = const <TimedWord>[],
  });

  final String id;
  final Q start;
  final Q end;
  final String text;
  final CaptionMotionSpec motion;
  final CaptionProgramStyleSpec style;
  final List<TimedWord> words;
}

/// Injected shaper/raster step. Must layout against [canvas] full engineering
/// size — never a monitor downscale. Returns null on unavailable glyphs.
typedef CaptionCoverageForCaption = CaptionGlyphCoverage? Function({
  required String captionId,
  required String text,
  required CaptionCanvas canvas,
  required CaptionMotionFrame motion,
});

/// Richer shaper/raster callback receiving full [CaptionProgramDrawEntry]
/// (style + words + motion).
typedef CaptionCoverageForEntry = CaptionGlyphCoverage? Function({
  required CaptionProgramDrawEntry entry,
  required CaptionCanvas canvas,
  required CaptionMotionFrame motion,
});

final Expando<CaptionCoverageForEntry> _kCaptionCoverageForEntryExpando =
    Expando<CaptionCoverageForEntry>('captionCoverageForEntry');

/// Attach an entry-aware [CaptionCoverageForEntry] to a [CaptionCoverageForCaption]
/// closure so callers passing [CaptionCoverageForCaption] automatically deliver
/// style and word-level timing without breaking existing signatures.
CaptionCoverageForCaption attachCaptionCoverageForEntry(
  CaptionCoverageForCaption base,
  CaptionCoverageForEntry forEntry,
) {
  _kCaptionCoverageForEntryExpando[base] = forEntry;
  return base;
}

/// Retrieve an attached [CaptionCoverageForEntry] if present.
CaptionCoverageForEntry? captionCoverageForEntryOf(
  CaptionCoverageForCaption base,
) =>
    _kCaptionCoverageForEntryExpando[base];

/// Composite a coverage mask (or full RGBA buffer) into [frame] via Porter-Duff
/// source-over.
ProgramFramePixels blitGlyphCoverageIntoProgramFrame(
  ProgramFramePixels frame, {
  required Uint8List coverage,
  required int coverageWidth,
  required int coverageHeight,
  required int destX,
  required int destY,
  required int fillR,
  required int fillG,
  required int fillB,
  required int opacityPermille,
  Uint8List? rgba,
}) {
  if (coverageWidth < 1 || coverageHeight < 1) {
    throw ArgumentError('coverage size must be positive');
  }
  if (opacityPermille < 0 || opacityPermille > 1000) {
    throw ArgumentError('opacityPermille out of range');
  }
  final out = Uint8List.fromList(frame.rgba);
  final op = opacityPermille;
  if (rgba != null) {
    if (rgba.length < coverageWidth * coverageHeight * 4) {
      throw ArgumentError('rgba buffer too short');
    }
    for (var y = 0; y < coverageHeight; y++) {
      final py = destY + y;
      if (py < 0 || py >= frame.height) continue;
      for (var x = 0; x < coverageWidth; x++) {
        final px = destX + x;
        if (px < 0 || px >= frame.width) continue;
        final si = (y * coverageWidth + x) * 4;
        final srcA = rgba[si + 3];
        if (srcA == 0) continue;
        final a = (srcA * op) ~/ 1000;
        if (a == 0) continue;
        final di = (py * frame.width + px) * 4;
        final inv = 255 - a;
        out[di] = (rgba[si] * a + out[di] * inv) ~/ 255;
        out[di + 1] = (rgba[si + 1] * a + out[di + 1] * inv) ~/ 255;
        out[di + 2] = (rgba[si + 2] * a + out[di + 2] * inv) ~/ 255;
        out[di + 3] = 255 - ((255 - out[di + 3]) * inv) ~/ 255;
      }
    }
    return ProgramFramePixels(
      frame: frame.frame,
      width: frame.width,
      height: frame.height,
      rgba: out,
    );
  }
  if (coverage.length < coverageWidth * coverageHeight) {
    throw ArgumentError('coverage buffer too short');
  }
  for (var y = 0; y < coverageHeight; y++) {
    final py = destY + y;
    if (py < 0 || py >= frame.height) continue;
    for (var x = 0; x < coverageWidth; x++) {
      final px = destX + x;
      if (px < 0 || px >= frame.width) continue;
      final cov = coverage[y * coverageWidth + x];
      if (cov == 0) continue;
      final a = (cov * op) ~/ 1000;
      if (a == 0) continue;
      final di = (py * frame.width + px) * 4;
      final inv = 255 - a;
      out[di] = (fillR * a + out[di] * inv) ~/ 255;
      out[di + 1] = (fillG * a + out[di + 1] * inv) ~/ 255;
      out[di + 2] = (fillB * a + out[di + 2] * inv) ~/ 255;
      out[di + 3] = 255 - ((255 - out[di + 3]) * inv) ~/ 255;
    }
  }
  return ProgramFramePixels(
    frame: frame.frame,
    width: frame.width,
    height: frame.height,
    rgba: out,
  );
}

/// Draw hitting captions into an already-composed program frame at engineering
/// canvas size, sampling the same [CaptionMotionSampler] for motion.
///
/// Refuses when [base] size ≠ engineering canvas (monitor downscale must not
/// re-layout). Coverage comes from [coverageForCaption] / [coverageForEntry]
/// (e.g. studio_text_shaper); this function does not call Flutter overlays or libass.
ProgramFramePixels drawCaptionsOntoProgramFrame({
  required ProgramFramePixels base,
  required FrameRate sequenceFps,
  required int deliveryFrameIndex,
  required int engineeringCanvasWidth,
  required int engineeringCanvasHeight,
  required List<CaptionProgramDrawEntry> captions,
  required CaptionCoverageForCaption coverageForCaption,
  CaptionCoverageForEntry? coverageForEntry,
  CaptionMotionSampler sampler = const CaptionMotionSampler(),
}) {
  if (base.width != engineeringCanvasWidth ||
      base.height != engineeringCanvasHeight) {
    throw const StudioException('S4_CAPTION_LAYOUT_NOT_FULL_CANVAS');
  }
  final canvas = CaptionCanvas(
    widthPx: engineeringCanvasWidth,
    heightPx: engineeringCanvasHeight,
  );
  final resolvedForEntry =
      coverageForEntry ?? captionCoverageForEntryOf(coverageForCaption);
  var current = base;
  var drew = false;
  for (final cap in captions) {
    if (!captionCoversDeliveryFrame(
      captionStart: cap.start,
      captionEnd: cap.end,
      sequenceFps: sequenceFps,
      deliveryFrameIndex: deliveryFrameIndex,
    )) {
      continue;
    }
    final localUs = captionLocalTimeUs(
      captionStart: cap.start,
      sequenceFps: sequenceFps,
      deliveryFrameIndex: deliveryFrameIndex,
    );
    final durUs = captionDurationUs(
      captionStart: cap.start,
      captionEnd: cap.end,
    );
    final durMs = durUs <= 0 ? 1 : (durUs + 999) ~/ 1000;
    final wordCaption = WordTimedCaption(
      id: cap.id,
      startMs: 0,
      endMs: durMs,
      text: cap.text,
      words: cap.words,
    );
    final motion = sampler.sample(
      spec: cap.motion,
      caption: wordCaption,
      localTimeUs: localUs,
      captionDurationUs: durUs,
      canvas: canvas,
    );
    if (motion.window == 'before' || motion.window == 'after') {
      continue;
    }
    if (motion.opacityPermille <= 0) continue;
    if (motion.units.isNotEmpty &&
        motion.units.every((u) => !u.visible || u.opacityPermille <= 0)) {
      continue;
    }
    final glyph = resolvedForEntry != null
        ? resolvedForEntry(entry: cap, canvas: canvas, motion: motion)
        : coverageForCaption(
            captionId: cap.id,
            text: cap.text,
            canvas: canvas,
            motion: motion,
          );
    if (glyph == null) {
      // Design 3.11 item 5: missing glyphs / failed coverage must not silently
      // drop a hitting caption. Fallback belongs in coverage admission; once
      // coverage returns null here, refuse honestly.
      throw const StudioException('S4_CAPTION_GLYPH_UNAVAILABLE');
    }
    if (glyph.isSkippedEmpty) {
      continue;
    }
    final blitOpacity = (glyph.rgba != null && motion.units.isNotEmpty)
        ? 1000
        : motion.opacityPermille;
    current = blitGlyphCoverageIntoProgramFrame(
      current,
      coverage: glyph.coverage,
      rgba: glyph.rgba,
      coverageWidth: glyph.width,
      coverageHeight: glyph.height,
      destX: glyph.originX,
      destY: glyph.originY,
      fillR: glyph.fillR,
      fillG: glyph.fillG,
      fillB: glyph.fillB,
      opacityPermille: blitOpacity,
    );
    drew = true;
  }
  if (!drew) return current;
  return ProgramFramePixels(
    frame: ProgramFrame(
      deliveryFrameIndex: base.frame.deliveryFrameIndex,
      effectEvaluationId: '${base.frame.effectEvaluationId}+caption',
    ),
    width: current.width,
    height: current.height,
    rgba: current.rgba,
  );
}
