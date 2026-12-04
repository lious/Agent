/// Enumerations for the inverse-telecine planner.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'inverse_telecine_exceptions.dart';

/// Caller-declared field order for FFmpeg `fieldmatch` `order=`.
///
/// Only [tff] and [bff] are accepted. There is no `auto` value: the
/// planner must never invent field-order detection or emit
/// `order=auto`.
enum InverseTelecineFieldOrder {
  /// Top field first (`order=tff`).
  tff('tff'),

  /// Bottom field first (`order=bff`).
  bff('bff');

  /// Creates a field order with its stable FFmpeg [id].
  const InverseTelecineFieldOrder(this.id);

  /// FFmpeg `order=` identifier.
  final String id;

  /// Looks up a field order by [id], trimming surrounding whitespace.
  static InverseTelecineFieldOrder fromId(
    String id, [
    String name = 'fieldOrder',
  ]) {
    final parsed = tryFromId(id);
    if (parsed != null) {
      return parsed;
    }
    final trimmed = id.trim();
    throw InverseTelecineException(
      trimmed.isEmpty
          ? InverseTelecineErrorCode.invalidField
          : InverseTelecineErrorCode.invalidIvtcSpec,
      trimmed.isEmpty
          ? '$name must be a non-empty string'
          : '$name "$trimmed" is not a supported inverse-telecine field order',
    );
  }

  /// Returns the matching field order, or `null` when [id] is empty
  /// or not `tff` / `bff` (including `auto`).
  static InverseTelecineFieldOrder? tryFromId(String id) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    for (final value in InverseTelecineFieldOrder.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    return null;
  }
}

/// FFmpeg `fieldmatch` matching mode. This phase locks [pc].
enum InverseTelecineMatchMode {
  /// Two-way p/c match (`mode=pc`).
  pc('pc');

  /// Creates a match mode with its stable FFmpeg [id].
  const InverseTelecineMatchMode(this.id);

  /// FFmpeg `mode=` identifier.
  final String id;

  /// Looks up a match mode by [id], trimming surrounding whitespace.
  static InverseTelecineMatchMode fromId(String id, [String name = 'mode']) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw InverseTelecineException(
        InverseTelecineErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    for (final value in InverseTelecineMatchMode.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw InverseTelecineException(
      InverseTelecineErrorCode.invalidField,
      '$name "$trimmed" is not a supported inverse-telecine match mode',
    );
  }
}

/// Whether [InverseTelecinePlan.filterGraph] is the preview or export graph.
enum InverseTelecineOutputIntent {
  /// Delivery graph ending in `yuv420p`.
  export('export'),

  /// Preview graph ending in `rgb24`, optionally a single `select` frame.
  preview('preview');

  /// Creates an intent with its stable [id].
  const InverseTelecineOutputIntent(this.id);

  /// Stable identifier.
  final String id;

  /// Looks up an intent by [id], trimming surrounding whitespace.
  static InverseTelecineOutputIntent fromId(
    String id, [
    String name = 'intent',
  ]) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw InverseTelecineException(
        InverseTelecineErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    for (final value in InverseTelecineOutputIntent.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw InverseTelecineException(
      InverseTelecineErrorCode.invalidField,
      '$name "$trimmed" is not a supported inverse-telecine output intent',
    );
  }
}

/// Structured warning / soft-error attached to a compiled IVTC plan.
enum InverseTelecineWarningCode {
  /// Report-only preset emits an empty filter graph.
  reportOnlyEmpty('report_only_empty'),

  /// Missing telecine or field-order declaration; empty graph.
  insufficientIvtcSpec('insufficient_ivtc_spec'),

  /// Illegal field-order token (for example `auto`); empty graph.
  invalidIvtcSpec('invalid_ivtc_spec'),

  /// Request field-order override differs from the preset default.
  fieldOrderOverride('field_order_override');

  /// Creates a warning code with its stable [id].
  const InverseTelecineWarningCode(this.id);

  /// Stable identifier.
  final String id;

  /// Looks up a warning code by [id], trimming surrounding whitespace.
  static InverseTelecineWarningCode fromId(String id, [String name = 'code']) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw InverseTelecineException(
        InverseTelecineErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    for (final value in InverseTelecineWarningCode.values) {
      if (value.id == trimmed) {
        return value;
      }
    }
    throw InverseTelecineException(
      InverseTelecineErrorCode.invalidField,
      '$name "$trimmed" is not a supported inverse-telecine warning',
    );
  }
}
