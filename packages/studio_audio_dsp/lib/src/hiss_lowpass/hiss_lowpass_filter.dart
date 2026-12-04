/// Deterministic FFmpeg 7.1.5 standalone hiss lowpass filter-graph
/// compiler. Web-safe: no dart:io.
library;

import 'hiss_lowpass_units.dart';

/// A complete `-af` / `-filter_complex` graph that applies a single
/// program-level `lowpass` to one audio stream, or an empty graph
/// when the report-only / invalid-cutoff / invalid-geometry /
/// nyquist-below-range paths are used (PCM unchanged).
///
/// The output pad is always [outputLabel] (`hlp_out`) when a graph is
/// emitted. Parameter order inside every `lowpass` stage is fixed:
/// `f`, then `poles`, then `mix`. All three keys are always written.
/// Canonical filter numbers use a trailing `.0` for exact integers.
/// This compiler never emits `highpass`, `afftdn`, `deesser`,
/// `adeclick`, `adeclip`, `acrossfade`, `afade`, `loudnorm`,
/// `adelay`, a room-tone bed, width EQ knobs, channel subsets,
/// `enable=` expressions, or a cascaded multi-stage lowpass, and
/// never writes the FFmpeg default cutoff of 500 Hz.
final class HissLowpassFilterSpec {
  HissLowpassFilterSpec({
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
    if (filterGraph.contains('highpass') ||
        filterGraph.contains('afftdn') ||
        filterGraph.contains('deesser') ||
        filterGraph.contains('adeclick') ||
        filterGraph.contains('adeclip') ||
        filterGraph.contains('acrossfade') ||
        filterGraph.contains('afade') ||
        filterGraph.contains('loudnorm') ||
        filterGraph.contains('adelay') ||
        filterGraph.contains('aloop') ||
        filterGraph.contains('anoisesrc') ||
        filterGraph.contains('width_type') ||
        filterGraph.contains('enable=') ||
        filterGraph.contains('outdoor_wind_rumble') ||
        filterGraph.contains('rumble_cut_40') ||
        filterGraph.contains('rumble_cut_80') ||
        filterGraph.contains('rumble_cut_120')) {
      throw ArgumentError.value(
        filterGraph,
        'filterGraph',
        'must not contain highpass, afftdn, deesser, adeclick, '
            'adeclip, acrossfade, afade, loudnorm, adelay, aloop, '
            'anoisesrc, width_type, enable=, outdoor_wind_rumble, or '
            'rumble highpass preset ids',
      );
    }
    if (_lowpassStageCount(filterGraph) > 1) {
      throw ArgumentError.value(
        filterGraph,
        'filterGraph',
        'must not contain a cascaded multi-stage lowpass',
      );
    }
    if (emitsFfmpegDefaultCutoff(filterGraph)) {
      throw ArgumentError.value(
        filterGraph,
        'filterGraph',
        'must not emit the FFmpeg lowpass default of 500 Hz',
      );
    }
  }

  static const jsonKeys = <String>[
    'usesFilterComplex',
    'usesLowpass',
    'filterGraph',
    'outputLabel',
  ];

  /// Canonical FFmpeg 7.1.5 output pad written by [compile].
  static const defaultOutputLabel = 'hlp_out';

  /// Fixed `lowpass` key order. All three keys are always emitted.
  static const lowpassKeyOrder = <String>['f', 'poles', 'mix'];

  /// Complete `-filter_complex` script ending at [outputLabel], or
  /// empty when report-only / invalid input.
  final String filterGraph;

  final String outputLabel;

  /// True when [filterGraph] is non-empty and should be passed as
  /// `-filter_complex`.
  bool get usesFilterComplex => filterGraph.isNotEmpty;

  /// True when the compiled graph applies `lowpass`.
  bool get usesLowpass => filterGraph.contains('lowpass=');

  /// Compile a graph for an already-clamped, in-range hiss cutoff.
  ///
  /// [cutoffHz] must already be inside the session's applied range
  /// `[appliedCutoffMinHz(sampleRateHz), appliedCutoffMaxHz(sampleRateHz)]`.
  /// [poles] must be 1 or 2. [mix] must already be inside 0..1. The
  /// session must not be in the `nyquist_below_hiss_range` state.
  static HissLowpassFilterSpec compile({
    required double cutoffHz,
    required int poles,
    required double mix,
    required int inputIndex,
    required int sampleRateHz,
  }) {
    if (!isValidInputIndex(inputIndex)) {
      throw ArgumentError.value(
        inputIndex,
        'inputIndex',
        'must be in 0..$hissLowpassInputIndexMax',
      );
    }
    if (!isValidSampleRate(sampleRateHz)) {
      throw ArgumentError.value(
        sampleRateHz,
        'sampleRateHz',
        'must be in $hissLowpassSampleRateMin..$hissLowpassSampleRateMax',
      );
    }
    if (nyquistBelowHissRange(sampleRateHz)) {
      throw ArgumentError.value(
        sampleRateHz,
        'sampleRateHz',
        'compile() refuses sessions whose Nyquist-safe cap is below '
            '$hissLowpassCutoffHzMin Hz',
      );
    }
    requireFinite(cutoffHz, 'cutoffHz');
    final min = appliedCutoffMinHz(sampleRateHz);
    final max = appliedCutoffMaxHz(sampleRateHz);
    if (cutoffHz < min || cutoffHz > max) {
      throw ArgumentError.value(
        cutoffHz,
        'cutoffHz',
        'compile() only emits cutoffs in $min..$max Hz for this '
            'session',
      );
    }
    if (!isLegalPoles(poles)) {
      throw ArgumentError.value(
        poles,
        'poles',
        'compile() only emits poles 1 or 2',
      );
    }
    requireInRange(mix, 'mix', hissLowpassMixMin, hissLowpassMixMax);

    final parts = <String>[
      'f=${formatFilterOption(cutoffHz)}',
      'poles=$poles',
      'mix=${formatFilterOption(mix)}',
    ];
    return HissLowpassFilterSpec(
      filterGraph:
          '[$inputIndex:a]lowpass=${parts.join(':')}[$defaultOutputLabel]',
      outputLabel: defaultOutputLabel,
    );
  }

  /// Empty graph helper used by report-only and structured errors.
  static HissLowpassFilterSpec empty() {
    return HissLowpassFilterSpec(
      filterGraph: '',
      outputLabel: defaultOutputLabel,
    );
  }

  static int _lowpassStageCount(String graph) {
    if (graph.isEmpty) return 0;
    var count = 0;
    var start = 0;
    while (true) {
      final index = graph.indexOf('lowpass=', start);
      if (index < 0) return count;
      count += 1;
      start = index + 'lowpass='.length;
    }
  }

  Map<String, Object?> toJson() => {
    'usesFilterComplex': usesFilterComplex,
    'usesLowpass': usesLowpass,
    'filterGraph': filterGraph,
    'outputLabel': outputLabel,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static HissLowpassFilterSpec fromJson(Map<String, Object?> json) {
    final spec = HissLowpassFilterSpec(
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
    final usesLowpass = requireJsonBoolArg(json, 'usesLowpass');
    if (usesLowpass != spec.usesLowpass) {
      throw ArgumentError.value(
        usesLowpass,
        'usesLowpass',
        'must match computed value ${spec.usesLowpass}',
      );
    }
    return spec;
  }

  @override
  bool operator ==(Object other) {
    return other is HissLowpassFilterSpec &&
        other.filterGraph == filterGraph &&
        other.outputLabel == outputLabel;
  }

  @override
  int get hashCode => Object.hash(filterGraph, outputLabel);
}
