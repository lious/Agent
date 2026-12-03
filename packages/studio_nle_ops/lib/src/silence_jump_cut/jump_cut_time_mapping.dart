/// Source ↔ compact-timeline mapping for a silence jump-cut plan.
/// Web-safe: no dart:io.
library;

import 'jump_cut_json.dart';
import 'jump_cut_models.dart';

/// Result of mapping a source time onto the compact output timeline.
final class SourceTimeMapResult {
  SourceTimeMapResult({
    required double sourceTimeMs,
    required double outputTimeMs,
    required this.wasRemoved,
  }) : sourceTimeMs = canonicalDouble(sourceTimeMs, 'sourceTimeMs'),
       outputTimeMs = _validateOutput(outputTimeMs);

  static const jsonKeys = <String>[
    'sourceTimeMs',
    'outputTimeMs',
    'wasRemoved',
  ];

  final double sourceTimeMs;
  final double outputTimeMs;

  /// `true` when [sourceTimeMs] landed inside a removed silence / filler
  /// interval and was snapped to the neighbouring cut point.
  final bool wasRemoved;

  static double _validateOutput(double outputTimeMs) {
    requireNonNegative(outputTimeMs, 'outputTimeMs');
    return canonicalDouble(outputTimeMs, 'outputTimeMs');
  }

  Map<String, Object?> toJson() => {
    'sourceTimeMs': sourceTimeMs,
    'outputTimeMs': outputTimeMs,
    'wasRemoved': wasRemoved,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory SourceTimeMapResult.fromJson(Map<String, Object?> json) {
    final raw = json['wasRemoved'];
    if (raw is! bool) {
      throw ArgumentError.value(raw, 'wasRemoved', 'must be a boolean');
    }
    return SourceTimeMapResult(
      sourceTimeMs: requireJsonFinite(json, 'sourceTimeMs'),
      outputTimeMs: requireJsonFinite(json, 'outputTimeMs'),
      wasRemoved: raw,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SourceTimeMapResult &&
      other.sourceTimeMs == sourceTimeMs &&
      other.outputTimeMs == outputTimeMs &&
      other.wasRemoved == wasRemoved;

  @override
  int get hashCode => Object.hash(sourceTimeMs, outputTimeMs, wasRemoved);

  @override
  String toString() =>
      'SourceTimeMapResult(sourceTimeMs: $sourceTimeMs, '
      'outputTimeMs: $outputTimeMs, wasRemoved: $wasRemoved)';
}

/// A subtitle or marker interval after jump-cut remapping. Zero-length
/// ranges are allowed so an instant cue can survive on a kept frame.
final class RemappedTimeRange {
  RemappedTimeRange({required double startMs, required double endMs})
    : startMs = _validate(startMs, 'startMs'),
      endMs = _validateEnd(startMs, endMs);

  static const jsonKeys = <String>['startMs', 'endMs', 'durationMs'];

  final double startMs;
  final double endMs;

  double get durationMs => canonicalDouble(endMs - startMs, 'durationMs');

  static double _validate(double value, String name) {
    requireNonNegative(value, name);
    return canonicalDouble(value, name);
  }

  static double _validateEnd(double startMs, double endMs) {
    requireFinite(endMs, 'endMs');
    final start = canonicalDouble(startMs, 'startMs');
    final end = canonicalDouble(endMs, 'endMs');
    if (end < start) {
      throw ArgumentError.value(
        endMs,
        'endMs',
        'must be >= startMs ($startMs)',
      );
    }
    return end;
  }

  Map<String, Object?> toJson() => {
    'startMs': startMs,
    'endMs': endMs,
    'durationMs': durationMs,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory RemappedTimeRange.fromJson(Map<String, Object?> json) =>
      RemappedTimeRange(
        startMs: requireJsonFinite(json, 'startMs'),
        endMs: requireJsonFinite(json, 'endMs'),
      );

  @override
  bool operator ==(Object other) =>
      other is RemappedTimeRange &&
      other.startMs == startMs &&
      other.endMs == endMs;

  @override
  int get hashCode => Object.hash(startMs, endMs);

  @override
  String toString() =>
      'RemappedTimeRange(startMs: $startMs, endMs: $endMs, durationMs: $durationMs)';
}

/// Bidirectional map between the original source timeline and the
/// compact jump-cut output, plus subtitle / marker range remapping.
final class JumpCutTimeMapping {
  JumpCutTimeMapping({
    required double sourceDurationMs,
    required double outputDurationMs,
    required List<RetainedClipSegment> retainedSegments,
  }) : sourceDurationMs = _validateDuration(
         sourceDurationMs,
         'sourceDurationMs',
       ),
       outputDurationMs = _validateOutputDuration(outputDurationMs),
       retainedSegments = unmodifiableList(retainedSegments) {
    _validateSegments(
      this.sourceDurationMs,
      this.outputDurationMs,
      this.retainedSegments,
    );
  }

  static const jsonKeys = <String>[
    'sourceDurationMs',
    'outputDurationMs',
    'retainedSegments',
  ];

  final double sourceDurationMs;
  final double outputDurationMs;
  final List<RetainedClipSegment> retainedSegments;

  static double _validateDuration(double value, String name) {
    requirePositive(value, name);
    return canonicalDouble(value, name);
  }

  static double _validateOutputDuration(double value) {
    requireNonNegative(value, 'outputDurationMs');
    return canonicalDouble(value, 'outputDurationMs');
  }

  static void _validateSegments(
    double sourceDurationMs,
    double outputDurationMs,
    List<RetainedClipSegment> segments,
  ) {
    var expectedOutput = 0.0;
    RetainedClipSegment? previous;
    for (var i = 0; i < segments.length; i++) {
      final segment = segments[i];
      if (segment.index != i) {
        throw ArgumentError.value(
          segment.index,
          'retainedSegments[$i].index',
          'must equal $i',
        );
      }
      if (segment.sourceEndMs > sourceDurationMs + 1e-9) {
        throw ArgumentError.value(
          segment.sourceEndMs,
          'retainedSegments[$i].sourceEndMs',
          'must be <= sourceDurationMs ($sourceDurationMs)',
        );
      }
      if (previous != null && segment.sourceStartMs < previous.sourceEndMs) {
        throw ArgumentError.value(
          segment.sourceStartMs,
          'retainedSegments[$i].sourceStartMs',
          'overlaps the previous retained segment',
        );
      }
      if ((segment.outputStartMs - expectedOutput).abs() > 1e-9) {
        throw ArgumentError.value(
          segment.outputStartMs,
          'retainedSegments[$i].outputStartMs',
          'must equal running output time $expectedOutput',
        );
      }
      expectedOutput = segment.outputEndMs;
      previous = segment;
    }
    if ((expectedOutput - outputDurationMs).abs() > 1e-9) {
      throw ArgumentError.value(
        outputDurationMs,
        'outputDurationMs',
        'must equal the end of the last retained segment ($expectedOutput)',
      );
    }
  }

  /// Map a source time onto the compact timeline. Times that fall
  /// inside a removed interval snap to the adjacent cut and are flagged
  /// with [SourceTimeMapResult.wasRemoved].
  SourceTimeMapResult mapSourceToOutputMs(double sourceTimeMs) {
    requireFinite(sourceTimeMs, 'sourceTimeMs');
    if (sourceTimeMs < 0 || sourceTimeMs > sourceDurationMs) {
      throw ArgumentError.value(
        sourceTimeMs,
        'sourceTimeMs',
        'must be in 0..$sourceDurationMs',
      );
    }
    final time = canonicalDouble(sourceTimeMs, 'sourceTimeMs');
    for (final segment in retainedSegments) {
      if (time >= segment.sourceStartMs && time <= segment.sourceEndMs) {
        final output = canonicalDouble(
          segment.outputStartMs + (time - segment.sourceStartMs),
          'outputTimeMs',
        );
        return SourceTimeMapResult(
          sourceTimeMs: time,
          outputTimeMs: output,
          wasRemoved: false,
        );
      }
    }
    if (retainedSegments.isEmpty) {
      return SourceTimeMapResult(
        sourceTimeMs: time,
        outputTimeMs: 0,
        wasRemoved: true,
      );
    }
    if (time < retainedSegments.first.sourceStartMs) {
      return SourceTimeMapResult(
        sourceTimeMs: time,
        outputTimeMs: 0,
        wasRemoved: true,
      );
    }
    for (var i = 0; i < retainedSegments.length - 1; i++) {
      final current = retainedSegments[i];
      final next = retainedSegments[i + 1];
      if (time > current.sourceEndMs && time < next.sourceStartMs) {
        return SourceTimeMapResult(
          sourceTimeMs: time,
          outputTimeMs: current.outputEndMs,
          wasRemoved: true,
        );
      }
    }
    return SourceTimeMapResult(
      sourceTimeMs: time,
      outputTimeMs: outputDurationMs,
      wasRemoved: true,
    );
  }

  /// Map a compact-timeline time back onto the source timeline.
  double mapOutputToSourceMs(double outputTimeMs) {
    requireFinite(outputTimeMs, 'outputTimeMs');
    if (outputTimeMs < 0 || outputTimeMs > outputDurationMs) {
      throw ArgumentError.value(
        outputTimeMs,
        'outputTimeMs',
        'must be in 0..$outputDurationMs',
      );
    }
    final time = canonicalDouble(outputTimeMs, 'outputTimeMs');
    if (retainedSegments.isEmpty) {
      throw ArgumentError.value(
        outputTimeMs,
        'outputTimeMs',
        'cannot map through an empty jump-cut plan',
      );
    }
    for (final segment in retainedSegments) {
      // Compact-timeline joints belong to the earlier segment so the
      // first match wins when outputEnd[i] == outputStart[i+1].
      if (time >= segment.outputStartMs && time <= segment.outputEndMs) {
        return canonicalDouble(
          segment.sourceStartMs + (time - segment.outputStartMs),
          'sourceTimeMs',
        );
      }
    }
    return retainedSegments.last.sourceEndMs;
  }

  /// Remap a subtitle or marker interval from the source timeline onto
  /// the compact timeline. Intervals that lie entirely inside removed
  /// media return `null`. Intervals that span a jump are cropped and
  /// collapsed to a single compact range covering every kept piece.
  RemappedTimeRange? remapSubtitleOrMarkerRange(double startMs, double endMs) {
    requireFinite(startMs, 'startMs');
    requireFinite(endMs, 'endMs');
    if (startMs < 0 || endMs > sourceDurationMs || endMs < startMs) {
      throw ArgumentError(
        'subtitle/marker range $startMs..$endMs is not inside 0..$sourceDurationMs or is inverted',
      );
    }
    final start = canonicalDouble(startMs, 'startMs');
    final end = canonicalDouble(endMs, 'endMs');
    if (start == end) {
      final mapped = mapSourceToOutputMs(start);
      if (mapped.wasRemoved) return null;
      return RemappedTimeRange(
        startMs: mapped.outputTimeMs,
        endMs: mapped.outputTimeMs,
      );
    }

    double? outStart;
    double? outEnd;
    var keptDuration = 0.0;
    for (final segment in retainedSegments) {
      final overlapStart = start > segment.sourceStartMs
          ? start
          : segment.sourceStartMs;
      final overlapEnd = end < segment.sourceEndMs ? end : segment.sourceEndMs;
      if (overlapEnd <= overlapStart) continue;
      final mappedStart =
          segment.outputStartMs + (overlapStart - segment.sourceStartMs);
      final mappedEnd =
          segment.outputStartMs + (overlapEnd - segment.sourceStartMs);
      outStart = outStart == null
          ? mappedStart
          : (mappedStart < outStart ? mappedStart : outStart);
      outEnd = outEnd == null
          ? mappedEnd
          : (mappedEnd > outEnd ? mappedEnd : outEnd);
      keptDuration += overlapEnd - overlapStart;
    }
    if (outStart == null || outEnd == null || keptDuration <= 0) {
      return null;
    }
    if (outEnd < outStart) return null;
    return RemappedTimeRange(startMs: outStart, endMs: outEnd);
  }

  Map<String, Object?> toJson() => {
    'sourceDurationMs': sourceDurationMs,
    'outputDurationMs': outputDurationMs,
    'retainedSegments': [
      for (final segment in retainedSegments) segment.toJson(),
    ],
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory JumpCutTimeMapping.fromJson(Map<String, Object?> json) {
    final rawSegments = requireJsonList(json, 'retainedSegments');
    return JumpCutTimeMapping(
      sourceDurationMs: requireJsonFinite(json, 'sourceDurationMs'),
      outputDurationMs: requireJsonFinite(json, 'outputDurationMs'),
      retainedSegments: [
        for (var i = 0; i < rawSegments.length; i++)
          RetainedClipSegment.fromJson(
            asJsonMap(rawSegments[i], 'retainedSegments[$i]'),
          ),
      ],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is JumpCutTimeMapping &&
      other.sourceDurationMs == sourceDurationMs &&
      other.outputDurationMs == outputDurationMs &&
      listEquals(other.retainedSegments, retainedSegments);

  @override
  int get hashCode => Object.hash(
    sourceDurationMs,
    outputDurationMs,
    Object.hashAll(retainedSegments),
  );
}
