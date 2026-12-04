/// Deterministic FFmpeg 7.1.5 standalone mains-hum notch
/// filter-graph compiler. Web-safe: no dart:io.
library;

import 'mains_hum_notch_units.dart';

/// A complete `-af` / `-filter_complex` graph that applies one or
/// more program-level `bandreject` stages to one audio stream, or
/// an empty graph when the report-only / invalid-frequency /
/// invalid-geometry / frequency-above-Nyquist paths are used (PCM
/// unchanged).
///
/// The output pad is always [outputLabel] (`mhn_out`) when a graph
/// is emitted. Parameter order inside every `bandreject` stage is
/// fixed: `f`, then `width_type`, then `width`, then `mix`. All
/// four keys are always written. Canonical filter numbers use a
/// trailing `.0` for exact integers. This compiler never emits
/// `highpass`, `lowpass`, `afftdn`, `deesser`, `equalizer`,
/// `adeclick`, `adeclip`, `acrossfade`, `afade`, `loudnorm`,
/// `adelay`, a room-tone bed, channel subsets, `enable=`
/// expressions, the pads `rhp_out` / `hlp_out`, a bare default
/// `bandreject`, or the FFmpeg default frequency of 3000 Hz.
final class MainsHumNotchFilterSpec {
  MainsHumNotchFilterSpec({
    required this.filterGraph,
    required this.outputLabel,
  }) {
    requireNonEmpty(outputLabel, 'outputLabel');
    if (outputLabel == 'rhp_out' || outputLabel == 'hlp_out') {
      throw ArgumentError.value(
        outputLabel,
        'outputLabel',
        'must not reuse rhp_out or hlp_out',
      );
    }
    if (filterGraph.isNotEmpty && !filterGraph.contains('[$outputLabel]')) {
      throw ArgumentError.value(
        filterGraph,
        'filterGraph',
        'must end at label $outputLabel when non-empty',
      );
    }
    if (filterGraph.contains('highpass') ||
        filterGraph.contains('lowpass') ||
        filterGraph.contains('afftdn') ||
        filterGraph.contains('deesser') ||
        filterGraph.contains('equalizer') ||
        filterGraph.contains('adeclick') ||
        filterGraph.contains('adeclip') ||
        filterGraph.contains('acrossfade') ||
        filterGraph.contains('afade') ||
        filterGraph.contains('loudnorm') ||
        filterGraph.contains('adelay') ||
        filterGraph.contains('aloop') ||
        filterGraph.contains('anoisesrc') ||
        filterGraph.contains('enable=') ||
        filterGraph.contains('[rhp_out]') ||
        filterGraph.contains('[hlp_out]') ||
        filterGraph.contains('outdoor_wind_rumble') ||
        filterGraph.contains('rumble_cut_40') ||
        filterGraph.contains('rumble_cut_80') ||
        filterGraph.contains('rumble_cut_120') ||
        filterGraph.contains('hiss_cut_8k') ||
        filterGraph.contains('hiss_cut_10k') ||
        filterGraph.contains('hiss_cut_12k')) {
      throw ArgumentError.value(
        filterGraph,
        'filterGraph',
        'must not contain highpass, lowpass, afftdn, deesser, '
            'equalizer, adeclick, adeclip, acrossfade, afade, '
            'loudnorm, adelay, aloop, anoisesrc, enable=, rhp_out, '
            'hlp_out, outdoor_wind_rumble, rumble highpass preset '
            'ids, or hiss lowpass preset ids',
      );
    }
    if (emitsBareDefaultBandreject(filterGraph) ||
        emitsFfmpegDefaultFrequency(filterGraph)) {
      throw ArgumentError.value(
        filterGraph,
        'filterGraph',
        'must not emit a bare default bandreject or the FFmpeg '
            'bandreject default of 3000 Hz',
      );
    }
  }

  static const jsonKeys = <String>[
    'usesFilterComplex',
    'usesBandreject',
    'filterGraph',
    'outputLabel',
  ];

  /// Canonical FFmpeg 7.1.5 output pad written by [compile].
  static const defaultOutputLabel = 'mhn_out';

  /// Fixed `bandreject` key order. All four keys are always emitted.
  static const bandrejectKeyOrder = <String>['f', 'width_type', 'width', 'mix'];

  /// Complete `-filter_complex` script ending at [outputLabel], or
  /// empty when report-only / invalid input.
  final String filterGraph;

  final String outputLabel;

  /// True when [filterGraph] is non-empty and should be passed as
  /// `-filter_complex`.
  bool get usesFilterComplex => filterGraph.isNotEmpty;

  /// True when the compiled graph applies `bandreject`.
  bool get usesBandreject => filterGraph.contains('bandreject=');

  /// Compile a graph for an already-resolved, in-band notch set.
  ///
  /// [notchHz] must be one of the legal catalog sets
  /// (`[50]`, `[50, 150]`, `[50, 150, 250]`, `[60]`, `[60, 180]`,
  /// `[60, 180, 300]`), already strictly below Nyquist, and in
  /// ascending frequency order. Width and mix are the locked
  /// constants Q=5 and 1.0.
  static MainsHumNotchFilterSpec compile({
    required List<double> notchHz,
    required int inputIndex,
    required int sampleRateHz,
  }) {
    if (!isValidInputIndex(inputIndex)) {
      throw ArgumentError.value(
        inputIndex,
        'inputIndex',
        'must be in 0..$mainsHumNotchInputIndexMax',
      );
    }
    if (!isValidSampleRate(sampleRateHz)) {
      throw ArgumentError.value(
        sampleRateHz,
        'sampleRateHz',
        'must be in $mainsHumNotchSampleRateMin..$mainsHumNotchSampleRateMax',
      );
    }
    if (!isLegalNotchSet(notchHz)) {
      throw ArgumentError.value(
        notchHz,
        'notchHz',
        'compile() only emits catalog 50/150/250 or 60/180/300 '
            'prefixes',
      );
    }
    for (final frequency in notchHz) {
      if (!isStrictlyBelowNyquist(frequency, sampleRateHz)) {
        throw ArgumentError.value(
          frequency,
          'notchHz',
          'compile() only emits notches strictly below Nyquist '
              '(sr/2=${nyquistHz(sampleRateHz)})',
        );
      }
    }

    final stages = <String>[
      for (final frequency in notchHz)
        'bandreject='
            'f=${formatFilterOption(frequency)}:'
            'width_type=q:'
            'width=${formatFilterOption(mainsHumNotchWidth)}:'
            'mix=${formatFilterOption(mainsHumNotchMix)}',
    ];
    return MainsHumNotchFilterSpec(
      filterGraph: '[$inputIndex:a]${stages.join(',')}[$defaultOutputLabel]',
      outputLabel: defaultOutputLabel,
    );
  }

  /// Empty graph helper used by report-only and structured errors.
  static MainsHumNotchFilterSpec empty() {
    return MainsHumNotchFilterSpec(
      filterGraph: '',
      outputLabel: defaultOutputLabel,
    );
  }

  Map<String, Object?> toJson() => {
    'usesFilterComplex': usesFilterComplex,
    'usesBandreject': usesBandreject,
    'filterGraph': filterGraph,
    'outputLabel': outputLabel,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static MainsHumNotchFilterSpec fromJson(Map<String, Object?> json) {
    final spec = MainsHumNotchFilterSpec(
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
    final usesBandreject = requireJsonBoolArg(json, 'usesBandreject');
    if (usesBandreject != spec.usesBandreject) {
      throw ArgumentError.value(
        usesBandreject,
        'usesBandreject',
        'must match computed value ${spec.usesBandreject}',
      );
    }
    return spec;
  }

  @override
  bool operator ==(Object other) {
    return other is MainsHumNotchFilterSpec &&
        other.filterGraph == filterGraph &&
        other.outputLabel == outputLabel;
  }

  @override
  int get hashCode => Object.hash(filterGraph, outputLabel);
}
