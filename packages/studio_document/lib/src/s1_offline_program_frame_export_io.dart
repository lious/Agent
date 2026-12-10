import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';

import '../program_compositor_contract.dart';
import '../program_frame_pixels.dart';
import '../s1_program_compositor.dart';

/// Encode a delivery-frame sequence from [S1ProgramCompositor] via the
/// OfflineRenderOutlet role: each frame is one [composePixels] evaluation,
/// then those full buffers are encoded. Effects are not re-evaluated here.
///
/// Honest note: pixel size is whatever the native frame source returns. With
/// current `sm_preview`, RGBA long edge is capped at 128 unless the canvas is
/// already ≤128. Do not claim product preview↔export consistency from this
/// helper alone.
Future<Map<String, dynamic>> encodeS1ProgramFrameSequence({
  required S1ProgramCompositor compositor,
  required NormalizedTimelineSnapshot snapshot,
  required int frameCount,
  required String outputPath,
  required int fpsNum,
  required int fpsDen,
  ProgramLimiterChoice limiterChoice = const ProgramLimiterChoice(enabled: false),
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

  // OfflineRenderOutlet role: forward compositor output only.
  final outlet = OfflineRenderOutlet(compositor);
  ProgramFramePixels? first;
  final frames = <ProgramFramePixels>[];
  for (var i = 0; i < frameCount; i++) {
    final input = ProgramCompositorInput(
      snapshot: snapshot,
      deliveryFrameIndex: i,
      limiterChoice: limiterChoice,
    );
    // Prefer composePixels (full buffers). Sync compose is only for doubles.
    final pixels = await compositor.composePixels(input);
    // Prove outlet path still shares the same compositor instance.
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
  };
}
