part of 'studio_media_io.dart';

/// Offline file execution, not a device AudioSink or presented-sample clock.
/// Shared play/export path: decode segments, then one overlapping mix48k pass
/// streamed in blocks, then optional program limiter after the bus mix.
/// Product 120s / 128-segment caps are removed. Limiter default is off;
/// does not claim V-024 or I-060.
Map<String, dynamic> _prepareAudio(
  NativeMedia media,
  Map<String, dynamic> recipe,
  int epoch,
) {
  void check() {
    if (media.cancelEpoch != epoch) throw const StudioException('CANCELED');
  }

  final count = recipe['sampleCount'] as int;
  if (Endian.host != Endian.little) {
    throw const StudioException('PCM_ENDIAN_UNSUPPORTED');
  }
  final segments = (recipe['segments'] as List).cast<Map<String, dynamic>>();
  var decodedFrames = 0;
  for (final segment in segments) {
    final n = (segment['decodeSampleCount'] as int?) ??
        (segment['sampleCount'] as int? ?? 0);
    if (segment['streamIndex'] != null && n > 0) decodedFrames += n;
  }
  admitPrepareAudioRecipe(
    sampleCount: count,
    segmentCount: segments.length,
    decodedSampleFrames: decodedFrames,
  );
  for (final segment in segments) {
    final start = segment['destStart'] as int? ?? 0;
    final n = segment['sampleCount'] as int? ?? 0;
    if (n < 1 || start < 0 || start + n > count) {
      throw const StudioException('AUDIO_SEGMENT_RANGE');
    }
  }
  final graph = AudioBusGraph(
    (recipe['buses'] as List)
        .map((b) => AudioBus.fromJson(Map<String, dynamic>.from(b as Map)))
        .toList(),
    recipe['masterId'] as String,
  );
  final dir = Directory(recipe['directory'] as String),
      mixed = File('${dir.path}/mix.f32');
  if (mixed.existsSync()) throw const StudioException('PCM_OUTPUT_MUST_BE_NEW');

  // Existing ProgramLimiterChoice shape on the recipe — default off.
  final limiterRaw = recipe['limiterChoice'];
  final limiterEnabled =
      limiterRaw is Map && limiterRaw['enabled'] == true;

  final regions = <Map<String, dynamic>>[];
  final pcmByIndex = <Float32List?>[];
  var committed = false;
  final opened = mixed.openSync(mode: FileMode.write);
  RandomAccessFile? file = opened;
  try {
    for (final segment in segments) {
      check();
      final destN = segment['sampleCount'] as int;
      final decodeN =
          (segment['decodeSampleCount'] as int?) ?? destN;
      if (decodeN < 1) {
        throw const StudioException('AUDIO_SEGMENT_RANGE');
      }
      if (segment['streamIndex'] == null) {
        pcmByIndex.add(null);
        continue;
      }
      final decoded = File('${dir.path}/region-${pcmByIndex.length}.f32');
      RandomAccessFile? source;
      try {
        regions.add(
          media._call(
            'sm_decode_audio',
            jsonEncode({
              'path': segment['path'],
              'outputPath': decoded.path,
              'streamIndex': segment['streamIndex'],
              'startSample': segment['startSample'],
              'sampleCount': decodeN,
            }),
          ),
        );
        check();
        source = decoded.openSync();
        final bytes = source.readSync(decodeN * 8);
        if (bytes.length != decodeN * 8) {
          throw const StudioException('PCM_READ_FAILED');
        }
        var pcm = Float32List.fromList(
          bytes.buffer.asFloat32List(bytes.offsetInBytes, decodeN * 2),
        );
        final speedPointsRaw = segment['speedCurvePoints'];
        final timeMapRaw = segment['timeMap'];
        final rateRaw = segment['rate'];
        if (speedPointsRaw is List && speedPointsRaw.isNotEmpty) {
          // G3: consume embedded speed-curve points via studio_document
          // SpeedCurveMap — no second curve implementation here.
          final curve = SpeedCurveMap.fromPoints([
            for (final p in speedPointsRaw)
              SpeedCurvePoint.fromJson(Map<String, dynamic>.from(p as Map)),
          ]);
          pcm = mapSpeedCurveStereoPcm(
            source: pcm,
            destFrames: destN,
            map: curve,
          );
        } else if (timeMapRaw is Map) {
          final clipLike = {
            'timeMap': Map<String, dynamic>.from(timeMapRaw),
            'timelineRange': {
              'start': {'n': '0', 'd': 1},
              'duration': Q.of(destN, 48000).toJson(),
            },
          };
          final retime = RetimeMap.fromClipTimeMap(clipLike);
          if (retime.kind != 'linear' ||
              retime.rate != Q.of(1) ||
              decodeN != destN) {
            pcm = mapRetimeStereoPcm(
              source: pcm,
              destFrames: destN,
              map: retime,
            );
          }
        } else {
          final rate = rateRaw is Map
              ? Q.fromJson(Map<String, dynamic>.from(rateRaw))
              : Q.of(1);
          if (rate != Q.of(1) || decodeN != destN) {
            pcm = mapConstantRateStereoPcm(
              source: pcm,
              destFrames: destN,
              rate: rate,
            );
          }
        }
        pcmByIndex.add(pcm);
      } finally {
        source?.closeSync();
        if (decoded.existsSync()) decoded.deleteSync();
      }
    }

    check();
    final peak = mixOverlappingAudioSegmentsToSink(
      graph: graph,
      segments: segments,
      pcmByIndex: pcmByIndex,
      sampleCount: count,
      onBlock: (block) {
        check();
        opened.writeFromSync(
          block.buffer.asUint8List(block.offsetInBytes, block.lengthInBytes),
        );
      },
    );
    opened.flushSync();
    check();

    var outPeak = peak;
    var appliedLimiter = false;
    if (limiterEnabled) {
      // Post-mix pass on the same prepareAudio file: one TruePeakLimiterNode
      // for play and export. Not a second export-only limiter path.
      opened.closeSync();
      file = null;
      final bytes = mixed.readAsBytesSync();
      final expected = count * 8;
      if (bytes.length != expected) {
        throw const StudioException('PCM_READ_FAILED');
      }
      final interleaved = Float32List.fromList(
        bytes.buffer.asFloat32List(bytes.offsetInBytes, count * 2),
      );
      final limited = applyProgramLimiterAfterBusMix(
        interleavedStereo: interleaved,
        limiterEnabled: true,
      );
      appliedLimiter = limited.appliedLimiter;
      outPeak = limited.peak;
      mixed.writeAsBytesSync(
        limited.interleavedStereo.buffer.asUint8List(
          limited.interleavedStereo.offsetInBytes,
          limited.interleavedStereo.lengthInBytes,
        ),
        flush: true,
      );
    }

    committed = true;
    return {
      'path': mixed.path,
      'sampleCount': count,
      'peak': outPeak,
      'warnings': [if (outPeak > 1) 'CLIPPING_RISK'],
      'regions': regions,
      'appliedLimiter': appliedLimiter,
      'defaultExportUsesLimiter': false,
    };
  } finally {
    try {
      file?.closeSync();
    } finally {
      if (!committed && mixed.existsSync()) mixed.deleteSync();
    }
  }
}
