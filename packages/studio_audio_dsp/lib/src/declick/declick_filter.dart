/// Deterministic FFmpeg 7.1.5 impulse-declick filter-graph compiler.
/// Web-safe: no dart:io.
library;

import 'declick_preset.dart';
import 'declick_scope_window.dart';
import 'declick_units.dart';

/// A complete `-af` / `-filter_complex` graph that applies
/// `adeclick` to one audio bed, or an empty graph when the
/// report-only preset is used (no repair, PCM unchanged).
///
/// The output pad is always [outputLabel] (`dc_out`) when a graph
/// is emitted. Parameter order inside every `adeclick` stage is
/// fixed (see the units library notes). This compiler never emits
/// `adeclip`, `acrossfade`, or `afade`.
final class DeclickFilterSpec {
  DeclickFilterSpec({required this.filterGraph, required this.outputLabel}) {
    requireNonEmpty(outputLabel, 'outputLabel');
    if (filterGraph.isNotEmpty && !filterGraph.contains('[$outputLabel]')) {
      throw ArgumentError.value(
        filterGraph,
        'filterGraph',
        'must end at label $outputLabel when non-empty',
      );
    }
    if (filterGraph.contains('adeclip') ||
        filterGraph.contains('acrossfade') ||
        filterGraph.contains('afade=')) {
      throw ArgumentError.value(
        filterGraph,
        'filterGraph',
        'must not contain adeclip, acrossfade, or afade',
      );
    }
  }

  static const jsonKeys = <String>[
    'usesFilterComplex',
    'usesAdeclick',
    'filterGraph',
    'outputLabel',
  ];

  /// Canonical FFmpeg 7.1.5 output pad written by [compile].
  static const defaultOutputLabel = 'dc_out';

  /// Fixed `adeclick` key order when no `enable` expression is used.
  static const adeclickKeyOrder = <String>[
    'window',
    'overlap',
    'arorder',
    'threshold',
    'burst',
    'method',
  ];

  /// Fixed `adeclick` key order when impulse points scope the repair.
  static const adeclickScopedKeyOrder = <String>[...adeclickKeyOrder, 'enable'];

  /// Complete `-filter_complex` script ending at [outputLabel], or
  /// empty when the report-only preset is used.
  final String filterGraph;

  final String outputLabel;

  /// True when [filterGraph] is non-empty and should be passed as
  /// `-filter_complex`.
  bool get usesFilterComplex => filterGraph.isNotEmpty;

  /// True when the compiled graph applies `adeclick`.
  bool get usesAdeclick => filterGraph.contains('adeclick=');

  /// Compile a graph for [preset] against [inputIndex] and optional
  /// already-located [scopeWindows]. An empty [scopeWindows] list
  /// on a repair preset means a full-segment `adeclick` with no
  /// `enable` expression (and no forged timestamps). A report-only
  /// preset always compiles to an empty graph.
  static DeclickFilterSpec compile({
    required DeclickPreset preset,
    required int inputIndex,
    List<DeclickScopeWindow> scopeWindows = const <DeclickScopeWindow>[],
  }) {
    requireInputIndex(inputIndex);
    if (preset.reportsOnly) {
      return DeclickFilterSpec(
        filterGraph: '',
        outputLabel: defaultOutputLabel,
      );
    }
    final stage = _adeclick(preset, scopeWindows);
    return DeclickFilterSpec(
      filterGraph: '[$inputIndex:a]$stage[$defaultOutputLabel]',
      outputLabel: defaultOutputLabel,
    );
  }

  static String _adeclick(
    DeclickPreset preset,
    List<DeclickScopeWindow> scopeWindows,
  ) {
    final parts = <String>[
      'window=${formatFilterOption(preset.windowMs)}',
      'overlap=${formatFilterOption(preset.overlapPercent)}',
      'arorder=${formatFilterOption(preset.arOrderPercent)}',
      'threshold=${formatFilterOption(preset.threshold)}',
      'burst=${formatFilterOption(preset.burstPercent)}',
      'method=${preset.overlapMethod.ffmpegName}',
    ];
    if (scopeWindows.isNotEmpty) {
      parts.add("enable='${_enableExpression(scopeWindows)}'");
    }
    return 'adeclick=${parts.join(':')}';
  }

  static String _enableExpression(List<DeclickScopeWindow> windows) {
    return [
      for (final window in windows)
        'between(t,${formatFilterTime(window.startSec)},${formatFilterTime(window.endSec)})',
    ].join('+');
  }

  Map<String, Object?> toJson() => {
    'usesFilterComplex': usesFilterComplex,
    'usesAdeclick': usesAdeclick,
    'filterGraph': filterGraph,
    'outputLabel': outputLabel,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DeclickFilterSpec fromJson(Map<String, Object?> json) {
    final spec = DeclickFilterSpec(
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
    final usesAdeclick = requireJsonBoolArg(json, 'usesAdeclick');
    if (usesAdeclick != spec.usesAdeclick) {
      throw ArgumentError.value(
        usesAdeclick,
        'usesAdeclick',
        'must match computed value ${spec.usesAdeclick}',
      );
    }
    return spec;
  }

  @override
  bool operator ==(Object other) {
    return other is DeclickFilterSpec &&
        other.filterGraph == filterGraph &&
        other.outputLabel == outputLabel;
  }

  @override
  int get hashCode => Object.hash(filterGraph, outputLabel);
}
