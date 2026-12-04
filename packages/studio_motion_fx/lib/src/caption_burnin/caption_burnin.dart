/// Word-highlight (karaoke) open-caption burn-in planner (Increment 22.03).
///
/// Web-safe: this library does not import `dart:io` and must not contain
/// dart2js-unsupported 64-bit integer literals. Duration or size ceilings
/// use modest int bounds or `(1 << 53) - 1` when an exclusive upper
/// bound is required.
library;

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

part 'caption_canonical.dart';
part 'caption_models.dart';
part 'caption_presets.dart';
part 'caption_planner.dart';

/// Schema id written into caption burn-in plans (Increment 22.03).
const String captionBurninSchemaVersion = 'studio.captionBurnin.v1';

/// Maximum accepted word-cue count in one request.
const int captionBurninMaxWordCount = 2048;

/// Maximum accepted characters in a single word cue.
const int captionBurninMaxWordChars = 128;

/// Maximum accepted frame edge, in pixels (well below the JS safe integer).
const int captionBurninMaxFrameEdge = 8192;

/// Minimum accepted frame edge, in pixels.
const int captionBurninMinFrameEdge = 16;

/// Stable error / diagnostic codes for the caption burn-in planner.
abstract final class CaptionBurninCodes {
  static const invalidFrame = 'CAPTION_BURNIN_INVALID_FRAME';
  static const invalidPreset = 'CAPTION_BURNIN_INVALID_PRESET';
  static const emptyCues = 'CAPTION_BURNIN_EMPTY_CUES';
  static const tooManyCues = 'CAPTION_BURNIN_TOO_MANY_CUES';
  static const emptyText = 'CAPTION_BURNIN_EMPTY_TEXT';
  static const textTooLong = 'CAPTION_BURNIN_TEXT_TOO_LONG';
  static const invalidTiming = 'CAPTION_BURNIN_INVALID_TIMING';
  static const negativeTime = 'CAPTION_BURNIN_NEGATIVE_TIME';
  static const invalidStructure = 'CAPTION_BURNIN_INVALID_STRUCTURE';
  static const wordOverlap = 'CAPTION_BURNIN_WORD_OVERLAP';
  static const safeZoneOverflow = 'CAPTION_BURNIN_SAFE_ZONE_OVERFLOW';
  static const wordTooShort = 'CAPTION_BURNIN_WORD_TOO_SHORT';
}

/// Deterministic caption burn-in failure with a stable [code].
final class CaptionBurninException implements Exception {
  /// Creates a structured planner exception.
  const CaptionBurninException(this.code, {this.path = '', this.message = ''});

  /// Stable machine-readable code from [CaptionBurninCodes].
  final String code;

  /// Optional JSON-pointer-like path to the offending field.
  final String path;

  /// Human-readable detail.
  final String message;

  @override
  String toString() {
    final buf = StringBuffer(code);
    if (path.isNotEmpty) buf.write(' at $path');
    if (message.isNotEmpty) buf.write(': $message');
    return buf.toString();
  }
}
