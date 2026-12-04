/// Deterministic FFmpeg 7.1.5 program bookend afade filter-graph
/// compiler. Web-safe: no dart:io.
library;

import 'bookend_afade_curve.dart';
import 'bookend_afade_units.dart';

/// A complete `-af` / `-filter_complex` graph that applies program-
/// level `afade` bookends to one audio stream, or an empty graph when
/// the report-only preset is used or fade durations exceed the
/// program (PCM unchanged).
///
/// The output pad is always [outputLabel] (`ba_out`) when a graph is
/// emitted. Parameter order inside every `afade` stage is fixed (see
/// the units library notes). This compiler never emits `acrossfade`,
/// `adeclick`, `adeclip`, `loudnorm`, `limiter`, `adelay`, or
/// room-tone bed filters.
final class BookendAfadeFilterSpec {
  BookendAfadeFilterSpec({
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
        filterGraph.contains('adeclick') ||
        filterGraph.contains('adeclip') ||
        filterGraph.contains('loudnorm') ||
        filterGraph.contains('limiter') ||
        filterGraph.contains('adelay') ||
        filterGraph.contains('aloop')) {
      throw ArgumentError.value(
        filterGraph,
        'filterGraph',
        'must not contain acrossfade, adeclick, adeclip, loudnorm, '
            'limiter, adelay, or aloop',
      );
    }
  }

  static const jsonKeys = <String>[
    'usesFilterComplex',
    'usesAfade',
    'filterGraph',
    'outputLabel',
  ];

  /// Canonical FFmpeg 7.1.5 output pad written by [compile].
  static const defaultOutputLabel = 'ba_out';

  /// Fixed `afade` key order for every compiled stage.
  static const afadeKeyOrder = <String>[
    'type',
    'start_time',
    'duration',
    'curve',
  ];

  /// Complete `-filter_complex` script ending at [outputLabel], or
  /// empty when report-only / exceeds-duration.
  final String filterGraph;

  final String outputLabel;

  /// True when [filterGraph] is non-empty and should be passed as
  /// `-filter_complex`.
  bool get usesFilterComplex => filterGraph.isNotEmpty;

  /// True when the compiled graph applies `afade`.
  bool get usesAfade => filterGraph.contains('afade=');

  /// Compile a graph for the effective fade durations and curve
  /// against [inputIndex]. Fade-in starts at 0; fade-out starts at
  /// [programDurationSec] - [fadeOutSec]. Zero durations omit that
  /// stage. An empty result is returned when both durations are zero
  /// (caller decides report-only / exceeds semantics).
  static BookendAfadeFilterSpec compile({
    required double programDurationSec,
    required double fadeInSec,
    required double fadeOutSec,
    required BookendAfadeCurve curve,
    required int inputIndex,
  }) {
    requireInputIndex(inputIndex);
    requireInRange(
      programDurationSec,
      'programDurationSec',
      bookendAfadeEpsilon,
      bookendAfadeTimeMax,
    );
    requireInRange(
      fadeInSec,
      'fadeInSec',
      bookendAfadeTimeMin,
      bookendAfadeTimeMax,
    );
    requireInRange(
      fadeOutSec,
      'fadeOutSec',
      bookendAfadeTimeMin,
      bookendAfadeTimeMax,
    );

    final stages = <String>[];
    if (fadeInSec > bookendAfadeEpsilon) {
      stages.add(_afade(type: 'in', startTime: 0.0, duration: fadeInSec, curve: curve));
    }
    if (fadeOutSec > bookendAfadeEpsilon) {
      final start = canonicalizeBookendAfadeDouble(
        programDurationSec - fadeOutSec,
      );
      stages.add(
        _afade(
          type: 'out',
          startTime: start,
          duration: fadeOutSec,
          curve: curve,
        ),
      );
    }
    if (stages.isEmpty) {
      return BookendAfadeFilterSpec(
        filterGraph: '',
        outputLabel: defaultOutputLabel,
      );
    }
    return BookendAfadeFilterSpec(
      filterGraph:
          '[$inputIndex:a]${stages.join(',')}[$defaultOutputLabel]',
      outputLabel: defaultOutputLabel,
    );
  }

  /// Empty graph helper used by report-only and exceeds-duration.
  static BookendAfadeFilterSpec empty() {
    return BookendAfadeFilterSpec(
      filterGraph: '',
      outputLabel: defaultOutputLabel,
    );
  }

  static String _afade({
    required String type,
    required double startTime,
    required double duration,
    required BookendAfadeCurve curve,
  }) {
    final parts = <String>[
      'type=$type',
      'start_time=${formatFilterOption(startTime)}',
      'duration=${formatFilterOption(duration)}',
      'curve=${curve.ffmpegName}',
    ];
    return 'afade=${parts.join(':')}';
  }

  Map<String, Object?> toJson() => {
    'usesFilterComplex': usesFilterComplex,
    'usesAfade': usesAfade,
    'filterGraph': filterGraph,
    'outputLabel': outputLabel,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static BookendAfadeFilterSpec fromJson(Map<String, Object?> json) {
    final spec = BookendAfadeFilterSpec(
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
    final usesAfade = requireJsonBoolArg(json, 'usesAfade');
    if (usesAfade != spec.usesAfade) {
      throw ArgumentError.value(
        usesAfade,
        'usesAfade',
        'must match computed value ${spec.usesAfade}',
      );
    }
    return spec;
  }

  @override
  bool operator ==(Object other) {
    return other is BookendAfadeFilterSpec &&
        other.filterGraph == filterGraph &&
        other.outputLabel == outputLabel;
  }

  @override
  int get hashCode => Object.hash(filterGraph, outputLabel);
}
