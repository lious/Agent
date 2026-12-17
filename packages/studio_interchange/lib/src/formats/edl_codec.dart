/// Deterministic CMX3600 EDL export / import.
/// Web-safe: this library does not import the dart IO library.
library;

import '../model/time.dart';
import '../model/timeline.dart';
import '../model/warning.dart';

final _eventPattern = RegExp(
  r'^(\d{3})\s+(\S+)\s+(\S+)\s+(\S+)(?:\s+(\d{3}))?\s+'
  r'(\d{2}:\d{2}:\d{2}[:;]\d{2})\s+'
  r'(\d{2}:\d{2}:\d{2}[:;]\d{2})\s+'
  r'(\d{2}:\d{2}:\d{2}[:;]\d{2})\s+'
  r'(\d{2}:\d{2}:\d{2}[:;]\d{2})\s*$',
);

/// CMX3600 EDL adapter (`TITLE:`, `FCM:`, event lines, `* FROM CLIP NAME:`, `* LOC:`).
final class EdlCodec {
  const EdlCodec();

  InterchangeExportResult export(InterchangeTimeline timeline) {
    final sink = WarningSink();
    collectEdlLimitations(timeline, sink);
    final document = _EdlWriter(timeline, sink).write();
    return InterchangeExportResult(document: document, warnings: sink.warnings);
  }

  InterchangeImportResult import(String document) {
    final sink = WarningSink();
    try {
      final timeline = _EdlReader(document, sink).read();
      return InterchangeImportResult(
        timeline: timeline,
        warnings: sink.warnings,
      );
    } on FormatException catch (error) {
      sink.add(
        code: InterchangeWarningCode.edlInvalidLine,
        severity: WarningSeverity.error,
        message: error.message,
      );
      return InterchangeImportResult(timeline: null, warnings: sink.warnings);
    }
  }
}

final class _EdlWriter {
  _EdlWriter(this.timeline, this.sink);

  final InterchangeTimeline timeline;
  final WarningSink sink;

  String write() {
    final buffer = StringBuffer()
      ..writeln('TITLE: ${timeline.name}')
      ..writeln(
        'FCM: ${timeline.frameRate.dropFrame ? 'DROP FRAME' : 'NON-DROP FRAME'}',
      )
      ..writeln();

    final videoTracks = timeline.tracks
        .where((track) => track.kind == TrackKind.video)
        .toList();
    final audioTracks = timeline.tracks
        .where((track) => track.kind == TrackKind.audio)
        .toList();

    var event = 1;
    if (videoTracks.isNotEmpty) {
      event = _writeTrack(buffer, videoTracks.first, 'V', event);
    }
    for (var i = 0; i < audioTracks.length; i++) {
      final channel = i == 0 ? 'A' : 'A${i + 1}';
      event = _writeTrack(buffer, audioTracks[i], channel, event);
    }

    for (final marker in timeline.markers) {
      final frames = marker.time.toFrames(timeline.frameRate);
      final tc = timeline.frameRate.formatTimecode(frames);
      final color = (marker.color ?? 'RED').toUpperCase();
      final comment = [
        if (marker.comment != null && marker.comment!.isNotEmpty)
          marker.comment,
        'ID=${marker.id}',
        if (marker.trackId != null) 'TRACK=${marker.trackId}',
        if (marker.duration != null) 'DUR=${marker.duration!.toFcpxml()}',
      ].join(' ');
      buffer.writeln('* LOC: $tc $color  ${marker.name}');
      buffer.writeln('* COMMENT: $comment');
    }

    return buffer.toString();
  }

  int _writeTrack(
    StringBuffer buffer,
    InterchangeTrack track,
    String channel,
    int startEvent,
  ) {
    var event = startEvent;
    final clips = track.clips.toList()
      ..sort((a, b) => a.timelineStart.compareTo(b.timelineStart));
    final transitions =
        track.transitions
            .where(
              (transition) =>
                  transition.type == TransitionType.dissolve ||
                  transition.type == TransitionType.wipe ||
                  transition.type == TransitionType.cut,
            )
            .toList()
          ..sort((a, b) => a.timelineStart.compareTo(b.timelineStart));

    for (var i = 0; i < clips.length; i++) {
      if (event > 999) {
        sink.add(
          code: InterchangeWarningCode.edlEventLimit,
          message: 'CMX3600 event numbers stop at 999; remaining events were skipped.',
          trackId: track.id,
          feature: 'event_limit',
        );
        break;
      }
      final clip = clips[i];
      final transition = i > 0
          ? _transitionBetween(transitions, clips[i - 1], clip)
          : null;

      final reel = _reelName(clip, track.id);
      final sourceIn = clip.sourceIn.toFrames(timeline.frameRate);
      final sourceOut = clip.sourceOut.toFrames(timeline.frameRate);
      final recordIn = clip.timelineStart.toFrames(timeline.frameRate);
      final recordOut = clip.timelineEnd.toFrames(timeline.frameRate);
      final transCode = _transitionCode(transition);
      final durationField = (transCode == 'C')
          ? '     '
          : ' ${_three(transition!.duration.toFrames(timeline.frameRate))}';

      buffer.writeln(
        '${_three(event)}  $reel ${channel.padRight(5)} ${transCode.padRight(3)}$durationField '
        '${timeline.frameRate.formatTimecode(sourceIn)} '
        '${timeline.frameRate.formatTimecode(sourceOut)} '
        '${timeline.frameRate.formatTimecode(recordIn)} '
        '${timeline.frameRate.formatTimecode(recordOut)}',
      );
      buffer.writeln('* FROM CLIP NAME: ${clip.name}');
      buffer.writeln('* COMMENT: ID=${clip.id} TRACK=${track.id}');
      event++;
    }
    return event;
  }

  InterchangeTransition? _transitionBetween(
    List<InterchangeTransition> transitions,
    InterchangeClip outgoing,
    InterchangeClip incoming,
  ) {
    for (final transition in transitions) {
      if (transition.outgoingClipId == outgoing.id &&
          transition.incomingClipId == incoming.id) {
        return transition;
      }
      if (_coversJoin(transitions, outgoing, incoming, transition)) {
        return transition;
      }
    }
    return null;
  }

  bool _coversJoin(
    List<InterchangeTransition> _,
    InterchangeClip outgoing,
    InterchangeClip incoming,
    InterchangeTransition transition,
  ) {
    return transition.timelineStart >= outgoing.timelineStart &&
        transition.timelineStart < incoming.timelineEnd &&
        transition.timelineEnd > outgoing.timelineStart;
  }

  String _transitionCode(InterchangeTransition? transition) {
    if (transition == null || transition.type == TransitionType.cut) {
      return 'C';
    }
    if (transition.type == TransitionType.dissolve) {
      return 'D';
    }
    if (transition.type == TransitionType.wipe) {
      final code = (transition.wipeCode ?? 1).toString().padLeft(3, '0');
      return 'W$code';
    }
    return 'C';
  }

  String _reelName(InterchangeClip clip, String trackId) {
    final raw = (clip.media?.name ?? clip.media?.mediaId ?? clip.name)
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9_]'), '');
    final reel = (raw.isEmpty ? 'AX' : raw);
    if (reel.length > 8) {
      sink.add(
        code: InterchangeWarningCode.edlTruncatedReelName,
        message: 'Reel name "$reel" was truncated to 8 characters.',
        trackId: trackId,
        clipId: clip.id,
        feature: 'reel_name',
      );
      return reel.substring(0, 8).padRight(8);
    }
    return reel.padRight(8);
  }

  String _three(int value) => value.toString().padLeft(3, '0');
}

final class _EdlReader {
  _EdlReader(this.document, this.sink);

  final String document;
  final WarningSink sink;

  InterchangeTimeline read() {
    final lines = document.split(RegExp(r'\r?\n'));
    var title = 'Untitled';
    var dropFrame = false;
    var sawEvent = false;
    final tracks = <String, _EdlTrack>{};
    final markers = <InterchangeMarker>[];
    _EdlEvent? current;

    void flush() {
      if (current == null) {
        return;
      }
      final acc = tracks.putIfAbsent(current!.channel, () {
        return _EdlTrack(
          id: current!.trackId ?? _trackIdFor(current!.channel),
          name: current!.trackId ?? _trackNameFor(current!.channel),
          kind: current!.channel == 'V' ? TrackKind.video : TrackKind.audio,
        );
      });
      acc.clips.add(current!.toClip());
      if (current!.transition != null) {
        acc.transitions.add(current!.transition!);
      }
      current = null;
    }

    for (var index = 0; index < lines.length; index++) {
      final raw = lines[index];
      final line = raw.trimRight();
      if (line.trim().isEmpty) {
        continue;
      }
      if (line.startsWith('TITLE:')) {
        title = line.substring(6).trim();
        continue;
      }
      if (line.startsWith('FCM:')) {
        dropFrame =
            line.toUpperCase().contains('DROP FRAME') &&
            !line.toUpperCase().contains('NON-DROP');
        continue;
      }
      if (line.startsWith('*')) {
        if (line.substring(1).trim().startsWith('LOC:')) {
          flush();
        }
        _handleComment(line, current, markers, dropFrame);
        continue;
      }
      final match = _eventPattern.firstMatch(line.trim());
      if (match == null) {
        sink.add(
          code: InterchangeWarningCode.edlUnknownLine,
          message: 'Unrecognized EDL line ${index + 1}: $line',
          feature: 'line',
        );
        continue;
      }
      flush();
      sawEvent = true;
      current = _parseEvent(match, dropFrame);
    }
    flush();

    if (!sawEvent && tracks.isEmpty) {
      // Empty but well-formed EDL is allowed (title only).
    }

    final rate = dropFrame ? FrameRate.ntsc2997Drop : FrameRate.film24;
    // Prefer 29.97 only when drop-frame; otherwise 24 is a conservative
    // default. If any parsed rate was DF, FrameRate is already set. When
    // NDF 29.97 / 25 / 30 cannot be distinguished from 24 by the EDL
    // header alone we stay on 24 and still parse the written frame
    // numbers, which stay consistent for 24 fps projects.

    final ordered = <InterchangeTrack>[];
    if (tracks.containsKey('V')) {
      ordered.add(tracks['V']!.toTrack());
    }
    final audioKeys = tracks.keys.where((key) => key != 'V').toList()..sort();
    for (final key in audioKeys) {
      ordered.add(tracks[key]!.toTrack());
    }

    return InterchangeTimeline(
      id: 'edl-timeline',
      name: title,
      frameRate: rate,
      tracks: ordered,
      markers: markers,
    );
  }

  void _handleComment(
    String line,
    _EdlEvent? current,
    List<InterchangeMarker> markers,
    bool dropFrame,
  ) {
    final body = line.substring(1).trim();
    if (body.startsWith('FROM CLIP NAME:')) {
      current?.clipName = body.substring('FROM CLIP NAME:'.length).trim();
      return;
    }
    if (body.startsWith('LOC:')) {
      final loc = body.substring(4).trim();
      final match = RegExp(r'^(\d{2}:\d{2}:\d{2}[:;]\d{2})\s+(\S+)\s+(.*)$')
          .firstMatch(loc);
      if (match == null) {
        sink.add(
          code: InterchangeWarningCode.edlInvalidLine,
          message: 'Invalid LOC comment: $line',
          feature: 'loc',
        );
        return;
      }
      final rate = dropFrame ? FrameRate.ntsc2997Drop : FrameRate.film24;
      try {
        final frames = rate.parseTimecode(match.group(1)!);
        markers.add(
          InterchangeMarker(
            id: 'loc-${markers.length + 1}',
            time: InterchangeTime.fromFrames(frames, rate),
            name: match.group(3)!.trim(),
            color: match.group(2),
          ),
        );
      } on FormatException catch (error) {
        sink.add(
          code: InterchangeWarningCode.edlInvalidTimecode,
          message: error.message,
          feature: 'loc',
        );
      }
      return;
    }
    if (body.startsWith('COMMENT:')) {
      final comment = body.substring('COMMENT:'.length).trim();
      final id = _field(comment, 'ID');
      final track = _field(comment, 'TRACK');
      final dur = _field(comment, 'DUR');
      if (current != null) {
        if (id != null) {
          current.id = id;
        }
        if (track != null) {
          current.trackId = track;
        }
      } else if (markers.isNotEmpty) {
        final last = markers.removeLast();
        markers.add(
          InterchangeMarker(
            id: id ?? last.id,
            time: last.time,
            name: last.name,
            duration: dur == null
                ? last.duration
                : InterchangeTime.parseFcpxml(dur),
            color: last.color,
            comment: _stripFields(comment),
            trackId: track ?? last.trackId,
          ),
        );
      }
      return;
    }
  }

  _EdlEvent _parseEvent(RegExpMatch match, bool dropFrame) {
    final rate = dropFrame ? FrameRate.ntsc2997Drop : FrameRate.film24;
    final channel = match.group(3)!;
    final trans = match.group(4)!;
    final transDur = match.group(5);
    InterchangeTime srcIn;
    InterchangeTime srcOut;
    InterchangeTime recIn;
    InterchangeTime recOut;
    try {
      srcIn = InterchangeTime.fromFrames(
        rate.parseTimecode(match.group(6)!),
        rate,
      );
      srcOut = InterchangeTime.fromFrames(
        rate.parseTimecode(match.group(7)!),
        rate,
      );
      recIn = InterchangeTime.fromFrames(
        rate.parseTimecode(match.group(8)!),
        rate,
      );
      recOut = InterchangeTime.fromFrames(
        rate.parseTimecode(match.group(9)!),
        rate,
      );
    } on FormatException catch (error) {
      sink.add(
        code: InterchangeWarningCode.edlInvalidTimecode,
        message: error.message,
        feature: 'event',
      );
      rethrow;
    }
    return _EdlEvent(
      id: 'event-${match.group(1)}',
      reel: match.group(2)!.trim(),
      channel: channel,
      srcIn: srcIn,
      srcOut: srcOut,
      recIn: recIn,
      recOut: recOut,
      transitionType: trans,
      transitionDuration: transDur == null
          ? null
          : InterchangeTime.fromFrames(int.parse(transDur), rate),
    );
  }

  String? _field(String comment, String key) {
    final match = RegExp('$key=([^\\s]+)').firstMatch(comment);
    return match?.group(1);
  }

  String? _stripFields(String comment) {
    final cleaned = comment
        .replaceAll(RegExp(r'ID=[^\s]+'), '')
        .replaceAll(RegExp(r'TRACK=[^\s]+'), '')
        .replaceAll(RegExp(r'DUR=[^\s]+'), '')
        .trim();
    return cleaned.isEmpty ? null : cleaned;
  }

  String _trackIdFor(String channel) =>
      channel == 'V' ? 'video-1' : 'audio-$channel';

  String _trackNameFor(String channel) =>
      channel == 'V' ? 'Video 1' : 'Audio $channel';
}

final class _EdlEvent {
  _EdlEvent({
    required this.id,
    required this.reel,
    required this.channel,
    required this.srcIn,
    required this.srcOut,
    required this.recIn,
    required this.recOut,
    required this.transitionType,
    required this.transitionDuration,
  });

  String id;
  final String reel;
  final String channel;
  String? clipName;
  String? trackId;
  final InterchangeTime srcIn;
  final InterchangeTime srcOut;
  final InterchangeTime recIn;
  final InterchangeTime recOut;
  final String transitionType;
  final InterchangeTime? transitionDuration;

  InterchangeClip toClip() {
    return InterchangeClip(
      id: id,
      name: clipName ?? id,
      timelineStart: recIn,
      duration: recOut - recIn,
      sourceIn: srcIn,
      sourceOut: srcOut,
      media: MediaReference(name: reel.trim(), mediaId: reel.trim()),
    );
  }

  InterchangeTransition? get transition {
    if (transitionType == 'C' || transitionDuration == null) {
      return null;
    }
    final type = transitionType.startsWith('W')
        ? TransitionType.wipe
        : TransitionType.dissolve;
    return InterchangeTransition(
      id: 'tr-$id',
      name: type == TransitionType.wipe ? 'Wipe' : 'Dissolve',
      type: type,
      timelineStart: recIn,
      duration: transitionDuration!,
      incomingClipId: id,
      wipeCode: type == TransitionType.wipe
          ? int.tryParse(transitionType.substring(1))
          : null,
    );
  }
}

final class _EdlTrack {
  _EdlTrack({required this.id, required this.name, required this.kind});

  final String id;
  final String name;
  final TrackKind kind;
  final List<InterchangeClip> clips = [];
  final List<InterchangeTransition> transitions = [];

  InterchangeTrack toTrack() {
    final items = <InterchangeItem>[...clips, ...transitions];
    items.sort((a, b) => a.timelineStart.compareTo(b.timelineStart));
    return InterchangeTrack(id: id, name: name, kind: kind, items: items);
  }
}
