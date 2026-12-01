/// Locale-aware number and duration formatting. Display only: a
/// source duration in milliseconds is never mutated.
library;

import 'locale.dart';

final class LocaleFormat {
  const LocaleFormat();

  static const _arabicIndic = {
    '0': '٠',
    '1': '١',
    '2': '٢',
    '3': '٣',
    '4': '٤',
    '5': '٥',
    '6': '٦',
    '7': '٧',
    '8': '٨',
    '9': '٩',
  };

  String formatNumber(
    num value,
    StudioUiLocale locale, {
    int fractionDigits = 0,
  }) {
    final sign = value < 0 ? '-' : '';
    final abs = value.abs();
    final factor = _pow10(fractionDigits);
    final scaled = (abs * factor).round();
    final whole = fractionDigits == 0 ? scaled : scaled ~/ factor;
    final frac = fractionDigits == 0
        ? ''
        : (scaled % factor).toString().padLeft(fractionDigits, '0');
    late final String grouped;
    late final String decimal;
    switch (locale) {
      case StudioUiLocale.es:
        grouped = _group(whole.toString(), '.');
        decimal = ',';
      case StudioUiLocale.ar:
        grouped = _group(whole.toString(), '٬');
        decimal = '٫';
      case StudioUiLocale.en:
      case StudioUiLocale.zhHans:
      case StudioUiLocale.ja:
        grouped = _group(whole.toString(), ',');
        decimal = '.';
    }
    final body = frac.isEmpty ? grouped : '$grouped$decimal$frac';
    final raw = '$sign$body';
    if (locale == StudioUiLocale.ar) return _toArabicIndic(raw);
    return raw;
  }

  /// Formats [milliseconds] for display. The caller must keep the
  /// original integer as the source fact.
  String formatDuration(int milliseconds, StudioUiLocale locale) {
    final safe = milliseconds < 0 ? 0 : milliseconds;
    final minutes = safe ~/ 60000;
    final seconds = (safe % 60000) ~/ 1000;
    final millis = safe % 1000;
    switch (locale) {
      case StudioUiLocale.zhHans:
      case StudioUiLocale.ja:
        final sec = seconds.toString().padLeft(2, '0');
        final ms = millis.toString().padLeft(3, '0');
        return '$minutes分$sec.$ms秒';
      case StudioUiLocale.es:
        final sec = seconds.toString().padLeft(2, '0');
        final ms = millis.toString().padLeft(3, '0');
        return '$minutes:$sec,$ms';
      case StudioUiLocale.ar:
        return _toArabicIndic(
          '$minutes:${seconds.toString().padLeft(2, '0')}.${millis.toString().padLeft(3, '0')}',
        );
      case StudioUiLocale.en:
        final sec = seconds.toString().padLeft(2, '0');
        final ms = millis.toString().padLeft(3, '0');
        return '$minutes:$sec.$ms';
    }
  }

  static String _group(String digits, String sep) {
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      final remaining = digits.length - i;
      if (i > 0 && remaining % 3 == 0) buffer.write(sep);
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  static String _toArabicIndic(String input) {
    final buffer = StringBuffer();
    for (final rune in input.split('')) {
      buffer.write(_arabicIndic[rune] ?? rune);
    }
    return buffer.toString();
  }

  static int _pow10(int exponent) {
    var value = 1;
    for (var i = 0; i < exponent; i++) {
      value *= 10;
    }
    return value;
  }
}
