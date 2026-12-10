import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'audio_bus.dart';
import 'clip_gain.dart';
import 'time.dart';

/// Compile official mix sources from a project document and already-decoded
/// 48k PCM. Muted / silent tracks and disabled clips are omitted, not mixed.
List<PcmInput> compileOfficialMixInputs({
  required Map<String, dynamic> project,
  required Map<String, Float32List> pcmByClipId,
  Map<String, GainEnvelope> clipAutomation = const {},
  Set<String> sourceAnchoredClipIds = const {},
}) {
  final sequences = project['sequences'] as List;
  if (sequences.length != 1) {
    throw const StudioException('FEATURE_NOT_IMPLEMENTED');
  }
  final sequence = sequences.single;
  final graph = AudioBusGraph([
    for (final raw in project['audioBuses'] as List)
      AudioBus.fromJson(Map<String, dynamic>.from(raw as Map)),
  ], sequence['masterBusId'] as String);
  final inputs = <PcmInput>[];
  for (final track in sequence['tracks'] as List) {
    if (track['kind'] != 'audio') continue;
    if (track['muted'] == true) continue;
    final busId = track['busId'] as String?;
    if (busId == null || !graph.buses.containsKey(busId)) {
      throw const StudioException('AUDIO_BUS_MISSING');
    }
    if (!graph.pathToMaster(busId).contains(graph.masterId)) {
      throw const StudioException('AUDIO_BUS_UNROUTED');
    }
    for (final clip in track['items'] as List) {
      if (clip['source'] == null || clip['enabled'] == false) continue;
      final id = clip['id'] as String;
      final samples = pcmByClipId[id];
      if (samples == null) {
        throw const StudioException('AUDIO_PCM_INVALID');
      }
      final timeMap = clip['timeMap'] as Map;
      if (timeMap['kind'] != 'linear') {
        throw const StudioException('FEATURE_NOT_IMPLEMENTED');
      }
      final rate = Q.fromJson(timeMap['rate']);
      final official = officialClipGain(project, clip as Map);
      inputs.add(
        PcmInput(
          busId: busId,
          samples: samples,
          channels: 2,
          gainDb: official.staticDb,
          automation: official.automation ?? clipAutomation[id],
          clipStart: Q.fromJson(clip['timelineRange']['start']),
          sourceStart: Q.fromJson(clip['sourceRange']['start']),
          rate: rate,
          sourceAnchored: official.automation != null
              ? false
              : sourceAnchoredClipIds.contains(id),
        ),
      );
    }
  }
  return List<PcmInput>.unmodifiable(inputs);
}


/// JSON fields for a prepareAudio segment so play and export share the same
/// [officialClipGain] staticDb / hold|linear envelope through mix48k.
Map<String, dynamic> officialClipGainForAudioSegment(
  Map<String, dynamic> project,
  Map clip,
) {
  final official = officialClipGain(project, clip);
  final timeMap = clip['timeMap'] as Map? ?? const {'kind': 'linear', 'rate': {'n': '1', 'd': 1}};
  final rate = timeMap['rate'] is Map
      ? Q.fromJson(Map<String, dynamic>.from(timeMap['rate'] as Map))
      : Q.of(1);
  return {
    'gainDb': official.staticDb,
    if (official.automation != null)
      'automation': {
        'points': [
          for (final point in official.automation!.points)
            {
              'time': point.time.toJson(),
              'db': point.db,
              'interpolation': point.interpolation == GainInterpolation.hold
                  ? 'hold'
                  : 'linear',
            },
        ],
      },
    'clipStart': Q.fromJson(
      Map<String, dynamic>.from(clip['timelineRange']['start'] as Map),
    ).toJson(),
    'sourceStart': Q.fromJson(
      Map<String, dynamic>.from(clip['sourceRange']['start'] as Map),
    ).toJson(),
    'rate': rate.toJson(),
    // Official gain keyframes are clip-local, not source-anchored.
    'sourceAnchored': false,
  };
}

GainEnvelope? gainEnvelopeFromAudioSegmentJson(Object? raw) {
  if (raw is! Map) return null;
  final pointsRaw = raw['points'];
  if (pointsRaw is! List || pointsRaw.isEmpty) return null;
  return GainEnvelope([
    for (final point in pointsRaw)
      GainPoint(
        Q.fromJson(Map<String, dynamic>.from((point as Map)['time'] as Map)),
        (point['db'] as num).toDouble(),
        interpolation: point['interpolation'] == 'hold'
            ? GainInterpolation.hold
            : GainInterpolation.linear,
      ),
  ]);
}

/// Reconstruct mix48k [PcmInput] gain fields from a prepareAudio segment map.
PcmInput pcmInputFromAudioSegment({
  required Map segment,
  required Float32List samples,
  required String defaultBusId,
}) {
  final clipStartRaw = segment['clipStart'];
  final sourceStartRaw = segment['sourceStart'];
  final rateRaw = segment['rate'];
  return PcmInput(
    busId: (segment['busId'] as String?) ?? defaultBusId,
    samples: samples,
    channels: 2,
    gainDb: (segment['gainDb'] as num?)?.toDouble() ?? 0,
    automation: gainEnvelopeFromAudioSegmentJson(segment['automation']),
    clipStart: clipStartRaw is Map
        ? Q.fromJson(Map<String, dynamic>.from(clipStartRaw))
        : Q.of(0),
    sourceStart: sourceStartRaw is Map
        ? Q.fromJson(Map<String, dynamic>.from(sourceStartRaw))
        : Q.of(0),
    rate: rateRaw is Map
        ? Q.fromJson(Map<String, dynamic>.from(rateRaw))
        : Q.of(1),
    sourceAnchored: segment['sourceAnchored'] == true,
  );
}

/// Absolute timeline time of the first sample in a prepareAudio DSP block.
Q timelineStartForAudioBlock(Map segment, int atSampleInSegment) {
  final destStart = segment['destStart'] as int? ?? 0;
  return Q.of(destStart + atSampleInSegment, 48000);
}

