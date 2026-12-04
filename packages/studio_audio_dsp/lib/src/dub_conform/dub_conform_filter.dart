/// Deterministic FFmpeg 7.1.5 `atempo` / `atrim` / `adelay` /
/// `concat` compiler for a [DubConformPlan].
/// Web-safe: no dart:io.
library;

import 'dub_conform_atempo.dart';
import 'dub_conform_segment_plan.dart';
import 'dub_conform_units.dart';

/// Compiled filter graph plus the overall `atempo` factor list
/// (for a single-segment plan; empty when the graph is complex).
final class DubConformFilterSpec {
  DubConformFilterSpec({
    required this.usesFilterComplex,
    required this.filterGraph,
    this.outputLabel,
    List<double> atempoFactors = const <double>[],
  }) : atempoFactors = List<double>.unmodifiable([
         for (final factor in atempoFactors)
           canonicalizeDubConformDouble(factor),
       ]) {
    if (usesFilterComplex) {
      requireNonEmpty(filterGraph, 'filterGraph');
      requireNonEmpty(outputLabel ?? '', 'outputLabel');
    }
  }

  static const jsonKeys = <String>[
    'usesFilterComplex',
    'filterGraph',
    'outputLabel',
    'atempoFactors',
  ];

  /// When true the caller must use `-filter_complex` and map
  /// `[outputLabel]`.
  final bool usesFilterComplex;

  /// Filter string ready for `ffmpeg -af` or `-filter_complex`.
  /// Empty when the planner could not conform.
  final String filterGraph;

  /// Pad label without brackets, typically `out`. Null for `-af`.
  final String? outputLabel;

  /// Split `atempo` factors for a simple single-segment graph.
  final List<double> atempoFactors;

  /// Empty refused plan (missing durations, incomplete cues, or a
  /// chain that would exceed [maxChainLength]).
  static final empty = DubConformFilterSpec(
    usesFilterComplex: false,
    filterGraph: '',
    outputLabel: null,
    atempoFactors: const <double>[],
  );

  /// Compile a graph from already-planned segments.
  ///
  /// A single segment with no leading pad and no source window
  /// becomes a linear `-af` `atempo` (or `anull`) chain. Several
  /// cues become an `asplit` / `atrim` / `atempo` / optional
  /// `adelay` / `concat` filter-complex. Dialogue is never
  /// end-trimmed to force a fit; short cues may receive a leading
  /// `adelay` so later landings can stay on target.
  static DubConformFilterSpec compile(List<DubConformSegmentPlan> segments) {
    if (segments.isEmpty) return empty;
    if (segments.length == 1) {
      return _compileSimple(segments.single);
    }
    return _compileComplex(segments);
  }

  static DubConformFilterSpec _compileSimple(DubConformSegmentPlan segment) {
    final tempo = DubConformAtempo.compileFactors(segment.atempoFactors);
    final stages = <String>[];
    final needsTrim = _needsTrim(segment);
    if (needsTrim) {
      stages.add(_atrim(segment));
      stages.add('asetpts=PTS-STARTPTS');
    }
    stages.add(tempo);
    if (segment.padSec > dubConformEpsilon) {
      stages.add(_adelay(segment.padSec));
      stages.add('asetpts=PTS-STARTPTS');
    }
    // Drop a lone trailing/leading identity `anull` only when it is
    // the entire graph; otherwise keep a defined stage list. When
    // we already have atrim or adelay, a mid-chain `anull` is
    // dropped as a no-op.
    final compact = [
      for (final stage in stages)
        if (stage != 'anull' || stages.length == 1) stage,
    ];
    final graph = compact.isEmpty ? 'anull' : compact.join(',');
    return DubConformFilterSpec(
      usesFilterComplex: false,
      filterGraph: graph,
      outputLabel: null,
      atempoFactors: segment.atempoFactors,
    );
  }

  static DubConformFilterSpec _compileComplex(
    List<DubConformSegmentPlan> segments,
  ) {
    final n = segments.length;
    final parts = <String>[];
    parts.add('[0:a]asplit=outputs=$n${_splitLabels(n)}');
    for (var i = 0; i < n; i++) {
      final segment = segments[i];
      final stages = <String>[_atrim(segment), 'asetpts=PTS-STARTPTS'];
      final tempo = DubConformAtempo.compileFactors(segment.atempoFactors);
      if (tempo != 'anull') {
        stages.add(tempo);
      }
      if (segment.padSec > dubConformEpsilon) {
        stages.add(_adelay(segment.padSec));
        stages.add('asetpts=PTS-STARTPTS');
      }
      parts.add('[s$i]${stages.join(',')}[c$i]');
    }
    final inputs = [for (var i = 0; i < n; i++) '[c$i]'].join();
    parts.add('${inputs}concat=n=$n:v=0:a=1[out]');
    return DubConformFilterSpec(
      usesFilterComplex: true,
      filterGraph: parts.join(';'),
      outputLabel: 'out',
      atempoFactors: const <double>[],
    );
  }

  static String _splitLabels(int n) =>
      [for (var i = 0; i < n; i++) '[s$i]'].join();

  static bool _needsTrim(DubConformSegmentPlan segment) {
    final start = segment.sourceStartSec;
    final end = segment.sourceEndSec;
    if (start == null && end == null) return false;
    if (start != null && start > dubConformEpsilon) return true;
    if (end != null &&
        segment.sourceDurationSec > dubConformEpsilon &&
        !nearlyEqual(end, (start ?? 0) + segment.sourceDurationSec) &&
        start != null &&
        start > dubConformEpsilon) {
      return true;
    }
    // A single whole-file window starting at 0 does not need atrim.
    if ((start ?? 0) <= dubConformEpsilon) return false;
    return true;
  }

  static String _atrim(DubConformSegmentPlan segment) {
    final start = segment.sourceStartSec ?? 0.0;
    final end = segment.sourceEndSec ?? (start + segment.sourceDurationSec);
    return 'atrim=start=${formatFilterTime(start)}:end=${formatFilterTime(end)}';
  }

  static String _adelay(double padSec) {
    return 'adelay=delays=${formatFilterTime(padSec)}s:all=1';
  }

  Map<String, Object?> toJson() => {
    'usesFilterComplex': usesFilterComplex,
    'filterGraph': filterGraph,
    'outputLabel': outputLabel,
    'atempoFactors': atempoFactors,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DubConformFilterSpec fromJson(Map<String, Object?> json) {
    return DubConformFilterSpec(
      usesFilterComplex: requireJsonBoolArg(json, 'usesFilterComplex'),
      filterGraph: requireJsonStringArg(json, 'filterGraph'),
      outputLabel: optionalJsonStringArg(json, 'outputLabel'),
      atempoFactors: requireJsonDoubleListArg(json, 'atempoFactors'),
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! DubConformFilterSpec) return false;
    if (other.usesFilterComplex != usesFilterComplex ||
        other.filterGraph != filterGraph ||
        other.outputLabel != outputLabel ||
        other.atempoFactors.length != atempoFactors.length) {
      return false;
    }
    for (var i = 0; i < atempoFactors.length; i++) {
      if (other.atempoFactors[i] != atempoFactors[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    usesFilterComplex,
    filterGraph,
    outputLabel,
    Object.hashAll(atempoFactors),
  );
}
