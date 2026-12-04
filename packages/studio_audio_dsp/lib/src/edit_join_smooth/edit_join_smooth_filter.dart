/// Deterministic FFmpeg 7.1.5 editorial-join filter-graph compiler.
/// Web-safe: no dart:io.
library;

import 'edit_join_smooth_fade_curve.dart';
import 'edit_join_smooth_input.dart';
import 'edit_join_smooth_join_plan.dart';
import 'edit_join_smooth_units.dart';

/// A complete `-filter_complex` graph that joins already-aligned
/// editorial segments with short `acrossfade` overlaps, or with
/// `concat` when a cut is a hard join (including `hard_cut_report`).
///
/// The output pad is always [outputLabel] (`ejs_out`). Parameter
/// order inside every filter is fixed (see the units library notes).
final class EditJoinSmoothFilterSpec {
  EditJoinSmoothFilterSpec({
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
  }

  static const jsonKeys = <String>[
    'usesFilterComplex',
    'filterGraph',
    'outputLabel',
  ];

  /// Canonical FFmpeg 7.1.5 output pad written by [compile].
  static const defaultOutputLabel = 'ejs_out';

  /// Fixed `acrossfade` key order.
  static const acrossfadeKeyOrder = <String>['d', 'o', 'c1', 'c2'];

  /// Fixed `concat` key order.
  static const concatKeyOrder = <String>['n', 'v', 'a'];

  /// Fixed `atrim` key order when both ends are known.
  static const atrimKeyOrder = <String>['start', 'end'];

  /// Fixed `asplit` key order.
  static const asplitKeyOrder = <String>['outputs'];

  /// Complete `-filter_complex` script ending at [outputLabel].
  final String filterGraph;

  final String outputLabel;

  /// Always true: both `acrossfade` and multi-input `concat` need
  /// `-filter_complex` on FFmpeg 7.1.5.
  bool get usesFilterComplex => filterGraph.isNotEmpty;

  /// True when the compiled graph applies at least one `acrossfade`.
  bool get usesAcrossfade => filterGraph.contains('acrossfade=');

  /// True when the compiled graph applies `afade`. The default
  /// compiler never emits `afade` (it uses `acrossfade` for fades).
  bool get usesAfade => filterGraph.contains('afade=');

  /// Compile a graph for [joins] against [input].
  static EditJoinSmoothFilterSpec compile({
    required EditJoinSmoothInput input,
    required List<EditJoinSmoothJoinPlan> joins,
  }) {
    if (joins.length != input.joinCount) {
      throw ArgumentError.value(
        joins,
        'joins',
        'must have one entry per adjacent segment pair',
      );
    }
    final prepared = _prepareSources(input);
    final chains = <String>[...prepared.prefixChains];
    var current = prepared.labels.first;
    for (var i = 0; i < joins.length; i++) {
      final next = prepared.labels[i + 1];
      final join = joins[i];
      final isLast = i == joins.length - 1;
      final out = isLast ? defaultOutputLabel : 'ejs_x$i';
      if (join.fadeApplied) {
        chains.add(
          '[$current][$next]${_acrossfade(join.appliedCrossfadeSec, join.fadeCurve)}[$out]',
        );
      } else {
        chains.add('[$current][$next]${_concat(2)}[$out]');
      }
      current = out;
    }
    return EditJoinSmoothFilterSpec(
      filterGraph: chains.join(';'),
      outputLabel: defaultOutputLabel,
    );
  }

  static _PreparedSources _prepareSources(EditJoinSmoothInput input) {
    final useCounts = <int, int>{};
    for (final segment in input.segments) {
      useCounts[segment.inputIndex] = (useCounts[segment.inputIndex] ?? 0) + 1;
    }
    final prefix = <String>[];
    final splitCursor = <int, int>{};
    for (final entry in useCounts.entries) {
      if (entry.value <= 1) continue;
      final labels = [
        for (var i = 0; i < entry.value; i++) 'ejs_s${entry.key}_$i',
      ];
      prefix.add(
        '[${entry.key}:a]asplit=outputs=${entry.value}'
        '${[for (final label in labels) '[$label]'].join()}',
      );
      splitCursor[entry.key] = 0;
    }
    final labels = <String>[];
    for (var i = 0; i < input.segments.length; i++) {
      final segment = input.segments[i];
      String source;
      final count = useCounts[segment.inputIndex] ?? 1;
      if (count > 1) {
        final cursor = splitCursor[segment.inputIndex]!;
        source = 'ejs_s${segment.inputIndex}_$cursor';
        splitCursor[segment.inputIndex] = cursor + 1;
      } else {
        source = '${segment.inputIndex}:a';
      }
      if (segment.hasSourceWindow) {
        final label = 'ejs_a$i';
        final start = segment.sourceStartSec!;
        final end = segment.sourceEndSec!;
        prefix.add(
          '[$source]atrim=start=${formatFilterTime(start)}'
          ':end=${formatFilterTime(end)},asetpts=PTS-STARTPTS[$label]',
        );
        labels.add(label);
      } else if (source.endsWith(':a')) {
        // Bare input pad, e.g. 0:a.
        labels.add(source);
      } else {
        labels.add(source);
      }
    }
    return _PreparedSources(prefixChains: prefix, labels: labels);
  }

  static String _acrossfade(double durationSec, EditJoinSmoothFadeCurve curve) {
    final d = formatFilterTime(durationSec);
    return 'acrossfade=d=$d:o=1:c1=${curve.ffmpegName}:c2=${curve.ffmpegName}';
  }

  static String _concat(int n) => 'concat=n=$n:v=0:a=1';

  Map<String, Object?> toJson() => {
    'usesFilterComplex': usesFilterComplex,
    'filterGraph': filterGraph,
    'outputLabel': outputLabel,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static EditJoinSmoothFilterSpec fromJson(Map<String, Object?> json) {
    final spec = EditJoinSmoothFilterSpec(
      filterGraph: requireJsonStringArg(json, 'filterGraph'),
      outputLabel: requireJsonStringArg(json, 'outputLabel'),
    );
    final uses = requireJsonBoolArg(json, 'usesFilterComplex');
    if (uses != spec.usesFilterComplex) {
      throw ArgumentError.value(
        uses,
        'usesFilterComplex',
        'must match computed value ${spec.usesFilterComplex}',
      );
    }
    return spec;
  }

  @override
  bool operator ==(Object other) {
    return other is EditJoinSmoothFilterSpec &&
        other.filterGraph == filterGraph &&
        other.outputLabel == outputLabel;
  }

  @override
  int get hashCode => Object.hash(filterGraph, outputLabel);
}

final class _PreparedSources {
  const _PreparedSources({required this.prefixChains, required this.labels});

  final List<String> prefixChains;
  final List<String> labels;
}
