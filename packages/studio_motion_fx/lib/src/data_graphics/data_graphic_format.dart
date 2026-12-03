/// Numeric and countdown formatting rules for data-driven graphics.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'data_graphic_exceptions.dart';
import 'data_graphic_json.dart';

/// Countdown clock formats.
///
/// Stable wire keys are the enum names (`mmSs`, `hhMmSs`, `mmSsTenth`).
enum DataGraphicCountdownFormat {
  /// Minutes and seconds, zero-padded (`00:15`).
  mmSs,

  /// Hours, minutes, and seconds, zero-padded (`01:02:05`).
  hhMmSs,

  /// Minutes, seconds, and a single tenth (`00:15.4`).
  mmSsTenth;

  /// Stable wire key, identical to [name].
  String get wireKey => name;

  /// Parses a stable wire key. Unknown or empty values are rejected.
  static DataGraphicCountdownFormat parse(
    String raw, {
    String name = 'countdownFormat',
  }) {
    switch (raw) {
      case 'mmSs':
        return DataGraphicCountdownFormat.mmSs;
      case 'hhMmSs':
        return DataGraphicCountdownFormat.hhMmSs;
      case 'mmSsTenth':
        return DataGraphicCountdownFormat.mmSsTenth;
      default:
        throw DataGraphicException(
          DataGraphicErrorCode.invalidField,
          '$name must be one of mmSs, hhMmSs, mmSsTenth; got "$raw"',
        );
    }
  }
}

/// Immutable formatting rule for numeric metrics and countdown clocks.
final class DataGraphicFormatRule {
  /// Creates a formatting rule after applying the documented
  /// guard-rails.
  factory DataGraphicFormatRule({
    DataGraphicCountdownFormat countdownFormat =
        DataGraphicCountdownFormat.mmSs,
    bool useThousandsSeparator = false,
    int fractionDigits = 0,
    String prefix = '',
    String suffix = '',
    bool useCompactAbbreviation = false,
  }) {
    if (fractionDigits < 0 || fractionDigits > 6) {
      throw DataGraphicException(
        DataGraphicErrorCode.invalidField,
        'fractionDigits must be in [0, 6], got $fractionDigits',
      );
    }
    return DataGraphicFormatRule._(
      countdownFormat: countdownFormat,
      useThousandsSeparator: useThousandsSeparator,
      fractionDigits: fractionDigits,
      prefix: prefix,
      suffix: suffix,
      useCompactAbbreviation: useCompactAbbreviation,
    );
  }

  const DataGraphicFormatRule._({
    required this.countdownFormat,
    required this.useThousandsSeparator,
    required this.fractionDigits,
    required this.prefix,
    required this.suffix,
    required this.useCompactAbbreviation,
  });

  /// Default rule: `mmSs` clocks, no thousands separator, zero
  /// fraction digits, empty prefix/suffix, no compact abbreviation.
  static final DataGraphicFormatRule defaults = DataGraphicFormatRule();

  /// Countdown clock format.
  final DataGraphicCountdownFormat countdownFormat;

  /// Whether the integer part of a numeric metric uses `,` as a
  /// thousands separator (`12,450`).
  final bool useThousandsSeparator;

  /// Number of digits after the decimal point, in `[0, 6]`.
  final int fractionDigits;

  /// Literal prefix written before the signed number (`$`, `+`, …).
  ///
  /// A prefix of `+` is treated as a sign marker: non-negative values
  /// are prefixed with `+` and negative values with `-` (never `+-`).
  final String prefix;

  /// Literal suffix written after the number and any compact unit
  /// (`%`, `K`, ` FPS`, …).
  final String suffix;

  /// When true, magnitudes ≥ 1,000 are abbreviated with `K` / `M` /
  /// `B` / `T` before [fractionDigits] is applied.
  final bool useCompactAbbreviation;

  /// Formats [value] according to this rule.
  ///
  /// [value] must be finite; `-0.0` is folded to `0.0` before
  /// formatting.
  String formatNumber(double value) {
    var scaled = canonicalDouble(value, 'value');
    var unit = '';
    if (useCompactAbbreviation) {
      final compact = _compactScale(scaled);
      scaled = compact.$1;
      unit = compact.$2;
    }

    final negative = scaled < 0.0;
    final magnitude = negative ? -scaled : scaled;
    final fixed = magnitude.toStringAsFixed(fractionDigits);
    final parts = fixed.split('.');
    var integerPart = parts[0];
    if (useThousandsSeparator) {
      integerPart = _withThousandsSeparator(integerPart);
    }
    final rendered = fractionDigits > 0
        ? '$integerPart.${parts[1]}'
        : integerPart;

    if (prefix == '+') {
      final sign = negative ? '-' : '+';
      return '$sign$rendered$unit$suffix';
    }
    final signed = negative ? '-$rendered' : rendered;
    return '$prefix$signed$unit$suffix';
  }

  /// Formats a remaining duration as a countdown clock.
  ///
  /// [remainingMs] is clamped to `≥ 0`. When [ceilingSeconds] is
  /// `true`, the displayed second (or tenth) is the ceiling of the
  /// remaining time, so a just-entered 15-second remainder renders as
  /// `00:15` and a zero remainder always renders as `00:00` (or
  /// `00:00:00` / `00:00.0` for the other formats). When
  /// [ceilingSeconds] is `false`, the displayed unit is floored.
  String formatCountdown({
    required int remainingMs,
    required bool ceilingSeconds,
  }) {
    final remaining = remainingMs < 0 ? 0 : remainingMs;
    switch (countdownFormat) {
      case DataGraphicCountdownFormat.mmSs:
        final totalSeconds = _displayUnits(
          remainingMs: remaining,
          unitMs: 1000,
          ceiling: ceilingSeconds,
        );
        final minutes = totalSeconds ~/ 60;
        final seconds = totalSeconds % 60;
        return '${_pad2(minutes)}:${_pad2(seconds)}';
      case DataGraphicCountdownFormat.hhMmSs:
        final totalSeconds = _displayUnits(
          remainingMs: remaining,
          unitMs: 1000,
          ceiling: ceilingSeconds,
        );
        final hours = totalSeconds ~/ 3600;
        final minutes = (totalSeconds % 3600) ~/ 60;
        final seconds = totalSeconds % 60;
        return '${_pad2(hours)}:${_pad2(minutes)}:${_pad2(seconds)}';
      case DataGraphicCountdownFormat.mmSsTenth:
        final totalTenths = _displayUnits(
          remainingMs: remaining,
          unitMs: 100,
          ceiling: ceilingSeconds,
        );
        final totalSeconds = totalTenths ~/ 10;
        final tenths = totalTenths % 10;
        final minutes = totalSeconds ~/ 60;
        final seconds = totalSeconds % 60;
        return '${_pad2(minutes)}:${_pad2(seconds)}.$tenths';
    }
  }

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  Map<String, dynamic> toJson() => {
    'countdownFormat': countdownFormat.wireKey,
    'fractionDigits': fractionDigits,
    'prefix': prefix,
    'suffix': suffix,
    'useCompactAbbreviation': useCompactAbbreviation,
    'useThousandsSeparator': useThousandsSeparator,
    'version': 1,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a formatting rule.
  factory DataGraphicFormatRule.fromJson(Object? json) {
    final map = requireObject(json, 'formatRule');
    final version = requireInt(requireField(map, 'version'), 'version');
    if (version != 1) {
      throw DataGraphicException(
        DataGraphicErrorCode.invalidField,
        'Unsupported format-rule version: $version',
      );
    }
    return DataGraphicFormatRule(
      countdownFormat: DataGraphicCountdownFormat.parse(
        requireString(requireField(map, 'countdownFormat'), 'countdownFormat'),
      ),
      useThousandsSeparator: requireBool(
        requireField(map, 'useThousandsSeparator'),
        'useThousandsSeparator',
      ),
      fractionDigits: requireInt(
        requireField(map, 'fractionDigits'),
        'fractionDigits',
      ),
      prefix: requireString(requireField(map, 'prefix'), 'prefix'),
      suffix: requireString(requireField(map, 'suffix'), 'suffix'),
      useCompactAbbreviation: requireBool(
        requireField(map, 'useCompactAbbreviation'),
        'useCompactAbbreviation',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DataGraphicFormatRule &&
      other.countdownFormat == countdownFormat &&
      other.useThousandsSeparator == useThousandsSeparator &&
      other.fractionDigits == fractionDigits &&
      other.prefix == prefix &&
      other.suffix == suffix &&
      other.useCompactAbbreviation == useCompactAbbreviation;

  @override
  int get hashCode => Object.hash(
    countdownFormat,
    useThousandsSeparator,
    fractionDigits,
    prefix,
    suffix,
    useCompactAbbreviation,
  );

  @override
  String toString() =>
      'DataGraphicFormatRule(countdownFormat: ${countdownFormat.wireKey}, '
      'fractionDigits: $fractionDigits, prefix: "$prefix", '
      'suffix: "$suffix", useThousandsSeparator: $useThousandsSeparator, '
      'useCompactAbbreviation: $useCompactAbbreviation)';

  static (double, String) _compactScale(double value) {
    final abs = value < 0.0 ? -value : value;
    if (abs >= 1e12) {
      return (canonicalDouble(value / 1e12, 'compact'), 'T');
    }
    if (abs >= 1e9) {
      return (canonicalDouble(value / 1e9, 'compact'), 'B');
    }
    if (abs >= 1e6) {
      return (canonicalDouble(value / 1e6, 'compact'), 'M');
    }
    if (abs >= 1e3) {
      return (canonicalDouble(value / 1e3, 'compact'), 'K');
    }
    return (value, '');
  }

  static String _withThousandsSeparator(String digits) {
    if (digits.length <= 3) {
      return digits;
    }
    final buffer = StringBuffer();
    final offset = digits.length % 3;
    if (offset > 0) {
      buffer.write(digits.substring(0, offset));
    }
    for (var i = offset; i < digits.length; i += 3) {
      if (buffer.isNotEmpty) {
        buffer.write(',');
      }
      buffer.write(digits.substring(i, i + 3));
    }
    return buffer.toString();
  }

  static int _displayUnits({
    required int remainingMs,
    required int unitMs,
    required bool ceiling,
  }) {
    if (remainingMs <= 0) {
      return 0;
    }
    if (ceiling) {
      return (remainingMs + unitMs - 1) ~/ unitMs;
    }
    return remainingMs ~/ unitMs;
  }

  static String _pad2(int value) {
    if (value < 10 && value >= 0) {
      return '0$value';
    }
    return '$value';
  }
}
