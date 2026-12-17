import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_interchange/studio_interchange.dart'
    show
        ExportOutputSelection,
        ExportPreset,
        ExportPresetId,
        ExportRational,
        deliveryFrameIndexForOutputFrame,
        h264LevelIdcForFrameSize,
        outputAudioSampleCountKeepingDuration,
        requireH264VideoBitrateTierForPreset,
        resolveExportPostCompose,
        resolveH264CrfFromVideoBitrateTier;

import '../product_shell_program_audio.dart';
import '../program_compositor_contract.dart';
import '../program_frame_pixels.dart';
import '../s1_program_compositor.dart';


/// Present for API parity with the Web stub; IO encode ignores this override.
typedef EncodeS1ProgramFrameSequenceFn = Future<Map<String, dynamic>> Function({
  required S1ProgramCompositor compositor,
  required NormalizedTimelineSnapshot snapshot,
  required int frameCount,
  required String outputPath,
  required int fpsNum,
  required int fpsDen,
  ProgramLimiterChoice limiterChoice,
  ProductShellProgramAudioPlan? programAudioPlan,
  String? programAudioPcmPath,
  int? programAudioSampleCount,
  ExportOutputSelection outputSelection,
  ExportPreset preset,
  bool includeProgramFramesForCompare,
  List<int> captureFrames,
});

EncodeS1ProgramFrameSequenceFn? encodeS1ProgramFrameSequenceOverride;

Future<_S1WebmEncoderChoice> _chooseS1WebmEncoders() async {
  try {
    final result = await Process.run('ffmpeg', ['-hide_banner', '-encoders']);
    final text = '${result.stdout}\n${result.stderr}';
    final video = text.contains('libvpx-vp9')
        ? 'libvpx-vp9'
        : (text.contains('libvpx') ? 'libvpx' : null);
    final audio = text.contains('libopus') ? 'libopus' : 'opus';
    if (video == null) {
      throw const StudioException(
        'WEBM_ENCODER_UNAVAILABLE',
        '本机 FFmpeg 缺少 libvpx / libvpx-vp9',
      );
    }
    return _S1WebmEncoderChoice(video: video, audio: audio);
  } on ProcessException {
    throw const StudioException('FFMPEG_UNAVAILABLE');
  }
}

final class _S1WebmEncoderChoice {
  const _S1WebmEncoderChoice({required this.video, required this.audio});
  final String video;
  final String audio;
}

/// Encode a delivery-frame sequence from [S1ProgramCompositor] via the
/// OfflineRenderOutlet role: each frame is one [composePixels] evaluation,
/// then those full buffers are encoded. Effects are not re-evaluated here.
///
/// When [outputSelection] asks for a different frame rate than the sequence
/// rate, mapping selects delivery frames **before** the first encode.
/// Size remap must start from the final YUV420 program frame (revised plan
/// Q2). Even output sizes reuse ffmpeg/libswscale bilinear fit into the
/// output canvas (same family as native [fit_yuv420p_into_canvas]):
/// proportional scale so the whole picture fits, center, limited-range black
/// pad. Covers same-aspect shrink, same-aspect enlarge, and different-aspect
/// letterbox/pillarbox. Odd output sizes refuse
/// [PROGRAM_FRAME_ODD_DIMENSION] (Q3). Letterbox and 等比放大 stay separately
/// booked — not claimed consistent. This path does not remux an
/// already-encoded MP4 for size/fps.
///
/// Program audio: both monitor and this encode must use the same
/// [ProductShellProgramAudioPlan] / prepareAudio evaluation. Mux
/// [programAudioPcmPath] only when [plan.previewCanPlayProgramAudio] is true
/// (monitor can play that same PCM). Otherwise stay `-an`. File sample rate
/// 44.1 kHz is a post-compose aresample of the 48 kHz program PCM in the
/// same encode pass when muxing — not a second program-audio evaluation.
///
/// Honest note: pixel size is whatever the native frame source returns. After
/// design v6 §6.4 S1, `sm_preview` / program frames keep the composed canvas
/// size (source limited by native FRAME_SIZE_LIMIT 8192 after t552u). Monitor
/// display may still proportionally downscale after compose. SDK
/// [exportVideo] that goes through native renderAsync still encodes canvas /
/// sequence first and may remux afterward; that is a different path from this
/// OfflineRenderOutlet sequence.
Future<Map<String, dynamic>> encodeS1ProgramFrameSequence({
  required S1ProgramCompositor compositor,
  required NormalizedTimelineSnapshot snapshot,
  required int frameCount,
  required String outputPath,
  required int fpsNum,
  required int fpsDen,
  ProgramLimiterChoice limiterChoice = const ProgramLimiterChoice(
    enabled: false,
  ),
  ProductShellProgramAudioPlan? programAudioPlan,
  String? programAudioPcmPath,
  int? programAudioSampleCount,
  ExportOutputSelection outputSelection = const ExportOutputSelection.raw(),
  ExportPreset preset = ExportPreset.h264,
  bool includeProgramFramesForCompare = false,
  List<int> captureFrames = const [],
}) async {
  if (compositor.nativeFrameSource == null) {
    throw const StudioException('S1_NATIVE_COMPOSE_UNAVAILABLE');
  }
  if (frameCount < 1) {
    throw const StudioException('S1_FRAME_COUNT_INVALID');
  }
  if (fpsNum < 1 || fpsDen < 1) {
    throw const StudioException('S1_FRAME_RATE_INVALID');
  }

  final plan =
      programAudioPlan ??
      planProductShellProgramAudio(
        includeEmbeddedAudioInProgramAudio:
            snapshot.includeEmbeddedAudioInProgramAudio,
        limiterChoice: limiterChoice,
        previewCanPlayProgramAudio: false,
      );
  final wantsMux =
      programAudioPcmPath != null && programAudioPcmPath.isNotEmpty;
  admitProductShellProgramAudioMux(
    plan: plan,
    exportIncludesProgramAudio: wantsMux,
  );
  if (plan.includeEmbeddedAudioInProgramAudio !=
          snapshot.includeEmbeddedAudioInProgramAudio ||
      plan.limiterChoice.enabled != limiterChoice.enabled) {
    throw const StudioException('PRODUCT_SHELL_PROGRAM_AUDIO_PLAN_MISMATCH');
  }

  if (compositor.rgbaToYuv420 == null) {
    throw const StudioException('S1_PROGRAM_YUV420_CONVERSION_UNAVAILABLE');
  }
  ProgramYuv420Pixels? first;
  final frames = <ProgramYuv420Pixels>[];
  final rgbaDiagnostics = <ProgramFramePixels>[];
  for (var i = 0; i < frameCount; i++) {
    final input = ProgramCompositorInput(
      snapshot: snapshot,
      deliveryFrameIndex: i,
      limiterChoice: plan.limiterChoice,
    );
    // RGBA after LUT/captions is a diagnostic intermediate, not the program frame.
    final rgba = await compositor.composePixels(input);
    rgbaDiagnostics.add(rgba);
    // Convert the same composed RGBA: diagnostic and final YUV420 come from
    // one composition per delivery frame (no second composePixels).
    final pixels = compositor.programYuv420FromComposedRgba(rgba);
    frames.add(pixels);
    first ??= pixels;
  }

  final width = first!.width;
  final height = first.height;
  for (final f in frames) {
    if (f.width != width || f.height != height) {
      throw const StudioException('S1_FRAME_SIZE_MISMATCH');
    }
  }
  if (captureFrames.length > 4 ||
      captureFrames.toSet().length != captureFrames.length) {
    throw const StudioException('CAPTURE_LIMIT');
  }
  if (captureFrames.any((n) => n < 0 || n >= frames.length)) {
    throw const StudioException('CAPTURE_RANGE');
  }

  final sequenceFps = ExportRational(fpsNum, fpsDen);
  final postCompose = resolveExportPostCompose(
    canvasWidth: width,
    canvasHeight: height,
    sequenceFps: sequenceFps,
    sequenceFrameCount: frameCount,
    selection: outputSelection,
  );

  final encodeWidth = postCompose.outputWidth;
  final encodeHeight = postCompose.outputHeight;
  final encodeFps = postCompose.outputFps;
  var yuv420SizeRemapKind = 'none';
  if (postCompose.needsSizeRemap) {
    final even = (encodeWidth & 1) == 0 && (encodeHeight & 1) == 0;
    // YUV420 fit needs even W/H (native fit_yuv420p_into_canvas same rule).
    if (!even) {
      // Q3: odd canvas or odd output size refuses PROGRAM_FRAME_ODD_DIMENSION.
      throw const StudioException('PROGRAM_FRAME_ODD_DIMENSION');
    }
    final sameAspect = width * encodeHeight == height * encodeWidth;
    final shrink = encodeWidth <= width &&
        encodeHeight <= height &&
        (encodeWidth < width || encodeHeight < height);
    final enlarge = encodeWidth >= width &&
        encodeHeight >= height &&
        (encodeWidth > width || encodeHeight > height);
    if (sameAspect && shrink) {
      yuv420SizeRemapKind = 'same-aspect-proportional-shrink';
    } else if (sameAspect && enlarge) {
      yuv420SizeRemapKind = 'same-aspect-proportional-enlarge';
    } else {
      // Different aspect: proportional fit + centered limited black pad.
      // Separately booked — not claimed consistent.
      yuv420SizeRemapKind = 'different-aspect-fit-black-pad';
    }
  }
  final encodeFrames = <ProgramYuv420Pixels>[];
  if (!postCompose.needsFrameRateRemap) {
    encodeFrames.addAll(frames);
  } else {
    for (var k = 0; k < postCompose.outputFrameCount; k++) {
      final n = deliveryFrameIndexForOutputFrame(
        outputFrame: k,
        sequenceFps: postCompose.sequenceFps,
        outputFps: postCompose.outputFps,
      );
      if (n < 0 || n >= frames.length) {
        throw const StudioException('S1_OUTPUT_FRAME_MAP_OUT_OF_RANGE');
      }
      encodeFrames.add(frames[n]);
    }
  }

  final raw = File('$outputPath.s1yuv420');
  final sink = raw.openWrite();
  try {
    for (final f in encodeFrames) {
      sink.add(f.planarBytes);
    }
  } finally {
    await sink.close();
  }

  if (postCompose.needsSizeRemap) {
    // Match native fit_yuv420p_into_canvas: proportional scale (even dims),
    // center, limited-range black pad. libswscale bilinear via ffmpeg.
    // Compare at encodeWidth×encodeHeight. Do not scale RGBA then convert.
    final scaled = File('$outputPath.s1yuv420.scaled');
    final ow = encodeWidth;
    final oh = encodeHeight;
    final vf =
        "scale=w='trunc(min($ow/iw\\,$oh/ih)*iw/2)*2':"
        "h='trunc(min($ow/iw\\,$oh/ih)*ih/2)*2':"
        'flags=bilinear:in_color_matrix=bt709:out_color_matrix=bt709,'
        "pad=$ow:$oh:x='trunc((ow-iw)/4)*2':y='trunc((oh-ih)/4)*2':"
        'color=black';
    final scale = await Process.run('ffmpeg', [
      '-v',
      'error',
      '-f',
      'rawvideo',
      '-pix_fmt',
      'yuv420p',
      '-s',
      '${width}x$height',
      '-framerate',
      '${encodeFps.n}/${encodeFps.d}',
      // Final program YUV420 is SDR BT.709 limited — tag input so ffmpeg does
      // not auto-insert YUV→RGB→YUV matrix convert toward output bt709/tv.
      '-color_primaries',
      'bt709',
      '-color_trc',
      'bt709',
      '-colorspace',
      'bt709',
      '-color_range',
      'tv',
      '-i',
      raw.path,
      '-frames:v',
      '${encodeFrames.length}',
      '-vf',
      vf,
      '-f',
      'rawvideo',
      '-pix_fmt',
      'yuv420p',
      '-y',
      scaled.path,
    ]);
    try {
      raw.deleteSync();
    } catch (_) {}
    if (scale.exitCode != 0) {
      try {
        scaled.deleteSync();
      } catch (_) {}
      final err = (scale.stderr ?? '').toString();
      throw StudioException(
        'S1_YUV420_SIZE_REMAP_FAILED',
        err.length > 400 ? err.substring(0, 400) : err,
      );
    }
    try {
      scaled.renameSync(raw.path);
    } catch (_) {
      raw.writeAsBytesSync(scaled.readAsBytesSync());
      try {
        scaled.deleteSync();
      } catch (_) {}
    }
  }

  final out = File(outputPath);
  final mux = wantsMux && plan.exportMayIncludeProgramAudio;
  final outAr = outputSelection.resolveAudioSampleRateHz();
  if (preset.isAudioOnly) {
    throw const StudioException('S1_AUDIO_ONLY_PRESET_NOT_SUPPORTED');
  }

  // Reuse FfmpegRenderExecutor._codecArgs mapping for ProRes/WebM.
  // H.264 keeps level/colors/veryfast and still does not apply
  // ExportPreset.h264's 12000 kbps -b:v. videoBitrateTier maps to CRF
  // (plan 2026-12-17); null omits -crf so byte-behavior matches 74c9a490.
  requireH264VideoBitrateTierForPreset(preset, outputSelection);
  final h264Crf = preset.id == ExportPresetId.h264
      ? resolveH264CrfFromVideoBitrateTier(outputSelection)
      : null;
  late final List<String> videoCodecArgs;
  late final String containerFormat;
  _S1WebmEncoderChoice? webmChoice;
  switch (preset.id) {
    case ExportPresetId.h264:
      final levelIdc = h264LevelIdcForFrameSize(encodeWidth, encodeHeight);
      if (levelIdc == null) {
        throw const StudioException('ENCODER_LEVEL_LIMIT');
      }
      final levelStr = switch (levelIdc) {
        40 => '4.0',
        50 => '5.0',
        51 => '5.1',
        62 => '6.2',
        _ => throw const StudioException('ENCODER_LEVEL_LIMIT'),
      };
      final crf = h264Crf!;
      videoCodecArgs = <String>[
        '-c:v',
        'libx264',
        '-preset',
        'veryfast',
        '-profile:v',
        'main',
        '-level',
        levelStr,
        if (crf.explicitCrf != null) ...['-crf', '${crf.explicitCrf}'],
        '-pix_fmt',
        'yuv420p',
        '-color_primaries',
        'bt709',
        '-color_trc',
        'bt709',
        '-colorspace',
        'bt709',
        '-color_range',
        'tv',
        '-frames:v',
        '${encodeFrames.length}',
      ];
      containerFormat = 'mp4';
    case ExportPresetId.prores:
      videoCodecArgs = <String>[
        '-c:v',
        'prores_ks',
        '-profile:v',
        '3',
        '-frames:v',
        '${encodeFrames.length}',
      ];
      containerFormat = 'mov';
    case ExportPresetId.webm:
      webmChoice = await _chooseS1WebmEncoders();
      videoCodecArgs = <String>[
        '-c:v',
        webmChoice.video,
        '-b:v',
        '${preset.videoBitrateKbps ?? 8000}k',
        '-frames:v',
        '${encodeFrames.length}',
      ];
      containerFormat = 'webm';
    case ExportPresetId.audioOnly:
      throw const StudioException('S1_AUDIO_ONLY_PRESET_NOT_SUPPORTED');
  }

  // Tag rawvideo as BT.709 limited (final program frame). Untagged input +
  // output -color_range tv makes ffmpeg auto_scale via intermediate RGB and
  // destroys already-correct limited YUV420 (design: H.264 feeds this plane
  // directly).
  final args = <String>[
    '-v',
    'error',
    '-f',
    'rawvideo',
    '-pix_fmt',
    'yuv420p',
    '-s',
    '${encodeWidth}x$encodeHeight',
    '-r',
    '${encodeFps.n}/${encodeFps.d}',
    '-color_primaries',
    'bt709',
    '-color_trc',
    'bt709',
    '-colorspace',
    'bt709',
    '-color_range',
    'tv',
    '-i',
    raw.path,
  ];
  if (mux) {
    final samples = programAudioSampleCount;
    if (samples == null || samples < 1) {
      throw const StudioException('PROGRAM_AUDIO_SAMPLE_COUNT_REQUIRED');
    }
    args.addAll([
      '-f',
      'f32le',
      '-ar',
      '48000',
      '-ac',
      '2',
      '-i',
      programAudioPcmPath!,
      ...videoCodecArgs,
    ]);
    final List<String> audioCodecArgs;
    switch (preset.id) {
      case ExportPresetId.h264:
        if (outAr == 48000) {
          audioCodecArgs = ['-c:a', 'aac', '-ar', '48000', '-ac', '2'];
        } else if (outAr == 44100) {
          final expected = outputAudioSampleCountKeepingDuration(
            programSampleCount: samples,
            fromHz: 48000,
            toHz: 44100,
          );
          audioCodecArgs = [
            '-af',
            'aresample=44100:async=1,atrim=end_sample=$expected,asetpts=N/SR/TB',
            '-c:a',
            'aac',
            '-ar',
            '44100',
            '-ac',
            '2',
            '-b:a',
            '192000',
          ];
        } else {
          throw const StudioException(
            'S1_UNSUPPORTED_EXPORT_AUDIO_SAMPLE_RATE',
          );
        }
      case ExportPresetId.prores:
        // pcm_s24le can carry 44100; convert honestly rather than claim 48 kHz.
        if (outAr == 48000) {
          audioCodecArgs = ['-c:a', 'pcm_s24le', '-ar', '48000', '-ac', '2'];
        } else if (outAr == 44100) {
          final expected = outputAudioSampleCountKeepingDuration(
            programSampleCount: samples,
            fromHz: 48000,
            toHz: 44100,
          );
          audioCodecArgs = [
            '-af',
            'aresample=44100:async=1,atrim=end_sample=$expected,asetpts=N/SR/TB',
            '-c:a',
            'pcm_s24le',
            '-ar',
            '44100',
            '-ac',
            '2',
          ];
        } else {
          throw const StudioException(
            'S1_UNSUPPORTED_EXPORT_AUDIO_SAMPLE_RATE',
          );
        }
      case ExportPresetId.webm:
        final audioEnc = webmChoice!.audio;
        if (outAr == 48000) {
          audioCodecArgs = [
            '-c:a',
            audioEnc,
            '-b:a',
            '${preset.audioBitrateKbps ?? 160}k',
            '-ar',
            '48000',
            '-ac',
            '2',
          ];
        } else if (outAr == 44100) {
          final expected = outputAudioSampleCountKeepingDuration(
            programSampleCount: samples,
            fromHz: 48000,
            toHz: 44100,
          );
          audioCodecArgs = [
            '-af',
            'aresample=44100:async=1,atrim=end_sample=$expected,asetpts=N/SR/TB',
            '-c:a',
            audioEnc,
            '-b:a',
            '${preset.audioBitrateKbps ?? 160}k',
            '-ar',
            '44100',
            '-ac',
            '2',
          ];
        } else {
          throw const StudioException(
            'S1_UNSUPPORTED_EXPORT_AUDIO_SAMPLE_RATE',
          );
        }
      case ExportPresetId.audioOnly:
        throw const StudioException('S1_AUDIO_ONLY_PRESET_NOT_SUPPORTED');
    }
    args.addAll([
      ...audioCodecArgs,
      '-shortest',
      '-f',
      containerFormat,
      '-y',
      out.path,
    ]);
  } else {
    args.addAll([
      ...videoCodecArgs,
      '-an',
      '-f',
      containerFormat,
      '-y',
      out.path,
    ]);
  }
  // Read-only post-size-remap / pre-encode capture at output size.
  // Distinct from canvas-sized preEncoderSamples. Test/diagnostics only.
  // Must run before encode deletes the remapped raw file.
  final postRemapPreEncoderSamples = <Map<String, Object?>>[];
  if (postCompose.needsSizeRemap && captureFrames.isNotEmpty) {
    final planar = raw.readAsBytesSync();
    final ySize = encodeWidth * encodeHeight;
    final cSize = (encodeWidth ~/ 2) * (encodeHeight ~/ 2);
    final frameBytes = ySize + cSize + cSize;
    if (planar.length != frameBytes * encodeFrames.length) {
      throw StudioException(
        'S1_YUV420_SIZE_REMAP_FAILED',
        'postRemapCaptureBytes',
      );
    }
    int encodeIndexForDelivery(int delivery) {
      if (!postCompose.needsFrameRateRemap) return delivery;
      for (var k = 0; k < postCompose.outputFrameCount; k++) {
        final n = deliveryFrameIndexForOutputFrame(
          outputFrame: k,
          sequenceFps: postCompose.sequenceFps,
          outputFps: postCompose.outputFps,
        );
        if (n == delivery) return k;
      }
      throw const StudioException('S1_OUTPUT_FRAME_MAP_OUT_OF_RANGE');
    }
    for (final n in captureFrames) {
      final k = encodeIndexForDelivery(n);
      final base = k * frameBytes;
      postRemapPreEncoderSamples.add({
        'frame': n,
        'encodeFrame': k,
        'width': encodeWidth,
        'height': encodeHeight,
        'y': planar.sublist(base, base + ySize),
        'u': planar.sublist(base + ySize, base + ySize + cSize),
        'v': planar.sublist(
          base + ySize + cSize,
          base + ySize + cSize + cSize,
        ),
        'stage': 'program-yuv420-post-remap-before-first-encode',
      });
    }
  }

  final encoded = await Process.run('ffmpeg', args);
  try {
    raw.deleteSync();
  } catch (_) {}
  if (encoded.exitCode != 0) {
    final err = (encoded.stderr ?? '').toString();
    throw StudioException(
      'S1_PROGRAM_FRAME_ENCODE_FAILED',
      err.length > 400 ? err.substring(0, 400) : err,
    );
  }
  final remapped = postCompose.needsRemap;
  // Final program frame captures (YUV420). Old RGBA stage kept as diagnostic.
  final preEncoderSamples = [
    for (final n in captureFrames)
      {
        'frame': n,
        'width': frames[n].width,
        'height': frames[n].height,
        'y': frames[n].y,
        'u': frames[n].u,
        'v': frames[n].v,
        'stage': 'program-yuv420-before-first-encode',
      },
  ];
  final preEncoderRgbaDiagnostic = [
    for (final n in captureFrames)
      {
        'frame': n,
        'width': rgbaDiagnostics[n].width,
        'height': rgbaDiagnostics[n].height,
        'rgba': rgbaDiagnostics[n].rgba,
        'stage': 'program-rgba-before-first-encode',
        'note':
            'diagnostic intermediate after LUT/captions, before YUV420; '
            'not the final program frame',
      },
  ];
  return {
    'outputPath': out.path,
    'width': encodeWidth,
    'height': encodeHeight,
    'frameCount': encodeFrames.length,
    'rawPixFmt': 'yuv420p',
    'videoBitrateTier': outputSelection.videoBitrateTier?.name,
    'h264Crf': h264Crf?.h264CrfLabel,
    'videoBitrateTierApplied': h264Crf?.videoBitrateTierApplied ?? false,
    'ffmpegInputPixFmt': 'yuv420p',
    'includeProgramFramesForCompare': includeProgramFramesForCompare,
    if (includeProgramFramesForCompare)
      'programFrames': [
        for (final f in frames)
          {
            'deliveryFrameIndex': f.frame.deliveryFrameIndex,
            'width': f.width,
            'height': f.height,
            'y': f.y,
            'u': f.u,
            'v': f.v,
            'stage': 'program-yuv420-before-first-encode',
          },
      ],
    if (preEncoderSamples.isNotEmpty) 'preEncoderSamples': preEncoderSamples,
    if (postRemapPreEncoderSamples.isNotEmpty)
      'postRemapPreEncoderSamples': postRemapPreEncoderSamples,
    if (preEncoderRgbaDiagnostic.isNotEmpty)
      'preEncoderRgbaDiagnostic': preEncoderRgbaDiagnostic,
    'fps': {'n': encodeFps.n, 'd': encodeFps.d},
    'encoderNote': mux
        ? (remapped
              ? 'OfflineRenderOutlet composePixels + post-compose size/fps on '
                    'uncompressed frames before first encode + shared prepareAudio PCM → ffmpeg '
                    '${preset.id.name}/${preset.container}'
              : 'OfflineRenderOutlet composePixels + shared prepareAudio PCM → ffmpeg '
                    '${preset.id.name}/${preset.container}')
        : (remapped
              ? 'OfflineRenderOutlet composePixels + post-compose size/fps on '
                    'uncompressed frames before first encode → ffmpeg ${preset.id.name}/'
                    '${preset.container} (S1)'
              : 'OfflineRenderOutlet composePixels sequence → ffmpeg ${preset.id.name}/'
                    '${preset.container} (S1)'),
    'programAudioMuxed': mux,
    'includeEmbeddedAudioInProgramAudio':
        plan.includeEmbeddedAudioInProgramAudio,
    'limiterChoice': productShellPrepareAudioLimiterChoice(plan.limiterChoice),
    'previewCanPlayProgramAudio': plan.previewCanPlayProgramAudio,
    'postComposeRemap': remapped,
    'yuv420SizeRemap': yuv420SizeRemapKind,
    'videoReencodedAfterCompose': false,
    if (mux) 'exportAudioSampleRateHz': outAr,
    if (!mux)
      'programAudioGap':
          'Product shell monitor has no prepareAudio/mix48k playback sink; '
          'S1 encode stays -an so export does not add sound preview cannot play.',
  };
}

/// Encode prepared program-audio PCM to the audio-only container (m4a / AAC).
///
/// Same prepareAudio / mix48k PCM the product monitor plays. Not trim/concat of
/// an arbitrary bound media file. Program evaluation stays 48 kHz; file sample
/// rate 44.1 kHz uses the same post-compose aresample + duration-keeping trim
/// as [encodeS1ProgramFrameSequence].
Future<Map<String, dynamic>> encodeProductShellProgramAudioOnly({
  required String outputPath,
  required String programAudioPcmPath,
  required int programAudioSampleCount,
  required ProductShellProgramAudioPlan programAudioPlan,
  ExportOutputSelection outputSelection = const ExportOutputSelection.raw(),
  ExportPreset preset = ExportPreset.audioOnly,
}) async {
  if (!preset.isAudioOnly) {
    throw const StudioException('S1_AUDIO_ONLY_PRESET_REQUIRED');
  }
  if (programAudioPcmPath.isEmpty) {
    throw const StudioException('PROGRAM_AUDIO_PCM_REQUIRED');
  }
  if (programAudioSampleCount < 1) {
    throw const StudioException('PROGRAM_AUDIO_SAMPLE_COUNT_REQUIRED');
  }
  admitProductShellProgramAudioMux(
    plan: programAudioPlan,
    exportIncludesProgramAudio: true,
  );
  if (!File(programAudioPcmPath).existsSync()) {
    throw const StudioException('PROGRAM_AUDIO_PCM_MISSING');
  }

  final outAr = outputSelection.resolveAudioSampleRateHz();
  final bitrateKbps = preset.audioBitrateKbps ?? 256;
  final args = <String>[
    '-v',
    'error',
    '-f',
    'f32le',
    '-ar',
    '48000',
    '-ac',
    '2',
    '-i',
    programAudioPcmPath,
  ];
  if (outAr == 48000) {
    args.addAll([
      '-c:a',
      'aac',
      '-b:a',
      '${bitrateKbps}k',
      '-ar',
      '48000',
      '-ac',
      '2',
    ]);
  } else if (outAr == 44100) {
    final expected = outputAudioSampleCountKeepingDuration(
      programSampleCount: programAudioSampleCount,
      fromHz: 48000,
      toHz: 44100,
    );
    args.addAll([
      '-af',
      'aresample=44100:async=1,atrim=end_sample=$expected,asetpts=N/SR/TB',
      '-c:a',
      'aac',
      '-b:a',
      '${bitrateKbps}k',
      '-ar',
      '44100',
      '-ac',
      '2',
    ]);
  } else {
    throw const StudioException('S1_UNSUPPORTED_EXPORT_AUDIO_SAMPLE_RATE');
  }
  args.addAll(['-f', 'ipod', '-y', outputPath]);

  final encoded = await Process.run('ffmpeg', args);
  if (encoded.exitCode != 0) {
    final err = (encoded.stderr ?? '').toString();
    throw StudioException(
      'PRODUCT_SHELL_PROGRAM_AUDIO_ONLY_ENCODE_FAILED',
      err.length > 400 ? err.substring(0, 400) : err,
    );
  }
  return {
    'outputPath': outputPath,
    'encoderNote':
        'product-shell program PCM → aac/${preset.container} '
        '(${bitrateKbps}k, ${outAr} Hz)',
    'programAudioMuxed': true,
    'includeEmbeddedAudioInProgramAudio':
        programAudioPlan.includeEmbeddedAudioInProgramAudio,
    'limiterChoice': productShellPrepareAudioLimiterChoice(
      programAudioPlan.limiterChoice,
    ),
    'previewCanPlayProgramAudio': programAudioPlan.previewCanPlayProgramAudio,
    'exportAudioSampleRateHz': outAr,
    'programAudioSampleCount': programAudioSampleCount,
    'audioBitrateKbps': bitrateKbps,
  };
}
