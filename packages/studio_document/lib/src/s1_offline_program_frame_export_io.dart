import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_interchange/studio_interchange.dart';

import '../product_shell_program_audio.dart';
import '../program_compositor_contract.dart';
import '../program_frame_pixels.dart';
import '../s1_program_compositor.dart';

/// Encode a delivery-frame sequence from [S1ProgramCompositor] via the
/// OfflineRenderOutlet role: each frame is one [composePixels] evaluation,
/// then those full buffers are encoded. Effects are not re-evaluated here.
///
/// When [outputSelection] asks for a different size or frame rate than the
/// composed canvas / sequence rate, mapping happens on the uncompressed
/// [ProgramFramePixels] **before** the first encode (design 3.10):
/// proportional fit + opaque black pad; output frame k copies or drops
/// delivery frame n via [deliveryFrameIndexForOutputFrame]. This path does
/// not remux an already-encoded MP4 for size/fps.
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
  ProgramLimiterChoice limiterChoice =
      const ProgramLimiterChoice(enabled: false),
  ProductShellProgramAudioPlan? programAudioPlan,
  String? programAudioPcmPath,
  int? programAudioSampleCount,
  ExportOutputSelection outputSelection = const ExportOutputSelection.raw(),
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

  final plan = programAudioPlan ??
      planProductShellProgramAudio(
        includeEmbeddedAudioInProgramAudio:
            snapshot.includeEmbeddedAudioInProgramAudio,
        limiterChoice: limiterChoice,
        previewCanPlayProgramAudio: false,
      );
  final wantsMux = programAudioPcmPath != null && programAudioPcmPath.isNotEmpty;
  admitProductShellProgramAudioMux(
    plan: plan,
    exportIncludesProgramAudio: wantsMux,
  );
  if (plan.includeEmbeddedAudioInProgramAudio !=
          snapshot.includeEmbeddedAudioInProgramAudio ||
      plan.limiterChoice.enabled != limiterChoice.enabled) {
    throw const StudioException('PRODUCT_SHELL_PROGRAM_AUDIO_PLAN_MISMATCH');
  }

  final outlet = OfflineRenderOutlet(compositor);
  ProgramFramePixels? first;
  final frames = <ProgramFramePixels>[];
  for (var i = 0; i < frameCount; i++) {
    final input = ProgramCompositorInput(
      snapshot: snapshot,
      deliveryFrameIndex: i,
      limiterChoice: plan.limiterChoice,
    );
    final pixels = await compositor.composePixels(input);
    try {
      outlet.encode(input);
    } on StudioException catch (e) {
      if (e.code != 'S1_USE_COMPOSE_ASYNC') rethrow;
      await compositor.composeAsync(input);
    }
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
  final encodeFrames = <ProgramFramePixels>[];
  if (!postCompose.needsRemap) {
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
      final src = frames[n];
      if (postCompose.needsSizeRemap) {
        final fitted = fitProgramRgbaIntoOutput(
          sourceWidth: src.width,
          sourceHeight: src.height,
          sourceRgba: src.rgba,
          outputWidth: encodeWidth,
          outputHeight: encodeHeight,
        );
        encodeFrames.add(
          ProgramFramePixels(
            frame: src.frame,
            width: fitted.width,
            height: fitted.height,
            rgba: fitted.rgba,
          ),
        );
      } else {
        encodeFrames.add(src);
      }
    }
  }

  final raw = File('$outputPath.s1rgba');
  final sink = raw.openWrite();
  try {
    for (final f in encodeFrames) {
      sink.add(f.rgba);
    }
  } finally {
    await sink.close();
  }

  final out = File(outputPath);
  final mux = wantsMux && plan.exportMayIncludeProgramAudio;
  final outAr = outputSelection.resolveAudioSampleRateHz();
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
  final x264Video = <String>[
    '-c:v',
    'libx264',
    '-preset',
    'veryfast',
    '-profile:v',
    'main',
    '-level',
    levelStr,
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
  final args = <String>[
    '-v',
    'error',
    '-f',
    'rawvideo',
    '-pix_fmt',
    'rgba',
    '-s',
    '${encodeWidth}x$encodeHeight',
    '-r',
    '${encodeFps.n}/${encodeFps.d}',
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
      ...x264Video,
    ]);
    if (outAr == 48000) {
      args.addAll(['-c:a', 'aac', '-ar', '48000', '-ac', '2']);
    } else if (outAr == 44100) {
      final expected = outputAudioSampleCountKeepingDuration(
        programSampleCount: samples,
        fromHz: 48000,
        toHz: 44100,
      );
      args.addAll([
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
      ]);
    } else {
      throw const StudioException('S1_UNSUPPORTED_EXPORT_AUDIO_SAMPLE_RATE');
    }
    args.addAll(['-shortest', '-f', 'mp4', '-y', out.path]);
  } else {
    args.addAll([
      ...x264Video,
      '-an',
      '-f',
      'mp4',
      '-y',
      out.path,
    ]);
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
  // Capture indices are sequence/delivery frames (canvas size), taken from
  // uncompressed program frames before size/fps remap — same role as native
  // preEncoderSamples, without a second video encode when needsRemap.
  final preEncoderSamples = [
    for (final n in captureFrames)
      {
        'frame': n,
        'width': frames[n].width,
        'height': frames[n].height,
        'rgba': frames[n].rgba,
        'stage': 'program-rgba-before-first-encode',
      },
  ];
  return {
    'outputPath': out.path,
    'width': encodeWidth,
    'height': encodeHeight,
    'frameCount': encodeFrames.length,
    'includeProgramFramesForCompare': includeProgramFramesForCompare,
    if (includeProgramFramesForCompare)
      'programFrames': [
        for (final f in frames)
          {
            'deliveryFrameIndex': f.frame.deliveryFrameIndex,
            'width': f.width,
            'height': f.height,
            'rgba': f.rgba,
          },
      ],
    if (preEncoderSamples.isNotEmpty) 'preEncoderSamples': preEncoderSamples,
    'fps': {'n': encodeFps.n, 'd': encodeFps.d},
    'encoderNote': mux
        ? (remapped
            ? 'OfflineRenderOutlet composePixels + post-compose size/fps on '
                'uncompressed frames before first encode + shared prepareAudio PCM → ffmpeg'
            : 'OfflineRenderOutlet composePixels + shared prepareAudio PCM → ffmpeg')
        : (remapped
            ? 'OfflineRenderOutlet composePixels + post-compose size/fps on '
                'uncompressed frames before first encode → ffmpeg libx264 (S1)'
            : 'OfflineRenderOutlet composePixels sequence → ffmpeg libx264 (S1)'),
    'programAudioMuxed': mux,
    'includeEmbeddedAudioInProgramAudio':
        plan.includeEmbeddedAudioInProgramAudio,
    'limiterChoice': productShellPrepareAudioLimiterChoice(plan.limiterChoice),
    'previewCanPlayProgramAudio': plan.previewCanPlayProgramAudio,
    'postComposeRemap': remapped,
    'videoReencodedAfterCompose': false,
    if (mux) 'exportAudioSampleRateHz': outAr,
    if (!mux)
      'programAudioGap':
          'Product shell monitor has no prepareAudio/mix48k playback sink; '
              'S1 encode stays -an so export does not add sound preview cannot play.',
  };
}
