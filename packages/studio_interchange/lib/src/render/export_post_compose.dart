/// Post-compose export size / frame-rate mapping (design 3.10).
/// Web-safe: no dart:io.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'export_parameter_options.dart';

/// Output frame k at outputFps maps to delivery frame n at sequenceFps:
/// t = k / outputFps; choose n with frameTime(n) ≤ t < frameTime(n+1),
/// frameTime(n) = n / sequenceFps. Equivalently n = floor(k * seq / out).
/// Copy or drop only — never blend.
int deliveryFrameIndexForOutputFrame({
  required int outputFrame,
  required ExportRational sequenceFps,
  required ExportRational outputFps,
}) {
  if (outputFrame < 0) {
    throw ArgumentError('outputFrame must be >= 0');
  }
  // n = floor(k * seq.n * out.d / (seq.d * out.n))
  final num =
      BigInt.from(outputFrame) *
      BigInt.from(sequenceFps.n) *
      BigInt.from(outputFps.d);
  final den = BigInt.from(sequenceFps.d) * BigInt.from(outputFps.n);
  return (num ~/ den).toInt();
}

/// Keep program duration: outCount = round(seqCount * outFps / seqFps)
/// using ties-to-even on the rational count.
int outputFrameCountKeepingDuration({
  required int sequenceFrameCount,
  required ExportRational sequenceFps,
  required ExportRational outputFps,
}) {
  if (sequenceFrameCount < 1) {
    throw ArgumentError('sequenceFrameCount must be >= 1');
  }
  // count_out = seqCount * (out.n/out.d) / (seq.n/seq.d)
  //           = seqCount * out.n * seq.d / (out.d * seq.n)
  final num =
      BigInt.from(sequenceFrameCount) *
      BigInt.from(outputFps.n) *
      BigInt.from(sequenceFps.d);
  final den = BigInt.from(outputFps.d) * BigInt.from(sequenceFps.n);
  final q = num ~/ den;
  final rem = num % den;
  if (rem == BigInt.zero) return q.toInt();
  final twice = rem * BigInt.two;
  if (twice > den || (twice == den && q.isOdd)) {
    return (q + BigInt.one).toInt();
  }
  return q.toInt();
}

/// Keep program duration when converting evaluated 48 kHz PCM to another
/// export-file sample rate: count_out = round(count_in * toHz / fromHz)
/// with ties-to-even (same rounding as [outputFrameCountKeepingDuration]).
int outputAudioSampleCountKeepingDuration({
  required int programSampleCount,
  required int fromHz,
  required int toHz,
}) {
  if (programSampleCount < 1) {
    throw ArgumentError('programSampleCount must be >= 1');
  }
  if (fromHz < 1 || toHz < 1) {
    throw ArgumentError('sample rates must be positive');
  }
  final num = BigInt.from(programSampleCount) * BigInt.from(toHz);
  final den = BigInt.from(fromHz);
  final q = num ~/ den;
  final rem = num % den;
  if (rem == BigInt.zero) return q.toInt();
  final twice = rem * BigInt.two;
  if (twice > den || (twice == den && q.isOdd)) {
    return (q + BigInt.one).toInt();
  }
  return q.toInt();
}

final class FittedProgramRgba {
  const FittedProgramRgba({
    required this.width,
    required this.height,
    required this.rgba,
  });
  final int width;
  final int height;
  final Uint8List rgba;
}

/// Place an already-composed program frame into [outputWidth]×[outputHeight].
/// Proportional scale so the whole picture fits; center; black pad.
/// [padAlpha] defaults to 255 (opaque) for final program/export canvas.
/// Multi-track stack uses padAlpha 0 so pads do not cover lower tracks.
/// Does not stretch or crop.
FittedProgramRgba fitProgramRgbaIntoOutput({
  required int sourceWidth,
  required int sourceHeight,
  required Uint8List sourceRgba,
  required int outputWidth,
  required int outputHeight,
  int padAlpha = 255,
}) {
  if (sourceWidth < 1 ||
      sourceHeight < 1 ||
      outputWidth < 1 ||
      outputHeight < 1) {
    throw ArgumentError('sizes must be positive');
  }
  if (sourceRgba.length != sourceWidth * sourceHeight * 4) {
    throw ArgumentError('sourceRgba length mismatch');
  }
  final scale = math.min(
    outputWidth / sourceWidth,
    outputHeight / sourceHeight,
  );
  final fittedW = math.max(1, (sourceWidth * scale).floor());
  final fittedH = math.max(1, (sourceHeight * scale).floor());
  final offX = (outputWidth - fittedW) ~/ 2;
  final offY = (outputHeight - fittedH) ~/ 2;
  final out = Uint8List(outputWidth * outputHeight * 4);
  for (var y = 0; y < outputHeight; y++) {
    for (var x = 0; x < outputWidth; x++) {
      final di = (y * outputWidth + x) * 4;
      final lx = x - offX;
      final ly = y - offY;
      if (lx < 0 || ly < 0 || lx >= fittedW || ly >= fittedH) {
        out[di] = 0;
        out[di + 1] = 0;
        out[di + 2] = 0;
        out[di + 3] = padAlpha.clamp(0, 255);
        continue;
      }
      final sx = lx * sourceWidth ~/ fittedW;
      final sy = ly * sourceHeight ~/ fittedH;
      final si = (sy * sourceWidth + sx) * 4;
      out[di] = sourceRgba[si];
      out[di + 1] = sourceRgba[si + 1];
      out[di + 2] = sourceRgba[si + 2];
      out[di + 3] = sourceRgba[si + 3];
    }
  }
  return FittedProgramRgba(width: outputWidth, height: outputHeight, rgba: out);
}

final class ExportPostComposePlan {
  const ExportPostComposePlan({
    required this.outputWidth,
    required this.outputHeight,
    required this.outputFps,
    required this.outputFrameCount,
    required this.needsSizeRemap,
    required this.needsFrameRateRemap,
    required this.sequenceFps,
  });

  final int outputWidth;
  final int outputHeight;
  final ExportRational outputFps;
  final int outputFrameCount;
  final bool needsSizeRemap;
  final bool needsFrameRateRemap;

  /// Sequence delivery rate for [deliveryFrameIndexForOutputFrame] (design 3.10).
  final ExportRational sequenceFps;

  bool get needsRemap => needsSizeRemap || needsFrameRateRemap;
}

/// Resolve post-compose export size/fps from canvas + sequence + selection.
ExportPostComposePlan resolveExportPostCompose({
  required int canvasWidth,
  required int canvasHeight,
  required ExportRational sequenceFps,
  required int sequenceFrameCount,
  required ExportOutputSelection selection,
}) {
  final size = selection.resolveOutputSize();
  final outW = size?.$1 ?? canvasWidth;
  final outH = size?.$2 ?? canvasHeight;
  final outFps = selection.resolveFrameRate(sequenceFps);
  final sameFps = outFps == sequenceFps;
  final outCount = sameFps
      ? sequenceFrameCount
      : outputFrameCountKeepingDuration(
          sequenceFrameCount: sequenceFrameCount,
          sequenceFps: sequenceFps,
          outputFps: outFps,
        );
  return ExportPostComposePlan(
    outputWidth: outW,
    outputHeight: outH,
    outputFps: outFps,
    outputFrameCount: outCount,
    needsSizeRemap: outW != canvasWidth || outH != canvasHeight,
    needsFrameRateRemap: !sameFps,
    sequenceFps: sequenceFps,
  );
}

/// H.264 level_idc for frame size, or null if beyond Level 6.2 MaxFS (139264).
/// 4.0=40 MaxFS 8192; 5.0=50 MaxFS 22080; 5.1=51 MaxFS 36864; 6.2=62 MaxFS 139264.
int? h264LevelIdcForFrameSize(int width, int height) {
  if (width < 1 || height < 1) {
    throw ArgumentError('sizes must be positive');
  }
  final mb = ((width + 15) ~/ 16) * ((height + 15) ~/ 16);
  if (mb <= 8192) return 40; // 4.0 / 4.1
  if (mb <= 22080) return 50; // 5.0
  if (mb <= 36864) return 51; // 5.1 / 5.2
  if (mb <= 139264) return 62; // 6.2
  return null;
}

/// FFmpeg vf for post-compose size remap (proportional + opaque black pad).
String exportPostComposeSizeFilter(int outputWidth, int outputHeight) =>
    'scale=$outputWidth:$outputHeight:force_original_aspect_ratio=decrease,'
    'pad=$outputWidth:$outputHeight:(ow-iw)/2:(oh-ih)/2:black,setsar=1';
