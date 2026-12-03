import 'dart:math' as math;

import 'package:studio_contracts/studio_contracts.dart';

/// sRGB color used by highlight templates and contrast checks.
final class CaptionRgb {
  const CaptionRgb(this.r, this.g, this.b);
  const CaptionRgb.black() : r = 0, g = 0, b = 0;
  const CaptionRgb.white() : r = 255, g = 255, b = 255;

  /// Channel values in 0–255 inclusive.
  final int r, g, b;

  /// Parse `#RRGGBB` or `RRGGBB`.
  factory CaptionRgb.fromHex(String hex) {
    final cleaned = hex.trim().replaceFirst('#', '').replaceFirst('0x', '');
    if (cleaned.length != 6 ||
        int.tryParse(cleaned, radix: 16) == null ||
        !RegExp(r'^[0-9A-Fa-f]{6}$').hasMatch(cleaned)) {
      throw const StudioException('CAPTION_COLOR_INVALID');
    }
    final value = int.parse(cleaned, radix: 16);
    return CaptionRgb((value >> 16) & 0xff, (value >> 8) & 0xff, value & 0xff);
  }

  String toHex() =>
      '#${r.toRadixString(16).padLeft(2, '0')}'
      '${g.toRadixString(16).padLeft(2, '0')}'
      '${b.toRadixString(16).padLeft(2, '0')}';

  @override
  bool operator ==(Object other) =>
      other is CaptionRgb && other.r == r && other.g == g && other.b == b;

  @override
  int get hashCode => Object.hash(r, g, b);
}

/// WCAG 2.1 relative-luminance and contrast-ratio checks.
final class CaptionContrast {
  static const minimumAa = 4.5;

  /// Relative luminance in 0–1, using the sRGB transfer and Rec. 709 weights
  /// from WCAG 2.1 § relative luminance.
  static double relativeLuminance(CaptionRgb color) {
    double lin(int channel) {
      final v = (channel.clamp(0, 255) / 255.0);
      return v <= 0.04045
          ? v / 12.92
          : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    }

    return 0.2126 * lin(color.r) +
        0.7152 * lin(color.g) +
        0.0722 * lin(color.b);
  }

  static double ratio(CaptionRgb a, CaptionRgb b) {
    final l1 = relativeLuminance(a);
    final l2 = relativeLuminance(b);
    final hi = l1 > l2 ? l1 : l2;
    final lo = l1 > l2 ? l2 : l1;
    return (hi + 0.05) / (lo + 0.05);
  }

  static ContrastCheck evaluate(
    CaptionRgb foreground,
    CaptionRgb background, {
    double minimum = minimumAa,
  }) {
    if (!minimum.isFinite || minimum <= 0) {
      throw const StudioException('HIGHLIGHT_STYLE_INVALID');
    }
    final l1 = relativeLuminance(foreground);
    final l2 = relativeLuminance(background);
    final hi = l1 > l2 ? l1 : l2;
    final lo = l1 > l2 ? l2 : l1;
    final value = (hi + 0.05) / (lo + 0.05);
    return ContrastCheck(
      foreground: foreground,
      background: background,
      ratio: value,
      foregroundLuminance: l1,
      backgroundLuminance: l2,
      minimum: minimum,
      passes: value + 1e-12 >= minimum,
    );
  }
}

/// Structured WCAG contrast result for a foreground/background pair.
final class ContrastCheck {
  const ContrastCheck({
    required this.foreground,
    required this.background,
    required this.ratio,
    required this.foregroundLuminance,
    required this.backgroundLuminance,
    required this.minimum,
    required this.passes,
  });

  final CaptionRgb foreground, background;
  final double ratio, foregroundLuminance, backgroundLuminance, minimum;
  final bool passes;
}

/// Highlight template bound to an active word at the playhead.
final class CaptionHighlightStyle {
  const CaptionHighlightStyle({
    this.scale = 1.0,
    this.strokeWidth = 0,
    this.strokeColor = const CaptionRgb.black(),
    this.backgroundBox = true,
    this.backgroundColor = const CaptionRgb.black(),
    this.foregroundColor = const CaptionRgb.white(),
    this.plateColor,
  });

  /// Default karaoke-friendly template: white on black, slight scale, outline.
  static const karaoke = CaptionHighlightStyle(
    scale: 1.15,
    strokeWidth: 2,
    strokeColor: CaptionRgb.black(),
    backgroundBox: true,
    backgroundColor: CaptionRgb.black(),
    foregroundColor: CaptionRgb.white(),
  );

  final double scale, strokeWidth;
  final CaptionRgb strokeColor, backgroundColor, foregroundColor;
  final bool backgroundBox;

  /// Fallback plate used for contrast when [backgroundBox] is false.
  final CaptionRgb? plateColor;

  CaptionRgb get contrastBackground =>
      backgroundBox ? backgroundColor : (plateColor ?? backgroundColor);

  ContrastCheck contrastCheck({double minimum = CaptionContrast.minimumAa}) =>
      CaptionContrast.evaluate(
        foregroundColor,
        contrastBackground,
        minimum: minimum,
      );

  BoundHighlightStyle bind({double minimum = CaptionContrast.minimumAa}) {
    if (!scale.isFinite ||
        scale <= 0 ||
        !strokeWidth.isFinite ||
        strokeWidth < 0) {
      throw const StudioException('HIGHLIGHT_STYLE_INVALID');
    }
    final contrast = contrastCheck(minimum: minimum);
    return BoundHighlightStyle(style: this, contrast: contrast);
  }
}

final class BoundHighlightStyle {
  const BoundHighlightStyle({required this.style, required this.contrast});
  final CaptionHighlightStyle style;
  final ContrastCheck contrast;
  bool get meetsContrast45 => contrast.passes;
}

/// A word or character span with integer millisecond timing.
final class TimedWord {
  TimedWord({
    required this.text,
    required this.startMs,
    required int endMs,
    this.index = 0,
  }) : endMs = endMs < startMs ? startMs : endMs {
    if (text.contains('\u0000') || text.length > 4096) {
      throw const StudioException('TIMED_WORD_INVALID');
    }
  }

  final String text;
  final int startMs, endMs, index;
  int get durationMs => endMs - startMs;
  bool get isInstant => durationMs == 0;

  bool contains(int playheadMs) {
    if (isInstant) return playheadMs == startMs;
    return playheadMs >= startMs && playheadMs < endMs;
  }

  /// Inclusive at the end so the last instant of a word can still read 1.0.
  double progressAt(int playheadMs) {
    if (playheadMs <= startMs) return isInstant && playheadMs == startMs ? 1.0 : 0.0;
    if (playheadMs >= endMs) return 1.0;
    return (playheadMs - startMs) / durationMs;
  }
}

enum WordPlaybackState { upcoming, active, completed }

enum PlayheadRegion { beforeCue, inWord, inGap, afterCue }

/// One caption cue with optional per-word (or per-character) timestamps.
final class WordTimedCaption {
  WordTimedCaption({
    required this.id,
    required this.startMs,
    required this.endMs,
    List<TimedWord> words = const [],
    this.language = 'und',
    String? text,
  }) : words = _normalizeWords(words),
       text = text ?? _joinWords(words) {
    requireId(id);
    if (endMs <= startMs ||
        this.text.length > 4096 ||
        this.text.contains('\u0000') ||
        !_language.hasMatch(language)) {
      throw const StudioException('WORD_TIMED_CAPTION_INVALID');
    }
  }

  static final _language = RegExp(r'^[A-Za-z]{2,8}(-[A-Za-z0-9]{1,8})*$');

  final String id, text, language;
  final int startMs, endMs;
  final List<TimedWord> words;
  int get durationMs => endMs - startMs;

  static List<TimedWord> _normalizeWords(List<TimedWord> raw) {
    if (raw.length > 10000) {
      throw const StudioException('CAPTION_RESOURCE_LIMIT');
    }
    final indexed = <TimedWord>[
      for (var i = 0; i < raw.length; i++)
        TimedWord(
          text: raw[i].text,
          startMs: raw[i].startMs,
          endMs: raw[i].endMs,
          index: i,
        ),
    ]..sort((a, b) {
      final byStart = a.startMs.compareTo(b.startMs);
      if (byStart != 0) return byStart;
      final byEnd = a.endMs.compareTo(b.endMs);
      return byEnd != 0 ? byEnd : a.index.compareTo(b.index);
    });
    return List.unmodifiable([
      for (var i = 0; i < indexed.length; i++)
        TimedWord(
          text: indexed[i].text,
          startMs: indexed[i].startMs,
          endMs: indexed[i].endMs,
          index: i,
        ),
    ]);
  }

  static String _joinWords(List<TimedWord> words) =>
      words.map((w) => w.text).join();
}

/// Evaluates the active word, karaoke progress, and bound highlight style
/// at a playhead time. Playheads outside the cue are valid and do not throw.
final class DynamicCaptionEvaluator {
  const DynamicCaptionEvaluator({
    this.style = CaptionHighlightStyle.karaoke,
    this.contrastMinimum = CaptionContrast.minimumAa,
  });

  final CaptionHighlightStyle style;
  final double contrastMinimum;

  DynamicCaptionFrame evaluate(WordTimedCaption caption, int playheadMs) {
    final highlight = style.bind(minimum: contrastMinimum);
    final states = <WordPlaybackState>[
      for (final word in caption.words) _state(word, playheadMs),
    ];
    final activeIndex = _activeIndex(caption.words, playheadMs);
    final region = _region(caption, playheadMs, activeIndex);
    final active = activeIndex == null ? null : caption.words[activeIndex];
    return DynamicCaptionFrame(
      caption: caption,
      playheadMs: playheadMs,
      region: region,
      activeWordIndex: activeIndex,
      activeWord: active,
      wordStates: List.unmodifiable(states),
      activeWordProgress: active?.progressAt(playheadMs) ?? 0.0,
      sentenceProgress: _sentenceProgress(caption, playheadMs),
      karaokeProgress: _karaokeProgress(caption, playheadMs),
      highlight: highlight,
    );
  }

  static WordPlaybackState _state(TimedWord word, int playheadMs) {
    if (word.contains(playheadMs)) return WordPlaybackState.active;
    if (word.isInstant) {
      return playheadMs < word.startMs
          ? WordPlaybackState.upcoming
          : WordPlaybackState.completed;
    }
    if (playheadMs < word.startMs) return WordPlaybackState.upcoming;
    return WordPlaybackState.completed;
  }

  /// When two words slightly overlap, the later-starting word that still
  /// contains the playhead wins. Instant words win exactly at their start.
  static int? _activeIndex(List<TimedWord> words, int playheadMs) {
    int? found;
    for (var i = 0; i < words.length; i++) {
      if (words[i].contains(playheadMs)) {
        found = i;
      }
    }
    return found;
  }

  static PlayheadRegion _region(
    WordTimedCaption caption,
    int playheadMs,
    int? activeIndex,
  ) {
    if (playheadMs < caption.startMs) return PlayheadRegion.beforeCue;
    if (playheadMs >= caption.endMs) return PlayheadRegion.afterCue;
    if (activeIndex != null) return PlayheadRegion.inWord;
    return PlayheadRegion.inGap;
  }

  static double _sentenceProgress(WordTimedCaption caption, int playheadMs) {
    if (playheadMs <= caption.startMs) return 0.0;
    if (playheadMs >= caption.endMs) return 1.0;
    return (playheadMs - caption.startMs) / caption.durationMs;
  }

  /// Duration-weighted word progress in 0–1. Empty word lists fall back to
  /// [sentenceProgress]. Instant words contribute a unit of 1 ms.
  static double _karaokeProgress(WordTimedCaption caption, int playheadMs) {
    if (caption.words.isEmpty) {
      return _sentenceProgress(caption, playheadMs);
    }
    var weighted = 0.0;
    var total = 0.0;
    for (final word in caption.words) {
      final weight = word.durationMs == 0 ? 1.0 : word.durationMs.toDouble();
      total += weight;
      weighted += word.progressAt(playheadMs) * weight;
    }
    return total == 0 ? 0.0 : (weighted / total).clamp(0.0, 1.0);
  }
}

final class DynamicCaptionFrame {
  const DynamicCaptionFrame({
    required this.caption,
    required this.playheadMs,
    required this.region,
    required this.activeWordIndex,
    required this.activeWord,
    required this.wordStates,
    required this.activeWordProgress,
    required this.sentenceProgress,
    required this.karaokeProgress,
    required this.highlight,
  });

  final WordTimedCaption caption;
  final int playheadMs;
  final PlayheadRegion region;
  final int? activeWordIndex;
  final TimedWord? activeWord;
  final List<WordPlaybackState> wordStates;
  final double activeWordProgress, sentenceProgress, karaokeProgress;
  final BoundHighlightStyle highlight;

  List<TimedWord> get completedWords => [
    for (var i = 0; i < caption.words.length; i++)
      if (wordStates[i] == WordPlaybackState.completed) caption.words[i],
  ];

  List<TimedWord> get upcomingWords => [
    for (var i = 0; i < caption.words.length; i++)
      if (wordStates[i] == WordPlaybackState.upcoming) caption.words[i],
  ];
}
