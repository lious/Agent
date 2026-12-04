/// Deterministic FFmpeg 7.1.5 room-tone filter-graph compiler.
/// Web-safe: no dart:io.
library;

import 'room_tone_gap_plan.dart';
import 'room_tone_input.dart';
import 'room_tone_units.dart';

/// A complete `-filter_complex` graph that extracts the chosen
/// room-tone sample, loops it with click-free `acrossfade` splices
/// when needed, fades the edges with `afade`, and drops the fill
/// into each gap with `atrim` + `concat`.
///
/// The output pad is always [outputLabel] (`rt_out`). Parameter
/// order inside every filter is fixed (see the room_tone_units library notes).
final class RoomToneFilterSpec {
  RoomToneFilterSpec({required this.filterGraph, required this.outputLabel}) {
    requireNonEmpty(outputLabel, 'outputLabel');
    if (filterGraph.isNotEmpty && !filterGraph.contains('[$outputLabel]')) {
      throw ArgumentError.value(
        filterGraph,
        'filterGraph',
        'must end at label $outputLabel when non-empty',
      );
    }
  }

  static const jsonKeys = <String>['filterGraph', 'outputLabel'];

  /// Canonical FFmpeg 7.1.5 output pad written by [compile].
  static const defaultOutputLabel = 'rt_out';

  /// Fixed `acrossfade` key order.
  static const acrossfadeKeyOrder = <String>['d', 'o', 'c1', 'c2'];

  /// Fixed `afade` key order.
  static const afadeKeyOrder = <String>['t', 'st', 'd', 'curve'];

  /// Fixed `atrim` key order when both ends are known.
  static const atrimKeyOrder = <String>['start', 'end'];

  /// Fixed `aloop` key order.
  static const aloopKeyOrder = <String>['loop', 'size'];

  /// Fixed `concat` key order.
  static const concatKeyOrder = <String>['n', 'v', 'a'];

  /// Empty when no gap could be filled; otherwise a complete
  /// `-filter_complex` script with a single `[rt_out]` pad.
  final String filterGraph;

  final String outputLabel;

  /// Compile a graph for [fills] against [input]. Unfilled gaps are
  /// left as original programme audio (typically silence).
  static RoomToneFilterSpec compile({
    required RoomToneInput input,
    required List<RoomToneGapPlan> fills,
  }) {
    final anyFilled = fills.any((fill) => fill.filled);
    if (!anyFilled) {
      return RoomToneFilterSpec(
        filterGraph: '',
        outputLabel: defaultOutputLabel,
      );
    }
    final segments = _segments(input: input, fills: fills);
    if (segments.isEmpty) {
      return RoomToneFilterSpec(
        filterGraph: '',
        outputLabel: defaultOutputLabel,
      );
    }
    final chains = <String>[];
    final n = segments.length;
    final splitLabels = [for (var i = 0; i < n; i++) 'rt_s$i'];
    final outLabels = [for (var i = 0; i < n; i++) 'rt_k$i'];
    chains.add(
      '[0:a]asplit=$n${[for (final label in splitLabels) '[$label]'].join()}',
    );
    for (var i = 0; i < n; i++) {
      final segment = segments[i];
      if (segment.fill == null) {
        chains.add(
          _keepChain(
            inputLabel: splitLabels[i],
            outputLabel: outLabels[i],
            startSec: segment.startSec,
            endSec: segment.endSec,
          ),
        );
        continue;
      }
      chains.add(
        _fillChain(
          inputLabel: splitLabels[i],
          outputLabel: outLabels[i],
          fill: segment.fill!,
        ),
      );
    }
    final concatInputs = [for (final label in outLabels) '[$label]'].join();
    chains.add('$concatInputs${_concat(n)}[$defaultOutputLabel]');
    return RoomToneFilterSpec(
      filterGraph: chains.join(';'),
      outputLabel: defaultOutputLabel,
    );
  }

  static List<_TimelineSegment> _segments({
    required RoomToneInput input,
    required List<RoomToneGapPlan> fills,
  }) {
    final segments = <_TimelineSegment>[];
    var cursor = 0.0;
    final programEnd = input.programDurationSec;
    for (final fill in fills) {
      final gap = fill.gap;
      if (gap.startSec - cursor > roomToneEpsilon) {
        segments.add(_TimelineSegment(startSec: cursor, endSec: gap.startSec));
      }
      if (fill.filled) {
        segments.add(
          _TimelineSegment(
            startSec: gap.startSec,
            endSec: gap.endSec,
            fill: fill,
          ),
        );
      } else if (gap.endSec - gap.startSec > roomToneEpsilon) {
        segments.add(
          _TimelineSegment(startSec: gap.startSec, endSec: gap.endSec),
        );
      }
      cursor = gap.endSec;
    }
    if (programEnd != null) {
      if (programEnd - cursor > roomToneEpsilon) {
        segments.add(_TimelineSegment(startSec: cursor, endSec: programEnd));
      }
    } else {
      segments.add(_TimelineSegment(startSec: cursor, endSec: null));
    }
    return segments;
  }

  static String _keepChain({
    required String inputLabel,
    required String outputLabel,
    required double startSec,
    required double? endSec,
  }) {
    final trim = _atrim(startSec: startSec, endSec: endSec);
    return '[$inputLabel]$trim,asetpts=PTS-STARTPTS[$outputLabel]';
  }

  static String _fillChain({
    required String inputLabel,
    required String outputLabel,
    required RoomToneGapPlan fill,
  }) {
    final sample = fill.sample!;
    final gapDur = fill.gap.durationSec;
    final edge = fill.edgeCrossfadeSec;
    final fadeOutStart = canonicalizeRoomToneDouble(
      (gapDur - edge).clamp(0.0, gapDur),
    );
    final edgeFades =
        '${_afade(type: 'in', startSec: 0.0, durationSec: edge)},'
        '${_afade(type: 'out', startSec: fadeOutStart, durationSec: edge)}';
    if (!fill.looped) {
      final takeEnd = canonicalizeRoomToneDouble(sample.startSec + gapDur);
      return '[$inputLabel]${_atrim(startSec: sample.startSec, endSec: takeEnd)},'
          'asetpts=PTS-STARTPTS,$edgeFades[$outputLabel]';
    }
    final loopXf = fill.loopCrossfadeSec;
    final a = '${inputLabel}_a';
    final b = '${inputLabel}_b';
    final sampleDur = sample.durationSec;
    final cycleEnd = canonicalizeRoomToneDouble(sampleDur);
    // After acrossfade the seamless cycle lives at [loopXf, sampleDur).
    return '[$inputLabel]${_atrim(startSec: sample.startSec, endSec: sample.endSec)},'
        'asetpts=PTS-STARTPTS,asplit=2[$a][$b];'
        '[$a][$b]${_acrossfade(loopXf)},'
        '${_atrim(startSec: loopXf, endSec: cycleEnd)},'
        'asetpts=PTS-STARTPTS,'
        '${_aloop(loopCount: fill.loopCount, size: fill.cycleSamples)},'
        '${_atrim(startSec: 0.0, endSec: gapDur)},'
        'asetpts=PTS-STARTPTS,$edgeFades[$outputLabel]';
  }

  static String _atrim({required double startSec, required double? endSec}) {
    final start = formatFilterTime(startSec);
    if (endSec == null) {
      return 'atrim=start=$start';
    }
    final end = formatFilterTime(endSec);
    return 'atrim=start=$start:end=$end';
  }

  static String _afade({
    required String type,
    required double startSec,
    required double durationSec,
  }) {
    final st = formatFilterTime(startSec);
    final d = formatFilterTime(durationSec);
    return 'afade=t=$type:st=$st:d=$d:curve=tri';
  }

  static String _acrossfade(double durationSec) {
    final d = formatFilterTime(durationSec);
    return 'acrossfade=d=$d:o=1:c1=tri:c2=tri';
  }

  static String _aloop({required int loopCount, required int size}) {
    return 'aloop=loop=$loopCount:size=$size';
  }

  static String _concat(int n) => 'concat=n=$n:v=0:a=1';

  Map<String, Object?> toJson() => {
    'filterGraph': filterGraph,
    'outputLabel': outputLabel,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static RoomToneFilterSpec fromJson(Map<String, Object?> json) {
    return RoomToneFilterSpec(
      filterGraph: requireJsonStringArg(json, 'filterGraph'),
      outputLabel: requireJsonStringArg(json, 'outputLabel'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is RoomToneFilterSpec &&
        other.filterGraph == filterGraph &&
        other.outputLabel == outputLabel;
  }

  @override
  int get hashCode => Object.hash(filterGraph, outputLabel);
}

final class _TimelineSegment {
  const _TimelineSegment({
    required this.startSec,
    required this.endSec,
    this.fill,
  });

  final double startSec;
  final double? endSec;
  final RoomToneGapPlan? fill;
}
