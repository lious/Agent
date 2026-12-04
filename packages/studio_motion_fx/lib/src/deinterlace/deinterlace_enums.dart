/// Enumerations for the deinterlace planner.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'deinterlace_exceptions.dart';

/// FFmpeg 7.1.5 deinterlace engine. Filter names were taken from
/// `/usr/bin/ffmpeg -h filter=bwdif` and `-h filter=yadif` on
/// FFmpeg 7.1.5-0+deb13u1. Prefer [bwdif] for modern footage;
/// [yadif] is retained for archival presets.
enum DeinterlaceEngine {
  /// Bob Weaver Deinterlacing Filter (`bwdif`).
  bwdif('bwdif'),

  /// Yet Another Deinterlacing Filter (`yadif`).
  yadif('yadif');

  /// Creates an engine with its stable FFmpeg filter [id].
  const DeinterlaceEngine(this.id);

  /// FFmpeg filter name.
  final String id;

  /// Looks up an engine by [id], trimming surrounding whitespace.
  static DeinterlaceEngine fromId(String id, [String name = 'engine']) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw DeinterlaceException(
        DeinterlaceErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    for (final value in DeinterlaceEngine.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw DeinterlaceException(
      DeinterlaceErrorCode.invalidField,
      '$name "$trimmed" is not a supported deinterlace engine',
    );
  }
}

/// FFmpeg 7.1.5 `bwdif` / `yadif` `mode` values.
///
/// `send_frame_nospatial` and `send_field_nospatial` are yadif-only.
/// Built-in presets use [sendFrame] so the output frame rate matches
/// the source (duration preserved).
enum DeinterlaceMode {
  /// One output frame per input frame.
  sendFrame('send_frame'),

  /// One output frame per input field (doubles frame rate).
  sendField('send_field'),

  /// Like [sendFrame], but skip the spatial interlacing check (yadif).
  sendFrameNospatial('send_frame_nospatial'),

  /// Like [sendField], but skip the spatial interlacing check (yadif).
  sendFieldNospatial('send_field_nospatial');

  /// Creates a mode with its stable FFmpeg wire [id].
  const DeinterlaceMode(this.id);

  /// FFmpeg `mode=` identifier.
  final String id;

  /// Whether this mode is valid only for `yadif`.
  bool get yadifOnly =>
      this == DeinterlaceMode.sendFrameNospatial ||
      this == DeinterlaceMode.sendFieldNospatial;

  /// Looks up a mode by [id], trimming surrounding whitespace.
  static DeinterlaceMode fromId(String id, [String name = 'mode']) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw DeinterlaceException(
        DeinterlaceErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    for (final value in DeinterlaceMode.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw DeinterlaceException(
      DeinterlaceErrorCode.invalidField,
      '$name "$trimmed" is not a supported deinterlace mode',
    );
  }
}

/// Assumed picture field parity (`parity` on bwdif / yadif).
enum DeinterlaceParity {
  /// Top field first.
  tff('tff'),

  /// Bottom field first.
  bff('bff'),

  /// Auto-detect parity inside FFmpeg (not a forged detection timestamp).
  auto('auto');

  /// Creates a parity with its stable FFmpeg wire [id].
  const DeinterlaceParity(this.id);

  /// FFmpeg `parity=` identifier.
  final String id;

  /// Looks up a parity by [id], trimming surrounding whitespace.
  static DeinterlaceParity fromId(String id, [String name = 'parity']) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw DeinterlaceException(
        DeinterlaceErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    for (final value in DeinterlaceParity.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw DeinterlaceException(
      DeinterlaceErrorCode.invalidField,
      '$name "$trimmed" is not a supported deinterlace parity',
    );
  }
}

/// Which frames to deinterlace (`deint` on bwdif / yadif).
enum DeinterlaceDeint {
  /// Deinterlace every frame.
  all('all'),

  /// Only frames marked as interlaced.
  interlaced('interlaced');

  /// Creates a deint scope with its stable FFmpeg wire [id].
  const DeinterlaceDeint(this.id);

  /// FFmpeg `deint=` identifier.
  final String id;

  /// Looks up a deint scope by [id], trimming surrounding whitespace.
  static DeinterlaceDeint fromId(String id, [String name = 'deint']) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw DeinterlaceException(
        DeinterlaceErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    for (final value in DeinterlaceDeint.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw DeinterlaceException(
      DeinterlaceErrorCode.invalidField,
      '$name "$trimmed" is not a supported deinterlace deint scope',
    );
  }
}

/// Whether [DeinterlacePlan.filterGraph] is the preview or export graph.
enum DeinterlaceOutputIntent {
  /// Delivery graph ending in `yuv420p`.
  export('export'),

  /// Preview graph ending in `rgb24`, optionally a single `select` frame.
  preview('preview');

  /// Creates an intent with its stable [id].
  const DeinterlaceOutputIntent(this.id);

  /// Stable identifier.
  final String id;

  /// Looks up an intent by [id], trimming surrounding whitespace.
  static DeinterlaceOutputIntent fromId(String id, [String name = 'intent']) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw DeinterlaceException(
        DeinterlaceErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    for (final value in DeinterlaceOutputIntent.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw DeinterlaceException(
      DeinterlaceErrorCode.invalidField,
      '$name "$trimmed" is not a supported deinterlace output intent',
    );
  }
}

/// Structured warning attached to a compiled deinterlace plan.
enum DeinterlaceWarningCode {
  /// Caller did not declare the source as interlaced.
  interlacedUndeclared('interlaced_undeclared'),

  /// Request parity override differs from the preset default.
  parityOverride('parity_override'),

  /// Request forced `deint=interlaced` instead of the preset `all`.
  deintMarkedOnly('deint_marked_only'),

  /// Report-only preset emits an empty filter graph.
  reportOnlyEmpty('report_only_empty');

  /// Creates a warning code with its stable [id].
  const DeinterlaceWarningCode(this.id);

  /// Stable identifier.
  final String id;

  /// Looks up a warning code by [id], trimming surrounding whitespace.
  static DeinterlaceWarningCode fromId(String id, [String name = 'code']) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw DeinterlaceException(
        DeinterlaceErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    for (final value in DeinterlaceWarningCode.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw DeinterlaceException(
      DeinterlaceErrorCode.invalidField,
      '$name "$trimmed" is not a supported deinterlace warning',
    );
  }
}
