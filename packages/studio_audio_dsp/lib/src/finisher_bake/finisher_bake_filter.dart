/// Deterministic FFmpeg 7.1.5 audio finisher-bake filter-graph
/// holder. Web-safe: no dart:io.
library;

import 'finisher_bake_units.dart';

/// A complete `-filter_complex` graph that stitches one or more
/// already-landed dynaudnorm / apad short graphs with rewritten
/// pads, or an empty graph when the report-only / invalid-spec /
/// insufficient-spec paths are used (PCM unchanged).
///
/// The output pad is always [outputLabel] (`aout`) when a graph is
/// emitted. Intermediate pads use `a1`, `a2`, …. This holder never
/// invents a second `dynaudnorm=` / `apad=` semantic; it only
/// records the stitched string the planner already built from child
/// planners. It never emits `loudnorm`, a bare `apad`, `enable=`,
/// leftover `dn_out` / `ap_out`, or a sample-rate / channel rewrite.
final class AudioFinisherBakeFilterSpec {
  AudioFinisherBakeFilterSpec({
    required this.filterGraph,
    required this.outputLabel,
  }) {
    requireNonEmpty(outputLabel, 'outputLabel');
    if (outputLabel == audioFinisherBakeDynaudnormChildPad ||
        outputLabel == audioFinisherBakeApadChildPad) {
      throw ArgumentError.value(
        outputLabel,
        'outputLabel',
        'must not reuse dn_out or ap_out',
      );
    }
    if (filterGraph.isNotEmpty && !filterGraph.contains('[$outputLabel]')) {
      throw ArgumentError.value(
        filterGraph,
        'filterGraph',
        'must end at label $outputLabel when non-empty',
      );
    }
    if (filterGraph.isNotEmpty && outputLabel != audioFinisherBakeOutputPad) {
      throw ArgumentError.value(
        outputLabel,
        'outputLabel',
        'applied bake graphs must end at $audioFinisherBakeOutputPad',
      );
    }
    if (filterGraph.contains('loudnorm') ||
        filterGraph.contains('alimiter') ||
        filterGraph.contains('asoftclip') ||
        filterGraph.contains('speechnorm') ||
        filterGraph.contains('silenceremove') ||
        filterGraph.contains('atrim') ||
        filterGraph.contains('enable=') ||
        filterGraph.contains('aresample=') ||
        filterGraph.contains('aformat=') ||
        filterGraph.contains('pan=') ||
        filterGraph.contains('channels=') ||
        retainsChildOutputPads(filterGraph)) {
      throw ArgumentError.value(
        filterGraph,
        'filterGraph',
        'must not contain loudnorm, alimiter, asoftclip, speechnorm, '
            'silenceremove, atrim, enable=, aresample=, aformat=, pan=, '
            'channels=, leftover dn_out, or leftover ap_out',
      );
    }
    if (emitsBareApad(filterGraph)) {
      throw ArgumentError.value(
        filterGraph,
        'filterGraph',
        'must not emit a bare apad (this 7.1.5 binary pads forever '
            'until an outer -t)',
      );
    }
  }

  static const jsonKeys = <String>[
    'usesFilterComplex',
    'usesDynaudnorm',
    'usesApad',
    'filterGraph',
    'outputLabel',
  ];

  /// Canonical FFmpeg 7.1.5 output pad written by applied bakes.
  static const defaultOutputLabel = audioFinisherBakeOutputPad;

  /// Complete `-filter_complex` script ending at [outputLabel], or
  /// empty when report-only / invalid input.
  final String filterGraph;

  final String outputLabel;

  /// True when [filterGraph] is non-empty and should be passed as
  /// `-filter_complex`.
  bool get usesFilterComplex => filterGraph.isNotEmpty;

  /// True when the compiled graph applies `dynaudnorm`.
  bool get usesDynaudnorm => filterGraph.contains('dynaudnorm=');

  /// True when the compiled graph applies `apad`.
  bool get usesApad =>
      filterGraph.contains('apad=pad_dur=') ||
      filterGraph.contains('apad=whole_dur=');

  /// Empty graph helper used by report-only and structured errors.
  static AudioFinisherBakeFilterSpec empty() {
    return AudioFinisherBakeFilterSpec(
      filterGraph: '',
      outputLabel: defaultOutputLabel,
    );
  }

  /// Applied bake graph ending at [defaultOutputLabel].
  static AudioFinisherBakeFilterSpec applied(String filterGraph) {
    return AudioFinisherBakeFilterSpec(
      filterGraph: filterGraph,
      outputLabel: defaultOutputLabel,
    );
  }

  Map<String, Object?> toJson() => {
    'usesFilterComplex': usesFilterComplex,
    'usesDynaudnorm': usesDynaudnorm,
    'usesApad': usesApad,
    'filterGraph': filterGraph,
    'outputLabel': outputLabel,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static AudioFinisherBakeFilterSpec fromJson(Map<String, Object?> json) {
    final spec = AudioFinisherBakeFilterSpec(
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
    final usesDynaudnorm = requireJsonBoolArg(json, 'usesDynaudnorm');
    if (usesDynaudnorm != spec.usesDynaudnorm) {
      throw ArgumentError.value(
        usesDynaudnorm,
        'usesDynaudnorm',
        'must match computed value ${spec.usesDynaudnorm}',
      );
    }
    final usesApad = requireJsonBoolArg(json, 'usesApad');
    if (usesApad != spec.usesApad) {
      throw ArgumentError.value(
        usesApad,
        'usesApad',
        'must match computed value ${spec.usesApad}',
      );
    }
    return spec;
  }

  @override
  bool operator ==(Object other) {
    return other is AudioFinisherBakeFilterSpec &&
        other.filterGraph == filterGraph &&
        other.outputLabel == outputLabel;
  }

  @override
  int get hashCode => Object.hash(filterGraph, outputLabel);
}
