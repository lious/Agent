/// Deterministic FFmpeg 7.1.5 limiter-repair filter-graph compiler.
/// Web-safe: no dart:io.
library;

import 'adeclip_preset.dart';
import 'adeclip_units.dart';

/// A complete `-af` / `-filter_complex` graph that applies
/// `adeclip` to one audio bed, or an empty graph when the
/// report-only preset is used (no repair, PCM unchanged).
///
/// The output pad is always [outputLabel] (`ac_out`) when a graph
/// is emitted. Parameter order inside every `adeclip` stage is
/// fixed (see the units library notes). This compiler never emits
/// `adeclick`, `acrossfade`, `afade`, `loudnorm`, or `limiter`.
final class AdeclipFilterSpec {
  AdeclipFilterSpec({required this.filterGraph, required this.outputLabel}) {
    requireNonEmpty(outputLabel, 'outputLabel');
    if (filterGraph.isNotEmpty && !filterGraph.contains('[$outputLabel]')) {
      throw ArgumentError.value(
        filterGraph,
        'filterGraph',
        'must end at label $outputLabel when non-empty',
      );
    }
    if (filterGraph.contains('adeclick') ||
        filterGraph.contains('acrossfade') ||
        filterGraph.contains('afade=') ||
        filterGraph.contains('loudnorm') ||
        filterGraph.contains('limiter')) {
      throw ArgumentError.value(
        filterGraph,
        'filterGraph',
        'must not contain adeclick, acrossfade, afade, loudnorm, or limiter',
      );
    }
  }

  static const jsonKeys = <String>[
    'usesFilterComplex',
    'usesAdeclip',
    'filterGraph',
    'outputLabel',
  ];

  /// Canonical FFmpeg 7.1.5 output pad written by [compile].
  static const defaultOutputLabel = 'ac_out';

  /// Fixed `adeclip` key order for every compiled stage.
  static const adeclipKeyOrder = <String>[
    'window',
    'overlap',
    'arorder',
    'threshold',
    'hsize',
    'method',
  ];

  /// Complete `-filter_complex` script ending at [outputLabel], or
  /// empty when the report-only preset is used.
  final String filterGraph;

  final String outputLabel;

  /// True when [filterGraph] is non-empty and should be passed as
  /// `-filter_complex`.
  bool get usesFilterComplex => filterGraph.isNotEmpty;

  /// True when the compiled graph applies `adeclip`.
  bool get usesAdeclip => filterGraph.contains('adeclip=');

  /// Compile a graph for [preset] against [inputIndex]. A repair
  /// preset always compiles a full-segment `adeclip` with no
  /// `enable` expression (and no forged timestamps). A report-only
  /// preset always compiles to an empty graph.
  static AdeclipFilterSpec compile({
    required AdeclipPreset preset,
    required int inputIndex,
  }) {
    requireInputIndex(inputIndex);
    if (preset.reportsOnly) {
      return AdeclipFilterSpec(
        filterGraph: '',
        outputLabel: defaultOutputLabel,
      );
    }
    final stage = _adeclip(preset);
    return AdeclipFilterSpec(
      filterGraph: '[$inputIndex:a]$stage[$defaultOutputLabel]',
      outputLabel: defaultOutputLabel,
    );
  }

  static String _adeclip(AdeclipPreset preset) {
    final parts = <String>[
      'window=${formatFilterOption(preset.windowMs)}',
      'overlap=${formatFilterOption(preset.overlapPercent)}',
      'arorder=${formatFilterOption(preset.arOrderPercent)}',
      'threshold=${formatFilterOption(preset.threshold)}',
      'hsize=${preset.hsize}',
      'method=${preset.overlapMethod.ffmpegName}',
    ];
    return 'adeclip=${parts.join(':')}';
  }

  Map<String, Object?> toJson() => {
    'usesFilterComplex': usesFilterComplex,
    'usesAdeclip': usesAdeclip,
    'filterGraph': filterGraph,
    'outputLabel': outputLabel,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static AdeclipFilterSpec fromJson(Map<String, Object?> json) {
    final spec = AdeclipFilterSpec(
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
    final usesAdeclip = requireJsonBoolArg(json, 'usesAdeclip');
    if (usesAdeclip != spec.usesAdeclip) {
      throw ArgumentError.value(
        usesAdeclip,
        'usesAdeclip',
        'must match computed value ${spec.usesAdeclip}',
      );
    }
    return spec;
  }

  @override
  bool operator ==(Object other) {
    return other is AdeclipFilterSpec &&
        other.filterGraph == filterGraph &&
        other.outputLabel == outputLabel;
  }

  @override
  int get hashCode => Object.hash(filterGraph, outputLabel);
}
