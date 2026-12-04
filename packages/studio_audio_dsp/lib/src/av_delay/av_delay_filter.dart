/// Deterministic FFmpeg 7.1.5 generic A/V delay filter-graph
/// compiler. Web-safe: no dart:io.
library;

import 'av_delay_units.dart';

/// A complete `-af` / `-filter_complex` graph that applies program-
/// level `adelay` to one audio stream, or an empty graph when the
/// report-only / all-zero / negative-delay paths are used (PCM
/// unchanged).
///
/// The output pad is always [outputLabel] (`avd_out`) when a graph is
/// emitted. Parameter order inside every `adelay` stage is fixed:
/// `delays`, then `all` when present. Each delay token uses a
/// canonical filter number plus the locked `ms` suffix. This
/// compiler never emits `acrossfade`, `afade`, `adeclick`,
/// `adeclip`, `loudnorm`, `highpass`, `limiter`, or room-tone bed
/// filters, and never writes `enable=` detection expressions.
final class AvDelayFilterSpec {
  AvDelayFilterSpec({
    required this.filterGraph,
    required this.outputLabel,
  }) {
    requireNonEmpty(outputLabel, 'outputLabel');
    if (filterGraph.isNotEmpty && !filterGraph.contains('[$outputLabel]')) {
      throw ArgumentError.value(
        filterGraph,
        'filterGraph',
        'must end at label $outputLabel when non-empty',
      );
    }
    if (filterGraph.contains('acrossfade') ||
        filterGraph.contains('afade') ||
        filterGraph.contains('adeclick') ||
        filterGraph.contains('adeclip') ||
        filterGraph.contains('loudnorm') ||
        filterGraph.contains('highpass') ||
        filterGraph.contains('limiter') ||
        filterGraph.contains('aloop')) {
      throw ArgumentError.value(
        filterGraph,
        'filterGraph',
        'must not contain acrossfade, afade, adeclick, adeclip, '
            'loudnorm, highpass, limiter, or aloop',
      );
    }
  }

  static const jsonKeys = <String>[
    'usesFilterComplex',
    'usesAdelay',
    'filterGraph',
    'outputLabel',
  ];

  /// Canonical FFmpeg 7.1.5 output pad written by [compile].
  static const defaultOutputLabel = 'avd_out';

  /// Fixed `adelay` key order. `all` is omitted when the compiled
  /// delays list already covers every channel.
  static const adelayKeyOrder = <String>['delays', 'all'];

  /// Complete `-filter_complex` script ending at [outputLabel], or
  /// empty when report-only / all-zero / negative-delay.
  final String filterGraph;

  final String outputLabel;

  /// True when [filterGraph] is non-empty and should be passed as
  /// `-filter_complex`.
  bool get usesFilterComplex => filterGraph.isNotEmpty;

  /// True when the compiled graph applies `adelay`.
  bool get usesAdelay => filterGraph.contains('adelay=');

  /// Compile a graph for the effective (already clamped, non-negative,
  /// not-all-zero) delay list against [inputIndex].
  ///
  /// [delaysMs] is the `delays=` list in milliseconds. When [useAll]
  /// is true the locked `all=1` flag is appended so remaining
  /// channels receive the last value.
  static AvDelayFilterSpec compile({
    required List<double> delaysMs,
    required bool useAll,
    required int inputIndex,
  }) {
    requireInputIndex(inputIndex);
    if (delaysMs.isEmpty) {
      throw ArgumentError.value(delaysMs, 'delaysMs', 'must not be empty');
    }
    for (final delay in delaysMs) {
      requireFinite(delay, 'delaysMs');
      if (delay < avDelayMsMin - avDelayEpsilonMs) {
        throw ArgumentError.value(
          delay,
          'delaysMs',
          'compile() does not emit negative delays',
        );
      }
    }
    if (delaysMs.every((delay) => nearlyEqualMs(delay, 0))) {
      throw ArgumentError.value(
        delaysMs,
        'delaysMs',
        'compile() does not emit a no-op adelay=0 graph',
      );
    }

    final delaysToken = delaysMs
        .map((delay) => '${formatFilterOption(delay)}ms')
        .join('|');
    final parts = <String>['delays=$delaysToken'];
    if (useAll) {
      parts.add('all=1');
    }
    return AvDelayFilterSpec(
      filterGraph:
          '[$inputIndex:a]adelay=${parts.join(':')}[$defaultOutputLabel]',
      outputLabel: defaultOutputLabel,
    );
  }

  /// Empty graph helper used by report-only, all-zero, and errors.
  static AvDelayFilterSpec empty() {
    return AvDelayFilterSpec(
      filterGraph: '',
      outputLabel: defaultOutputLabel,
    );
  }

  Map<String, Object?> toJson() => {
    'usesFilterComplex': usesFilterComplex,
    'usesAdelay': usesAdelay,
    'filterGraph': filterGraph,
    'outputLabel': outputLabel,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static AvDelayFilterSpec fromJson(Map<String, Object?> json) {
    final spec = AvDelayFilterSpec(
      filterGraph: requireJsonStringArg(json, 'filterGraph'),
      outputLabel: requireJsonStringArg(json, 'outputLabel'),
    );
    final usesComplex = requireJsonBoolArg(json, 'usesFilterComplex');
    if (usesComplex != spec.usesFilterComplex) {
      throw ArgumentError.value(
        usesComplex,
        'usesFilterComplex',
        'must match computed value ${spec.usesFilterComplex}',
      );
    }
    final usesAdelay = requireJsonBoolArg(json, 'usesAdelay');
    if (usesAdelay != spec.usesAdelay) {
      throw ArgumentError.value(
        usesAdelay,
        'usesAdelay',
        'must match computed value ${spec.usesAdelay}',
      );
    }
    return spec;
  }

  @override
  bool operator ==(Object other) {
    return other is AvDelayFilterSpec &&
        other.filterGraph == filterGraph &&
        other.outputLabel == outputLabel;
  }

  @override
  int get hashCode => Object.hash(filterGraph, outputLabel);
}
