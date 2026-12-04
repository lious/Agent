/// Enumerations for export containers, codecs, and scene complexity.
/// Web-safe: this library does not import the dart IO library.
library;

import 'export_budget_validate.dart';

/// Output container family used by a budget preset or plan.
enum ExportContainerFormat {
  mp4('mp4', 'MP4', 0.018),
  mov('mov', 'MOV', 0.015),
  mkv('mkv', 'MKV', 0.012),
  webm('webm', 'WebM', 0.010);

  const ExportContainerFormat(
    this.id,
    this.displayName,
    this.defaultMuxingOverheadRatio,
  );

  /// Stable wire identifier (`mp4`, `mov`, `mkv`, `webm`).
  final String id;

  /// Human-readable label used in Markdown summaries.
  final String displayName;

  /// Typical container muxing overhead as a fraction of media bytes.
  final double defaultMuxingOverheadRatio;

  static ExportContainerFormat fromId(String id, {String name = 'container'}) {
    final normalized = requireNonEmptyString(id, name);
    for (final value in values) {
      if (value.id == normalized) {
        return value;
      }
    }
    throw ArgumentError.value(id, name, 'unknown export container format');
  }

  static ExportContainerFormat fromJson(
    Object? json, {
    String path = 'container',
  }) {
    final id = requireJsonString(json, path);
    for (final value in values) {
      if (value.id == id) {
        return value;
      }
    }
    throwInvalidJson(path, expected: 'unknown container "$id"');
  }
}

/// Video codec families considered by the planner.
enum ExportVideoCodec {
  h264('h264', 'H.264', 1.0),
  h265('h265', 'H.265', 1.45),
  av1('av1', 'AV1', 1.75),
  prores('prores', 'ProRes', 1.0);

  const ExportVideoCodec(this.id, this.displayName, this.efficiency);

  /// Stable wire identifier (`h264`, `h265`, `av1`, `prores`).
  final String id;

  /// Human-readable label used in Markdown summaries.
  final String displayName;

  /// Bits-per-pixel efficiency versus an H.264 reference (ProRes is
  /// modelled with its own target BPP, so its factor stays 1.0).
  final double efficiency;

  /// Canonical comparison order: H.264, H.265, AV1, ProRes.
  static const List<ExportVideoCodec> canonicalOrder = [
    ExportVideoCodec.h264,
    ExportVideoCodec.h265,
    ExportVideoCodec.av1,
    ExportVideoCodec.prores,
  ];

  /// True when this family is an intra-frame mezzanine codec.
  bool get isMezzanine => this == ExportVideoCodec.prores;

  static ExportVideoCodec fromId(String id, {String name = 'codec'}) {
    final normalized = requireNonEmptyString(id, name);
    for (final value in values) {
      if (value.id == normalized) {
        return value;
      }
    }
    throw ArgumentError.value(id, name, 'unknown export video codec');
  }

  static ExportVideoCodec fromJson(Object? json, {String path = 'codec'}) {
    final id = requireJsonString(json, path);
    for (final value in values) {
      if (value.id == id) {
        return value;
      }
    }
    throwInvalidJson(path, expected: 'unknown codec "$id"');
  }
}

/// Scene-complexity classes that scale the minimum acceptable BPP.
enum ExportSceneComplexity {
  staticTalkingHead('static_talking_head', 'Static talking head', 0.70),
  standardVlog('standard_vlog', 'Standard vlog', 1.00),
  highMotionGaming('high_motion_gaming', 'High-motion gaming', 1.50);

  const ExportSceneComplexity(this.id, this.displayName, this.bppDemandFactor);

  /// Stable wire identifier.
  final String id;

  /// Human-readable label used in Markdown summaries.
  final String displayName;

  /// Multiplier applied to a preset's [minAcceptableBpp]. Talking-head
  /// content needs fewer bits; high-motion gaming needs more.
  final double bppDemandFactor;

  static ExportSceneComplexity fromId(
    String id, {
    String name = 'sceneComplexity',
  }) {
    final normalized = requireNonEmptyString(id, name);
    for (final value in values) {
      if (value.id == normalized) {
        return value;
      }
    }
    throw ArgumentError.value(id, name, 'unknown export scene complexity');
  }

  static ExportSceneComplexity fromJson(
    Object? json, {
    String path = 'sceneComplexity',
  }) {
    final id = requireJsonString(json, path);
    for (final value in values) {
      if (value.id == id) {
        return value;
      }
    }
    throwInvalidJson(path, expected: 'unknown scene complexity "$id"');
  }
}
