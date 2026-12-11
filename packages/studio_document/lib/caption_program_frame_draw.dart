import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'caption_delivery_frame.dart';
import 'caption_motion.dart';
import 'dynamic_captions.dart';
import 'program_compositor_contract.dart';
import 'program_frame_pixels.dart';
import 'time.dart';

/// One rasterized glyph coverage mask ready to composite into a program frame.
final class CaptionGlyphCoverage {
  const CaptionGlyphCoverage({
    required this.coverage,
    required this.width,
    required this.height,
    required this.originX,
    required this.originY,
    required this.fillR,
    required this.fillG,
    required this.fillB,
  });

  final Uint8List coverage;
  final int width;
  final int height;
  final int originX;
  final int originY;
  final int fillR;
  final int fillG;
  final int fillB;
}

/// Caption entry for compositor-side draw (rational timeline range + motion).
final class CaptionProgramDrawEntry {
  const CaptionProgramDrawEntry({
    required this.id,
    required this.start,
    required this.end,
    required this.text,
    required this.motion,
  });

  final String id;
  final Q start;
  final Q end;
  final String text;
  final CaptionMotionSpec motion;
}

/// Injected shaper/raster step. Must layout against [canvas] full engineering
/// size — never a monitor downscale. Returns null to skip drawing that cue.
typedef CaptionCoverageForCaption = CaptionGlyphCoverage? Function({
  required String captionId,
  required String text,
  required CaptionCanvas canvas,
  required CaptionMotionFrame motion,
});

/// Composite a coverage mask into [frame] (premultiplied-style over black/opaque).
ProgramFramePixels blitGlyphCoverageIntoProgramFrame(
  ProgramFramePixels frame, {
  required Uint8List coverage,
  required int coverageWidth,
  required int coverageHeight,
  required int destX,
  required int destY,
  required int fillR,
  required int fillG,
  required int fillB,
  required int opacityPermille,
}) {
  if (coverageWidth < 1 || coverageHeight < 1) {
    throw ArgumentError('coverage size must be positive');
  }
  if (coverage.length < coverageWidth * coverageHeight) {
    throw ArgumentError('coverage buffer too short');
  }
  if (opacityPermille < 0 || opacityPermille > 1000) {
    throw ArgumentError('opacityPermille out of range');
  }
  final out = Uint8List.fromList(frame.rgba);
  final op = opacityPermille;
  for (var y = 0; y < coverageHeight; y++) {
    final py = destY + y;
    if (py < 0 || py >= frame.height) continue;
    for (var x = 0; x < coverageWidth; x++) {
      final px = destX + x;
      if (px < 0 || px >= frame.width) continue;
      final cov = coverage[y * coverageWidth + x];
      if (cov == 0) continue;
      final a = (cov * op) ~/ 1000;
      if (a == 0) continue;
      final di = (py * frame.width + px) * 4;
      final inv = 255 - a;
      out[di] = (fillR * a + out[di] * inv) ~/ 255;
      out[di + 1] = (fillG * a + out[di + 1] * inv) ~/ 255;
      out[di + 2] = (fillB * a + out[di + 2] * inv) ~/ 255;
      out[di + 3] = 255 - ((255 - out[di + 3]) * inv) ~/ 255;
    }
  }
  return ProgramFramePixels(
    frame: frame.frame,
    width: frame.width,
    height: frame.height,
    rgba: out,
  );
}

/// Draw hitting captions into an already-composed program frame at engineering
/// canvas size, sampling the same [CaptionMotionSampler] for motion.
///
/// Refuses when [base] size ≠ engineering canvas (monitor downscale must not
/// re-layout). Coverage comes from [coverageForCaption] (e.g. studio_text_shaper);
/// this function does not call Flutter overlays or libass.
ProgramFramePixels drawCaptionsOntoProgramFrame({
  required ProgramFramePixels base,
  required FrameRate sequenceFps,
  required int deliveryFrameIndex,
  required int engineeringCanvasWidth,
  required int engineeringCanvasHeight,
  required List<CaptionProgramDrawEntry> captions,
  required CaptionCoverageForCaption coverageForCaption,
  CaptionMotionSampler sampler = const CaptionMotionSampler(),
}) {
  if (base.width != engineeringCanvasWidth ||
      base.height != engineeringCanvasHeight) {
    throw const StudioException('S4_CAPTION_LAYOUT_NOT_FULL_CANVAS');
  }
  final canvas = CaptionCanvas(
    widthPx: engineeringCanvasWidth,
    heightPx: engineeringCanvasHeight,
  );
  var current = base;
  var drew = false;
  for (final cap in captions) {
    if (!captionCoversDeliveryFrame(
      captionStart: cap.start,
      captionEnd: cap.end,
      sequenceFps: sequenceFps,
      deliveryFrameIndex: deliveryFrameIndex,
    )) {
      continue;
    }
    final localUs = captionLocalTimeUs(
      captionStart: cap.start,
      sequenceFps: sequenceFps,
      deliveryFrameIndex: deliveryFrameIndex,
    );
    final durUs = captionDurationUs(
      captionStart: cap.start,
      captionEnd: cap.end,
    );
    final wordCaption = WordTimedCaption(
      id: cap.id,
      startMs: 0,
      endMs: durUs <= 0 ? 1 : (durUs + 999) ~/ 1000,
      text: cap.text,
    );
    final motion = sampler.sample(
      spec: cap.motion,
      caption: wordCaption,
      localTimeUs: localUs,
      captionDurationUs: durUs,
      canvas: canvas,
    );
    if (motion.window == 'before' || motion.window == 'after') {
      continue;
    }
    if (motion.opacityPermille <= 0) continue;
    final glyph = coverageForCaption(
      captionId: cap.id,
      text: cap.text,
      canvas: canvas,
      motion: motion,
    );
    if (glyph == null) {
      // Design 3.11 item 5: missing glyphs / failed coverage must not silently
      // drop a hitting caption. Fallback belongs in coverage admission; once
      // coverage returns null here, refuse honestly.
      throw const StudioException('S4_CAPTION_GLYPH_UNAVAILABLE');
    }
    current = blitGlyphCoverageIntoProgramFrame(
      current,
      coverage: glyph.coverage,
      coverageWidth: glyph.width,
      coverageHeight: glyph.height,
      destX: glyph.originX,
      destY: glyph.originY,
      fillR: glyph.fillR,
      fillG: glyph.fillG,
      fillB: glyph.fillB,
      opacityPermille: motion.opacityPermille,
    );
    drew = true;
  }
  if (!drew) return current;
  return ProgramFramePixels(
    frame: ProgramFrame(
      deliveryFrameIndex: base.frame.deliveryFrameIndex,
      effectEvaluationId: '${base.frame.effectEvaluationId}+caption',
    ),
    width: current.width,
    height: current.height,
    rgba: current.rgba,
  );
}
