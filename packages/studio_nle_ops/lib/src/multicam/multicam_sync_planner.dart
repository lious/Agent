import 'package:studio_contracts/studio_contracts.dart';

import 'json_values.dart';
import 'multicam_angle_source.dart';
import 'multicam_codes.dart';

const String multicamSyncPlanSchemaVersion = 'studio.multicamSyncPlan.v1';

/// Placement of one angle on the common sync timeline.
final class MulticamAngleAlignment {
  MulticamAngleAlignment({
    required this.angleId,
    required this.mediaRef,
    required this.durationMs,
    required this.fps,
    required this.rawOffsetMs,
    required this.timelineOffsetMs,
    required this.sourceTrimStartMs,
    required this.timelineStartMs,
    required this.timelineEndMs,
    required this.observedDriftMs,
    required this.status,
    this.label = '',
    this.negativeOffsetClamped = false,
    this.clampedOffsetMs = 0,
    List<String> warnings = const [],
  }) : warnings = List.unmodifiable(List<String>.from(warnings)),
       usableDurationMs = durationMs - sourceTrimStartMs {
    if (angleId.isEmpty) {
      throw ArgumentError('angleId must not be empty');
    }
    if (mediaRef.isEmpty) {
      throw ArgumentError('mediaRef must not be empty');
    }
    if (durationMs <= 0) {
      throw ArgumentError('durationMs must be > 0');
    }
    finite(fps, 'fps');
    if (fps <= 0) throw ArgumentError('fps must be > 0');
    if (sourceTrimStartMs < 0) {
      throw ArgumentError('sourceTrimStartMs must be >= 0');
    }
    if (sourceTrimStartMs >= durationMs) {
      throw ArgumentError('sourceTrimStartMs must be < durationMs');
    }
    if (clampedOffsetMs < 0) {
      throw ArgumentError('clampedOffsetMs must be >= 0');
    }
    if (timelineStartMs != timelineOffsetMs) {
      throw ArgumentError('timelineStartMs must equal timelineOffsetMs');
    }
    if (timelineEndMs != timelineStartMs + usableDurationMs) {
      throw ArgumentError(
        'timelineEndMs must equal timelineStartMs + usableDurationMs',
      );
    }
  }

  final String angleId;
  final String label;
  final String mediaRef;
  final int durationMs;
  final double fps;

  /// Offset of source frame 0 relative to the named reference, before clamp.
  final int rawOffsetMs;

  /// Offset of the first used source frame on the common (non-negative when
  /// clamped) timeline.
  final int timelineOffsetMs;

  /// Leading source media dropped so this angle can start at or after 0.
  /// Zero when the planner shifts the whole timeline instead of trimming.
  final int sourceTrimStartMs;

  final int timelineStartMs;
  final int timelineEndMs;
  final int usableDurationMs;
  final bool negativeOffsetClamped;
  final int clampedOffsetMs;
  final int observedDriftMs;
  final MulticamAngleSyncStatus status;
  final List<String> warnings;

  /// Source-local time corresponding to timeline time [timelineMs].
  int sourceTimeAt(int timelineMs) =>
      sourceTrimStartMs + (timelineMs - timelineOffsetMs);

  /// Whether this angle has picture at [timelineMs] (end-exclusive).
  bool covers(int timelineMs) =>
      timelineMs >= timelineStartMs && timelineMs < timelineEndMs;

  bool coversRange(int startMs, int endMs) =>
      startMs < endMs && startMs >= timelineStartMs && endMs <= timelineEndMs;

  Map<String, dynamic> toJson() => {
    'angleId': angleId,
    'label': label,
    'mediaRef': mediaRef,
    'durationMs': durationMs,
    'fps': fps,
    'rawOffsetMs': rawOffsetMs,
    'timelineOffsetMs': timelineOffsetMs,
    'sourceTrimStartMs': sourceTrimStartMs,
    'timelineStartMs': timelineStartMs,
    'timelineEndMs': timelineEndMs,
    'usableDurationMs': usableDurationMs,
    'negativeOffsetClamped': negativeOffsetClamped,
    'clampedOffsetMs': clampedOffsetMs,
    'observedDriftMs': observedDriftMs,
    'status': status.name,
    'warnings': List<String>.from(warnings),
  };

  factory MulticamAngleAlignment.fromJson(
    Map<String, dynamic> j,
  ) => MulticamAngleAlignment(
    angleId: (j['angleId'] as String?) ?? (j['angle_id'] as String?) ?? '',
    label: (j['label'] as String?) ?? '',
    mediaRef: (j['mediaRef'] as String?) ?? (j['media_ref'] as String?) ?? '',
    durationMs: integer(j['durationMs'] ?? j['duration_ms']),
    fps: number(j['fps']),
    rawOffsetMs: integer(j['rawOffsetMs'] ?? j['raw_offset_ms']),
    timelineOffsetMs: integer(j['timelineOffsetMs'] ?? j['timeline_offset_ms']),
    sourceTrimStartMs: integer(
      j['sourceTrimStartMs'] ?? j['source_trim_start_ms'] ?? 0,
    ),
    timelineStartMs: integer(
      j['timelineStartMs'] ??
          j['timeline_start_ms'] ??
          j['timelineOffsetMs'] ??
          j['timeline_offset_ms'],
    ),
    timelineEndMs: integer(j['timelineEndMs'] ?? j['timeline_end_ms']),
    observedDriftMs: integer(
      j['observedDriftMs'] ?? j['observed_drift_ms'] ?? 0,
    ),
    status: MulticamAngleSyncStatus.values.byName(
      (j['status'] as String?) ?? 'ok',
    ),
    negativeOffsetClamped:
        j['negativeOffsetClamped'] as bool? ??
        j['negative_offset_clamped'] as bool? ??
        false,
    clampedOffsetMs: integer(
      j['clampedOffsetMs'] ?? j['clamped_offset_ms'] ?? 0,
    ),
    warnings: _stringList(j['warnings']),
  );

  @override
  bool operator ==(Object other) =>
      other is MulticamAngleAlignment &&
      other.angleId == angleId &&
      other.label == label &&
      other.mediaRef == mediaRef &&
      other.durationMs == durationMs &&
      other.fps == fps &&
      other.rawOffsetMs == rawOffsetMs &&
      other.timelineOffsetMs == timelineOffsetMs &&
      other.sourceTrimStartMs == sourceTrimStartMs &&
      other.timelineStartMs == timelineStartMs &&
      other.timelineEndMs == timelineEndMs &&
      other.negativeOffsetClamped == negativeOffsetClamped &&
      other.clampedOffsetMs == clampedOffsetMs &&
      other.observedDriftMs == observedDriftMs &&
      other.status == status &&
      listEquals(other.warnings, warnings);

  @override
  int get hashCode => Object.hash(
    angleId,
    label,
    mediaRef,
    durationMs,
    fps,
    rawOffsetMs,
    timelineOffsetMs,
    sourceTrimStartMs,
    timelineStartMs,
    timelineEndMs,
    negativeOffsetClamped,
    clampedOffsetMs,
    observedDriftMs,
    status,
    Object.hashAll(warnings),
  );
}

/// Aggregate quality of a finished [MulticamSyncPlan].
final class MulticamSyncQualityReport {
  MulticamSyncQualityReport({
    required this.maxObservedDriftMs,
    required this.maxAllowedDriftMs,
    required this.driftWithinTolerance,
    required this.commonOverlapStartMs,
    required this.commonOverlapEndMs,
    required this.commonOverlapDurationMs,
    required this.grade,
    List<String> warnings = const [],
  }) : warnings = List.unmodifiable(List<String>.from(warnings)) {
    if (maxObservedDriftMs < 0) {
      throw ArgumentError('maxObservedDriftMs must be >= 0');
    }
    if (maxAllowedDriftMs <= 0) {
      throw ArgumentError('maxAllowedDriftMs must be > 0');
    }
    if (commonOverlapDurationMs < 0) {
      throw ArgumentError('commonOverlapDurationMs must be >= 0');
    }
    final span = commonOverlapEndMs - commonOverlapStartMs;
    if (commonOverlapDurationMs == 0) {
      if (span > 0) {
        throw ArgumentError(
          'commonOverlapDurationMs must match the overlap span',
        );
      }
    } else if (span != commonOverlapDurationMs) {
      throw ArgumentError(
        'commonOverlapDurationMs must equal '
        'commonOverlapEndMs - commonOverlapStartMs',
      );
    }
  }

  final int maxObservedDriftMs;
  final int maxAllowedDriftMs;
  final bool driftWithinTolerance;
  final int commonOverlapStartMs;
  final int commonOverlapEndMs;
  final int commonOverlapDurationMs;
  final MulticamSyncQualityGrade grade;
  final List<String> warnings;

  Map<String, dynamic> toJson() => {
    'maxObservedDriftMs': maxObservedDriftMs,
    'maxAllowedDriftMs': maxAllowedDriftMs,
    'driftWithinTolerance': driftWithinTolerance,
    'commonOverlapStartMs': commonOverlapStartMs,
    'commonOverlapEndMs': commonOverlapEndMs,
    'commonOverlapDurationMs': commonOverlapDurationMs,
    'grade': grade.name,
    'warnings': List<String>.from(warnings),
  };

  factory MulticamSyncQualityReport.fromJson(Map<String, dynamic> j) =>
      MulticamSyncQualityReport(
        maxObservedDriftMs: integer(
          j['maxObservedDriftMs'] ?? j['max_observed_drift_ms'],
        ),
        maxAllowedDriftMs: integer(
          j['maxAllowedDriftMs'] ?? j['max_allowed_drift_ms'],
        ),
        driftWithinTolerance:
            j['driftWithinTolerance'] as bool? ??
            j['drift_within_tolerance'] as bool? ??
            false,
        commonOverlapStartMs: integer(
          j['commonOverlapStartMs'] ?? j['common_overlap_start_ms'],
        ),
        commonOverlapEndMs: integer(
          j['commonOverlapEndMs'] ?? j['common_overlap_end_ms'],
        ),
        commonOverlapDurationMs: integer(
          j['commonOverlapDurationMs'] ?? j['common_overlap_duration_ms'],
        ),
        grade: MulticamSyncQualityGrade.values.byName(
          (j['grade'] as String?) ?? 'failed',
        ),
        warnings: _stringList(j['warnings']),
      );

  @override
  bool operator ==(Object other) =>
      other is MulticamSyncQualityReport &&
      other.maxObservedDriftMs == maxObservedDriftMs &&
      other.maxAllowedDriftMs == maxAllowedDriftMs &&
      other.driftWithinTolerance == driftWithinTolerance &&
      other.commonOverlapStartMs == commonOverlapStartMs &&
      other.commonOverlapEndMs == commonOverlapEndMs &&
      other.commonOverlapDurationMs == commonOverlapDurationMs &&
      other.grade == grade &&
      listEquals(other.warnings, warnings);

  @override
  int get hashCode => Object.hash(
    maxObservedDriftMs,
    maxAllowedDriftMs,
    driftWithinTolerance,
    commonOverlapStartMs,
    commonOverlapEndMs,
    commonOverlapDurationMs,
    grade,
    Object.hashAll(warnings),
  );
}

/// Immutable, JSON-round-trippable result of [MulticamSyncPlanner.plan].
final class MulticamSyncPlan {
  MulticamSyncPlan({
    required this.mode,
    required this.referenceAngleId,
    required this.config,
    required this.quality,
    required this.timelineStartMs,
    required this.timelineEndMs,
    required this.negativeOffsetClamped,
    required this.clampedOffsetMs,
    required List<MulticamAngleSource> sources,
    required List<MulticamAngleAlignment> angles,
    this.schemaVersion = multicamSyncPlanSchemaVersion,
  }) : sources = List.unmodifiable(List<MulticamAngleSource>.from(sources)),
       angles = List.unmodifiable(List<MulticamAngleAlignment>.from(angles)),
       timelineDurationMs = timelineEndMs - timelineStartMs {
    if (schemaVersion != multicamSyncPlanSchemaVersion) {
      throw FormatException('Unsupported schemaVersion: $schemaVersion');
    }
    if (referenceAngleId.isEmpty) {
      throw ArgumentError('referenceAngleId must not be empty');
    }
    if (this.sources.isEmpty || this.angles.isEmpty) {
      throw ArgumentError('sources and angles must not be empty');
    }
    if (this.sources.length != this.angles.length) {
      throw ArgumentError('sources and angles must have the same length');
    }
    if (clampedOffsetMs < 0) {
      throw ArgumentError('clampedOffsetMs must be >= 0');
    }
    if (timelineDurationMs < 0) {
      throw ArgumentError('timelineEndMs must be >= timelineStartMs');
    }
    for (var i = 0; i < this.sources.length; i++) {
      if (this.sources[i].angleId != this.angles[i].angleId) {
        throw ArgumentError(
          'sources[$i].angleId does not match angles[$i].angleId',
        );
      }
    }
  }

  final String schemaVersion;
  final MulticamSyncMode mode;
  final String referenceAngleId;
  final MulticamSyncConfig config;
  final List<MulticamAngleSource> sources;
  final List<MulticamAngleAlignment> angles;
  final MulticamSyncQualityReport quality;
  final int timelineStartMs;
  final int timelineEndMs;
  final int timelineDurationMs;
  final bool negativeOffsetClamped;
  final int clampedOffsetMs;

  MulticamAngleAlignment alignment(String angleId) {
    for (final angle in angles) {
      if (angle.angleId == angleId) return angle;
    }
    throw StudioException(multicamSyncInvalid, 'angles.$angleId');
  }

  bool hasAngle(String angleId) =>
      angles.any((angle) => angle.angleId == angleId);

  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'mode': mode.name,
    'referenceAngleId': referenceAngleId,
    'config': config.toJson(),
    'sources': sources.map((s) => s.toJson()).toList(),
    'angles': angles.map((a) => a.toJson()).toList(),
    'quality': quality.toJson(),
    'timelineStartMs': timelineStartMs,
    'timelineEndMs': timelineEndMs,
    'timelineDurationMs': timelineDurationMs,
    'negativeOffsetClamped': negativeOffsetClamped,
    'clampedOffsetMs': clampedOffsetMs,
  };

  factory MulticamSyncPlan.fromJson(Map<String, dynamic> j) {
    final schema =
        (j['schemaVersion'] as String?) ??
        (j['schema_version'] as String?) ??
        multicamSyncPlanSchemaVersion;
    final config = MulticamSyncConfig.fromJson(
      object(j['config'] ?? {'mode': j['mode'] ?? 'timecode'}),
    );
    return MulticamSyncPlan(
      schemaVersion: schema,
      mode: MulticamSyncMode.values.byName(
        (j['mode'] as String?) ?? config.mode.name,
      ),
      referenceAngleId:
          (j['referenceAngleId'] as String?) ??
          (j['reference_angle_id'] as String?) ??
          '',
      config: config,
      sources: [
        for (final item in (j['sources'] as List? ?? const []))
          MulticamAngleSource.fromJson(object(item)),
      ],
      angles: [
        for (final item in (j['angles'] as List? ?? const []))
          MulticamAngleAlignment.fromJson(object(item)),
      ],
      quality: MulticamSyncQualityReport.fromJson(object(j['quality'])),
      timelineStartMs: integer(
        j['timelineStartMs'] ?? j['timeline_start_ms'] ?? 0,
      ),
      timelineEndMs: integer(j['timelineEndMs'] ?? j['timeline_end_ms']),
      negativeOffsetClamped:
          j['negativeOffsetClamped'] as bool? ??
          j['negative_offset_clamped'] as bool? ??
          false,
      clampedOffsetMs: integer(
        j['clampedOffsetMs'] ?? j['clamped_offset_ms'] ?? 0,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MulticamSyncPlan &&
      other.schemaVersion == schemaVersion &&
      other.mode == mode &&
      other.referenceAngleId == referenceAngleId &&
      other.config == config &&
      listEquals(other.sources, sources) &&
      listEquals(other.angles, angles) &&
      other.quality == quality &&
      other.timelineStartMs == timelineStartMs &&
      other.timelineEndMs == timelineEndMs &&
      other.negativeOffsetClamped == negativeOffsetClamped &&
      other.clampedOffsetMs == clampedOffsetMs;

  @override
  int get hashCode => Object.hash(
    schemaVersion,
    mode,
    referenceAngleId,
    config,
    Object.hashAll(sources),
    Object.hashAll(angles),
    quality,
    timelineStartMs,
    timelineEndMs,
    negativeOffsetClamped,
    clampedOffsetMs,
  );
}

/// Deterministic N-angle alignment by timecode, audio-peak offset, or clap.
final class MulticamSyncPlanner {
  const MulticamSyncPlanner();

  MulticamSyncPlan plan({
    required List<MulticamAngleSource> angles,
    required MulticamSyncConfig config,
  }) {
    if (angles.isEmpty) {
      throw const StudioException(multicamSyncInvalid, 'angles');
    }

    final seen = <String>{};
    for (final angle in angles) {
      if (!seen.add(angle.angleId)) {
        throw StudioException(multicamSyncInvalid, 'angles.${angle.angleId}');
      }
      _requireAnchor(angle, config.mode);
    }

    final referenceId = config.referenceAngleId ?? angles.first.angleId;
    MulticamAngleSource? reference;
    for (final angle in angles) {
      if (angle.angleId == referenceId) {
        reference = angle;
        break;
      }
    }
    if (reference == null) {
      throw StudioException(multicamSyncInvalid, 'config.referenceAngleId');
    }

    final referenceWorld = _worldStartMs(reference, config.mode);
    final rawOffsets = <String, int>{
      for (final angle in angles)
        angle.angleId: _worldStartMs(angle, config.mode) - referenceWorld,
    };

    var minRaw = rawOffsets.values.first;
    for (final offset in rawOffsets.values) {
      if (offset < minRaw) minRaw = offset;
    }
    final shouldClamp = config.clampNegativeOffsets && minRaw < 0;
    final shift = shouldClamp ? -minRaw : 0;

    final alignments = <MulticamAngleAlignment>[];
    var maxAbsDrift = 0;
    var overlapStart = 0;
    var overlapEnd = 0;
    var first = true;
    var shortestUsable = 0;

    for (final angle in angles) {
      final raw = rawOffsets[angle.angleId]!;
      final timelineOffset = raw + shift;
      final sourceTrimStartMs = 0;
      final usable = angle.durationMs - sourceTrimStartMs;
      final start = timelineOffset;
      final end = timelineOffset + usable;
      final drift = angle.observedDriftMs();
      final absDrift = drift.abs();
      if (absDrift > maxAbsDrift) maxAbsDrift = absDrift;

      final warnings = <String>[];
      var status = MulticamAngleSyncStatus.ok;
      if (absDrift > config.maxAllowedDriftMs) {
        warnings.add('driftExceedsTolerance');
        status = MulticamAngleSyncStatus.failed;
      } else if (absDrift * 2 > config.maxAllowedDriftMs) {
        warnings.add('driftApproachingLimit');
        status = MulticamAngleSyncStatus.warning;
      }

      alignments.add(
        MulticamAngleAlignment(
          angleId: angle.angleId,
          label: angle.label,
          mediaRef: angle.mediaRef,
          durationMs: angle.durationMs,
          fps: angle.fps,
          rawOffsetMs: raw,
          timelineOffsetMs: timelineOffset,
          sourceTrimStartMs: sourceTrimStartMs,
          timelineStartMs: start,
          timelineEndMs: end,
          observedDriftMs: drift,
          status: status,
          negativeOffsetClamped: shouldClamp && raw < 0,
          clampedOffsetMs: raw < 0 ? shift : 0,
          warnings: warnings,
        ),
      );

      if (first) {
        overlapStart = start;
        overlapEnd = end;
        shortestUsable = usable;
        first = false;
      } else {
        if (start > overlapStart) overlapStart = start;
        if (end < overlapEnd) overlapEnd = end;
        if (usable < shortestUsable) shortestUsable = usable;
      }
    }

    final hasOverlap = overlapEnd > overlapStart;
    final overlapDuration = hasOverlap ? overlapEnd - overlapStart : 0;
    final driftOk = maxAbsDrift <= config.maxAllowedDriftMs;
    final qualityWarnings = <String>[];
    if (!driftOk) qualityWarnings.add('driftExceedsTolerance');
    if (!hasOverlap) qualityWarnings.add('noCommonOverlap');

    final grade = _grade(
      driftOk: driftOk,
      hasOverlap: hasOverlap,
      maxObservedDriftMs: maxAbsDrift,
      maxAllowedDriftMs: config.maxAllowedDriftMs,
      overlapDurationMs: overlapDuration,
      shortestUsableMs: shortestUsable,
    );
    if (grade == MulticamSyncQualityGrade.warning &&
        hasOverlap &&
        shortestUsable > 0 &&
        overlapDuration * 4 < shortestUsable) {
      qualityWarnings.add('shortCommonOverlap');
    }

    var timelineStart = alignments.first.timelineStartMs;
    var timelineEnd = alignments.first.timelineEndMs;
    for (final alignment in alignments) {
      if (alignment.timelineStartMs < timelineStart) {
        timelineStart = alignment.timelineStartMs;
      }
      if (alignment.timelineEndMs > timelineEnd) {
        timelineEnd = alignment.timelineEndMs;
      }
    }

    return MulticamSyncPlan(
      mode: config.mode,
      referenceAngleId: reference.angleId,
      config: config,
      sources: angles,
      angles: alignments,
      quality: MulticamSyncQualityReport(
        maxObservedDriftMs: maxAbsDrift,
        maxAllowedDriftMs: config.maxAllowedDriftMs,
        driftWithinTolerance: driftOk,
        commonOverlapStartMs: overlapStart,
        commonOverlapEndMs: overlapEnd,
        commonOverlapDurationMs: overlapDuration,
        grade: grade,
        warnings: qualityWarnings,
      ),
      timelineStartMs: timelineStart,
      timelineEndMs: timelineEnd,
      negativeOffsetClamped: shouldClamp,
      clampedOffsetMs: shift,
    );
  }

  static void _requireAnchor(MulticamAngleSource angle, MulticamSyncMode mode) {
    switch (mode) {
      case MulticamSyncMode.timecode:
        if (angle.resolvedStartTimecodeMs() == null) {
          throw StudioException(
            multicamSyncInvalid,
            'angles.${angle.angleId}.startTimecodeMs',
          );
        }
      case MulticamSyncMode.audioPeakOffset:
        if (angle.audioPeakOffsetMs == null) {
          throw StudioException(
            multicamSyncInvalid,
            'angles.${angle.angleId}.audioPeakOffsetMs',
          );
        }
      case MulticamSyncMode.clapMarker:
        if (angle.clapMarkerMs == null) {
          throw StudioException(
            multicamSyncInvalid,
            'angles.${angle.angleId}.clapMarkerMs',
          );
        }
        if (angle.clapMarkerMs! > angle.durationMs) {
          throw StudioException(
            multicamSyncInvalid,
            'angles.${angle.angleId}.clapMarkerMs',
          );
        }
    }
  }

  /// World time of source frame 0 in the chosen mode.
  static int _worldStartMs(MulticamAngleSource angle, MulticamSyncMode mode) {
    switch (mode) {
      case MulticamSyncMode.timecode:
        return angle.resolvedStartTimecodeMs()!;
      case MulticamSyncMode.audioPeakOffset:
        return angle.audioPeakOffsetMs!;
      case MulticamSyncMode.clapMarker:
        return -angle.clapMarkerMs!;
    }
  }

  static MulticamSyncQualityGrade _grade({
    required bool driftOk,
    required bool hasOverlap,
    required int maxObservedDriftMs,
    required int maxAllowedDriftMs,
    required int overlapDurationMs,
    required int shortestUsableMs,
  }) {
    if (!driftOk || !hasOverlap) {
      return MulticamSyncQualityGrade.failed;
    }
    final shortOverlap =
        shortestUsableMs > 0 && overlapDurationMs * 4 < shortestUsableMs;
    final highDrift = maxObservedDriftMs * 2 > maxAllowedDriftMs;
    if (shortOverlap || highDrift) {
      return MulticamSyncQualityGrade.warning;
    }
    final excellentDrift =
        maxObservedDriftMs == 0 || maxObservedDriftMs * 10 <= maxAllowedDriftMs;
    final excellentOverlap =
        shortestUsableMs <= 0 || overlapDurationMs * 4 >= shortestUsableMs * 3;
    if (excellentDrift && excellentOverlap) {
      return MulticamSyncQualityGrade.excellent;
    }
    return MulticamSyncQualityGrade.good;
  }
}

List<String> _stringList(Object? value) {
  if (value == null) return const [];
  return [for (final item in value as List) item as String];
}
