part of 'studio_media.dart';

/// Offline file execution, not a device AudioSink or presented-sample clock.
/// Shared play/export path: decode segments, then one overlapping mix48k pass
/// streamed in blocks. Product 120s / 128-segment caps are removed.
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
    final n = segment['sampleCount'] as int? ?? 0;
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

  final regions = <Map<String, dynamic>>[];
  final pcmByIndex = <Float32List?>[];
  var committed = false;
  final file = mixed.openSync(mode: FileMode.write);
  try {
    for (final segment in segments) {
      check();
      final n = segment['sampleCount'] as int;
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
              'sampleCount': n,
            }),
          ),
        );
        check();
        source = decoded.openSync();
        final bytes = source.readSync(n * 8);
        if (bytes.length != n * 8) {
          throw const StudioException('PCM_READ_FAILED');
        }
        pcmByIndex.add(
          Float32List.fromList(
            bytes.buffer.asFloat32List(bytes.offsetInBytes, n * 2),
          ),
        );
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
        file.writeFromSync(
          block.buffer.asUint8List(block.offsetInBytes, block.lengthInBytes),
        );
      },
    );
    file.flushSync();
    check();
    committed = true;
    return {
      'path': mixed.path,
      'sampleCount': count,
      'peak': peak,
      'warnings': [if (peak > 1) 'CLIPPING_RISK'],
      'regions': regions,
    };
  } finally {
    try {
      file.closeSync();
    } finally {
      if (!committed && mixed.existsSync()) mixed.deleteSync();
    }
  }
}
