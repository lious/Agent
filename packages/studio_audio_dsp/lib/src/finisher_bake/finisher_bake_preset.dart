/// Built-in audio finisher-bake chain presets and segment catalog.
/// Web-safe: no dart:io.
library;

import 'finisher_bake_preset_id.dart';
import 'finisher_bake_units.dart';

/// Which in-package planner produces an applied bake segment.
enum AudioFinisherBakeSegmentFamily {
  dynaudnorm('dynaudnorm'),
  apad('apad');

  const AudioFinisherBakeSegmentFamily(this.id);
  final String id;
}

/// Returns the in-package planner family for a known segment [id],
/// or null when the id is the shared `report_only` skip token.
///
/// Unknown ids throw [ArgumentError] so the planner can surface
/// [AudioFinisherBakeError.invalidBakeSpecCode] instead of inventing
/// a substitute filter.
AudioFinisherBakeSegmentFamily? tryResolveAudioFinisherBakeSegmentFamily(
  String id,
) {
  final trimmed = id.trim();
  if (trimmed.isEmpty) {
    throw ArgumentError.value(id, 'segmentId', 'must be non-empty');
  }
  if (trimmed == audioFinisherBakeSkipSegmentId) {
    return null;
  }
  if (audioFinisherBakeDynaudnormSegmentIds.contains(trimmed)) {
    return AudioFinisherBakeSegmentFamily.dynaudnorm;
  }
  if (audioFinisherBakeApadSegmentIds.contains(trimmed)) {
    return AudioFinisherBakeSegmentFamily.apad;
  }
  throw ArgumentError.value(
    id,
    'segmentId',
    'unknown audio finisher-bake segment',
  );
}

/// Whether [id] is a documented skippable / applied audio bake
/// segment.
bool isKnownAudioFinisherBakeSegmentId(String id) {
  final trimmed = id.trim();
  return trimmed == audioFinisherBakeSkipSegmentId ||
      audioFinisherBakeDynaudnormSegmentIds.contains(trimmed) ||
      audioFinisherBakeApadSegmentIds.contains(trimmed);
}

/// Immutable ordered bake-chain preset.
///
/// Built-in presets expose an ordered list of already-landed
/// in-package planner segment ids. The bake planner calls those
/// planners and rewrites pads; it never hand-writes a second
/// `dynaudnorm=` / `apad=` semantic.
final class AudioFinisherBakePreset {
  AudioFinisherBakePreset({
    required this.id,
    required List<String> segmentPresetIds,
    required this.reportsOnly,
  }) : segmentPresetIds = List<String>.unmodifiable(segmentPresetIds) {
    _validate();
  }

  static const jsonKeys = <String>[
    'id',
    'nameZh',
    'nameEn',
    'reportsOnly',
    'segmentPresetIds',
  ];

  final AudioFinisherBakePresetId id;

  /// Ordered child planner preset ids.
  final List<String> segmentPresetIds;

  /// When true the planner never emits a PCM-changing filter.
  final bool reportsOnly;

  String get nameZh => id.nameZh;
  String get nameEn => id.nameEn;

  /// Locked default: dynaudnorm_mild then apad_1s.
  static final audioBakeDynaudnormMildThenApad1s = AudioFinisherBakePreset(
    id: AudioFinisherBakePresetId.audioBakeDynaudnormMildThenApad1s,
    segmentPresetIds: const <String>['dynaudnorm_mild', 'apad_1s'],
    reportsOnly: false,
  );

  /// Report only; never emit a filter or change PCM.
  static final reportOnly = AudioFinisherBakePreset(
    id: AudioFinisherBakePresetId.reportOnly,
    segmentPresetIds: const <String>[],
    reportsOnly: true,
  );

  static final List<AudioFinisherBakePreset> catalog =
      <AudioFinisherBakePreset>[
    audioBakeDynaudnormMildThenApad1s,
    reportOnly,
  ];

  static AudioFinisherBakePreset byId(AudioFinisherBakePresetId id) {
    switch (id) {
      case AudioFinisherBakePresetId.audioBakeDynaudnormMildThenApad1s:
        return audioBakeDynaudnormMildThenApad1s;
      case AudioFinisherBakePresetId.reportOnly:
        return reportOnly;
    }
  }

  static AudioFinisherBakePreset fromId(String id) =>
      byId(AudioFinisherBakePresetId.fromId(id));

  /// The workbench default suggestion.
  static AudioFinisherBakePreset get workbenchDefault =>
      audioBakeDynaudnormMildThenApad1s;

  void _validate() {
    if (isForbiddenBakePresetId(id.id)) {
      throw ArgumentError.value(
        id.id,
        'id',
        'must not reuse an occupied dynaudnorm / apad / rumble / '
            'hiss / hum / deemph / stereo-widen preset id',
      );
    }
    if (reportsOnly) {
      if (segmentPresetIds.isNotEmpty) {
        throw ArgumentError.value(
          segmentPresetIds,
          'segmentPresetIds',
          'report_only must store an empty segment list',
        );
      }
      return;
    }
    if (segmentPresetIds.isEmpty) {
      throw ArgumentError.value(
        segmentPresetIds,
        'segmentPresetIds',
        'apply presets must declare at least one segment',
      );
    }
    var seenApad = false;
    for (final raw in segmentPresetIds) {
      if (raw.isEmpty) {
        throw ArgumentError.value(
          segmentPresetIds,
          'segmentPresetIds',
          'segment ids must be non-empty',
        );
      }
      final family = tryResolveAudioFinisherBakeSegmentFamily(raw);
      if (family == null) {
        continue;
      }
      if (family == AudioFinisherBakeSegmentFamily.apad) {
        seenApad = true;
      } else if (seenApad &&
          family == AudioFinisherBakeSegmentFamily.dynaudnorm) {
        throw ArgumentError.value(
          segmentPresetIds,
          'segmentPresetIds',
          'domain order is dynaudnorm then apad',
        );
      }
    }
  }

  Map<String, Object?> toJson() => {
    'id': id.id,
    'nameZh': nameZh,
    'nameEn': nameEn,
    'reportsOnly': reportsOnly,
    'segmentPresetIds': List<String>.from(segmentPresetIds),
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static AudioFinisherBakePreset fromJson(Map<String, Object?> json) {
    final id = AudioFinisherBakePresetId.fromId(
      requireJsonStringArg(json, 'id'),
    );
    final nameZh = requireJsonStringArg(json, 'nameZh');
    final nameEn = requireJsonStringArg(json, 'nameEn');
    if (nameZh != id.nameZh || nameEn != id.nameEn) {
      throw ArgumentError.value(
        {'nameZh': nameZh, 'nameEn': nameEn},
        'nameZh/nameEn',
        'must match preset id ${id.id}',
      );
    }
    final reportsOnly = requireJsonBoolArg(json, 'reportsOnly');
    final segments = optionalJsonStringListArg(json, 'segmentPresetIds') ??
        const <String>[];
    final preset = AudioFinisherBakePreset(
      id: id,
      segmentPresetIds: segments,
      reportsOnly: reportsOnly,
    );
    if (reportsOnly != preset.reportsOnly) {
      throw ArgumentError.value(
        reportsOnly,
        'reportsOnly',
        'must match computed value ${preset.reportsOnly}',
      );
    }
    final catalogued = byId(preset.id);
    if (preset != catalogued) {
      throw ArgumentError.value(
        json,
        'preset',
        'must match catalogued preset ${catalogued.id.id}',
      );
    }
    return catalogued;
  }

  @override
  bool operator ==(Object other) {
    return other is AudioFinisherBakePreset &&
        other.id == id &&
        other.reportsOnly == reportsOnly &&
        listEquals(other.segmentPresetIds, segmentPresetIds);
  }

  @override
  int get hashCode => Object.hash(
    id,
    reportsOnly,
    Object.hashAll(segmentPresetIds),
  );
}
