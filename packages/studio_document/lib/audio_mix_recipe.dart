import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'audio_bus.dart';
import 'clip_gain.dart';
import 'time.dart';
import 'retime.dart';
import 'speed_curve.dart';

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
      final retime = RetimeMap.fromClipTimeMap(Map<String, dynamic>.from(clip as Map));
      final rate = retime.rate;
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
/// When the clip has an admitted speedCurve, embeds `speedCurvePoints` so
/// [studio_media] audio_pipeline can remap via the same [SpeedCurveMap.sourceAt]
/// (no second curve implementation).
Map<String, dynamic> officialClipGainForAudioSegment(
  Map<String, dynamic> project,
  Map clip,
) {
  final official = officialClipGain(project, clip);
  final timeMap = Map<String, dynamic>.from(
    clip['timeMap'] as Map? ??
        const {
          'kind': 'linear',
          'rate': {'n': '1', 'd': 1},
        },
  );
  final curve = speedCurveMapForClip(project, clip);
  final rate = curve?.averageRate ??
      RetimeMap.fromClipTimeMap({
        ...clip,
        'timeMap': timeMap,
      }).rate;
  return {
    'gainDb': official.staticDb,
    'timeMap': timeMap,
    if (curve != null)
      'speedCurvePoints': [
        for (final p in curve.points) p.toJson(),
      ],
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


/// Map decoded source PCM onto destination timeline frames with constant linear
/// rate: `sourceSample = sampleIndex(rate * (i/48000), 48000, tiesToEven)`.
/// Same formula as video `sourceTime = timelineOffset * rate` (design §4.2).
/// Does not implement speed curves / piecewise TimeMap.
Float32List mapConstantRateStereoPcm({
  required Float32List source,
  required int destFrames,
  required Q rate,
}) {
  if (rate <= Q.of(0)) {
    throw const StudioException('TIME_MAP_MISMATCH');
  }
  if (destFrames < 1 || source.length % 2 != 0) {
    throw const StudioException('AUDIO_PCM_INVALID');
  }
  final srcFrames = source.length ~/ 2;
  if (rate == Q.of(1)) {
    if (srcFrames < destFrames) {
      throw const StudioException('AUDIO_PCM_INVALID');
    }
    if (srcFrames == destFrames) return Float32List.fromList(source);
    return Float32List.fromList(source.sublist(0, destFrames * 2));
  }
  final out = Float32List(destFrames * 2);
  for (var i = 0; i < destFrames; i++) {
    var srcIndex = sampleIndex(
      rate * Q.of(i, 48000),
      48000,
      Rounding.tiesToEven,
    ).toInt();
    // Half-open timeline: last dest frame can ties-round to srcFrames.
    if (srcIndex == srcFrames && srcFrames > 0) {
      srcIndex = srcFrames - 1;
    }
    if (srcIndex < 0 || srcIndex >= srcFrames) {
      throw const StudioException('AUDIO_PCM_INVALID');
    }
    out[i * 2] = source[srcIndex * 2];
    out[i * 2 + 1] = source[srcIndex * 2 + 1];
  }
  return out;
}


/// Map decoded source PCM onto destination frames with [RetimeMap.sourceAt]
/// (design 3.11 item 10). Same mapping video uses; linear reduces to
/// [mapConstantRateStereoPcm].
Float32List mapRetimeStereoPcm({
  required Float32List source,
  required int destFrames,
  required RetimeMap map,
}) {
  if (map.kind == 'linear') {
    return mapConstantRateStereoPcm(
      source: source,
      destFrames: destFrames,
      rate: map.rate,
    );
  }
  if (destFrames < 1 || source.length % 2 != 0) {
    throw const StudioException('AUDIO_PCM_INVALID');
  }
  final srcFrames = source.length ~/ 2;
  final out = Float32List(destFrames * 2);
  for (var i = 0; i < destFrames; i++) {
    final local = Q.of(i, 48000);
    // Last dest frame may sit at duration; clamp into sourceAt domain.
    final u = local > map.duration ? map.duration : local;
    final sourceOffset = map.sourceAt(u);
    var srcIndex = sampleIndex(
      sourceOffset,
      48000,
      Rounding.tiesToEven,
    ).toInt();
    if (srcIndex == srcFrames && srcFrames > 0) {
      srcIndex = srcFrames - 1;
    }
    if (srcIndex < 0 || srcIndex >= srcFrames) {
      throw const StudioException('AUDIO_PCM_INVALID');
    }
    out[i * 2] = source[srcIndex * 2];
    out[i * 2 + 1] = source[srcIndex * 2 + 1];
  }
  return out;
}

/// Shared sample picker for piecewise / speed-curve (design 3.11 item 10 + G3).
Float32List mapSourceAtStereoPcm({
  required Float32List source,
  required int destFrames,
  required Q duration,
  required Q Function(Q u) sourceAt,
}) {
  if (destFrames < 1 || source.length % 2 != 0) {
    throw const StudioException('AUDIO_PCM_INVALID');
  }
  final srcFrames = source.length ~/ 2;
  final out = Float32List(destFrames * 2);
  for (var i = 0; i < destFrames; i++) {
    final local = Q.of(i, 48000);
    final u = local > duration ? duration : local;
    final sourceOffset = sourceAt(u);
    var srcIndex = sampleIndex(
      sourceOffset,
      48000,
      Rounding.tiesToEven,
    ).toInt();
    if (srcIndex == srcFrames && srcFrames > 0) {
      srcIndex = srcFrames - 1;
    }
    if (srcIndex < 0 || srcIndex >= srcFrames) {
      throw const StudioException('AUDIO_PCM_INVALID');
    }
    out[i * 2] = source[srcIndex * 2];
    out[i * 2 + 1] = source[srcIndex * 2 + 1];
  }
  return out;
}

Float32List mapSpeedCurveStereoPcm({
  required Float32List source,
  required int destFrames,
  required SpeedCurveMap map,
}) =>
    mapSourceAtStereoPcm(
      source: source,
      destFrames: destFrames,
      duration: map.duration,
      sourceAt: map.sourceAt,
    );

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


/// Resource ceilings for the shared prepareAudio path (S3 Step 2).
///
/// Product 120s / 128-segment caps are removed. Decode memory and an extreme
/// segment-count ceiling remain so the shared mix48k path can refuse runaway
/// recipes honestly. Failure here is still not "S3 complete".
const int prepareAudioMaxDecodedBytes = 512 * 1024 * 1024; // stereo f32 sum
const int prepareAudioMaxSegmentCount = 8192;
/// Extreme wall length (~8h @48k). Output is streamed in blocks, so this is
/// not an in-memory product duration cap like the old 120s rule.
const int prepareAudioMaxSampleCount = 8 * 3600 * 48000;

/// Admit a prepareAudio recipe before decode/mix.
///
/// Overlapping segments are allowed. The old product caps (120s,
/// 128 segments) are not applied.
void admitPrepareAudioRecipe({
  required int sampleCount,
  required int segmentCount,
  int decodedSampleFrames = 0,
}) {
  if (sampleCount < 1 || sampleCount > prepareAudioMaxSampleCount) {
    throw const StudioException('AUDIO_EXPORT_DURATION_LIMIT');
  }
  if (segmentCount < 0 || segmentCount > prepareAudioMaxSegmentCount) {
    throw const StudioException('AUDIO_SEGMENT_LIMIT');
  }
  if (decodedSampleFrames > prepareAudioMaxDecodedBytes ~/ 8) {
    throw const StudioException('AUDIO_SEGMENT_LIMIT');
  }
}

Float32List _stereoBlockSilence(int frames) => Float32List(frames * 2);

Float32List _segmentContributionForBlock({
  required Float32List segmentPcm,
  required int destStart,
  required int segmentFrames,
  required int blockStart,
  required int blockFrames,
}) {
  final out = _stereoBlockSilence(blockFrames);
  final overlapStart = destStart > blockStart ? destStart : blockStart;
  final segmentEnd = destStart + segmentFrames;
  final blockEnd = blockStart + blockFrames;
  final overlapEnd = segmentEnd < blockEnd ? segmentEnd : blockEnd;
  if (overlapEnd <= overlapStart) return out;
  final local = overlapStart - destStart;
  final dest = overlapStart - blockStart;
  final copyFrames = overlapEnd - overlapStart;
  out.setRange(
    dest * 2,
    (dest + copyFrames) * 2,
    segmentPcm,
    local * 2,
  );
  return out;
}

/// Stream overlapping prepareAudio segments through one [mix48k] call per block.
///
/// Play and export both decode into [pcmByIndex] then call this — there is no
/// second mixer. A null entry means the segment contributes silence and must
/// not erase other overlapping audio.
double mixOverlappingAudioSegmentsToSink({
  required AudioBusGraph graph,
  required List<Map<String, dynamic>> segments,
  required List<Float32List?> pcmByIndex,
  required int sampleCount,
  required void Function(Float32List interleavedStereo) onBlock,
  int blockFrames = 1024,
}) {
  if (pcmByIndex.length != segments.length) {
    throw const StudioException('AUDIO_LENGTH_MISMATCH');
  }
  admitPrepareAudioRecipe(
    sampleCount: sampleCount,
    segmentCount: segments.length,
  );
  for (var i = 0; i < segments.length; i++) {
    final segment = segments[i];
    final start = segment['destStart'] as int? ?? 0;
    final n = segment['sampleCount'] as int? ?? 0;
    if (n < 1 || start < 0 || start + n > sampleCount) {
      throw const StudioException('AUDIO_SEGMENT_RANGE');
    }
    final pcm = pcmByIndex[i];
    if (pcm != null && pcm.length < n * 2) {
      throw const StudioException('AUDIO_PCM_INVALID');
    }
  }

  var peak = 0.0;
  for (var blockStart = 0; blockStart < sampleCount; blockStart += blockFrames) {
    final frames = blockStart + blockFrames <= sampleCount
        ? blockFrames
        : sampleCount - blockStart;
    final inputs = <PcmInput>[];
    for (var i = 0; i < segments.length; i++) {
      final pcm = pcmByIndex[i];
      if (pcm == null) continue;
      final segment = segments[i];
      final start = segment['destStart'] as int;
      final n = segment['sampleCount'] as int;
      if (start >= blockStart + frames || start + n <= blockStart) continue;
      final contributed = _segmentContributionForBlock(
        segmentPcm: pcm,
        destStart: start,
        segmentFrames: n,
        blockStart: blockStart,
        blockFrames: frames,
      );
      var any = false;
      for (final v in contributed) {
        if (v != 0) {
          any = true;
          break;
        }
      }
      if (!any) continue;
      inputs.add(
        pcmInputFromAudioSegment(
          segment: segment,
          samples: contributed,
          defaultBusId: graph.masterId,
        ),
      );
    }
    final Float32List block;
    if (inputs.isEmpty) {
      block = _stereoBlockSilence(frames);
    } else {
      final mixed = mix48k(
        graph,
        inputs,
        timelineStart: Q.of(blockStart, 48000),
      );
      block = mixed.interleavedStereo;
      peak = peak > mixed.peak ? peak : mixed.peak;
    }
    onBlock(block);
  }
  return peak;
}

/// Test helper: collect [mixOverlappingAudioSegmentsToSink] into one buffer.
MixedAudio mixOverlappingAudioSegments({
  required AudioBusGraph graph,
  required List<Map<String, dynamic>> segments,
  required List<Float32List?> pcmByIndex,
  required int sampleCount,
  int blockFrames = 1024,
}) {
  final out = Float32List(sampleCount * 2);
  var at = 0;
  final peak = mixOverlappingAudioSegmentsToSink(
    graph: graph,
    segments: segments,
    pcmByIndex: pcmByIndex,
    sampleCount: sampleCount,
    blockFrames: blockFrames,
    onBlock: (block) {
      out.setRange(at, at + block.length, block);
      at += block.length;
    },
  );
  return MixedAudio(out, peak);
}
