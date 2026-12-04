/// Complete multicam alignment plan. Web-safe: no dart:io.
library;

import 'dart:convert';

import 'camera_align_filter.dart';
import 'camera_sync_alignment.dart';
import 'common_overlap_window.dart';
import 'multicam_sync_config.dart';
import 'multicam_sync_drift_warning.dart';
import 'multicam_sync_units.dart';

/// Deterministic alignment of 2–8 cameras onto one timeline.
final class MulticamSyncPlan {
  MulticamSyncPlan({
    required this.config,
    required this.referenceCameraId,
    required List<CameraSyncAlignment> alignments,
    List<MulticamSyncDriftWarning> driftWarnings = const [],
    required this.commonOverlap,
    List<CameraAlignFilter>? alignFilters,
  }) : alignments = List<CameraSyncAlignment>.unmodifiable(alignments),
       driftWarnings = List<MulticamSyncDriftWarning>.unmodifiable(
         driftWarnings,
       ),
       alignFilters = List<CameraAlignFilter>.unmodifiable(
         alignFilters ??
             [
               for (final alignment in alignments)
                 CameraAlignFilter.fromTimelineStart(
                   cameraId: alignment.cameraId,
                   timelineStartMs: alignment.timelineStartMs,
                 ),
             ],
       ) {
    requireNonEmpty(referenceCameraId, 'referenceCameraId');
    if (this.alignments.length < multicamCameraCountMin ||
        this.alignments.length > multicamCameraCountMax) {
      throw ArgumentError.value(
        this.alignments.length,
        'alignments.length',
        'must be in $multicamCameraCountMin..$multicamCameraCountMax',
      );
    }
    final ids = <String>{};
    var referenceCount = 0;
    for (final alignment in this.alignments) {
      if (!ids.add(alignment.cameraId)) {
        throw ArgumentError.value(
          alignment.cameraId,
          'alignments',
          'duplicate cameraId',
        );
      }
      if (alignment.isReference) referenceCount++;
    }
    if (!ids.contains(referenceCameraId)) {
      throw ArgumentError.value(
        referenceCameraId,
        'referenceCameraId',
        'must match an alignment',
      );
    }
    if (referenceCount != 1) {
      throw ArgumentError.value(
        referenceCount,
        'alignments',
        'exactly one alignment must be the reference',
      );
    }
    final reference = alignmentFor(referenceCameraId);
    if (!reference.isReference) {
      throw ArgumentError.value(
        referenceCameraId,
        'referenceCameraId',
        'does not point at the isReference alignment',
      );
    }
    if (this.alignFilters.length != this.alignments.length) {
      throw ArgumentError.value(
        this.alignFilters.length,
        'alignFilters.length',
        'must match alignments.length',
      );
    }
    for (var i = 0; i < this.alignments.length; i++) {
      if (this.alignFilters[i].cameraId != this.alignments[i].cameraId) {
        throw ArgumentError.value(
          this.alignFilters[i].cameraId,
          'alignFilters[$i].cameraId',
          'must match alignments[$i].cameraId',
        );
      }
    }
  }

  static const jsonKeys = <String>[
    'config',
    'referenceCameraId',
    'alignments',
    'driftWarnings',
    'commonOverlap',
    'alignFilters',
  ];

  final MulticamSyncConfig config;
  final String referenceCameraId;
  final List<CameraSyncAlignment> alignments;
  final List<MulticamSyncDriftWarning> driftWarnings;
  final CommonOverlapWindow commonOverlap;
  final List<CameraAlignFilter> alignFilters;

  bool get hasCommonOverlap => commonOverlap.hasCommonOverlap;

  double get commonOverlapStartMs => commonOverlap.commonOverlapStartMs;

  double get commonOverlapEndMs => commonOverlap.commonOverlapEndMs;

  double get commonOverlapDurationMs => commonOverlap.commonOverlapDurationMs;

  CameraSyncAlignment alignmentFor(String cameraId) {
    for (final alignment in alignments) {
      if (alignment.cameraId == cameraId) return alignment;
    }
    throw ArgumentError.value(cameraId, 'cameraId', 'unknown camera');
  }

  CameraAlignFilter alignFilterFor(String cameraId) {
    for (final filter in alignFilters) {
      if (filter.cameraId == cameraId) return filter;
    }
    throw ArgumentError.value(cameraId, 'cameraId', 'unknown camera');
  }

  /// FFmpeg 7.1.5 `amix` filter graph that delays every input onto
  /// the unified timeline. Input pads are `[0:a]`, `[1:a]`, … in
  /// [alignments] order.
  String compiledAmixFilterGraph({bool normalize = false}) {
    final parts = <String>[];
    final labels = <String>[];
    for (var i = 0; i < alignFilters.length; i++) {
      final label = 'a$i';
      parts.add('[$i:a]${alignFilters[i].audioFilter}[$label]');
      labels.add('[$label]');
    }
    final norm = normalize ? '1' : '0';
    parts.add(
      '${labels.join()}amix=inputs=${alignFilters.length}:'
      'duration=longest:normalize=$norm[aout]',
    );
    return parts.join(';');
  }

  Map<String, Object?> toJson() => {
    'config': config.toJson(),
    'referenceCameraId': referenceCameraId,
    'alignments': [for (final alignment in alignments) alignment.toJson()],
    'driftWarnings': [for (final warning in driftWarnings) warning.toJson()],
    'commonOverlap': commonOverlap.toJson(),
    'alignFilters': [for (final filter in alignFilters) filter.toJson()],
  };

  String toCanonicalJson() => encodeCanonicalSyncJson(toJson());

  static MulticamSyncPlan fromJson(Map<String, Object?> json) {
    return MulticamSyncPlan(
      config: MulticamSyncConfig.fromJson(
        requireJsonMapArg(json, 'config'),
      ),
      referenceCameraId: requireJsonStringArg(json, 'referenceCameraId'),
      alignments: [
        for (final item in requireJsonListArg(json, 'alignments'))
          CameraSyncAlignment.fromJson(asStringKeyedMap(item, 'alignment')),
      ],
      driftWarnings: [
        for (final item in requireJsonListArg(json, 'driftWarnings'))
          MulticamSyncDriftWarning.fromJson(asStringKeyedMap(item, 'warning')),
      ],
      commonOverlap: CommonOverlapWindow.fromJson(
        requireJsonMapArg(json, 'commonOverlap'),
      ),
      alignFilters: [
        for (final item in requireJsonListArg(json, 'alignFilters'))
          CameraAlignFilter.fromJson(asStringKeyedMap(item, 'alignFilter')),
      ],
    );
  }

  static MulticamSyncPlan fromCanonicalJson(String encoded) {
    return MulticamSyncPlan.fromJson(
      asStringKeyedMap(jsonDecode(encoded), 'plan'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is MulticamSyncPlan &&
        other.config == config &&
        other.referenceCameraId == referenceCameraId &&
        listEquals(other.alignments, alignments) &&
        listEquals(other.driftWarnings, driftWarnings) &&
        other.commonOverlap == commonOverlap &&
        listEquals(other.alignFilters, alignFilters);
  }

  @override
  int get hashCode => Object.hash(
    config,
    referenceCameraId,
    Object.hashAll(alignments),
    Object.hashAll(driftWarnings),
    commonOverlap,
    Object.hashAll(alignFilters),
  );
}
