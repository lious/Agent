/// SMPTE timecode parser, formatter, and offset math.
/// Web-safe: no dart:io.
library;

import 'dart:convert';

import 'multicam_sync_units.dart';

/// A validated SMPTE start (or event) timecode.
///
/// [text] uses `HH:MM:SS:FF` for non-drop-frame and `HH:MM:SS;FF` for
/// drop-frame. Hours are `00..23`, minutes / seconds `00..59`, and
/// frames `00..(nominalFps - 1)`. Drop-frame is accepted only for
/// 29.97 / 59.94 family rates (nominal 30 or 60) and rejects the
/// dropped frame numbers at the start of each non-tenth minute.
final class SmpteTimecode {
  SmpteTimecode({
    required this.hours,
    required this.minutes,
    required this.seconds,
    required this.frames,
    this.dropFrame = false,
  }) {
    _validateFields();
  }

  /// Parse `HH:MM:SS:FF` (NDF) or `HH:MM:SS;FF` (DF).
  factory SmpteTimecode.parse(String text, {required double frameRate}) {
    requireNonEmpty(text, 'timecode');
    requireFinite(frameRate, 'frameRate');
    final match = _pattern.firstMatch(text.trim());
    if (match == null) {
      throw ArgumentError.value(
        text,
        'timecode',
        'must be HH:MM:SS:FF or HH:MM:SS;FF',
      );
    }
    final hours = int.parse(match.group(1)!);
    final minutes = int.parse(match.group(2)!);
    final seconds = int.parse(match.group(3)!);
    final dropFrame = match.group(4) == ';';
    final frames = int.parse(match.group(5)!);
    final tc = SmpteTimecode(
      hours: hours,
      minutes: minutes,
      seconds: seconds,
      frames: frames,
      dropFrame: dropFrame,
    );
    tc.validateAgainstFrameRate(frameRate);
    return tc;
  }

  static final RegExp _pattern = RegExp(r'^(\d{2}):(\d{2}):(\d{2})([:;])(\d{2})$');

  static const jsonKeys = <String>[
    'hours',
    'minutes',
    'seconds',
    'frames',
    'dropFrame',
    'text',
  ];

  final int hours;
  final int minutes;
  final int seconds;
  final int frames;
  final bool dropFrame;

  /// Canonical `HH:MM:SS:FF` / `HH:MM:SS;FF` text.
  String get text {
    final sep = dropFrame ? ';' : ':';
    return '${_two(hours)}:${_two(minutes)}:${_two(seconds)}$sep${_two(frames)}';
  }

  void _validateFields() {
    if (hours < 0 || hours > 23) {
      throw ArgumentError.value(hours, 'hours', 'must be in 0..23');
    }
    if (minutes < 0 || minutes > 59) {
      throw ArgumentError.value(minutes, 'minutes', 'must be in 0..59');
    }
    if (seconds < 0 || seconds > 59) {
      throw ArgumentError.value(seconds, 'seconds', 'must be in 0..59');
    }
    if (frames < 0) {
      throw ArgumentError.value(frames, 'frames', 'must be >= 0');
    }
  }

  /// Check frame count and drop-frame legality against [frameRate].
  void validateAgainstFrameRate(double frameRate) {
    final nominal = nominalSmpteFrameRate(frameRate, 'frameRate');
    if (frames >= nominal) {
      throw ArgumentError.value(
        frames,
        'frames',
        'must be in 0..${nominal - 1} at $frameRate fps',
      );
    }
    if (dropFrame) {
      if (nominal != 30 && nominal != 60) {
        throw ArgumentError.value(
          text,
          'timecode',
          'drop-frame is only valid at 29.97 / 59.94 family rates',
        );
      }
      final dropped = nominal == 30 ? 2 : 4;
      if (minutes % 10 != 0 && seconds == 0 && frames < dropped) {
        throw ArgumentError.value(
          text,
          'timecode',
          'drop-frame numbers 00..${_two(dropped - 1)} are skipped '
              'at the start of non-tenth minutes',
        );
      }
    }
  }

  /// Absolute frame index since `00:00:00:00` / `00:00:00;00`.
  int toFrameNumber(double frameRate) {
    validateAgainstFrameRate(frameRate);
    final nominal = nominalSmpteFrameRate(frameRate, 'frameRate');
    final raw = ((hours * 3600 + minutes * 60 + seconds) * nominal) + frames;
    if (!dropFrame) return raw;
    final droppedPerMinute = nominal == 30 ? 2 : 4;
    final totalMinutes = hours * 60 + minutes;
    return raw - droppedPerMinute * (totalMinutes - totalMinutes ~/ 10);
  }

  /// Real time of this timecode at [frameRate], in milliseconds.
  double toMilliseconds(double frameRate) {
    final framesCount = toFrameNumber(frameRate);
    return canonicalizeSyncDouble(
      framesCount * 1000.0 / frameRate,
      'timecodeMs',
    );
  }

  /// Start-offset of `this` relative to [reference], in milliseconds.
  ///
  /// A later start timecode yields a *positive* offset, matching the
  /// engine sign convention (the camera started later).
  double offsetMsFrom(SmpteTimecode reference, double frameRate) {
    return canonicalizeSyncDouble(
      toMilliseconds(frameRate) - reference.toMilliseconds(frameRate),
      'timecodeOffsetMs',
    );
  }

  /// Reconstruct from an absolute frame index.
  static SmpteTimecode fromFrameNumber({
    required int frameNumber,
    required double frameRate,
    bool dropFrame = false,
  }) {
    if (frameNumber < 0) {
      throw ArgumentError.value(frameNumber, 'frameNumber', 'must be >= 0');
    }
    final nominal = nominalSmpteFrameRate(frameRate, 'frameRate');
    var remaining = frameNumber;
    if (dropFrame) {
      if (nominal != 30 && nominal != 60) {
        throw ArgumentError.value(
          frameRate,
          'frameRate',
          'drop-frame is only valid at 29.97 / 59.94 family rates',
        );
      }
      final droppedPerMinute = nominal == 30 ? 2 : 4;
      final framesPer10Minutes = nominal * 60 * 10 - droppedPerMinute * 9;
      final tens = remaining ~/ framesPer10Minutes;
      remaining = remaining % framesPer10Minutes;
      var minutes = tens * 10;
      if (remaining >= nominal * 60) {
        // First minute of a 10-minute block has no drops.
        remaining -= nominal * 60;
        minutes += 1;
        final framesPerDropMinute = nominal * 60 - droppedPerMinute;
        minutes += remaining ~/ framesPerDropMinute;
        remaining = remaining % framesPerDropMinute;
        remaining += droppedPerMinute;
      }
      final hours = minutes ~/ 60;
      minutes = minutes % 60;
      if (hours > 23) {
        throw ArgumentError.value(
          frameNumber,
          'frameNumber',
          'exceeds 23:59:59 at $frameRate fps',
        );
      }
      final seconds = remaining ~/ nominal;
      final frames = remaining % nominal;
      return SmpteTimecode(
        hours: hours,
        minutes: minutes,
        seconds: seconds,
        frames: frames,
        dropFrame: true,
      );
    }
    final framesPerSecond = nominal;
    final framesPerMinute = framesPerSecond * 60;
    final framesPerHour = framesPerMinute * 60;
    final hours = remaining ~/ framesPerHour;
    remaining = remaining % framesPerHour;
    if (hours > 23) {
      throw ArgumentError.value(
        frameNumber,
        'frameNumber',
        'exceeds 23:59:59 at $frameRate fps',
      );
    }
    final minutes = remaining ~/ framesPerMinute;
    remaining = remaining % framesPerMinute;
    final seconds = remaining ~/ framesPerSecond;
    final frames = remaining % framesPerSecond;
    return SmpteTimecode(
      hours: hours,
      minutes: minutes,
      seconds: seconds,
      frames: frames,
    );
  }

  Map<String, Object?> toJson() => {
    'hours': hours,
    'minutes': minutes,
    'seconds': seconds,
    'frames': frames,
    'dropFrame': dropFrame,
    'text': text,
  };

  String toCanonicalJson() => encodeCanonicalSyncJson(toJson());

  static SmpteTimecode fromJson(
    Map<String, Object?> json, {
    double? frameRate,
  }) {
    final text = requireJsonNullableStringArg(json, 'text');
    final hours = requireJsonIntArg(json, 'hours');
    final minutes = requireJsonIntArg(json, 'minutes');
    final seconds = requireJsonIntArg(json, 'seconds');
    final frames = requireJsonIntArg(json, 'frames');
    final dropFrame = requireJsonBoolArg(json, 'dropFrame');
    final tc = SmpteTimecode(
      hours: hours,
      minutes: minutes,
      seconds: seconds,
      frames: frames,
      dropFrame: dropFrame,
    );
    if (text != null && text != tc.text) {
      throw ArgumentError.value(
        text,
        'text',
        'does not match structured fields (${tc.text})',
      );
    }
    if (frameRate != null) {
      tc.validateAgainstFrameRate(frameRate);
    }
    return tc;
  }

  static SmpteTimecode fromCanonicalJson(
    String encoded, {
    double? frameRate,
  }) {
    return SmpteTimecode.fromJson(
      asStringKeyedMap(jsonDecode(encoded), 'timecode'),
      frameRate: frameRate,
    );
  }

  @override
  String toString() => text;

  @override
  bool operator ==(Object other) {
    return other is SmpteTimecode &&
        other.hours == hours &&
        other.minutes == minutes &&
        other.seconds == seconds &&
        other.frames == frames &&
        other.dropFrame == dropFrame;
  }

  @override
  int get hashCode => Object.hash(hours, minutes, seconds, frames, dropFrame);
}

String _two(int value) => value.toString().padLeft(2, '0');
