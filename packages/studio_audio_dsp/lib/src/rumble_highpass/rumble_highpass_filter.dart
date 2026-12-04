/// Deterministic FFmpeg 7.1.5 standalone rumble highpass filter-graph
/// compiler. Web-safe: no dart:io.
library;

import 'rumble_highpass_units.dart';

/// A complete `-af` / `-filter_complex` graph that applies a single
/// program-level `highpass` to one audio stream, or an empty graph
/// when the report-only / invalid-cutoff / invalid-geometry paths
/// are used (PCM unchanged).
///
/// The output pad is always [outputLabel] (`rhp_out`) when a graph is
/// emitted. Parameter order inside every `highpass` stage is fixed:
/// `f`, then `poles`, then `mix`. All three keys are always written.
/// Canonical filter numbers use a trailing `.0` for exact integers.
/// This compiler never emits `afftdn`, `adeclick`, `adeclip`,
/// `acrossfade`, `afade`, `loudnorm`, `adelay`, `lowpass`, a
/// room-tone bed, width EQ knobs, channel subsets, `enable=`
/// expressions, or a cascaded multi-stage highpass, and never writes
/// the FFmpeg default cutoff of 3000 Hz.
final class RumbleHighpassFilterSpec {
  RumbleHighpassFilterSpec({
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
    if (filterGraph.contains('afftdn') ||
        filterGraph.contains('adeclick') ||
        filterGraph.contains('adeclip') ||
        filterGraph.contains('acrossfade') ||
        filterGraph.contains('afade') ||
        filterGraph.contains('loudnorm') ||
        filterGraph.contains('adelay') ||
        filterGraph.contains('lowpass') ||
        filterGraph.contains('aloop') ||
        filterGraph.contains('anoisesrc') ||
        filterGraph.contains('width_type') ||
        filterGraph.contains('enable=') ||
        filterGraph.contains('outdoor_wind_rumble')) {
      throw ArgumentError.value(
        filterGraph,
        'filterGraph',
        'must not contain afftdn, adeclick, adeclip, acrossfade, '
            'afade, loudnorm, adelay, lowpass, aloop, anoisesrc, '
            'width_type, enable=, or outdoor_wind_rumble',
      );
    }
    if (_highpassStageCount(filterGraph) > 1) {
      throw ArgumentError.value(
        filterGraph,
        'filterGraph',
        'must not contain a cascaded multi-stage highpass',
      );
    }
    if (filterGraph.contains('f=3000') ||
        filterGraph.contains('frequency=3000')) {
      throw ArgumentError.value(
        filterGraph,
        'filterGraph',
        'must not emit the FFmpeg highpass default of 3000 Hz',
      );
    }
  }

  static const jsonKeys = <String>[
    'usesFilterComplex',
    'usesHighpass',
    'filterGraph',
    'outputLabel',
  ];

  /// Canonical FFmpeg 7.1.5 output pad written by [compile].
  static const defaultOutputLabel = 'rhp_out';

  /// Fixed `highpass` key order. All three keys are always emitted.
  static const highpassKeyOrder = <String>['f', 'poles', 'mix'];

  /// Complete `-filter_complex` script ending at [outputLabel], or
  /// empty when report-only / invalid input.
  final String filterGraph;

  final String outputLabel;

  /// True when [filterGraph] is non-empty and should be passed as
  /// `-filter_complex`.
  bool get usesFilterComplex => filterGraph.isNotEmpty;

  /// True when the compiled graph applies `highpass`.
  bool get usesHighpass => filterGraph.contains('highpass=');

  /// Compile a graph for an already-clamped, in-range rumble cutoff.
  ///
  /// [cutoffHz] must already be inside [rumbleHighpassCutoffHzMin]
  /// ..[rumbleHighpassCutoffHzMax]. [poles] must be 1 or 2. [mix]
  /// must already be inside 0..1.
  static RumbleHighpassFilterSpec compile({
    required double cutoffHz,
    required int poles,
    required double mix,
    required int inputIndex,
  }) {
    if (!isValidInputIndex(inputIndex)) {
      throw ArgumentError.value(
        inputIndex,
        'inputIndex',
        'must be in 0..$rumbleHighpassInputIndexMax',
      );
    }
    requireFinite(cutoffHz, 'cutoffHz');
    if (cutoffHz < rumbleHighpassCutoffHzMin ||
        cutoffHz > rumbleHighpassCutoffHzMax) {
      throw ArgumentError.value(
        cutoffHz,
        'cutoffHz',
        'compile() only emits cutoffs in '
            '$rumbleHighpassCutoffHzMin..$rumbleHighpassCutoffHzMax Hz',
      );
    }
    if (!isLegalPoles(poles)) {
      throw ArgumentError.value(
        poles,
        'poles',
        'compile() only emits poles 1 or 2',
      );
    }
    requireInRange(mix, 'mix', rumbleHighpassMixMin, rumbleHighpassMixMax);

    final parts = <String>[
      'f=${formatFilterOption(cutoffHz)}',
      'poles=$poles',
      'mix=${formatFilterOption(mix)}',
    ];
    return RumbleHighpassFilterSpec(
      filterGraph:
          '[$inputIndex:a]highpass=${parts.join(':')}[$defaultOutputLabel]',
      outputLabel: defaultOutputLabel,
    );
  }

  /// Empty graph helper used by report-only and structured errors.
  static RumbleHighpassFilterSpec empty() {
    return RumbleHighpassFilterSpec(
      filterGraph: '',
      outputLabel: defaultOutputLabel,
    );
  }

  static int _highpassStageCount(String graph) {
    if (graph.isEmpty) return 0;
    var count = 0;
    var start = 0;
    while (true) {
      final index = graph.indexOf('highpass=', start);
      if (index < 0) return count;
      count += 1;
      start = index + 'highpass='.length;
    }
  }

  Map<String, Object?> toJson() => {
    'usesFilterComplex': usesFilterComplex,
    'usesHighpass': usesHighpass,
    'filterGraph': filterGraph,
    'outputLabel': outputLabel,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static RumbleHighpassFilterSpec fromJson(Map<String, Object?> json) {
    final spec = RumbleHighpassFilterSpec(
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
    final usesHighpass = requireJsonBoolArg(json, 'usesHighpass');
    if (usesHighpass != spec.usesHighpass) {
      throw ArgumentError.value(
        usesHighpass,
        'usesHighpass',
        'must match computed value ${spec.usesHighpass}',
      );
    }
    return spec;
  }

  @override
  bool operator ==(Object other) {
    return other is RumbleHighpassFilterSpec &&
        other.filterGraph == filterGraph &&
        other.outputLabel == outputLabel;
  }

  @override
  int get hashCode => Object.hash(filterGraph, outputLabel);
}
