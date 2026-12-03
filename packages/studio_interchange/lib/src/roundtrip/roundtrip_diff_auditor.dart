/// Deterministic round-trip diff auditor, drift stats, and bilingual warnings.
/// Web-safe: this library does not import the dart IO library.
library;

import '../formats/canonical_json.dart';
import '../formats/edl_codec.dart';
import '../formats/fcpxml_codec.dart';
import '../formats/otio_codec.dart';
import '../model/time.dart';
import '../model/timeline.dart';
import '../model/warning.dart';
import 'interchange_roundtrip_profile.dart';
import 'roundtrip_snapshot.dart';

/// Kind of a recorded difference between two snapshots.
enum RoundtripDiffKind { missing, degraded, added }

/// Stable bilingual warning / finding codes.
abstract final class RoundtripWarningCode {
  static const driftOverBudget = 'roundtrip.drift.over_budget';
  static const missingClip = 'roundtrip.missing.clip';
  static const missingMarker = 'roundtrip.missing.marker';
  static const missingSubtitle = 'roundtrip.missing.subtitle';
  static const missingNestedReference = 'roundtrip.missing.nested_reference';
  static const missingTrack = 'roundtrip.missing.track';
  static const addedItem = 'roundtrip.added.item';
  static const degradedSpeedFlattened = 'roundtrip.degraded.speed_flattened';
  static const degradedSpeedRampFlattened =
      'roundtrip.degraded.speed_ramp_flattened';
  static const degradedNestedFlattened = 'roundtrip.degraded.nested_flattened';
  static const degradedSubtitleTruncated =
      'roundtrip.degraded.subtitle_truncated';
  static const degradedTracksMerged = 'roundtrip.degraded.tracks_merged';
  static const unsupportedSubtitles = 'roundtrip.unsupported.subtitles';
  static const unsupportedMultiVideoTrack =
      'roundtrip.unsupported.multi_video_track';
  static const unsupportedSpeed = 'roundtrip.unsupported.speed';
  static const unsupportedNestedReference =
      'roundtrip.unsupported.nested_reference';
  static const unsupportedSpeedRamp = 'roundtrip.unsupported.speed_ramp';
  static const unsupportedOverlappingTracks =
      'roundtrip.unsupported.overlapping_tracks';
  static const frameRateChanged = 'roundtrip.framerate.changed';
  static const importFailed = 'roundtrip.import.failed';
  static const codecWarning = 'roundtrip.codec.warning';
}

/// One compared timing field and its frame-level drift.
final class FrameDriftEntry {
  const FrameDriftEntry({
    required this.id,
    required this.kind,
    required this.field,
    required this.driftFrames,
    required this.expectedTime,
    required this.actualTime,
    this.trackId,
  });

  final String id;
  final RoundtripItemKind kind;
  final String field;
  final int driftFrames;
  final String expectedTime;
  final String actualTime;
  final String? trackId;

  bool exceeds(int budget) => driftFrames > budget;

  Map<String, Object?> toJson() => {
    'id': id,
    'kind': kind.name,
    'field': field,
    'driftFrames': driftFrames,
    'expectedTime': expectedTime,
    'actualTime': actualTime,
    if (trackId != null) 'trackId': trackId,
  };

  factory FrameDriftEntry.fromJson(Map<String, Object?> json) {
    return FrameDriftEntry(
      id: json['id']! as String,
      kind: RoundtripItemKind.values.byName(json['kind']! as String),
      field: json['field']! as String,
      driftFrames: _asInt(json['driftFrames'], 'driftFrames'),
      expectedTime: json['expectedTime']! as String,
      actualTime: json['actualTime']! as String,
      trackId: json['trackId'] as String?,
    );
  }
}

/// Aggregate frame-drift statistics for a comparison.
final class FrameDriftSummary {
  FrameDriftSummary({
    required this.comparedCount,
    required this.maxDriftFrames,
    required this.totalAbsoluteDriftFrames,
    required this.overBudgetCount,
    required this.withinDriftBudget,
    required this.maxFrameDriftFrames,
    List<FrameDriftEntry> entries = const [],
  }) : entries = List.unmodifiable(entries) {
    if (comparedCount < 0 ||
        maxDriftFrames < 0 ||
        totalAbsoluteDriftFrames < 0 ||
        overBudgetCount < 0) {
      throw ArgumentError('frame drift counts must be >= 0');
    }
  }

  final int comparedCount;
  final int maxDriftFrames;
  final int totalAbsoluteDriftFrames;
  final int overBudgetCount;
  final bool withinDriftBudget;
  final int maxFrameDriftFrames;
  final List<FrameDriftEntry> entries;

  /// Fixed 3-decimal-place average, computed with integer rounding.
  String get averageDriftFrames {
    if (comparedCount == 0) {
      return '0.000';
    }
    final milli =
        (totalAbsoluteDriftFrames * 1000 + comparedCount ~/ 2) ~/ comparedCount;
    final whole = milli ~/ 1000;
    final frac = (milli % 1000).toString().padLeft(3, '0');
    return '$whole.$frac';
  }

  Map<String, Object?> toJson() => {
    'comparedCount': comparedCount,
    'maxDriftFrames': maxDriftFrames,
    'totalAbsoluteDriftFrames': totalAbsoluteDriftFrames,
    'averageDriftFrames': averageDriftFrames,
    'overBudgetCount': overBudgetCount,
    'withinDriftBudget': withinDriftBudget,
    'maxFrameDriftFrames': maxFrameDriftFrames,
    'entries': [for (final entry in entries) entry.toJson()],
  };

  factory FrameDriftSummary.fromJson(Map<String, Object?> json) {
    final rawEntries = json['entries'] as List<Object?>? ?? const [];
    return FrameDriftSummary(
      comparedCount: _asInt(json['comparedCount'], 'comparedCount'),
      maxDriftFrames: _asInt(json['maxDriftFrames'], 'maxDriftFrames'),
      totalAbsoluteDriftFrames: _asInt(
        json['totalAbsoluteDriftFrames'],
        'totalAbsoluteDriftFrames',
      ),
      overBudgetCount: _asInt(json['overBudgetCount'], 'overBudgetCount'),
      withinDriftBudget: json['withinDriftBudget'] as bool? ?? false,
      maxFrameDriftFrames: _asInt(
        json['maxFrameDriftFrames'],
        'maxFrameDriftFrames',
      ),
      entries: [
        for (final item in rawEntries)
          FrameDriftEntry.fromJson(Map<String, Object?>.from(item! as Map)),
      ],
    );
  }
}

/// A missing, degraded, or added object recorded by the auditor.
final class RoundtripDiffItem {
  const RoundtripDiffItem({
    required this.kind,
    required this.itemKind,
    required this.id,
    required this.code,
    required this.messageZh,
    required this.messageEn,
    this.trackId,
    this.sortTime,
    this.feature,
    this.details = const {},
  });

  final RoundtripDiffKind kind;
  final RoundtripItemKind itemKind;
  final String id;
  final String code;
  final String messageZh;
  final String messageEn;
  final String? trackId;
  final InterchangeTime? sortTime;
  final RoundtripFeature? feature;
  final Map<String, String> details;

  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'itemKind': itemKind.name,
    'id': id,
    'code': code,
    'messageZh': messageZh,
    'messageEn': messageEn,
    if (trackId != null) 'trackId': trackId,
    if (sortTime != null) 'sortTime': sortTime!.toFcpxml(),
    if (feature != null) 'feature': feature!.name,
    if (details.isNotEmpty) 'details': Map<String, String>.from(details),
  };

  factory RoundtripDiffItem.fromJson(Map<String, Object?> json) {
    final rawDetails = json['details'] as Map<String, Object?>? ?? const {};
    return RoundtripDiffItem(
      kind: RoundtripDiffKind.values.byName(json['kind']! as String),
      itemKind: RoundtripItemKind.values.byName(json['itemKind']! as String),
      id: json['id']! as String,
      code: json['code']! as String,
      messageZh: json['messageZh']! as String,
      messageEn: json['messageEn']! as String,
      trackId: json['trackId'] as String?,
      sortTime: json['sortTime'] == null
          ? null
          : InterchangeTime.parseFcpxml(json['sortTime']! as String),
      feature: json['feature'] == null
          ? null
          : RoundtripFeature.values.byName(json['feature']! as String),
      details: {
        for (final entry in rawDetails.entries) entry.key: '${entry.value}',
      },
    );
  }

  int compareTo(RoundtripDiffItem other) {
    final kindCmp = itemKind.name.compareTo(other.itemKind.name);
    if (kindCmp != 0) {
      return kindCmp;
    }
    final idCmp = id.compareTo(other.id);
    if (idCmp != 0) {
      return idCmp;
    }
    final trackCmp = (trackId ?? '').compareTo(other.trackId ?? '');
    if (trackCmp != 0) {
      return trackCmp;
    }
    final aTime = sortTime ?? InterchangeTime.zero;
    final bTime = other.sortTime ?? InterchangeTime.zero;
    return aTime.compareTo(bTime);
  }
}

/// Bilingual warning with a stable code and optional object association.
final class RoundtripWarning {
  const RoundtripWarning({
    required this.code,
    required this.severity,
    required this.messageZh,
    required this.messageEn,
    this.objectId,
    this.trackId,
    this.feature,
  });

  final String code;
  final WarningSeverity severity;
  final String messageZh;
  final String messageEn;
  final String? objectId;
  final String? trackId;
  final RoundtripFeature? feature;

  Map<String, Object?> toJson() => {
    'code': code,
    'severity': severity.name,
    'messageZh': messageZh,
    'messageEn': messageEn,
    if (objectId != null) 'objectId': objectId,
    if (trackId != null) 'trackId': trackId,
    if (feature != null) 'feature': feature!.name,
  };

  factory RoundtripWarning.fromJson(Map<String, Object?> json) {
    return RoundtripWarning(
      code: json['code']! as String,
      severity: WarningSeverity.values.byName(json['severity']! as String),
      messageZh: json['messageZh']! as String,
      messageEn: json['messageEn']! as String,
      objectId: json['objectId'] as String?,
      trackId: json['trackId'] as String?,
      feature: json['feature'] == null
          ? null
          : RoundtripFeature.values.byName(json['feature']! as String),
    );
  }

  int compareTo(RoundtripWarning other) {
    final codeCmp = code.compareTo(other.code);
    if (codeCmp != 0) {
      return codeCmp;
    }
    final sev = severity.name.compareTo(other.severity.name);
    if (sev != 0) {
      return sev;
    }
    final idCmp = (objectId ?? '').compareTo(other.objectId ?? '');
    if (idCmp != 0) {
      return idCmp;
    }
    return (trackId ?? '').compareTo(other.trackId ?? '');
  }
}

/// Summary counts included in every audit report.
final class RoundtripAuditMetrics {
  const RoundtripAuditMetrics({
    required this.sourceClipCount,
    required this.sourceMarkerCount,
    required this.sourceSubtitleCount,
    required this.sourceNestedCount,
    required this.sourceSpeedClipCount,
    required this.importedClipCount,
    required this.missingCount,
    required this.degradedCount,
    required this.addedCount,
    required this.warningCount,
    required this.errorCount,
  });

  final int sourceClipCount;
  final int sourceMarkerCount;
  final int sourceSubtitleCount;
  final int sourceNestedCount;
  final int sourceSpeedClipCount;
  final int importedClipCount;
  final int missingCount;
  final int degradedCount;
  final int addedCount;
  final int warningCount;
  final int errorCount;

  Map<String, Object?> toJson() => {
    'sourceClipCount': sourceClipCount,
    'sourceMarkerCount': sourceMarkerCount,
    'sourceSubtitleCount': sourceSubtitleCount,
    'sourceNestedCount': sourceNestedCount,
    'sourceSpeedClipCount': sourceSpeedClipCount,
    'importedClipCount': importedClipCount,
    'missingCount': missingCount,
    'degradedCount': degradedCount,
    'addedCount': addedCount,
    'warningCount': warningCount,
    'errorCount': errorCount,
  };

  factory RoundtripAuditMetrics.fromJson(Map<String, Object?> json) {
    return RoundtripAuditMetrics(
      sourceClipCount: _asInt(json['sourceClipCount'], 'sourceClipCount'),
      sourceMarkerCount: _asInt(json['sourceMarkerCount'], 'sourceMarkerCount'),
      sourceSubtitleCount: _asInt(
        json['sourceSubtitleCount'],
        'sourceSubtitleCount',
      ),
      sourceNestedCount: _asInt(json['sourceNestedCount'], 'sourceNestedCount'),
      sourceSpeedClipCount: _asInt(
        json['sourceSpeedClipCount'],
        'sourceSpeedClipCount',
      ),
      importedClipCount: _asInt(json['importedClipCount'], 'importedClipCount'),
      missingCount: _asInt(json['missingCount'], 'missingCount'),
      degradedCount: _asInt(json['degradedCount'], 'degradedCount'),
      addedCount: _asInt(json['addedCount'], 'addedCount'),
      warningCount: _asInt(json['warningCount'], 'warningCount'),
      errorCount: _asInt(json['errorCount'], 'errorCount'),
    );
  }
}

/// Deterministic audit result for one before/after (or real codec) comparison.
final class RoundtripAuditReport {
  RoundtripAuditReport({
    required this.passed,
    required this.profile,
    required this.frameRate,
    required this.sourceTimelineId,
    required this.frameDrift,
    required this.metrics,
    this.importedTimelineId,
    this.startTimecode,
    List<RoundtripDiffItem> missingItems = const [],
    List<RoundtripDiffItem> degradedItems = const [],
    List<RoundtripDiffItem> addedItems = const [],
    List<RoundtripWarning> warnings = const [],
  }) : missingItems = List.unmodifiable(missingItems),
       degradedItems = List.unmodifiable(degradedItems),
       addedItems = List.unmodifiable(addedItems),
       warnings = List.unmodifiable(warnings);

  final bool passed;
  final InterchangeRoundtripProfile profile;
  final FrameRate frameRate;
  final String sourceTimelineId;
  final String? importedTimelineId;
  final InterchangeTime? startTimecode;
  final FrameDriftSummary frameDrift;
  final List<RoundtripDiffItem> missingItems;
  final List<RoundtripDiffItem> degradedItems;
  final List<RoundtripDiffItem> addedItems;
  final List<RoundtripWarning> warnings;
  final RoundtripAuditMetrics metrics;

  InterchangeRoundtripFormat get format => profile.format;

  Map<String, Object?> toJson() => {
    'passed': passed,
    'format': format.name,
    'profile': profile.toJson(),
    'frameRate': frameRate.toJson(),
    'sourceTimelineId': sourceTimelineId,
    if (importedTimelineId != null) 'importedTimelineId': importedTimelineId,
    if (startTimecode != null) 'startTimecode': startTimecode!.toFcpxml(),
    'frameDrift': frameDrift.toJson(),
    'missingItems': [for (final item in missingItems) item.toJson()],
    'degradedItems': [for (final item in degradedItems) item.toJson()],
    'addedItems': [for (final item in addedItems) item.toJson()],
    'warnings': [for (final warning in warnings) warning.toJson()],
    'metrics': metrics.toJson(),
  };

  String toCanonicalJson() => canonicalJson(toJson());

  factory RoundtripAuditReport.fromJson(Map<String, Object?> json) {
    final profile = InterchangeRoundtripProfile.fromJson(
      Map<String, Object?>.from(json['profile']! as Map),
    );
    return RoundtripAuditReport(
      passed: json['passed']! as bool,
      profile: profile,
      frameRate: FrameRate.fromJson(
        Map<String, Object?>.from(json['frameRate']! as Map),
      ),
      sourceTimelineId: json['sourceTimelineId']! as String,
      importedTimelineId: json['importedTimelineId'] as String?,
      startTimecode: json['startTimecode'] == null
          ? null
          : InterchangeTime.parseFcpxml(json['startTimecode']! as String),
      frameDrift: FrameDriftSummary.fromJson(
        Map<String, Object?>.from(json['frameDrift']! as Map),
      ),
      missingItems: _items(json['missingItems']),
      degradedItems: _items(json['degradedItems']),
      addedItems: _items(json['addedItems']),
      warnings: [
        for (final item in json['warnings'] as List<Object?>? ?? const [])
          RoundtripWarning.fromJson(Map<String, Object?>.from(item! as Map)),
      ],
      metrics: RoundtripAuditMetrics.fromJson(
        Map<String, Object?>.from(json['metrics']! as Map),
      ),
    );
  }
}

/// Compares two timeline snapshots (or runs a real FCPXML / OTIO / EDL round-trip).
final class RoundtripDiffAuditor {
  const RoundtripDiffAuditor();

  /// Audit two already-materialized snapshots.
  RoundtripAuditReport audit({
    required RoundtripTimelineSnapshot before,
    required RoundtripTimelineSnapshot after,
    required InterchangeRoundtripProfile profile,
    List<InterchangeWarning> codecWarnings = const [],
  }) {
    return _audit(
      before: before,
      after: after,
      profile: profile,
      codecWarnings: codecWarnings,
    );
  }

  /// Audit two package timelines by first converting them to snapshots.
  RoundtripAuditReport auditTimelines({
    required InterchangeTimeline before,
    required InterchangeTimeline after,
    required InterchangeRoundtripProfile profile,
    List<InterchangeWarning> codecWarnings = const [],
  }) {
    return audit(
      before: RoundtripTimelineSnapshot.fromTimeline(before),
      after: RoundtripTimelineSnapshot.fromTimeline(after),
      profile: profile,
      codecWarnings: codecWarnings,
    );
  }

  /// Export [timeline] with the real package codec, import it, and audit.
  RoundtripAuditReport auditCodecRoundtrip({
    required InterchangeTimeline timeline,
    InterchangeRoundtripFormat? format,
    InterchangeRoundtripProfile? profile,
  }) {
    final resolvedFormat = format ?? profile?.format;
    if (resolvedFormat == null) {
      throw ArgumentError('a format or profile is required');
    }
    final resolvedProfile =
        profile ?? InterchangeRoundtripProfile.forFormat(resolvedFormat);
    final exportResult = _export(resolvedFormat, timeline);
    final importResult = _import(resolvedFormat, exportResult.document);
    final warnings = <InterchangeWarning>[
      ...exportResult.warnings,
      ...importResult.warnings,
    ];
    final before = RoundtripTimelineSnapshot.fromTimeline(timeline);
    if (importResult.timeline == null) {
      // Keep a complete, honest missing-item audit even when the real
      // codec rejects the document (for example CMX3600 cannot parse
      // 59.94 drop-frame event times with a 29.97 display rate).
      warnings.add(
        InterchangeWarning(
          code: RoundtripWarningCode.importFailed,
          severity: WarningSeverity.error,
          message:
              'Real ${resolvedFormat.name.toUpperCase()} import failed and produced no timeline.',
        ),
      );
      return audit(
        before: before,
        after: RoundtripTimelineSnapshot(
          id: 'import-failed',
          name: timeline.name,
          frameRate: timeline.frameRate,
          startTimecode: timeline.startTimecode,
        ),
        profile: resolvedProfile,
        codecWarnings: warnings,
      );
    }
    return audit(
      before: before,
      after: RoundtripTimelineSnapshot.fromTimeline(importResult.timeline!),
      profile: resolvedProfile,
      codecWarnings: warnings,
    );
  }

  /// Convenience: project an audit snapshot, run the real codec, and audit.
  RoundtripAuditReport auditSnapshotRoundtrip({
    required RoundtripTimelineSnapshot snapshot,
    required InterchangeRoundtripProfile profile,
  }) {
    return auditCodecRoundtrip(
      timeline: snapshot.toTimeline(),
      profile: profile,
    );
  }

  RoundtripAuditReport _audit({
    required RoundtripTimelineSnapshot before,
    required RoundtripTimelineSnapshot after,
    required InterchangeRoundtripProfile profile,
    required List<InterchangeWarning> codecWarnings,
  }) {
    final missing = <RoundtripDiffItem>[];
    final degraded = <RoundtripDiffItem>[];
    final added = <RoundtripDiffItem>[];
    final warnings = <RoundtripWarning>[
      ..._capabilityWarnings(before, profile),
      ..._bridgeCodecWarnings(codecWarnings),
    ];

    if (before.frameRate != after.frameRate) {
      warnings.add(
        RoundtripWarning(
          code: RoundtripWarningCode.frameRateChanged,
          severity: profile.isSupported(RoundtripFeature.nonIntegerFrameRate)
              ? WarningSeverity.error
              : WarningSeverity.warning,
          messageZh:
              '导入后的帧率从 ${_rateLabel(before.frameRate)} 变为 ${_rateLabel(after.frameRate)}。',
          messageEn:
              'Imported frame rate changed from ${_rateLabel(before.frameRate)} to ${_rateLabel(after.frameRate)}.',
          feature: RoundtripFeature.nonIntegerFrameRate,
        ),
      );
    }

    final firstVideoId = _firstVideoTrackId(before);
    final afterClips = {for (final clip in after.allClips) clip.id: clip};
    final afterMarkers = {
      for (final marker in after.markers) marker.id: marker,
    };
    final afterSubtitles = {
      for (final subtitle in after.subtitles) subtitle.id: subtitle,
    };
    final afterNested = {
      for (final nested in after.nestedReferences) nested.id: nested,
    };
    final matchedClipIds = <String>{};
    final matchedMarkerIds = <String>{};
    final matchedSubtitleIds = <String>{};
    final matchedNestedIds = <String>{};
    final driftEntries = <FrameDriftEntry>[];

    for (final track in before.tracks) {
      final afterTrack = _trackById(after, track.id);
      if (afterTrack == null && track.kind != TrackKind.caption) {
        final feature =
            track.kind == TrackKind.video &&
                firstVideoId != null &&
                track.id != firstVideoId
            ? RoundtripFeature.overlappingTracks
            : RoundtripFeature.multiTrackClips;
        missing.add(
          _diff(
            kind: RoundtripDiffKind.missing,
            itemKind: RoundtripItemKind.track,
            id: track.id,
            trackId: track.id,
            feature: feature,
            code: RoundtripWarningCode.missingTrack,
            messageZh: '轨道 "${track.name}" (${track.kind.name}) 在往返后丢失。',
            messageEn:
                'Track "${track.name}" (${track.kind.name}) was lost after round-trip.',
          ),
        );
      }
      if (track.kind == TrackKind.caption) {
        continue;
      }
      for (final clip in track.clips) {
        final matched = _matchClip(clip, afterClips, after);
        if (matched == null) {
          final feature = _clipFeature(clip, track, firstVideoId);
          missing.add(
            _diff(
              kind: RoundtripDiffKind.missing,
              itemKind: RoundtripItemKind.clip,
              id: clip.id,
              trackId: clip.trackId,
              sortTime: clip.timelineStart,
              feature: feature,
              code: RoundtripWarningCode.missingClip,
              messageZh: '片段 "${clip.name}" (${clip.id}) 在往返后丢失。',
              messageEn:
                  'Clip "${clip.name}" (${clip.id}) was lost after round-trip.',
            ),
          );
          continue;
        }
        matchedClipIds.add(matched.id);
        _collectTimingDrift(
          entries: driftEntries,
          id: clip.id,
          kind: RoundtripItemKind.clip,
          trackId: clip.trackId,
          rate: before.frameRate,
          pairs: [
            ('in', clip.timelineStart, matched.timelineStart),
            ('out', clip.timelineEnd, matched.timelineEnd),
            ('duration', clip.duration, matched.duration),
            ('sourceIn', clip.sourceIn, matched.sourceIn),
            ('sourceOut', clip.sourceOut, matched.sourceOut),
          ],
        );
        _auditSpeed(clip, matched, degraded);
        _auditNestedOnClip(clip, matched, afterNested, degraded);
      }
    }

    for (final marker in before.markers) {
      final matched =
          afterMarkers[marker.id] ??
          _matchMarker(marker, after.markers, before.frameRate);
      if (matched == null) {
        missing.add(
          _diff(
            kind: RoundtripDiffKind.missing,
            itemKind: RoundtripItemKind.marker,
            id: marker.id,
            trackId: marker.trackId,
            sortTime: marker.time,
            feature: RoundtripFeature.markers,
            code: RoundtripWarningCode.missingMarker,
            messageZh: '标记 "${marker.name}" (${marker.id}) 在往返后丢失。',
            messageEn:
                'Marker "${marker.name}" (${marker.id}) was lost after round-trip.',
          ),
        );
        continue;
      }
      matchedMarkerIds.add(matched.id);
      _collectTimingDrift(
        entries: driftEntries,
        id: marker.id,
        kind: RoundtripItemKind.marker,
        trackId: marker.trackId,
        rate: before.frameRate,
        pairs: [
          ('in', marker.time, matched.time),
          ('out', marker.end, matched.end),
          (
            'duration',
            marker.duration ?? InterchangeTime.zero,
            matched.duration ?? InterchangeTime.zero,
          ),
        ],
      );
    }

    for (final subtitle in before.subtitles) {
      final matched =
          afterSubtitles[subtitle.id] ??
          _matchSubtitle(subtitle, after.subtitles);
      if (matched == null) {
        missing.add(
          _diff(
            kind: RoundtripDiffKind.missing,
            itemKind: RoundtripItemKind.subtitle,
            id: subtitle.id,
            trackId: subtitle.trackId,
            sortTime: subtitle.timelineStart,
            feature: RoundtripFeature.subtitles,
            code: RoundtripWarningCode.missingSubtitle,
            messageZh: '字幕 "${subtitle.text}" (${subtitle.id}) 在往返后丢失。',
            messageEn:
                'Subtitle "${subtitle.text}" (${subtitle.id}) was lost after round-trip.',
          ),
        );
        continue;
      }
      matchedSubtitleIds.add(matched.id);
      _collectTimingDrift(
        entries: driftEntries,
        id: subtitle.id,
        kind: RoundtripItemKind.subtitle,
        trackId: subtitle.trackId,
        rate: before.frameRate,
        pairs: [
          ('in', subtitle.timelineStart, matched.timelineStart),
          ('out', subtitle.timelineEnd, matched.timelineEnd),
          ('duration', subtitle.duration, matched.duration),
        ],
      );
      if (matched.text != subtitle.text ||
          (subtitle.style != null &&
              matched.style != null &&
              matched.style != subtitle.style) ||
          (subtitle.style != null && matched.style == null)) {
        degraded.add(
          _diff(
            kind: RoundtripDiffKind.degraded,
            itemKind: RoundtripItemKind.subtitle,
            id: subtitle.id,
            trackId: subtitle.trackId,
            sortTime: subtitle.timelineStart,
            feature: RoundtripFeature.subtitles,
            code: RoundtripWarningCode.degradedSubtitleTruncated,
            messageZh: '字幕 "${subtitle.id}" 的文本或样式在往返后被截断或改写。',
            messageEn:
                'Subtitle "${subtitle.id}" text or style was truncated or rewritten after round-trip.',
            details: {
              'expectedText': subtitle.text,
              'actualText': matched.text,
            },
          ),
        );
      }
    }

    for (final nested in before.nestedReferences) {
      final matched =
          afterNested[nested.id] ??
          _matchNested(nested, after.nestedReferences);
      if (matched != null) {
        matchedNestedIds.add(matched.id);
        continue;
      }
      final clipSurvived =
          afterClips.containsKey(nested.clipId) ||
          after.allClips.any((clip) => clip.id == nested.clipId);
      if (clipSurvived) {
        // Already recorded by _auditNestedOnClip when the clip was matched.
        continue;
      }
      missing.add(
        _diff(
          kind: RoundtripDiffKind.missing,
          itemKind: RoundtripItemKind.nestedReference,
          id: nested.id,
          trackId: nested.trackId,
          feature: RoundtripFeature.nestedReferences,
          code: RoundtripWarningCode.missingNestedReference,
          messageZh: '嵌套引用 ${nested.id}（序列 ${nested.sequenceId}）在往返后丢失。',
          messageEn:
              'Nested reference ${nested.id} (sequence ${nested.sequenceId}) was lost after round-trip.',
          details: {'clipId': nested.clipId, 'sequenceId': nested.sequenceId},
        ),
      );
    }

    for (final clip in after.videoAndAudioClips) {
      if (!matchedClipIds.contains(clip.id) &&
          !_sourceHasClip(before, clip.id)) {
        added.add(
          _diff(
            kind: RoundtripDiffKind.added,
            itemKind: RoundtripItemKind.clip,
            id: clip.id,
            trackId: clip.trackId,
            sortTime: clip.timelineStart,
            code: RoundtripWarningCode.addedItem,
            messageZh: '往返后新增了片段 "${clip.name}" (${clip.id})。',
            messageEn:
                'Clip "${clip.name}" (${clip.id}) was added after round-trip.',
          ),
        );
      }
    }
    for (final marker in after.markers) {
      if (!matchedMarkerIds.contains(marker.id) &&
          !before.markers.any((item) => item.id == marker.id)) {
        added.add(
          _diff(
            kind: RoundtripDiffKind.added,
            itemKind: RoundtripItemKind.marker,
            id: marker.id,
            trackId: marker.trackId,
            sortTime: marker.time,
            feature: RoundtripFeature.markers,
            code: RoundtripWarningCode.addedItem,
            messageZh: '往返后新增了标记 "${marker.name}" (${marker.id})。',
            messageEn:
                'Marker "${marker.name}" (${marker.id}) was added after round-trip.',
          ),
        );
      }
    }

    missing.sort((a, b) => a.compareTo(b));
    degraded.sort((a, b) => a.compareTo(b));
    added.sort((a, b) => a.compareTo(b));
    driftEntries.sort(_compareDrift);

    final budget = profile.maxFrameDriftFrames;
    var maxDrift = 0;
    var totalDrift = 0;
    var overBudget = 0;
    for (final entry in driftEntries) {
      if (entry.driftFrames > maxDrift) {
        maxDrift = entry.driftFrames;
      }
      totalDrift += entry.driftFrames;
      if (entry.exceeds(budget)) {
        overBudget++;
      }
    }
    final withinBudget = overBudget == 0;
    if (!withinBudget) {
      warnings.add(
        RoundtripWarning(
          code: RoundtripWarningCode.driftOverBudget,
          severity: WarningSeverity.error,
          messageZh: '最大帧漂移为 $maxDrift 帧，超过预算 $budget 帧；共 $overBudget 项超预算。',
          messageEn:
              'Maximum frame drift is $maxDrift frame(s), exceeding the budget of $budget frame(s); $overBudget field(s) are over budget.',
        ),
      );
    }

    for (final item in [...missing, ...degraded]) {
      if (item.messageZh.isEmpty || item.messageEn.isEmpty) {
        continue;
      }
      final unexpected =
          item.feature != null &&
          profile.isSupported(item.feature!) &&
          item.kind == RoundtripDiffKind.missing;
      warnings.add(
        RoundtripWarning(
          code: item.code,
          severity: unexpected
              ? WarningSeverity.error
              : WarningSeverity.warning,
          messageZh: item.messageZh,
          messageEn: item.messageEn,
          objectId: item.id,
          trackId: item.trackId,
          feature: item.feature,
        ),
      );
    }

    final sortedWarnings = _sortWarnings(warnings);
    final errorCount = sortedWarnings
        .where((warning) => warning.severity == WarningSeverity.error)
        .length;
    final unexpectedMissing = missing.where((item) {
      final feature = item.feature;
      return feature != null && profile.isSupported(feature);
    }).length;
    final passed = withinBudget && errorCount == 0 && unexpectedMissing == 0;

    final sourceSpeed = before.allClips
        .where((clip) => clip.hasConstantSpeedChange || clip.hasSpeedRamp)
        .length;
    return RoundtripAuditReport(
      passed: passed,
      profile: profile,
      frameRate: before.frameRate,
      sourceTimelineId: before.id,
      importedTimelineId: after.id,
      startTimecode: before.startTimecode,
      frameDrift: FrameDriftSummary(
        comparedCount: driftEntries.length,
        maxDriftFrames: maxDrift,
        totalAbsoluteDriftFrames: totalDrift,
        overBudgetCount: overBudget,
        withinDriftBudget: withinBudget,
        maxFrameDriftFrames: budget,
        entries: driftEntries,
      ),
      missingItems: missing,
      degradedItems: degraded,
      addedItems: added,
      warnings: sortedWarnings,
      metrics: RoundtripAuditMetrics(
        sourceClipCount: before.videoAndAudioClips.length,
        sourceMarkerCount: before.markers.length,
        sourceSubtitleCount: before.subtitles.length,
        sourceNestedCount: before.nestedReferences.length,
        sourceSpeedClipCount: sourceSpeed,
        importedClipCount: after.videoAndAudioClips.length,
        missingCount: missing.length,
        degradedCount: degraded.length,
        addedCount: added.length,
        warningCount: sortedWarnings.length,
        errorCount: errorCount,
      ),
    );
  }
}

void _auditSpeed(
  RoundtripClipSnapshot before,
  RoundtripClipSnapshot after,
  List<RoundtripDiffItem> degraded,
) {
  if (before.hasSpeedRamp && !after.hasSpeedRamp) {
    degraded.add(
      _diff(
        kind: RoundtripDiffKind.degraded,
        itemKind: RoundtripItemKind.speed,
        id: before.id,
        trackId: before.trackId,
        sortTime: before.timelineStart,
        feature: RoundtripFeature.speedRamps,
        code: RoundtripWarningCode.degradedSpeedRampFlattened,
        messageZh: '片段 ${before.id} 的变速曲线在往返后被平坦化或丢弃。',
        messageEn:
            'Speed ramp on clip ${before.id} was flattened or dropped after round-trip.',
        details: {
          'expectedRamp': encodeSpeedRamp(before.speedRamp),
          'actualSpeed': after.speed.toFcpxml(),
        },
      ),
    );
  }
  if (before.hasConstantSpeedChange && after.speed != before.speed) {
    degraded.add(
      _diff(
        kind: RoundtripDiffKind.degraded,
        itemKind: RoundtripItemKind.speed,
        id: before.id,
        trackId: before.trackId,
        sortTime: before.timelineStart,
        feature: RoundtripFeature.constantSpeed,
        code: RoundtripWarningCode.degradedSpeedFlattened,
        messageZh:
            '片段 ${before.id} 的变速 ${before.speed.toFcpxml()} 在往返后变为 ${after.speed.toFcpxml()}。',
        messageEn:
            'Speed ${before.speed.toFcpxml()} on clip ${before.id} became ${after.speed.toFcpxml()} after round-trip.',
        details: {
          'expectedSpeed': before.speed.toFcpxml(),
          'actualSpeed': after.speed.toFcpxml(),
        },
      ),
    );
  }
}

void _auditNestedOnClip(
  RoundtripClipSnapshot before,
  RoundtripClipSnapshot after,
  Map<String, RoundtripNestedRef> afterNested,
  List<RoundtripDiffItem> degraded,
) {
  if (!before.isNestedReference) {
    return;
  }
  final stillNested =
      after.isNestedReference &&
      after.nestedSequenceId == before.nestedSequenceId;
  final stillListed = afterNested.values.any(
    (nested) =>
        nested.clipId == before.id &&
        nested.sequenceId == before.nestedSequenceId,
  );
  if (stillNested || stillListed) {
    return;
  }
  degraded.add(
    _diff(
      kind: RoundtripDiffKind.degraded,
      itemKind: RoundtripItemKind.nestedReference,
      id: 'nest-${before.id}',
      trackId: before.trackId,
      sortTime: before.timelineStart,
      feature: RoundtripFeature.nestedReferences,
      code: RoundtripWarningCode.degradedNestedFlattened,
      messageZh:
          '片段 ${before.id} 的嵌套引用（序列 ${before.nestedSequenceId}）在往返后被展开为普通片段。',
      messageEn:
          'Nested reference on clip ${before.id} (sequence ${before.nestedSequenceId}) was flattened into a regular clip after round-trip.',
      details: {
        'clipId': before.id,
        'sequenceId': before.nestedSequenceId ?? '',
      },
    ),
  );
}

void _collectTimingDrift({
  required List<FrameDriftEntry> entries,
  required String id,
  required RoundtripItemKind kind,
  required String? trackId,
  required FrameRate rate,
  required List<(String, InterchangeTime, InterchangeTime)> pairs,
}) {
  for (final pair in pairs) {
    final expected = pair.$2;
    final actual = pair.$3;
    final drift = (expected.toFrames(rate) - actual.toFrames(rate)).abs();
    entries.add(
      FrameDriftEntry(
        id: id,
        kind: kind,
        field: pair.$1,
        driftFrames: drift,
        expectedTime: expected.toFcpxml(),
        actualTime: actual.toFcpxml(),
        trackId: trackId,
      ),
    );
  }
}

RoundtripClipSnapshot? _matchClip(
  RoundtripClipSnapshot clip,
  Map<String, RoundtripClipSnapshot> byId,
  RoundtripTimelineSnapshot after,
) {
  final exact = byId[clip.id];
  if (exact != null) {
    return exact;
  }
  RoundtripClipSnapshot? fallback;
  for (final candidate in after.allClips) {
    if (candidate.trackId == clip.trackId && candidate.name == clip.name) {
      if (fallback != null) {
        return null;
      }
      fallback = candidate;
    }
  }
  return fallback;
}

RoundtripMarkerSnapshot? _matchMarker(
  RoundtripMarkerSnapshot marker,
  List<RoundtripMarkerSnapshot> after,
  FrameRate rate,
) {
  RoundtripMarkerSnapshot? fallback;
  for (final candidate in after) {
    if (candidate.name != marker.name) {
      continue;
    }
    if (candidate.time.toFrames(rate) != marker.time.toFrames(rate)) {
      continue;
    }
    if (fallback != null) {
      return null;
    }
    fallback = candidate;
  }
  return fallback;
}

RoundtripSubtitleSnapshot? _matchSubtitle(
  RoundtripSubtitleSnapshot subtitle,
  List<RoundtripSubtitleSnapshot> after,
) {
  RoundtripSubtitleSnapshot? fallback;
  for (final candidate in after) {
    if (candidate.trackId == subtitle.trackId &&
        candidate.text == subtitle.text) {
      if (fallback != null) {
        return null;
      }
      fallback = candidate;
    }
  }
  return fallback;
}

RoundtripNestedRef? _matchNested(
  RoundtripNestedRef nested,
  List<RoundtripNestedRef> after,
) {
  for (final candidate in after) {
    if (candidate.clipId == nested.clipId &&
        candidate.sequenceId == nested.sequenceId) {
      return candidate;
    }
  }
  return null;
}

bool _sourceHasClip(RoundtripTimelineSnapshot before, String id) {
  return before.allClips.any((clip) => clip.id == id);
}

RoundtripTrackSnapshot? _trackById(
  RoundtripTimelineSnapshot snapshot,
  String id,
) {
  for (final track in snapshot.tracks) {
    if (track.id == id) {
      return track;
    }
  }
  return null;
}

String? _firstVideoTrackId(RoundtripTimelineSnapshot snapshot) {
  for (final track in snapshot.tracks) {
    if (track.kind == TrackKind.video) {
      return track.id;
    }
  }
  return null;
}

RoundtripFeature _clipFeature(
  RoundtripClipSnapshot clip,
  RoundtripTrackSnapshot track,
  String? firstVideoId,
) {
  if (track.kind == TrackKind.caption) {
    return RoundtripFeature.subtitles;
  }
  if (track.kind == TrackKind.video &&
      firstVideoId != null &&
      track.id != firstVideoId) {
    return RoundtripFeature.overlappingTracks;
  }
  return RoundtripFeature.multiTrackClips;
}

List<RoundtripWarning> _capabilityWarnings(
  RoundtripTimelineSnapshot before,
  InterchangeRoundtripProfile profile,
) {
  final warnings = <RoundtripWarning>[];
  final videoTracks = before.tracks
      .where((track) => track.kind == TrackKind.video)
      .toList();
  if (videoTracks.length > 1 &&
      !profile.isSupported(RoundtripFeature.multiTrackClips)) {
    warnings.add(
      RoundtripWarning(
        code: RoundtripWarningCode.unsupportedMultiVideoTrack,
        severity: WarningSeverity.warning,
        messageZh:
            '${profile.format.name.toUpperCase()} 无法完整保留 ${videoTracks.length} 条视频轨，额外视频轨将被丢弃或降级。',
        messageEn:
            '${profile.format.name.toUpperCase()} cannot fully preserve ${videoTracks.length} video tracks; extra video tracks will be dropped or degraded.',
        feature: RoundtripFeature.multiTrackClips,
      ),
    );
  }
  if (videoTracks.length > 1 &&
      !profile.isSupported(RoundtripFeature.overlappingTracks)) {
    warnings.add(
      RoundtripWarning(
        code: RoundtripWarningCode.unsupportedOverlappingTracks,
        severity: WarningSeverity.warning,
        messageZh: '${profile.format.name.toUpperCase()} 无法保留重叠视频轨道。',
        messageEn:
            '${profile.format.name.toUpperCase()} cannot preserve overlapping video tracks.',
        feature: RoundtripFeature.overlappingTracks,
      ),
    );
  }
  if (before.subtitles.isNotEmpty &&
      !profile.isSupported(RoundtripFeature.subtitles)) {
    warnings.add(
      RoundtripWarning(
        code: RoundtripWarningCode.unsupportedSubtitles,
        severity: WarningSeverity.warning,
        messageZh:
            '${profile.format.name.toUpperCase()} 不支持字幕/字幕轨，${before.subtitles.length} 条字幕将丢失。',
        messageEn:
            '${profile.format.name.toUpperCase()} does not support subtitles/captions; ${before.subtitles.length} cue(s) will be lost.',
        feature: RoundtripFeature.subtitles,
      ),
    );
  }
  final speedClips = before.allClips
      .where((clip) => clip.hasConstantSpeedChange)
      .toList();
  if (speedClips.isNotEmpty &&
      !profile.isSupported(RoundtripFeature.constantSpeed)) {
    warnings.add(
      RoundtripWarning(
        code: RoundtripWarningCode.unsupportedSpeed,
        severity: WarningSeverity.warning,
        messageZh:
            '${profile.format.name.toUpperCase()} 不支持恒定变速，${speedClips.length} 个片段的速度将被平坦化为 1x。',
        messageEn:
            '${profile.format.name.toUpperCase()} does not encode constant speed changes; ${speedClips.length} clip(s) will be flattened to 1x.',
        feature: RoundtripFeature.constantSpeed,
      ),
    );
  }
  final rampClips = before.allClips.where((clip) => clip.hasSpeedRamp).toList();
  if (rampClips.isNotEmpty &&
      !profile.isSupported(RoundtripFeature.speedRamps)) {
    warnings.add(
      RoundtripWarning(
        code: RoundtripWarningCode.unsupportedSpeedRamp,
        severity: WarningSeverity.warning,
        messageZh:
            '${profile.format.name.toUpperCase()} 无法以原生 time map 编码变速曲线，${rampClips.length} 条曲线可能被降级为 sidecar 或丢弃。',
        messageEn:
            '${profile.format.name.toUpperCase()} cannot natively encode speed ramps; ${rampClips.length} ramp(s) may be stored as sidecar metadata or dropped.',
        feature: RoundtripFeature.speedRamps,
      ),
    );
  }
  if (before.nestedReferences.isNotEmpty &&
      !profile.isSupported(RoundtripFeature.nestedReferences)) {
    warnings.add(
      RoundtripWarning(
        code: RoundtripWarningCode.unsupportedNestedReference,
        severity: WarningSeverity.warning,
        messageZh:
            '${profile.format.name.toUpperCase()} 无法以原生复合片段/嵌套序列编码 ${before.nestedReferences.length} 个嵌套引用，它们可能被展开或仅保留 sidecar。',
        messageEn:
            '${profile.format.name.toUpperCase()} cannot natively encode ${before.nestedReferences.length} nested reference(s); they may be flattened or kept only as sidecar metadata.',
        feature: RoundtripFeature.nestedReferences,
      ),
    );
  }
  return warnings;
}

List<RoundtripWarning> _bridgeCodecWarnings(List<InterchangeWarning> warnings) {
  final bridged = <RoundtripWarning>[];
  for (final warning in warnings) {
    final zh = _codecMessageZh(warning);
    bridged.add(
      RoundtripWarning(
        code: warning.code.isEmpty
            ? RoundtripWarningCode.codecWarning
            : warning.code,
        severity: warning.severity,
        messageZh: zh,
        messageEn: warning.message,
        objectId: warning.clipId,
        trackId: warning.trackId,
        feature: _featureForCodecCode(warning.code),
      ),
    );
  }
  return bridged;
}

String _codecMessageZh(InterchangeWarning warning) {
  switch (warning.code) {
    case InterchangeWarningCode.edlUnsupportedMultiVideoTrack:
      return 'CMX3600 EDL 只支持一条视频轨；额外视频轨未被导出。';
    case InterchangeWarningCode.edlUnsupportedCaptionTrack:
      return 'CMX3600 EDL 无法表示字幕轨。';
    case InterchangeWarningCode.edlUnsupportedSpeed:
      return 'CMX3600 EDL 不会编码片段变速。';
    case InterchangeWarningCode.edlUnsupportedEffect:
      return 'CMX3600 EDL 无法表示视频效果。';
    case InterchangeWarningCode.edlUnsupportedAudioFilter:
      return 'CMX3600 EDL 无法表示音频滤镜。';
    case InterchangeWarningCode.edlUnsupportedTransition:
      return 'CMX3600 EDL 无法表示该转场类型。';
    case InterchangeWarningCode.edlUnsupportedNestedMetadata:
      return 'CMX3600 EDL 无法表示嵌套元数据。';
    case InterchangeWarningCode.edlTruncatedReelName:
      return '卷名（reel name）已被截断为 8 个字符。';
    case InterchangeWarningCode.edlEventLimit:
      return 'CMX3600 事件号上限为 999，剩余事件已跳过。';
    case InterchangeWarningCode.fcpxmlEffectSidecar:
      return '效果已作为 sidecar 元数据导出，而非原生 Final Cut 滤镜。';
    case InterchangeWarningCode.fcpxmlLayoutLaneSiblings:
      return '并行轨道已按 FCPXML lane 布局导出。';
    case InterchangeWarningCode.fcpxmlAssumedDefaultFormat:
      return 'FCPXML 导出时使用了默认画幅格式。';
    case RoundtripWarningCode.importFailed:
      return '真实交换格式导入失败，无法得到时间线。';
    default:
      return warning.message;
  }
}

RoundtripFeature? _featureForCodecCode(String code) {
  switch (code) {
    case InterchangeWarningCode.edlUnsupportedMultiVideoTrack:
      return RoundtripFeature.multiTrackClips;
    case InterchangeWarningCode.edlUnsupportedCaptionTrack:
      return RoundtripFeature.subtitles;
    case InterchangeWarningCode.edlUnsupportedSpeed:
      return RoundtripFeature.constantSpeed;
    case InterchangeWarningCode.edlUnsupportedNestedMetadata:
      return RoundtripFeature.nestedReferences;
    default:
      return null;
  }
}

InterchangeExportResult _export(
  InterchangeRoundtripFormat format,
  InterchangeTimeline timeline,
) {
  switch (format) {
    case InterchangeRoundtripFormat.fcpxml:
      return const FcpxmlCodec().export(timeline);
    case InterchangeRoundtripFormat.otio:
      return const OtioCodec().export(timeline);
    case InterchangeRoundtripFormat.edl:
      return const EdlCodec().export(timeline);
  }
}

InterchangeImportResult _import(
  InterchangeRoundtripFormat format,
  String document,
) {
  switch (format) {
    case InterchangeRoundtripFormat.fcpxml:
      return const FcpxmlCodec().import(document);
    case InterchangeRoundtripFormat.otio:
      return const OtioCodec().import(document);
    case InterchangeRoundtripFormat.edl:
      return const EdlCodec().import(document);
  }
}

String _rateLabel(FrameRate rate) {
  final drop = rate.dropFrame ? ' DF' : '';
  return '${rate.numerator}/${rate.denominator}$drop';
}

RoundtripDiffItem _diff({
  required RoundtripDiffKind kind,
  required RoundtripItemKind itemKind,
  required String id,
  required String code,
  required String messageZh,
  required String messageEn,
  String? trackId,
  InterchangeTime? sortTime,
  RoundtripFeature? feature,
  Map<String, String> details = const {},
}) {
  return RoundtripDiffItem(
    kind: kind,
    itemKind: itemKind,
    id: id,
    code: code,
    messageZh: messageZh,
    messageEn: messageEn,
    trackId: trackId,
    sortTime: sortTime,
    feature: feature,
    details: _sortedUnmodifiable(details),
  );
}

List<RoundtripWarning> _sortWarnings(List<RoundtripWarning> warnings) {
  final copy = [...warnings]..sort((a, b) => a.compareTo(b));
  return copy;
}

int _compareDrift(FrameDriftEntry a, FrameDriftEntry b) {
  final kind = a.kind.name.compareTo(b.kind.name);
  if (kind != 0) {
    return kind;
  }
  final id = a.id.compareTo(b.id);
  if (id != 0) {
    return id;
  }
  final field = a.field.compareTo(b.field);
  if (field != 0) {
    return field;
  }
  return (a.trackId ?? '').compareTo(b.trackId ?? '');
}

List<RoundtripDiffItem> _items(Object? raw) {
  final list = raw as List<Object?>? ?? const [];
  return [
    for (final item in list)
      RoundtripDiffItem.fromJson(Map<String, Object?>.from(item! as Map)),
  ];
}

Map<String, String> _sortedUnmodifiable(Map<String, String> input) {
  if (input.isEmpty) {
    return const {};
  }
  final keys = input.keys.toList()..sort();
  return Map.unmodifiable({for (final key in keys) key: input[key]!});
}

int _asInt(Object? value, String field) {
  if (value is int) {
    return value;
  }
  if (value is num && value.round() == value) {
    return value.toInt();
  }
  throw FormatException('$field must be an integer');
}
