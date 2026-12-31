part of 'studio_media_io.dart';

/// Apply PEC audio retime (`'reverse'` or `'silence'`) to mapped interleaved
/// stereo 48 kHz PCM (`destFrames` stereo frames = `destFrames * 2` floats).
///
/// - `'silence'`: returns a fresh zero-filled [Float32List] of `destFrames * 2`
///   samples (never multiplies source samples by zero, preventing `NaN` propagation).
/// - `'reverse'`: reverses stereo frames in-pair (`out[2*i] = pcm[2*(destN-1-i)]`,
///   `out[2*i+1] = pcm[2*(destN-1-i)+1]`) without swapping L/R; `destFrames == 1`
///   is unchanged.
/// - `null` / identity: returns [pcm] unchanged.
Float32List applyPecAudioRetimeStereoPcm(
  Float32List pcm, {
  required int destFrames,
  required String? mode,
}) {
  if (mode == null) return pcm;
  if (mode == 'silence') {
    return Float32List(destFrames * 2);
  }
  if (mode == 'reverse') {
    if (destFrames <= 1) return pcm;
    final out = Float32List(destFrames * 2);
    for (var i = 0; i < destFrames; i++) {
      final srcFrame = destFrames - 1 - i;
      out[i * 2] = pcm[srcFrame * 2];
      out[i * 2 + 1] = pcm[srcFrame * 2 + 1];
    }
    return out;
  }
  throw StudioException(
    'CLIP_RETIME_INVALID',
    'unsupported pecAudioRetime: $mode',
  );
}

/// Map one decoded interleaved stereo 48 kHz PCM segment according to its
/// `speedCurvePoints` / `timeMap` / `rate`, optional `pecPreservePitch`
/// (pure-Dart WSOLA for constant-rate segments), and `pecAudioRetime`
/// (`'silence'` or `'reverse'`).
///
/// Exposed for deterministic unit tests without requiring native FFmpeg decode.
Float32List mapProgramAudioSegmentStereoPcm({
  required Float32List source,
  required int decodeFrames,
  required int destFrames,
  required Map<String, dynamic> segment,
  int sampleRate = 48000,
}) {
  final pecPreservePitchRaw = segment['pecPreservePitch'];
  if (pecPreservePitchRaw != null && pecPreservePitchRaw is! bool) {
    throw const StudioException(
      'CLIP_RETIME_INVALID',
      'pecPreservePitch must be a bool',
    );
  }
  final pecPreservePitch = pecPreservePitchRaw == true;

  final pecAudioRetimeRaw = segment['pecAudioRetime'];
  if (pecAudioRetimeRaw != null && pecAudioRetimeRaw is! String) {
    throw const StudioException(
      'CLIP_RETIME_INVALID',
      'pecAudioRetime must be a String',
    );
  }
  final pecAudioRetime = pecAudioRetimeRaw as String?;
  final wantPreservePitch = pecPreservePitch && pecAudioRetime != 'silence';

  var pcm = source;
  final speedPointsRaw = segment['speedCurvePoints'];
  final timeMapRaw = segment['timeMap'];
  final rateRaw = segment['rate'];
  if (speedPointsRaw is List && speedPointsRaw.isNotEmpty) {
    final curve = SpeedCurveMap.fromPoints([
      for (final p in speedPointsRaw)
        SpeedCurvePoint.fromJson(Map<String, dynamic>.from(p as Map)),
    ]);
    if (wantPreservePitch) {
      final frameSegments = curve.toFrameSegments(
        srcFrames: pcm.length ~/ 2,
        destFrames: destFrames,
        sampleRate: sampleRate,
      );
      pcm = wsolaTimeScalePiecewiseStereoPcm(
        source: pcm,
        destFrames: destFrames,
        sampleRate: sampleRate,
        segments: [
          for (final s in frameSegments)
            WsolaPiecewiseSegment(
              srcStartFrame: s.srcStartFrame,
              srcEndFrame: s.srcEndFrame,
              destStartFrame: s.destStartFrame,
              destEndFrame: s.destEndFrame,
            ),
        ],
      );
    } else {
      pcm = mapSpeedCurveStereoPcm(
        source: pcm,
        destFrames: destFrames,
        map: curve,
      );
    }
  } else if (timeMapRaw is Map) {
    final clipLike = {
      'timeMap': Map<String, dynamic>.from(timeMapRaw),
      'timelineRange': {
        'start': {'n': '0', 'd': 1},
        'duration': Q.of(destFrames, sampleRate).toJson(),
      },
    };
    final retime = RetimeMap.fromClipTimeMap(clipLike);
    if (retime.kind == 'piecewise') {
      if (wantPreservePitch) {
        final frameSegments = retime.toFrameSegments(
          srcFrames: pcm.length ~/ 2,
          destFrames: destFrames,
          sampleRate: sampleRate,
        );
        pcm = wsolaTimeScalePiecewiseStereoPcm(
          source: pcm,
          destFrames: destFrames,
          sampleRate: sampleRate,
          segments: [
            for (final s in frameSegments)
              WsolaPiecewiseSegment(
                srcStartFrame: s.srcStartFrame,
                srcEndFrame: s.srcEndFrame,
                destStartFrame: s.destStartFrame,
                destEndFrame: s.destEndFrame,
              ),
          ],
        );
      } else {
        pcm = mapRetimeStereoPcm(
          source: pcm,
          destFrames: destFrames,
          map: retime,
        );
      }
    } else if (retime.kind != 'linear') {
      if (wantPreservePitch) {
        throw const StudioException(
          'CLIP_PRESERVE_PITCH_SPEED_CURVE_UNSUPPORTED',
        );
      }
      pcm = mapRetimeStereoPcm(
        source: pcm,
        destFrames: destFrames,
        map: retime,
      );
    } else if (wantPreservePitch) {
      final rateDouble = retime.rate.n.toDouble() / retime.rate.d.toDouble();
      if (!(decodeFrames == destFrames && (rateDouble - 1.0).abs() <= 1e-6)) {
        pcm = wsolaTimeScaleStereoPcm(
          source: pcm,
          destFrames: destFrames,
          sampleRate: sampleRate,
        );
      }
    } else if (retime.rate != Q.of(1) || decodeFrames != destFrames) {
      pcm = mapRetimeStereoPcm(
        source: pcm,
        destFrames: destFrames,
        map: retime,
      );
    }
  } else {
    final rate = rateRaw is Map
        ? Q.fromJson(Map<String, dynamic>.from(rateRaw))
        : Q.of(1);
    if (wantPreservePitch) {
      final rateDouble = rate.n.toDouble() / rate.d.toDouble();
      if (!(decodeFrames == destFrames && (rateDouble - 1.0).abs() <= 1e-6)) {
        pcm = wsolaTimeScaleStereoPcm(
          source: pcm,
          destFrames: destFrames,
          sampleRate: sampleRate,
        );
      }
    } else if (rate != Q.of(1) || decodeFrames != destFrames) {
      pcm = mapConstantRateStereoPcm(
        source: pcm,
        destFrames: destFrames,
        rate: rate,
      );
    }
  }

  if (pecAudioRetime != null) {
    pcm = applyPecAudioRetimeStereoPcm(
      pcm,
      destFrames: destFrames,
      mode: pecAudioRetime,
    );
  }
  return pcm;
}


/// Parse one optional `audioGainCurve` on a prepareAudio segment, mapping
/// [ClipMotionMaskException] to [StudioException] (`CLIP_MOTION_CURVE_INVALID`).
KeyframeTrack? _parseSegmentAudioGainCurve(Object? rawCurve) {
  if (rawCurve == null) return null;
  try {
    return parseClipAudioGainCurve(rawCurve);
  } on ClipMotionMaskException catch (e) {
    throw StudioException(e.code, e.detail ?? '');
  }
}

/// Stream overlapping prepareAudio segments through stateful per-track mixer
/// strips (fader + cosine pan -> EQ -> Compressor -> Gate), optional two-track
/// auto-ducking (only counting active audible tracks that write samples),
/// per-clip `audio.gainDb` Bezier curves, and [mix48k] bus routing.
///
/// Exposed for deterministic unit tests (T1–T7) without requiring native FFmpeg
/// decode when PCM is supplied directly.
double mixProgramAudioSegmentsWithMixerToSink({
  required AudioBusGraph graph,
  required List<Map<String, dynamic>> segments,
  required List<Float32List?> pcmByIndex,
  required int sampleCount,
  required void Function(Float32List interleavedStereo) onBlock,
  ProgramAudioMixerSpec? mixerSpec,
  List<String>? trackOrder,
  int blockFrames = 1024,
}) {
  if (pcmByIndex.length != segments.length) {
    throw const StudioException('AUDIO_LENGTH_MISMATCH');
  }
  admitPrepareAudioRecipe(
    sampleCount: sampleCount,
    segmentCount: segments.length,
  );
  final parsedCurves = <KeyframeTrack?>[];
  final parsedAutomations = <GainEnvelope?>[];
  final clipStarts = <Q>[];
  final sourceStarts = <Q>[];
  final rates = <Q>[];
  final sourceAnchoredList = <bool>[];
  final staticDbs = <double>[];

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
    parsedCurves.add(_parseSegmentAudioGainCurve(segment['audioGainCurve']));
    parsedAutomations.add(
      gainEnvelopeFromAudioSegmentJson(segment['automation']),
    );
    clipStarts.add(
      segment['clipStart'] is Map
          ? Q.fromJson(Map<String, dynamic>.from(segment['clipStart'] as Map))
          : Q.of(start, 48000),
    );
    sourceStarts.add(
      segment['sourceStart'] is Map
          ? Q.fromJson(Map<String, dynamic>.from(segment['sourceStart'] as Map))
          : Q.of(0),
    );
    rates.add(
      segment['rate'] is Map
          ? Q.fromJson(Map<String, dynamic>.from(segment['rate'] as Map))
          : Q.of(1),
    );
    sourceAnchoredList.add(segment['sourceAnchored'] == true);
    staticDbs.add((segment['gainDb'] as num?)?.toDouble() ?? 0.0);
  }

  final hasAudioGainCurves = parsedCurves.any((c) => c != null);
  final hasTrackDspOrDucking = mixerSpec?.hasTrackDspOrDucking == true;

  // Fast path when no track DSP/ducking and no non-identity audio.gainDb curve.
  // Note: two-pass LUFS is handled post-mix by the caller, not skipped here.
  if (!hasTrackDspOrDucking && !hasAudioGainCurves) {
    return mixOverlappingAudioSegmentsToSink(
      graph: graph,
      segments: segments,
      pcmByIndex: pcmByIndex,
      sampleCount: sampleCount,
      onBlock: onBlock,
      blockFrames: blockFrames,
    );
  }

  // Group contributing segment indices by trackId, preserving sequence trackOrder.
  final segmentIndicesByTrack = <String, List<int>>{};
  final trackBusIdByTrackId = <String, String>{};
  final discoveredOrder = <String>[];
  for (var i = 0; i < segments.length; i++) {
    final pcm = pcmByIndex[i];
    if (pcm == null) continue;
    final segment = segments[i];
    final n = segment['sampleCount'] as int? ?? 0;
    if (n < 1) continue;
    final trackId = (segment['trackId'] as String?) ?? '__segment_$i';
    if (!segmentIndicesByTrack.containsKey(trackId)) {
      segmentIndicesByTrack[trackId] = <int>[];
      discoveredOrder.add(trackId);
      trackBusIdByTrackId[trackId] =
          (segment['busId'] as String?) ?? graph.masterId;
    }
    segmentIndicesByTrack[trackId]!.add(i);
  }

  // Active tracks: only tracks that actually write samples, ordered by trackOrder.
  final activeTracks = <String>[];
  if (trackOrder != null && trackOrder.isNotEmpty) {
    for (final tid in trackOrder) {
      if (segmentIndicesByTrack.containsKey(tid)) {
        activeTracks.add(tid);
      }
    }
    for (final tid in discoveredOrder) {
      if (!activeTracks.contains(tid)) {
        activeTracks.add(tid);
      }
    }
  } else {
    activeTracks.addAll(discoveredOrder);
  }

  // Persistent stateful processors per active track (reused across all blocks).
  final stripProcessors = <String, StatefulProgramTrackStripProcessor>{
    for (final tid in activeTracks)
      tid: StatefulProgramTrackStripProcessor(
        spec: mixerSpec?.tracksById[tid] ?? ProgramAudioTrackStripSpec(),
        sampleRate: 48000,
      ),
  };

  final AutoDuckingProcessor? ducker =
      (mixerSpec?.duckingEnabled == true && activeTracks.length >= 2)
          ? AutoDuckingProcessor(sampleRate: 48000)
          : null;

  var peak = 0.0;
  for (var blockStart = 0; blockStart < sampleCount; blockStart += blockFrames) {
    final frames = blockStart + blockFrames <= sampleCount
        ? blockFrames
        : sampleCount - blockStart;
    final blockEnd = blockStart + frames;

    if (activeTracks.isEmpty) {
      onBlock(Float32List(frames * 2));
      continue;
    }

    final processedByTrack = <String, Float32List>{};
    for (final tid in activeTracks) {
      final trackBlock = Float32List(frames * 2);
      final indices = segmentIndicesByTrack[tid]!;
      for (final segIdx in indices) {
        final pcm = pcmByIndex[segIdx]!;
        final segment = segments[segIdx];
        final destStart = segment['destStart'] as int;
        final segFrames = segment['sampleCount'] as int;
        final segEnd = destStart + segFrames;
        if (destStart >= blockEnd || segEnd <= blockStart) continue;

        final overlapStart = destStart > blockStart ? destStart : blockStart;
        final overlapEnd = segEnd < blockEnd ? segEnd : blockEnd;
        final staticDb = staticDbs[segIdx];
        final automation = parsedAutomations[segIdx];
        final curve = parsedCurves[segIdx];

        if (automation == null && curve == null) {
          final clampedDb = staticDb.clamp(-96.0, 12.0).toDouble();
          final linear = math.pow(10.0, clampedDb / 20.0).toDouble();
          for (var t = overlapStart; t < overlapEnd; t++) {
            final local = t - destStart;
            final dst = t - blockStart;
            trackBlock[dst * 2] += (pcm[local * 2] * linear);
            trackBlock[dst * 2 + 1] += (pcm[local * 2 + 1] * linear);
          }
        } else {
          final clipStart = clipStarts[segIdx];
          final sourceStart = sourceStarts[segIdx];
          final rate = rates[segIdx];
          final sourceAnchored = sourceAnchoredList[segIdx];
          for (var t = overlapStart; t < overlapEnd; t++) {
            final local = t - destStart;
            final dst = t - blockStart;
            var baseDb = staticDb;
            if (automation != null) {
              baseDb += automation.atTimeline(
                Q.of(t, 48000),
                clipStart: clipStart,
                sourceStart: sourceStart,
                rate: rate,
                sourceAnchored: sourceAnchored,
              );
            }
            final curveDb = curve == null
                ? 0.0
                : const KeyframeEvaluator().evaluate(
                    curve,
                    audioEqualPowerCurveTimeSeconds(segment, t) ??
                        local / 48000.0,
                  );
            final totalDb = (baseDb + curveDb).clamp(-96.0, 12.0).toDouble();
            final linear = math.pow(10.0, totalDb / 20.0).toDouble();
            trackBlock[dst * 2] += (pcm[local * 2] * linear);
            trackBlock[dst * 2 + 1] += (pcm[local * 2 + 1] * linear);
          }
        }
      }
      processedByTrack[tid] =
          stripProcessors[tid]!.processInterleavedStereoBlock(trackBlock);
    }

    if (ducker != null && activeTracks.length >= 2) {
      final bedId = activeTracks[0];
      final voiceId = activeTracks[1];
      processedByTrack[bedId] = processInterleavedStereoDuckingBlock(
        ducker: ducker,
        programInterleavedStereo: processedByTrack[bedId]!,
        sidechainInterleavedStereo: processedByTrack[voiceId]!,
      );
    }

    final inputs = <PcmInput>[
      for (final tid in activeTracks)
        PcmInput(
          busId: trackBusIdByTrackId[tid]!,
          samples: processedByTrack[tid]!,
          channels: 2,
          gainDb: 0,
          pan: 0,
        ),
    ];

    final mixed = mix48k(
      graph,
      inputs,
      timelineStart: Q.of(blockStart, 48000),
    );
    if (mixed.peak > peak) peak = mixed.peak;
    onBlock(mixed.interleavedStereo);
  }
  return peak;
}

/// Offline file execution, not a device AudioSink or presented-sample clock.
/// Shared play/export path: decode segments, then one overlapping mix48k pass
/// streamed in blocks (with optional stateful mixer strips, ducking, and
/// audio.gainDb curves), then optional post-mix two-pass LUFS or single-pass
/// program limiter. Product 120s / 128-segment caps are removed. Limiter and
/// two-pass LUFS default off; does not claim V-024 or I-060.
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
    // Validate any audioGainCurve eagerly so invalid curves fail before decode.
    _parseSegmentAudioGainCurve(segment['audioGainCurve']);
  }

  final mixerConfigRaw = recipe['mixerConfig'];
  final ProgramAudioMixerSpec? mixerSpec = mixerConfigRaw == null
      ? null
      : ProgramAudioMixerSpec.fromJson(mixerConfigRaw);
  final trackOrderRaw = recipe['trackOrder'];
  final List<String>? trackOrder = trackOrderRaw is List
      ? [for (final t in trackOrderRaw) if (t is String) t]
      : null;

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
        final pcm = mapProgramAudioSegmentStereoPcm(
          source: Float32List.fromList(
            bytes.buffer.asFloat32List(bytes.offsetInBytes, decodeN * 2),
          ),
          decodeFrames: decodeN,
          destFrames: destN,
          segment: segment,
        );
        pcmByIndex.add(
          segment['pecAudioEqualPower'] == null
              ? pcm
              : applyAudioEqualPowerCrossfadeStereoPcm(
                  pcm,
                  destStart: segment['destStart'] as int,
                  destFrames: destN,
                  plan: segment['pecAudioEqualPower'],
                ),
        );
      } finally {
        source?.closeSync();
        if (decoded.existsSync()) decoded.deleteSync();
      }
    }

    check();
    final hasAudioGainCurves = segments.any(
      (s) => _parseSegmentAudioGainCurve(s['audioGainCurve']) != null,
    );
    final twoPassEnabled = mixerSpec?.twoPassLufs.enabled == true;
    final canUseFastPath =
        (mixerSpec == null ||
            (!mixerSpec.hasTrackDspOrDucking && !twoPassEnabled)) &&
        !hasAudioGainCurves;

    final double peak;
    if (canUseFastPath) {
      peak = mixOverlappingAudioSegmentsToSink(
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
    } else {
      peak = mixProgramAudioSegmentsWithMixerToSink(
        graph: graph,
        segments: segments,
        pcmByIndex: pcmByIndex,
        sampleCount: count,
        mixerSpec: mixerSpec,
        trackOrder: trackOrder,
        onBlock: (block) {
          check();
          opened.writeFromSync(
            block.buffer.asUint8List(block.offsetInBytes, block.lengthInBytes),
          );
        },
      );
    }
    opened.flushSync();
    check();

    var outPeak = peak;
    var appliedLimiter = false;
    var appliedTwoPassLufs = false;
    double? measuredLufs;
    double? appliedLufsGainDb;
    double? outputLufs;
    double? truePeakDbTp;

    if (twoPassEnabled) {
      // Post-mix two-pass LUFS pass (includes TruePeakLimiterNode; does NOT
      // stack a second single-pass limiterChoice pass).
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
      final normalized = applyProgramTwoPassLufsAfterBusMix(
        interleavedStereo: interleaved,
        spec: mixerSpec!.twoPassLufs,
      );
      appliedTwoPassLufs = normalized.appliedTwoPassLufs;
      appliedLimiter = normalized.appliedLimiter;
      outPeak = normalized.peak;
      measuredLufs = normalized.measuredLufs;
      appliedLufsGainDb = normalized.appliedLufsGainDb;
      outputLufs = normalized.outputLufs;
      truePeakDbTp = normalized.truePeakDbTp;
      if (appliedTwoPassLufs) {
        mixed.writeAsBytesSync(
          normalized.interleavedStereo.buffer.asUint8List(
            normalized.interleavedStereo.offsetInBytes,
            normalized.interleavedStereo.lengthInBytes,
          ),
          flush: true,
        );
      }
    } else if (limiterEnabled) {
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
      'appliedTwoPassLufs': appliedTwoPassLufs,
      'measuredLufs': measuredLufs,
      'appliedLufsGainDb': appliedLufsGainDb,
      'outputLufs': outputLufs,
      'truePeakDbTp': truePeakDbTp,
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

/// Apply `audioEqualPower` equal-power crossfade gains to one mapped
/// interleaved stereo segment PCM (timeline order, after retime/reverse).
///
/// [plan] is the segment's `pecAudioEqualPower`:
/// `{'windows': [{'startSample': int, 'endSample': int, 'role': 'left'|'right'}],
///   'curveOriginSample': int, 'curveEndSample': int}`.
///
/// Left leg: `cos(pi/2 * p)`, right leg: `sin(pi/2 * p)`, with
/// `p = (s - windowStart) / (windowEnd - windowStart)`. Returns a new
/// [Float32List]; [pcm] is never modified. `plan == null` returns [pcm].
Float32List applyAudioEqualPowerCrossfadeStereoPcm(
  Float32List pcm, {
  required int destStart,
  required int destFrames,
  required Object? plan,
  int sampleRate = 48000,
}) {
  if (plan == null) return pcm;
  if (plan is! Map) {
    throw const StudioException('TRANSITION_PROFILE_UNSUPPORTED');
  }
  final windows = plan['windows'];
  if (windows is! List) {
    throw const StudioException('TRANSITION_PROFILE_UNSUPPORTED');
  }
  final parsed = <(int, int, String)>[];
  for (final w in windows) {
    if (w is! Map) {
      throw const StudioException('TRANSITION_PROFILE_UNSUPPORTED');
    }
    final ws = w['startSample'], we = w['endSample'], role = w['role'];
    if (ws is! int || we is! int || (role != 'left' && role != 'right')) {
      throw const StudioException('TRANSITION_PROFILE_UNSUPPORTED');
    }
    parsed.add((ws, we, role as String));
  }
  if (destFrames < 0 || pcm.length < destFrames * 2) {
    throw const StudioException('AUDIO_PCM_INVALID');
  }
  for (final (ws, we, _) in parsed) {
    if (we <= ws || ws < destStart || we > destStart + destFrames) {
      throw const StudioException('TRANSITION_RANGE');
    }
  }
  final out = Float32List.fromList(pcm);
  for (final (ws, we, role) in parsed) {
    final span = (we - ws).toDouble();
    for (var s = ws; s < we; s++) {
      final p = (s - ws) / span;
      final g = role == 'left'
          ? math.cos(math.pi / 2 * p)
          : math.sin(math.pi / 2 * p);
      final i = (s - destStart) * 2;
      out[i] = out[i] * g;
      out[i + 1] = out[i + 1] * g;
    }
  }
  return out;
}

/// Clip-local `audioGainCurve` time (seconds) for absolute program sample [t]
/// when [segment] carries `pecAudioEqualPower`; null otherwise (caller keeps
/// `local / 48000`). Anchored at the original clip start and clamped to the
/// original clip span so handle extensions hold the first/last keyframe.
double? audioEqualPowerCurveTimeSeconds(Map segment, int t) {
  final plan = segment['pecAudioEqualPower'];
  if (plan is! Map) return null;
  final origin = plan['curveOriginSample'];
  final end = plan['curveEndSample'];
  if (origin is! int || end is! int || end < origin) {
    throw const StudioException('TRANSITION_PROFILE_UNSUPPORTED');
  }
  final maxT = (end - origin) / 48000.0;
  final v = (t - origin) / 48000.0;
  if (v < 0) return 0.0;
  if (v > maxT) return maxT;
  return v;
}
