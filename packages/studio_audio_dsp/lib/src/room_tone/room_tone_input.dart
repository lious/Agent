/// Planner input: gaps, candidate sample windows, and optional
/// crossfade / sample-rate overrides. Web-safe: no dart:io.
library;

import 'room_tone_gap.dart';
import 'room_tone_sample_window.dart';
import 'room_tone_units.dart';

/// Everything [RoomTonePlanner] needs to select a sample and compile
/// a filter graph. The planner never reads the clock, never uses a
/// RNG, and never opens media.
final class RoomToneInput {
  RoomToneInput({
    required List<RoomToneGap> gaps,
    required List<RoomToneSampleWindow> windows,
    int? sampleRateHz,
    double? programDurationSec,
    double? crossfadeSec,
  }) : gaps = List<RoomToneGap>.unmodifiable(gaps),
       windows = List<RoomToneSampleWindow>.unmodifiable(windows),
       sampleRateHz = sampleRateHz ?? roomToneDefaultSampleRateHz,
       programDurationSec = programDurationSec == null
           ? null
           : canonicalizeRoomToneDouble(programDurationSec),
       crossfadeSec = crossfadeSec == null
           ? null
           : canonicalizeRoomToneDouble(crossfadeSec) {
    _validate();
  }

  static const jsonKeys = <String>[
    'sampleRateHz',
    'programDurationSec',
    'crossfadeSec',
    'gaps',
    'windows',
  ];

  /// Gaps / ripple-delete intervals, already sorted on construction.
  final List<RoomToneGap> gaps;

  /// Candidate room-tone / ambience windows with diagnostics.
  final List<RoomToneSampleWindow> windows;

  /// Sample rate used to compute `aloop` `size`, in Hz.
  final int sampleRateHz;

  /// Optional known programme duration, in seconds. When omitted the
  /// trailing slice after the last gap is taken with `atrim=start=...`
  /// (no `end`) through to EOF.
  final double? programDurationSec;

  /// Optional caller override for the edge (and, after clamping, loop)
  /// crossfade duration, in seconds. Clamped to the preset range and
  /// to half the usable sample / gap length.
  final double? crossfadeSec;

  void _validate() {
    requireSampleRate(sampleRateHz);
    if (gaps.isEmpty) {
      throw ArgumentError.value(gaps, 'gaps', 'must not be empty');
    }
    final duration = programDurationSec;
    if (duration != null) {
      requireInRange(
        duration,
        'programDurationSec',
        roomToneSampleAbsMin,
        roomToneTimeMax,
      );
    }
    final crossfade = crossfadeSec;
    if (crossfade != null) {
      requireInRange(
        crossfade,
        'crossfadeSec',
        roomToneCrossfadeAbsMin,
        roomToneCrossfadeAbsMax,
      );
    }
    var previousEnd = -1.0;
    for (var i = 0; i < gaps.length; i++) {
      final gap = gaps[i];
      if (gap.startSec < previousEnd - roomToneEpsilon) {
        throw ArgumentError.value(
          gap.startSec,
          'gaps[$i].startSec',
          'gaps must be sorted and non-overlapping',
        );
      }
      if (duration != null && gap.endSec - duration > roomToneEpsilon) {
        throw ArgumentError.value(
          gap.endSec,
          'gaps[$i].endSec',
          'must be <= programDurationSec',
        );
      }
      previousEnd = gap.endSec;
    }
  }

  Map<String, Object?> toJson() => {
    'sampleRateHz': sampleRateHz,
    'programDurationSec': programDurationSec,
    'crossfadeSec': crossfadeSec,
    'gaps': [for (final gap in gaps) gap.toJson()],
    'windows': [for (final window in windows) window.toJson()],
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static RoomToneInput fromJson(Map<String, Object?> json) {
    return RoomToneInput(
      sampleRateHz: optionalJsonIntArg(json, 'sampleRateHz'),
      programDurationSec: optionalJsonFiniteArg(json, 'programDurationSec'),
      crossfadeSec: optionalJsonFiniteArg(json, 'crossfadeSec'),
      gaps: _mapList(json, 'gaps', RoomToneGap.fromJson),
      windows: _mapList(json, 'windows', RoomToneSampleWindow.fromJson),
    );
  }

  static List<T> _mapList<T>(
    Map<String, Object?> json,
    String key,
    T Function(Map<String, Object?> json) decode,
  ) {
    final raw = requireJsonListArg(json, key);
    final values = <T>[];
    for (final item in raw) {
      if (item is Map<String, Object?>) {
        values.add(decode(item));
        continue;
      }
      if (item is Map) {
        values.add(
          decode({
            for (final entry in item.entries) entry.key.toString(): entry.value,
          }),
        );
        continue;
      }
      throw ArgumentError.value(item, key, 'each entry must be an object');
    }
    return values;
  }

  @override
  bool operator ==(Object other) {
    if (other is! RoomToneInput) return false;
    if (other.sampleRateHz != sampleRateHz ||
        other.programDurationSec != programDurationSec ||
        other.crossfadeSec != crossfadeSec ||
        other.gaps.length != gaps.length ||
        other.windows.length != windows.length) {
      return false;
    }
    for (var i = 0; i < gaps.length; i++) {
      if (other.gaps[i] != gaps[i]) return false;
    }
    for (var i = 0; i < windows.length; i++) {
      if (other.windows[i] != windows[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    sampleRateHz,
    programDurationSec,
    crossfadeSec,
    Object.hashAll(gaps),
    Object.hashAll(windows),
  );
}
