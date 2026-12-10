import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';

import '../product_shell_program_audio.dart';
import '../program_compositor_contract.dart';
import '../program_frame_pixels.dart';
import '../s1_program_compositor.dart';

/// Encode a delivery-frame sequence from [S1ProgramCompositor] via the
/// OfflineRenderOutlet role: each frame is one [composePixels] evaluation,
/// then those full buffers are encoded. Effects are not re-evaluated here.
///
/// Program audio: both monitor and this encode must use the same
/// [ProductShellProgramAudioPlan] / prepareAudio evaluation. When the product
/// monitor cannot play program audio, this path stays silent (`-an`) and must
/// not accept an export-only PCM mux. Do not claim product preview↔export
/// consistency from this helper alone.
///
/// Honest note: pixel size is whatever the native frame source returns. With
/// current `sm_preview`, RGBA long edge is capped at 128 unless the canvas is
/// already ≤128.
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
        // Product shell default: monitor has no prepareAudio + sink yet.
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

  // OfflineRenderOutlet role: forward compositor output only.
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

  final raw = File('$outputPath.s1rgba');
  final sink = raw.openWrite();
  try {
    for (final f in frames) {
      sink.add(f.rgba);
    }
  } finally {
    await sink.close();
  }

  final out = File(outputPath);
  // Preview cannot play program audio on the product shell yet → stay silent.
  // Never mux export-only PCM here (admission above already refused wantsMux).
  final encoded = await Process.run('ffmpeg', [
    '-v',
    'error',
    '-f',
    'rawvideo',
    '-pix_fmt',
    'rgba',
    '-s',
    '${width}x$height',
    '-r',
    '$fpsNum/$fpsDen',
    '-i',
    raw.path,
    '-c:v',
    'libx264',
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
    '-an',
    '-y',
    out.path,
  ]);
  try {
    raw.deleteSync();
  } catch (_) {}
  if (encoded.exitCode != 0) {
    throw const StudioException('S1_PROGRAM_FRAME_ENCODE_FAILED');
  }
  return {
    'outputPath': out.path,
    'width': width,
    'height': height,
    'frameCount': frameCount,
    'fps': {'n': fpsNum, 'd': fpsDen},
    'encoderNote':
        'OfflineRenderOutlet composePixels sequence → ffmpeg libx264 (S1)',
    'programAudioMuxed': false,
    'includeEmbeddedAudioInProgramAudio':
        plan.includeEmbeddedAudioInProgramAudio,
    'limiterChoice': productShellPrepareAudioLimiterChoice(plan.limiterChoice),
    'previewCanPlayProgramAudio': plan.previewCanPlayProgramAudio,
    'programAudioGap':
        'Product shell monitor has no prepareAudio/mix48k playback sink; '
            'S1 encode stays -an so export does not add sound preview cannot play.',
  };
}
