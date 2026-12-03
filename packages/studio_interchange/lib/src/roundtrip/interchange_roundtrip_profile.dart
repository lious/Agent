/// Capability matrices and frame-drift budgets for FCPXML / OTIO / EDL.
/// Web-safe: this library does not import the dart IO library.
library;

import '../formats/canonical_json.dart';

/// Professional interchange formats audited by the round-trip engine.
enum InterchangeRoundtripFormat {
  /// Final Cut Pro XML 1.11.
  fcpxml,

  /// OpenTimelineIO JSON.
  otio,

  /// CMX 3600 EDL.
  edl,
}

/// Support level of a feature in a given interchange format.
enum RoundtripCapability {
  /// The format can represent the feature faithfully.
  supported,

  /// The format can carry a reduced or sidecar form of the feature.
  degraded,

  /// The format cannot represent the feature.
  unsupported,
}

/// Features compared by the capability matrix and the auditor.
enum RoundtripFeature {
  /// Multiple video / audio clip tracks.
  multiTrackClips,

  /// Timeline or track markers.
  markers,

  /// Subtitle / caption tracks and cues.
  subtitles,

  /// Constant speed changes.
  constantSpeed,

  /// Time-varying speed ramps.
  speedRamps,

  /// Nested sequences / compound clip references.
  nestedReferences,

  /// Non-integer frame rates such as 23.976, 29.97, and 59.94.
  nonIntegerFrameRate,

  /// Overlapping clips on parallel tracks.
  overlappingTracks,
}

/// Immutable format profile: capability matrix plus a frame-drift budget.
final class InterchangeRoundtripProfile {
  InterchangeRoundtripProfile({
    required this.format,
    this.maxFrameDriftFrames = defaultMaxFrameDriftFrames,
    Map<RoundtripFeature, RoundtripCapability>? capabilities,
  }) : capabilities = _freezeCapabilities(
         format,
         capabilities ?? defaultCapabilities(format),
       ) {
    if (maxFrameDriftFrames < 0) {
      throw ArgumentError.value(
        maxFrameDriftFrames,
        'maxFrameDriftFrames',
        'frame drift budget must be >= 0',
      );
    }
  }

  /// Default frame-accurate drift budget (≤ 1 display frame).
  static const defaultMaxFrameDriftFrames = 1;

  factory InterchangeRoundtripProfile.fcpxml({
    int maxFrameDriftFrames = defaultMaxFrameDriftFrames,
    Map<RoundtripFeature, RoundtripCapability>? capabilities,
  }) {
    return InterchangeRoundtripProfile(
      format: InterchangeRoundtripFormat.fcpxml,
      maxFrameDriftFrames: maxFrameDriftFrames,
      capabilities: capabilities,
    );
  }

  factory InterchangeRoundtripProfile.otio({
    int maxFrameDriftFrames = defaultMaxFrameDriftFrames,
    Map<RoundtripFeature, RoundtripCapability>? capabilities,
  }) {
    return InterchangeRoundtripProfile(
      format: InterchangeRoundtripFormat.otio,
      maxFrameDriftFrames: maxFrameDriftFrames,
      capabilities: capabilities,
    );
  }

  factory InterchangeRoundtripProfile.edl({
    int maxFrameDriftFrames = defaultMaxFrameDriftFrames,
    Map<RoundtripFeature, RoundtripCapability>? capabilities,
  }) {
    return InterchangeRoundtripProfile(
      format: InterchangeRoundtripFormat.edl,
      maxFrameDriftFrames: maxFrameDriftFrames,
      capabilities: capabilities,
    );
  }

  factory InterchangeRoundtripProfile.forFormat(
    InterchangeRoundtripFormat format, {
    int maxFrameDriftFrames = defaultMaxFrameDriftFrames,
    Map<RoundtripFeature, RoundtripCapability>? capabilities,
  }) {
    return InterchangeRoundtripProfile(
      format: format,
      maxFrameDriftFrames: maxFrameDriftFrames,
      capabilities: capabilities,
    );
  }

  /// Format-level default capability matrix (honest about typical tool support).
  static Map<RoundtripFeature, RoundtripCapability> defaultCapabilities(
    InterchangeRoundtripFormat format,
  ) {
    switch (format) {
      case InterchangeRoundtripFormat.otio:
        return const {
          RoundtripFeature.multiTrackClips: RoundtripCapability.supported,
          RoundtripFeature.markers: RoundtripCapability.supported,
          RoundtripFeature.subtitles: RoundtripCapability.supported,
          RoundtripFeature.constantSpeed: RoundtripCapability.supported,
          RoundtripFeature.speedRamps: RoundtripCapability.unsupported,
          RoundtripFeature.nestedReferences: RoundtripCapability.supported,
          RoundtripFeature.nonIntegerFrameRate: RoundtripCapability.supported,
          RoundtripFeature.overlappingTracks: RoundtripCapability.supported,
        };
      case InterchangeRoundtripFormat.fcpxml:
        return const {
          RoundtripFeature.multiTrackClips: RoundtripCapability.supported,
          RoundtripFeature.markers: RoundtripCapability.supported,
          RoundtripFeature.subtitles: RoundtripCapability.supported,
          RoundtripFeature.constantSpeed: RoundtripCapability.supported,
          RoundtripFeature.speedRamps: RoundtripCapability.degraded,
          RoundtripFeature.nestedReferences: RoundtripCapability.degraded,
          RoundtripFeature.nonIntegerFrameRate: RoundtripCapability.supported,
          RoundtripFeature.overlappingTracks: RoundtripCapability.supported,
        };
      case InterchangeRoundtripFormat.edl:
        return const {
          RoundtripFeature.multiTrackClips: RoundtripCapability.degraded,
          RoundtripFeature.markers: RoundtripCapability.supported,
          RoundtripFeature.subtitles: RoundtripCapability.unsupported,
          RoundtripFeature.constantSpeed: RoundtripCapability.unsupported,
          RoundtripFeature.speedRamps: RoundtripCapability.unsupported,
          RoundtripFeature.nestedReferences: RoundtripCapability.unsupported,
          RoundtripFeature.nonIntegerFrameRate: RoundtripCapability.degraded,
          RoundtripFeature.overlappingTracks: RoundtripCapability.unsupported,
        };
    }
  }

  final InterchangeRoundtripFormat format;
  final int maxFrameDriftFrames;
  final Map<RoundtripFeature, RoundtripCapability> capabilities;

  RoundtripCapability capabilityFor(RoundtripFeature feature) {
    return capabilities[feature] ?? RoundtripCapability.unsupported;
  }

  bool isSupported(RoundtripFeature feature) =>
      capabilityFor(feature) == RoundtripCapability.supported;

  bool isDegraded(RoundtripFeature feature) =>
      capabilityFor(feature) == RoundtripCapability.degraded;

  bool isUnsupported(RoundtripFeature feature) =>
      capabilityFor(feature) == RoundtripCapability.unsupported;

  /// Features whose capability equals [capability], in enum declaration order.
  List<RoundtripFeature> featuresWith(RoundtripCapability capability) {
    return [
      for (final feature in RoundtripFeature.values)
        if (capabilityFor(feature) == capability) feature,
    ];
  }

  Map<String, Object?> toJson() => {
    'format': format.name,
    'maxFrameDriftFrames': maxFrameDriftFrames,
    'capabilities': {
      for (final feature in RoundtripFeature.values)
        feature.name: capabilityFor(feature).name,
    },
  };

  String toCanonicalJson() => canonicalJson(toJson());

  factory InterchangeRoundtripProfile.fromJson(Map<String, Object?> json) {
    final formatName = json['format'];
    if (formatName is! String) {
      throw FormatException('profile is missing a format name');
    }
    final format = _formatByName(formatName);
    final rawBudget = json['maxFrameDriftFrames'];
    final budget = rawBudget == null
        ? defaultMaxFrameDriftFrames
        : _asInt(rawBudget, 'maxFrameDriftFrames');
    final rawCaps = json['capabilities'];
    Map<RoundtripFeature, RoundtripCapability>? capabilities;
    if (rawCaps != null) {
      if (rawCaps is! Map) {
        throw FormatException('profile capabilities must be an object');
      }
      capabilities = {};
      for (final entry in rawCaps.entries) {
        final feature = _featureByName('${entry.key}');
        final capability = _capabilityByName('${entry.value}');
        capabilities[feature] = capability;
      }
    }
    return InterchangeRoundtripProfile(
      format: format,
      maxFrameDriftFrames: budget,
      capabilities: capabilities,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is InterchangeRoundtripProfile &&
      other.format == format &&
      other.maxFrameDriftFrames == maxFrameDriftFrames &&
      _capabilityEquals(other.capabilities, capabilities);

  @override
  int get hashCode => Object.hash(
    format,
    maxFrameDriftFrames,
    Object.hashAll([
      for (final feature in RoundtripFeature.values)
        Object.hash(feature, capabilityFor(feature)),
    ]),
  );
}

Map<RoundtripFeature, RoundtripCapability> _freezeCapabilities(
  InterchangeRoundtripFormat format,
  Map<RoundtripFeature, RoundtripCapability> input,
) {
  final merged = Map<RoundtripFeature, RoundtripCapability>.from(
    InterchangeRoundtripProfile.defaultCapabilities(format),
  );
  merged.addAll(input);
  return Map.unmodifiable({
    for (final feature in RoundtripFeature.values)
      feature: merged[feature] ?? RoundtripCapability.unsupported,
  });
}

bool _capabilityEquals(
  Map<RoundtripFeature, RoundtripCapability> a,
  Map<RoundtripFeature, RoundtripCapability> b,
) {
  if (identical(a, b)) {
    return true;
  }
  for (final feature in RoundtripFeature.values) {
    if ((a[feature] ?? RoundtripCapability.unsupported) !=
        (b[feature] ?? RoundtripCapability.unsupported)) {
      return false;
    }
  }
  return true;
}

InterchangeRoundtripFormat _formatByName(String name) {
  for (final value in InterchangeRoundtripFormat.values) {
    if (value.name == name) {
      return value;
    }
  }
  throw FormatException('unknown interchange format: $name');
}

RoundtripFeature _featureByName(String name) {
  for (final value in RoundtripFeature.values) {
    if (value.name == name) {
      return value;
    }
  }
  throw FormatException('unknown round-trip feature: $name');
}

RoundtripCapability _capabilityByName(String name) {
  for (final value in RoundtripCapability.values) {
    if (value.name == name) {
      return value;
    }
  }
  throw FormatException('unknown round-trip capability: $name');
}

int _asInt(Object value, String field) {
  if (value is int) {
    return value;
  }
  if (value is num && value.round() == value) {
    return value.toInt();
  }
  throw FormatException('$field must be an integer');
}
