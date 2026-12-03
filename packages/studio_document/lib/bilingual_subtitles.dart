import 'package:studio_contracts/studio_contracts.dart';

import 'dynamic_captions.dart';

/// Explicit writing direction for a subtitle line or run.
enum CaptionDirection { ltr, rtl, auto }

/// Unicode bidi isolates (UAX #9): LRI, RLI, FSI, and PDI.
final class BidiIsolates {
  static const lri = '\u2066';
  static const rli = '\u2067';
  static const fsi = '\u2068';
  static const pdi = '\u2069';

  static final _isolate = RegExp('[\u2066-\u2069]');

  static String strip(String text) => text.replaceAll(_isolate, '');

  static String wrap(String text, CaptionDirection direction) =>
      _wrapRaw(strip(text), direction);

  static String _wrapRaw(String inner, CaptionDirection direction) {
    switch (direction) {
      case CaptionDirection.ltr:
        return '$lri$inner$pdi';
      case CaptionDirection.rtl:
        return '$rli$inner$pdi';
      case CaptionDirection.auto:
        return '$fsi$inner$pdi';
    }
  }

  /// Isolate each strong directional run so mixed RTL/LTR text and
  /// punctuation cannot scramble across language boundaries.
  static String wrapRuns(String text, {CaptionDirection? paragraph}) {
    final raw = strip(text);
    if (raw.isEmpty) {
      return wrap(raw, paragraph ?? CaptionDirection.auto);
    }
    final runs = <({CaptionDirection dir, String text})>[];
    var current = StringBuffer();
    CaptionDirection? currentDir;
    for (final unit in raw.runes) {
      final dir = _strongDirection(unit);
      if (dir == null) {
        current.writeCharCode(unit);
        continue;
      }
      if (currentDir == null) {
        currentDir = dir;
        current.writeCharCode(unit);
        continue;
      }
      if (dir == currentDir) {
        current.writeCharCode(unit);
        continue;
      }
      runs.add((dir: currentDir, text: current.toString()));
      current = StringBuffer()..writeCharCode(unit);
      currentDir = dir;
    }
    if (current.isNotEmpty) {
      runs.add((
        dir: currentDir ?? paragraph ?? CaptionDirection.auto,
        text: current.toString(),
      ));
    }
    final paragraphDir =
        paragraph ??
        (runs.isEmpty ? CaptionDirection.auto : runs.first.dir);
    final body = [
      for (final run in runs) wrap(run.text, run.dir),
    ].join();
    return _wrapRaw(body, paragraphDir);
  }

  static CaptionDirection? _strongDirection(int unit) {
    if ((unit >= 0x0590 && unit <= 0x05ff) ||
        (unit >= 0x0600 && unit <= 0x06ff) ||
        (unit >= 0x0700 && unit <= 0x074f) ||
        (unit >= 0x0750 && unit <= 0x077f) ||
        (unit >= 0x08a0 && unit <= 0x08ff) ||
        (unit >= 0xfb50 && unit <= 0xfdff) ||
        (unit >= 0xfe70 && unit <= 0xfeff)) {
      return CaptionDirection.rtl;
    }
    if ((unit >= 0x41 && unit <= 0x5a) ||
        (unit >= 0x61 && unit <= 0x7a) ||
        (unit >= 0xc0 && unit <= 0x24f) ||
        (unit >= 0x1e00 && unit <= 0x1eff) ||
        (unit >= 0x2e80 && unit <= 0x9fff) ||
        (unit >= 0xac00 && unit <= 0xd7af) ||
        (unit >= 0x3040 && unit <= 0x30ff)) {
      return CaptionDirection.ltr;
    }
    return null;
  }
}

/// Resolve an explicit or automatic direction from language and text.
CaptionDirection resolveCaptionDirection({
  required CaptionDirection requested,
  required String language,
  required String text,
}) {
  if (requested != CaptionDirection.auto) return requested;
  final lang = language.toLowerCase();
  final primary = lang.split('-').first;
  if (const {'ar', 'he', 'fa', 'ur', 'yi', 'ps'}.contains(primary)) {
    return CaptionDirection.rtl;
  }
  for (final unit in BidiIsolates.strip(text).runes) {
    final dir = BidiIsolates._strongDirection(unit);
    if (dir != null) return dir;
  }
  return CaptionDirection.ltr;
}

enum BilingualStack { primaryBelow, secondaryBelow }

/// One paired primary/secondary cue, optionally with word-level timing.
final class BilingualSubtitleCue {
  BilingualSubtitleCue({
    required this.id,
    required this.startMs,
    required this.endMs,
    required this.primaryText,
    required this.secondaryText,
    this.primaryLanguage = 'und',
    this.secondaryLanguage = 'und',
    this.primaryDirection = CaptionDirection.auto,
    this.secondaryDirection = CaptionDirection.auto,
    this.primaryWords,
    this.secondaryWords,
  }) {
    requireId(id);
    if (endMs <= startMs ||
        primaryText.length > 4096 ||
        secondaryText.length > 4096 ||
        primaryText.contains('\u0000') ||
        secondaryText.contains('\u0000') ||
        !_language.hasMatch(primaryLanguage) ||
        !_language.hasMatch(secondaryLanguage)) {
      throw const StudioException('BILINGUAL_CUE_INVALID');
    }
    if (primaryWords != null &&
        (primaryWords!.startMs != startMs || primaryWords!.endMs != endMs)) {
      throw const StudioException('BILINGUAL_CUE_INVALID');
    }
    if (secondaryWords != null &&
        (secondaryWords!.startMs != startMs ||
            secondaryWords!.endMs != endMs)) {
      throw const StudioException('BILINGUAL_CUE_INVALID');
    }
  }

  static final _language = RegExp(r'^[A-Za-z]{2,8}(-[A-Za-z0-9]{1,8})*$');

  final String id, primaryText, secondaryText;
  final String primaryLanguage, secondaryLanguage;
  final int startMs, endMs;
  final CaptionDirection primaryDirection, secondaryDirection;
  final WordTimedCaption? primaryWords, secondaryWords;

  CaptionDirection get resolvedPrimaryDirection => resolveCaptionDirection(
    requested: primaryDirection,
    language: primaryLanguage,
    text: primaryText,
  );

  CaptionDirection get resolvedSecondaryDirection => resolveCaptionDirection(
    requested: secondaryDirection,
    language: secondaryLanguage,
    text: secondaryText,
  );

  String get isolatedPrimaryText => BidiIsolates.wrapRuns(
    primaryText,
    paragraph: resolvedPrimaryDirection,
  );

  String get isolatedSecondaryText => BidiIsolates.wrapRuns(
    secondaryText,
    paragraph: resolvedSecondaryDirection,
  );
}

/// A paired bilingual track. Cues must not overlap and must share the
/// track language pair.
final class BilingualSubtitleTrack {
  BilingualSubtitleTrack({
    required this.primaryLanguage,
    required this.secondaryLanguage,
    required List<BilingualSubtitleCue> cues,
    this.primaryDirection = CaptionDirection.auto,
    this.secondaryDirection = CaptionDirection.auto,
  }) : cues = List.unmodifiable(
         cues.toList()..sort((a, b) {
           final byStart = a.startMs.compareTo(b.startMs);
           return byStart != 0 ? byStart : a.id.compareTo(b.id);
         }),
       ) {
    if (!_language.hasMatch(primaryLanguage) ||
        !_language.hasMatch(secondaryLanguage) ||
        cues.length > 10000) {
      throw const StudioException('BILINGUAL_TRACK_INVALID');
    }
    if (cues.map((c) => c.id).toSet().length != cues.length) {
      throw const StudioException('DUPLICATE_ID');
    }
    for (final cue in this.cues) {
      if (cue.primaryLanguage != primaryLanguage ||
          cue.secondaryLanguage != secondaryLanguage) {
        throw const StudioException('BILINGUAL_TRACK_INVALID');
      }
    }
    for (var i = 1; i < this.cues.length; i++) {
      if (this.cues[i].startMs < this.cues[i - 1].endMs) {
        throw const StudioException('CAPTION_OVERLAP');
      }
    }
  }

  static final _language = RegExp(r'^[A-Za-z]{2,8}(-[A-Za-z0-9]{1,8})*$');

  final String primaryLanguage, secondaryLanguage;
  final CaptionDirection primaryDirection, secondaryDirection;
  final List<BilingualSubtitleCue> cues;
}

/// Axis-aligned box in PlayRes pixels: [left, top, right, bottom].
final class CaptionLayoutBox {
  const CaptionLayoutBox(this.left, this.top, this.right, this.bottom);
  final double left, top, right, bottom;
  double get width => right - left;
  double get height => bottom - top;

  bool overlaps(CaptionLayoutBox other) =>
      left < other.right && other.left < right && top < other.bottom && other.top < bottom;

  bool isInside(CaptionLayoutBox outer, {double epsilon = 1e-9}) =>
      left + epsilon >= outer.left &&
      top + epsilon >= outer.top &&
      right - epsilon <= outer.right &&
      bottom - epsilon <= outer.bottom;
}

final class BilingualLayoutRequest {
  const BilingualLayoutRequest({
    required this.playResX,
    required this.playResY,
    required this.safeAreaInsets,
    required this.primaryFontSize,
    this.secondaryToPrimaryRatio = 0.8,
    this.lineHeight = 1.2,
    this.gapPx = 8,
    this.minGapPx = 2,
    this.primaryLineCount = 1,
    this.secondaryLineCount = 1,
    this.stack = BilingualStack.primaryBelow,
  });

  final int playResX, playResY, primaryLineCount, secondaryLineCount;
  final List<double> safeAreaInsets;
  final double primaryFontSize, secondaryToPrimaryRatio, lineHeight, gapPx, minGapPx;
  final BilingualStack stack;
}

final class BilingualLayoutResult {
  const BilingualLayoutResult({
    required this.safeArea,
    required this.primaryBox,
    required this.secondaryBox,
    required this.primaryFontSize,
    required this.secondaryFontSize,
    required this.scale,
    required this.compressed,
    required this.clamped,
    required this.gapPx,
    required this.warnings,
  });

  final CaptionLayoutBox safeArea, primaryBox, secondaryBox;
  final double primaryFontSize, secondaryFontSize, scale, gapPx;
  final bool compressed, clamped;
  final List<String> warnings;

  bool get overlaps => primaryBox.overlaps(secondaryBox);
  bool get withinSafeArea =>
      primaryBox.isInside(safeArea) && secondaryBox.isInside(safeArea);
}

/// Place primary and secondary lines inside the I-010-style safe area,
/// shrinking typography when they would overlap or overflow.
final class BilingualSafeAreaLayout {
  const BilingualSafeAreaLayout();

  BilingualLayoutResult layout(BilingualLayoutRequest request) {
    if (request.playResX <= 0 ||
        request.playResY <= 0 ||
        request.primaryFontSize <= 0 ||
        !request.primaryFontSize.isFinite ||
        request.secondaryToPrimaryRatio <= 0 ||
        !request.secondaryToPrimaryRatio.isFinite ||
        request.lineHeight <= 0 ||
        !request.lineHeight.isFinite ||
        request.gapPx < 0 ||
        request.minGapPx < 0 ||
        request.minGapPx > request.gapPx ||
        request.primaryLineCount < 1 ||
        request.secondaryLineCount < 1 ||
        !_insets(request.safeAreaInsets)) {
      throw const StudioException('BILINGUAL_LAYOUT_INVALID');
    }
    final insets = request.safeAreaInsets;
    final safe = CaptionLayoutBox(
      insets[0] * request.playResX,
      insets[1] * request.playResY,
      (1 - insets[2]) * request.playResX,
      (1 - insets[3]) * request.playResY,
    );
    if (safe.width <= 0 || safe.height <= 0) {
      throw const StudioException('BILINGUAL_LAYOUT_INVALID');
    }

    var gap = request.gapPx;
    var scale = 1.0;
    var compressed = false;
    var clamped = false;
    final warnings = <String>[];

    double heightOf(double font, int lines) => font * request.lineHeight * lines;

    var primaryFont = request.primaryFontSize;
    var secondaryFont = request.primaryFontSize * request.secondaryToPrimaryRatio;
    var primaryH = heightOf(primaryFont, request.primaryLineCount);
    var secondaryH = heightOf(secondaryFont, request.secondaryLineCount);
    var needed = primaryH + secondaryH + gap;

    if (needed > safe.height) {
      if (gap > request.minGapPx) {
        gap = request.minGapPx;
        needed = primaryH + secondaryH + gap;
        compressed = true;
        warnings.add('BILINGUAL_LAYOUT_GAP_COMPRESSED');
      }
    }
    if (needed > safe.height) {
      scale = safe.height / needed;
      primaryFont *= scale;
      secondaryFont *= scale;
      primaryH = heightOf(primaryFont, request.primaryLineCount);
      secondaryH = heightOf(secondaryFont, request.secondaryLineCount);
      needed = primaryH + secondaryH + gap;
      compressed = true;
      warnings.add('BILINGUAL_LAYOUT_COMPRESSED');
      if (scale + 1e-12 < 0.5) {
        clamped = true;
        warnings.add('BILINGUAL_LAYOUT_CLAMPED');
      }
    }

    // Numerical slack: keep the stack strictly inside the safe area.
    if (needed > safe.height) {
      final slack = needed - safe.height;
      gap = (gap - slack).clamp(0.0, gap);
      needed = primaryH + secondaryH + gap;
      clamped = true;
      if (!warnings.contains('BILINGUAL_LAYOUT_CLAMPED')) {
        warnings.add('BILINGUAL_LAYOUT_CLAMPED');
      }
    }

    late CaptionLayoutBox primaryBox;
    late CaptionLayoutBox secondaryBox;
    if (request.stack == BilingualStack.primaryBelow) {
      primaryBox = CaptionLayoutBox(
        safe.left,
        safe.bottom - primaryH,
        safe.right,
        safe.bottom,
      );
      secondaryBox = CaptionLayoutBox(
        safe.left,
        primaryBox.top - gap - secondaryH,
        safe.right,
        primaryBox.top - gap,
      );
    } else {
      secondaryBox = CaptionLayoutBox(
        safe.left,
        safe.bottom - secondaryH,
        safe.right,
        safe.bottom,
      );
      primaryBox = CaptionLayoutBox(
        safe.left,
        secondaryBox.top - gap - primaryH,
        safe.right,
        secondaryBox.top - gap,
      );
    }

    final result = BilingualLayoutResult(
      safeArea: safe,
      primaryBox: primaryBox,
      secondaryBox: secondaryBox,
      primaryFontSize: primaryFont,
      secondaryFontSize: secondaryFont,
      scale: scale,
      compressed: compressed,
      clamped: clamped,
      gapPx: gap,
      warnings: List.unmodifiable(warnings),
    );
    if (result.overlaps || !result.withinSafeArea) {
      throw const StudioException('BILINGUAL_LAYOUT_INVALID');
    }
    return result;
  }

  static bool _insets(List<double> insets) {
    if (insets.length != 4) return false;
    if (insets.any((value) => !value.isFinite || value < 0 || value > 1)) {
      return false;
    }
    return insets[0] + insets[2] < 1 && insets[1] + insets[3] < 1;
  }
}
