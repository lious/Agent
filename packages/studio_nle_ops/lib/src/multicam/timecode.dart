import 'package:studio_contracts/studio_contracts.dart';

import 'json_values.dart';
import 'multicam_codes.dart';

final _smpte = RegExp(r'^(\d{1,3}):([0-5]\d):([0-5]\d)[:;](\d{1,3})$');
final _hmsMs = RegExp(r'^(\d{1,3}):([0-5]\d):([0-5]\d)[.,](\d{1,3})$');
final _hms = RegExp(r'^(\d{1,3}):([0-5]\d):([0-5]\d)$');

/// Convert a standard timecode string to milliseconds at [fps].
///
/// Supported forms:
/// - `HH:MM:SS:FF` / `HH:MM:SS;FF` (non-drop frame count at [fps])
/// - `HH:MM:SS.mmm` / `HH:MM:SS,mmm`
/// - `HH:MM:SS`
///
/// The `;` separator is accepted as a frame delimiter but is **not**
/// interpreted as SMPTE drop-frame compensation. Invalid strings, non-finite
/// or non-positive [fps], or a frame index that does not fit in one second
/// at [fps] throw [StudioException] with [multicamSyncInvalid].
int parseTimecodeToMs(String timecode, double fps, {String path = 'timecode'}) {
  final raw = timecode.trim();
  if (raw.isEmpty) {
    throw StudioException(multicamSyncInvalid, path);
  }
  finite(fps, 'fps');
  if (fps <= 0) {
    throw StudioException(multicamSyncInvalid, path);
  }

  final smpte = _smpte.firstMatch(raw);
  if (smpte != null) {
    final hours = int.parse(smpte.group(1)!);
    final minutes = int.parse(smpte.group(2)!);
    final seconds = int.parse(smpte.group(3)!);
    final frames = int.parse(smpte.group(4)!);
    final maxFrames = fps.ceil();
    if (frames >= maxFrames) {
      throw StudioException(multicamSyncInvalid, path);
    }
    final secondMs = ((hours * 3600) + (minutes * 60) + seconds) * 1000;
    return secondMs + (frames * 1000 / fps).round();
  }

  final hmsMs = _hmsMs.firstMatch(raw);
  if (hmsMs != null) {
    final hours = int.parse(hmsMs.group(1)!);
    final minutes = int.parse(hmsMs.group(2)!);
    final seconds = int.parse(hmsMs.group(3)!);
    final frac = hmsMs.group(4)!;
    final millis = int.parse(frac.padRight(3, '0').substring(0, 3));
    return ((hours * 3600) + (minutes * 60) + seconds) * 1000 + millis;
  }

  final hms = _hms.firstMatch(raw);
  if (hms != null) {
    final hours = int.parse(hms.group(1)!);
    final minutes = int.parse(hms.group(2)!);
    final seconds = int.parse(hms.group(3)!);
    return ((hours * 3600) + (minutes * 60) + seconds) * 1000;
  }

  throw StudioException(multicamSyncInvalid, path);
}
