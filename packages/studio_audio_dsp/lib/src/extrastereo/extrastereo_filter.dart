/// Deterministic FFmpeg 7.1.5 standalone stereo-widen
/// filter-graph compiler. Web-safe: no dart:io.
library;

import 'extrastereo_units.dart';

/// A complete `-af` / `-filter_complex` graph that applies one
/// program-level `extrastereo` stage to one stereo audio stream,
/// or an empty graph when the report-only / invalid-spec /
/// insufficient-spec / unsupported-layout paths are used (PCM
/// unchanged).
///
/// The output pad is always [outputLabel] (`es_out`) when a
/// graph is emitted. Parameter order inside every `extrastereo`
/// stage is fixed: `m`, then `c`. Both keys are always written.
/// This compiler never emits `enable=`, `stereowiden`,
/// `crossfeed`, `bs2b`, `stereotools`, `dialoguenhance`,
/// `aemphasis`, `highpass`, `lowpass`, `bandreject`, the pads
/// `aem_out` / `rhp_out` / `hlp_out` / `mhn_out`, `c=true`, or
/// a bare default `extrastereo`.
final class ExtrastereoFilterSpec {
  ExtrastereoFilterSpec({
    required this.filterGraph,
    required this.outputLabel,
  }) {
    requireNonEmpty(outputLabel, 'outputLabel');
    if (outputLabel == 'aem_out' ||
        outputLabel == 'rhp_out' ||
        outputLabel == 'hlp_out' ||
        outputLabel == 'mhn_out') {
      throw ArgumentError.value(
        outputLabel,
        'outputLabel',
        'must not reuse aem_out, rhp_out, hlp_out, or mhn_out',
      );
    }
    if (filterGraph.isNotEmpty && !filterGraph.contains('[$outputLabel]')) {
      throw ArgumentError.value(
        filterGraph,
        'filterGraph',
        'must end at label $outputLabel when non-empty',
      );
    }
    if (filterGraph.contains('stereowiden') ||
        filterGraph.contains('crossfeed') ||
        filterGraph.contains('bs2b') ||
        filterGraph.contains('stereotools') ||
        filterGraph.contains('dialoguenhance') ||
        filterGraph.contains('aemphasis') ||
        filterGraph.contains('highpass') ||
        filterGraph.contains('lowpass') ||
        filterGraph.contains('bandreject') ||
        filterGraph.contains('treble') ||
        filterGraph.contains('bass') ||
        filterGraph.contains('equalizer') ||
        filterGraph.contains('firequalizer') ||
        filterGraph.contains('asubcut') ||
        filterGraph.contains('loudnorm') ||
        filterGraph.contains('adeclick') ||
        filterGraph.contains('adeclip') ||
        filterGraph.contains('acrossfade') ||
        filterGraph.contains('afade') ||
        filterGraph.contains('adelay') ||
        filterGraph.contains('aloop') ||
        filterGraph.contains('anoisesrc') ||
        filterGraph.contains('enable=') ||
        filterGraph.contains('c=true') ||
        filterGraph.contains('[aem_out]') ||
        filterGraph.contains('[rhp_out]') ||
        filterGraph.contains('[hlp_out]') ||
        filterGraph.contains('[mhn_out]') ||
        filterGraph.contains('outdoor_wind_rumble') ||
        filterGraph.contains('rumble_cut_') ||
        filterGraph.contains('hiss_cut_') ||
        filterGraph.contains('hum_notch_') ||
        filterGraph.contains('deemph_')) {
      throw ArgumentError.value(
        filterGraph,
        'filterGraph',
        'must not contain stereowiden, crossfeed, bs2b, '
            'stereotools, dialoguenhance, aemphasis, highpass, '
            'lowpass, bandreject, treble, bass, equalizer, '
            'firequalizer, asubcut, loudnorm, adeclick, adeclip, '
            'acrossfade, afade, adelay, aloop, anoisesrc, enable=, '
            'c=true, aem_out, rhp_out, hlp_out, mhn_out, or '
            'occupied deemph / rumble / hiss / hum / cleanup '
            'preset ids',
      );
    }
    if (emitsBareExtrastereo(filterGraph)) {
      throw ArgumentError.value(
        filterGraph,
        'filterGraph',
        'must not emit a bare extrastereo (the 7.1.5 defaults '
            'are m=2.5 and c=1, which change PCM)',
      );
    }
  }

  static const jsonKeys = <String>[
    'usesFilterComplex',
    'usesExtrastereo',
    'filterGraph',
    'outputLabel',
  ];

  /// Canonical FFmpeg 7.1.5 output pad written by [compile].
  static const defaultOutputLabel = 'es_out';

  /// Fixed `extrastereo` key order. Both keys are always emitted.
  static const extrastereoKeyOrder = <String>['m', 'c'];

  /// Complete `-filter_complex` script ending at [outputLabel], or
  /// empty when report-only / invalid input.
  final String filterGraph;

  final String outputLabel;

  /// True when [filterGraph] is non-empty and should be passed as
  /// `-filter_complex`.
  bool get usesFilterComplex => filterGraph.isNotEmpty;

  /// True when the compiled graph applies `extrastereo`.
  bool get usesExtrastereo => filterGraph.contains('extrastereo=');

  /// Compile a graph for an already-accepted difference
  /// coefficient. [m] must be in `1 < m ≤ 10`. Clipping is
  /// always written as `c=1`.
  static ExtrastereoFilterSpec compile({
    required double m,
    required int inputIndex,
  }) {
    if (!isValidInputIndex(inputIndex)) {
      throw ArgumentError.value(
        inputIndex,
        'inputIndex',
        'must be in 0..$extrastereoInputIndexMax',
      );
    }
    if (!isLegalApplyM(m)) {
      throw ArgumentError.value(
        m,
        'm',
        'compile() only emits 1 < m ≤ $extrastereoMMax',
      );
    }

    final mText = formatCanonicalDouble(m);
    return ExtrastereoFilterSpec(
      filterGraph:
          '[$inputIndex:a]extrastereo=m=$mText:c=$extrastereoDefaultC'
          '[$defaultOutputLabel]',
      outputLabel: defaultOutputLabel,
    );
  }

  /// Empty graph helper used by report-only and structured errors.
  static ExtrastereoFilterSpec empty() {
    return ExtrastereoFilterSpec(
      filterGraph: '',
      outputLabel: defaultOutputLabel,
    );
  }

  Map<String, Object?> toJson() => {
    'usesFilterComplex': usesFilterComplex,
    'usesExtrastereo': usesExtrastereo,
    'filterGraph': filterGraph,
    'outputLabel': outputLabel,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static ExtrastereoFilterSpec fromJson(Map<String, Object?> json) {
    final spec = ExtrastereoFilterSpec(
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
    final usesExtrastereo = requireJsonBoolArg(json, 'usesExtrastereo');
    if (usesExtrastereo != spec.usesExtrastereo) {
      throw ArgumentError.value(
        usesExtrastereo,
        'usesExtrastereo',
        'must match computed value ${spec.usesExtrastereo}',
      );
    }
    return spec;
  }

  @override
  bool operator ==(Object other) {
    return other is ExtrastereoFilterSpec &&
        other.filterGraph == filterGraph &&
        other.outputLabel == outputLabel;
  }

  @override
  int get hashCode => Object.hash(filterGraph, outputLabel);
}
