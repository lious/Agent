/// Deterministic FFmpeg 7.1.5 standalone de-emphasis
/// filter-graph compiler. Web-safe: no dart:io.
library;

import 'aemphasis_units.dart';

/// A complete `-af` / `-filter_complex` graph that applies one
/// program-level `aemphasis` stage to one audio stream, or an
/// empty graph when the report-only / invalid-spec /
/// invalid-geometry / unsupported-production paths are used (PCM
/// unchanged).
///
/// The output pad is always [outputLabel] (`aem_out`) when a
/// graph is emitted. Parameter order inside every `aemphasis`
/// stage is fixed: `mode`, then `type`. Both keys are always
/// written. This compiler never emits `level_in`, `level_out`,
/// `enable=`, `highpass`, `lowpass`, `treble`, `bass`,
/// `equalizer`, `firequalizer`, `bandreject`, `asubcut`,
/// `loudnorm`, `dialoguenhance`, `adeclick`, `adeclip`,
/// `acrossfade`, `afade`, `adelay`, a room-tone bed, the pads
/// `rhp_out` / `hlp_out` / `mhn_out`, or a bare default
/// `aemphasis`.
final class AemphasisFilterSpec {
  AemphasisFilterSpec({required this.filterGraph, required this.outputLabel}) {
    requireNonEmpty(outputLabel, 'outputLabel');
    if (outputLabel == 'rhp_out' ||
        outputLabel == 'hlp_out' ||
        outputLabel == 'mhn_out') {
      throw ArgumentError.value(
        outputLabel,
        'outputLabel',
        'must not reuse rhp_out, hlp_out, or mhn_out',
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
        filterGraph.contains('treble') ||
        filterGraph.contains('bass') ||
        filterGraph.contains('equalizer') ||
        filterGraph.contains('firequalizer') ||
        filterGraph.contains('bandreject') ||
        filterGraph.contains('asubcut') ||
        filterGraph.contains('loudnorm') ||
        filterGraph.contains('dialoguenhance') ||
        filterGraph.contains('adeclick') ||
        filterGraph.contains('adeclip') ||
        filterGraph.contains('acrossfade') ||
        filterGraph.contains('afade') ||
        filterGraph.contains('adelay') ||
        filterGraph.contains('aloop') ||
        filterGraph.contains('anoisesrc') ||
        filterGraph.contains('enable=') ||
        filterGraph.contains('level_in') ||
        filterGraph.contains('level_out') ||
        filterGraph.contains('[rhp_out]') ||
        filterGraph.contains('[hlp_out]') ||
        filterGraph.contains('[mhn_out]') ||
        filterGraph.contains('outdoor_wind_rumble') ||
        filterGraph.contains('rumble_cut_') ||
        filterGraph.contains('hiss_cut_') ||
        filterGraph.contains('hum_notch_')) {
      throw ArgumentError.value(
        filterGraph,
        'filterGraph',
        'must not contain highpass, lowpass, treble, bass, '
            'equalizer, firequalizer, bandreject, asubcut, '
            'loudnorm, dialoguenhance, adeclick, adeclip, '
            'acrossfade, afade, adelay, aloop, anoisesrc, enable=, '
            'level_in, level_out, rhp_out, hlp_out, mhn_out, or '
            'occupied rumble / hiss / hum / cleanup preset ids',
      );
    }
    if (emitsBareAemphasis(filterGraph)) {
      throw ArgumentError.value(
        filterGraph,
        'filterGraph',
        'must not emit a bare aemphasis (the 7.1.5 defaults are '
            'mode=reproduction and type=cd, which change PCM)',
      );
    }
  }

  static const jsonKeys = <String>[
    'usesFilterComplex',
    'usesAemphasis',
    'filterGraph',
    'outputLabel',
  ];

  /// Canonical FFmpeg 7.1.5 output pad written by [compile].
  static const defaultOutputLabel = 'aem_out';

  /// Fixed `aemphasis` key order. Both keys are always emitted.
  static const aemphasisKeyOrder = <String>['mode', 'type'];

  /// Complete `-filter_complex` script ending at [outputLabel], or
  /// empty when report-only / invalid input.
  final String filterGraph;

  final String outputLabel;

  /// True when [filterGraph] is non-empty and should be passed as
  /// `-filter_complex`.
  bool get usesFilterComplex => filterGraph.isNotEmpty;

  /// True when the compiled graph applies `aemphasis`.
  bool get usesAemphasis => filterGraph.contains('aemphasis=');

  /// Compile a graph for an already-accepted type and
  /// reproduction mode.
  ///
  /// [type] must be one of `cd`, `riaa`, `75fm`, `50fm`. [mode]
  /// must be `reproduction`. Levels are omitted.
  static AemphasisFilterSpec compile({
    required String type,
    required String mode,
    required int inputIndex,
  }) {
    if (!isValidInputIndex(inputIndex)) {
      throw ArgumentError.value(
        inputIndex,
        'inputIndex',
        'must be in 0..$aemphasisInputIndexMax',
      );
    }
    if (!isAcceptedApplyType(type)) {
      throw ArgumentError.value(
        type,
        'type',
        'compile() only emits cd, riaa, 75fm, or 50fm',
      );
    }
    if (!isReproductionMode(mode)) {
      throw ArgumentError.value(
        mode,
        'mode',
        'compile() only emits mode=reproduction',
      );
    }

    return AemphasisFilterSpec(
      filterGraph:
          '[$inputIndex:a]aemphasis=mode=$mode:type=$type'
          '[$defaultOutputLabel]',
      outputLabel: defaultOutputLabel,
    );
  }

  /// Empty graph helper used by report-only and structured errors.
  static AemphasisFilterSpec empty() {
    return AemphasisFilterSpec(
      filterGraph: '',
      outputLabel: defaultOutputLabel,
    );
  }

  Map<String, Object?> toJson() => {
    'usesFilterComplex': usesFilterComplex,
    'usesAemphasis': usesAemphasis,
    'filterGraph': filterGraph,
    'outputLabel': outputLabel,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static AemphasisFilterSpec fromJson(Map<String, Object?> json) {
    final spec = AemphasisFilterSpec(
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
    final usesAemphasis = requireJsonBoolArg(json, 'usesAemphasis');
    if (usesAemphasis != spec.usesAemphasis) {
      throw ArgumentError.value(
        usesAemphasis,
        'usesAemphasis',
        'must match computed value ${spec.usesAemphasis}',
      );
    }
    return spec;
  }

  @override
  bool operator ==(Object other) {
    return other is AemphasisFilterSpec &&
        other.filterGraph == filterGraph &&
        other.outputLabel == outputLabel;
  }

  @override
  int get hashCode => Object.hash(filterGraph, outputLabel);
}
