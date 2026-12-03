/// Structured interchange warnings. Web-safe: no dart IO library.
library;

import 'time.dart';
import 'timeline.dart';

enum WarningSeverity { info, warning, error }

/// Stable warning / loss-report codes. Never silently drop unsupported
/// features without emitting one of these.
abstract final class InterchangeWarningCode {
  static const edlUnsupportedMultiVideoTrack =
      'edl.unsupported.multi_video_track';
  static const edlUnsupportedEffect = 'edl.unsupported.effect';
  static const edlUnsupportedAudioFilter = 'edl.unsupported.audio_filter';
  static const edlUnsupportedTransition = 'edl.unsupported.transition';
  static const edlUnsupportedNestedMetadata =
      'edl.unsupported.nested_metadata';
  static const edlUnsupportedCaptionTrack = 'edl.unsupported.caption_track';
  static const edlUnsupportedSpeed = 'edl.unsupported.speed';
  static const edlTruncatedReelName = 'edl.truncated.reel_name';
  static const edlEventLimit = 'edl.event_limit';
  static const edlUnknownLine = 'edl.unknown.line';
  static const edlInvalidLine = 'edl.invalid.line';
  static const edlInvalidTimecode = 'edl.invalid.timecode';

  static const otioUnknownSchema = 'otio.unknown.schema';
  static const otioUnknownField = 'otio.unknown.field';
  static const otioInvalidDocument = 'otio.invalid.document';
  static const otioDroppedMetadata = 'otio.dropped.metadata';

  static const fcpxmlUnknownElement = 'fcpxml.unknown.element';
  static const fcpxmlUnknownAttribute = 'fcpxml.unknown.attribute';
  static const fcpxmlInvalidDocument = 'fcpxml.invalid.document';
  static const fcpxmlAssumedDefaultFormat = 'fcpxml.assumed.default_format';
  static const fcpxmlEffectSidecar = 'fcpxml.effect.sidecar';
  static const fcpxmlLayoutLaneSiblings = 'fcpxml.layout.lane_siblings';

  static const keymapInvalidDocument = 'keymap.invalid.document';
  static const keymapUnknownModifier = 'keymap.unknown.modifier';
  static const keymapConflict = 'keymap.conflict';

  static const reviewInvalidDocument = 'review.invalid.document';
  static const reviewInvalidAttachmentHash = 'review.invalid.attachment_hash';
  static const reviewInvalidTimecode = 'review.invalid.timecode';

  static const snapshotInvalidDocument = 'snapshot.invalid.document';
  static const snapshotChecksumMismatch = 'snapshot.checksum.mismatch';
  static const snapshotUnknownId = 'snapshot.unknown.id';
}

/// One honest, structured interchange warning.
final class InterchangeWarning {
  const InterchangeWarning({
    required this.code,
    this.severity = WarningSeverity.warning,
    required this.message,
    this.trackId,
    this.clipId,
    this.feature,
  });

  final String code;
  final WarningSeverity severity;
  final String message;
  final String? trackId;
  final String? clipId;
  final String? feature;

  Map<String, Object?> toJson() => {
        'code': code,
        'severity': severity.name,
        'message': message,
        if (trackId != null) 'trackId': trackId,
        if (clipId != null) 'clipId': clipId,
        if (feature != null) 'feature': feature,
      };

  @override
  bool operator ==(Object other) =>
      other is InterchangeWarning &&
      other.code == code &&
      other.severity == severity &&
      other.message == message &&
      other.trackId == trackId &&
      other.clipId == clipId &&
      other.feature == feature;

  @override
  int get hashCode =>
      Object.hash(code, severity, message, trackId, clipId, feature);

  @override
  String toString() => 'InterchangeWarning($code, $severity, $message)';
}

/// Deterministic export payload plus the structured warning list.
final class InterchangeExportResult {
  const InterchangeExportResult({
    required this.document,
    required this.warnings,
  });

  final String document;
  final List<InterchangeWarning> warnings;

  bool get hasErrors =>
      warnings.any((warning) => warning.severity == WarningSeverity.error);
}

/// Import payload plus the structured warning list.
final class InterchangeImportResult {
  const InterchangeImportResult({
    required this.timeline,
    required this.warnings,
  });

  final InterchangeTimeline? timeline;
  final List<InterchangeWarning> warnings;

  bool get hasErrors =>
      warnings.any((warning) => warning.severity == WarningSeverity.error);
}

/// Shared helper used by the three codecs.
final class WarningSink {
  WarningSink();

  final List<InterchangeWarning> _warnings = [];

  List<InterchangeWarning> get warnings => List.unmodifiable(_warnings);

  void add({
    required String code,
    required String message,
    WarningSeverity severity = WarningSeverity.warning,
    String? trackId,
    String? clipId,
    String? feature,
  }) {
    _warnings.add(
      InterchangeWarning(
        code: code,
        severity: severity,
        message: message,
        trackId: trackId,
        clipId: clipId,
        feature: feature,
      ),
    );
  }
}

/// Collects export losses that CMX3600 cannot represent.
void collectEdlLimitations(
  InterchangeTimeline timeline,
  WarningSink sink,
) {
  final videoTracks =
      timeline.tracks.where((track) => track.kind == TrackKind.video).toList();
  if (videoTracks.length > 1) {
    for (final extra in videoTracks.skip(1)) {
      sink.add(
        code: InterchangeWarningCode.edlUnsupportedMultiVideoTrack,
        message:
            'CMX3600 EDL supports a single video track; track "${extra.name}" was not exported.',
        trackId: extra.id,
        feature: 'multi_video_track',
      );
    }
  }
  for (final track in timeline.tracks) {
    if (track.kind == TrackKind.caption) {
      sink.add(
        code: InterchangeWarningCode.edlUnsupportedCaptionTrack,
        message:
            'CMX3600 EDL cannot represent caption track "${track.name}".',
        trackId: track.id,
        feature: 'caption_track',
      );
    }
    for (final item in track.items) {
      if (item is InterchangeClip) {
        if (item.effects.isNotEmpty) {
          final audio = track.kind == TrackKind.audio;
          sink.add(
            code: audio
                ? InterchangeWarningCode.edlUnsupportedAudioFilter
                : InterchangeWarningCode.edlUnsupportedEffect,
            message:
                'EDL cannot represent ${item.effects.length} effect(s) on clip "${item.name}".',
            trackId: track.id,
            clipId: item.id,
            feature: audio ? 'audio_filter' : 'effect',
          );
        }
        if (item.speed != InterchangeTime.rational(1, 1)) {
          sink.add(
            code: InterchangeWarningCode.edlUnsupportedSpeed,
            message:
                'EDL export does not encode speed ${item.speed.numerator}/${item.speed.denominator} for clip "${item.name}".',
            trackId: track.id,
            clipId: item.id,
            feature: 'speed',
          );
        }
        if (item.metadata.isNotEmpty) {
          sink.add(
            code: InterchangeWarningCode.edlUnsupportedNestedMetadata,
            message:
                'EDL cannot represent nested metadata on clip "${item.name}".',
            trackId: track.id,
            clipId: item.id,
            feature: 'nested_metadata',
          );
        }
      } else if (item is InterchangeTransition) {
        if (item.type == TransitionType.custom ||
            item.type == TransitionType.audioCrossfade) {
          sink.add(
            code: InterchangeWarningCode.edlUnsupportedTransition,
            message:
                'EDL cannot represent ${item.type.name} transition "${item.name}".',
            trackId: track.id,
            clipId: item.id,
            feature: 'transition',
          );
        }
      }
    }
  }
  if (timeline.metadata.isNotEmpty) {
    sink.add(
      code: InterchangeWarningCode.edlUnsupportedNestedMetadata,
      message: 'EDL cannot represent timeline metadata.',
      feature: 'nested_metadata',
    );
  }
}
