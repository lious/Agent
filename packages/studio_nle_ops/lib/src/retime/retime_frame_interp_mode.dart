/// Frame-interpolation modes for speed-ramp retiming.
/// Web-safe: no dart:io.
library;

import 'retime_json.dart';

/// How missing or newly created frames are produced after a `setpts`
/// remap. Wire names are the enum names themselves.
///
/// Mapping verified against FFmpeg 7.1.5 `ffmpeg -h filter=minterpolate`
/// / `fps`:
///   * [nearest] — `setpts` plus `fps=<fps>` (duplicate / drop frames)
///   * [frameBlend] — `minterpolate=fps=<fps>:mi_mode=blend`
///   * [opticalFlow] — `minterpolate=fps=<fps>:mi_mode=mci:mc_mode=aobmc:me_mode=bidir:vsbmc=1`
enum RetimeFrameInterpMode {
  nearest,
  frameBlend,
  opticalFlow;

  /// Stable JSON / wire token.
  String get wireName => name;

  /// Parses a wire token and rejects unknown values.
  static RetimeFrameInterpMode fromWire(String raw) {
    for (final value in RetimeFrameInterpMode.values) {
      if (value.wireName == raw) return value;
    }
    throw ArgumentError.value(
      raw,
      'interpMode',
      'unknown RetimeFrameInterpMode',
    );
  }

  static RetimeFrameInterpMode fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'interpMode', 'must be a string');
    }
    return fromWire(json);
  }

  /// FFmpeg 7.1.5 filter fragment applied after `setpts`, or `null`
  /// when the caller should skip interpolation entirely.
  String interpolateFilter(double fps) {
    final fpsText = formatFilterNumber(fps);
    return switch (this) {
      RetimeFrameInterpMode.nearest => 'fps=$fpsText',
      RetimeFrameInterpMode.frameBlend =>
        'minterpolate=fps=$fpsText:mi_mode=blend',
      RetimeFrameInterpMode.opticalFlow =>
        'minterpolate=fps=$fpsText:mi_mode=mci:mc_mode=aobmc:me_mode=bidir:vsbmc=1',
    };
  }
}
