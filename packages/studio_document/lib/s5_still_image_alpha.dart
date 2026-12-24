import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 's5_clip_mask.dart';
import 's5_video_track_stack.dart';

/// PEC G27: still-image self alpha admission and composition (bounded subset:
/// image asset, no transform2d / crop / colorBasic / transition / G26 mask).
/// Pure Dart, Web-safe: no platform IO, FFI or Flutter imports.

Never _refuse() => throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');

Map? _assetById(Map<String, dynamic> project, String assetId) {
  for (final a in project['assets'] as List) {
    if (a is Map && a['id'] == assetId) return a;
  }
  return null;
}

/// True when the sampled clip may take the G27 still-alpha path. PNG header
/// subset checks (colour type, bit depth, interlace, even size, opacity) are
/// performed by the SDK decoder; this predicate covers document-level facts.
bool stillImageAlphaEligible({
  required Map<String, dynamic> project,
  required String clipId,
  required String assetId,
  Map<String, double>? transform2d,
  Map<String, Map<String, double>>? rasterEffects,
  bool inTransitionWindow = false,
}) {
  final asset = _assetById(project, assetId);
  if (asset == null || asset['kind'] != 'image') return false;
  if (transform2d != null || rasterEffects != null || inTransitionWindow) {
    return false;
  }
  if (clipMaskSpec(project, clipId) != null) return false;
  return true;
}

void _check(Uint8List rgba, int width, int height) {
  if (width < 1 || height < 1 || rgba.length != width * height * 4) _refuse();
}

/// Expands 8-bit gray+alpha samples to straight RGBA (R = G = B = gray).
Uint8List expandStillGrayAlphaToRgba({
  required Uint8List ga,
  required int width,
  required int height,
}) {
  if (width < 1 || height < 1 || ga.length != width * height * 2) _refuse();
  final out = Uint8List(width * height * 4);
  for (var i = 0; i < width * height; i++) {
    final g = ga[i * 2];
    out[i * 4] = g;
    out[i * 4 + 1] = g;
    out[i * 4 + 2] = g;
    out[i * 4 + 3] = ga[i * 2 + 1];
  }
  return out;
}

/// Coverage frame: straight RGB kept, alpha = still alpha A; A == 0 clears RGB.
/// Clip opacity is not multiplied here (applied once during stacking).
Uint8List composeStillAlphaCoverageLayer({
  required Uint8List rgba,
  required int width,
  required int height,
}) {
  _check(rgba, width, height);
  final out = Uint8List.fromList(rgba);
  for (var i = 0; i < width * height; i++) {
    final o = i * 4;
    if (out[o + 3] == 0) {
      out[o] = 0;
      out[o + 1] = 0;
      out[o + 2] = 0;
    }
  }
  return out;
}

/// Black-composite frame: a_eff = (A / 255) * (opacityQ16 / 65536);
/// each channel encodeBt709(decodeBt709(v) * a_eff); alpha 255.
Uint8List composeStillAlphaBlackComposite({
  required Uint8List rgba,
  required int width,
  required int height,
  required int opacityQ16,
}) {
  _check(rgba, width, height);
  if (opacityQ16 < 0 || opacityQ16 > 65536) _refuse();
  final out = Uint8List(rgba.length);
  final opacity = opacityQ16 / 65536;
  for (var i = 0; i < width * height; i++) {
    final o = i * 4;
    final a = rgba[o + 3];
    out[o + 3] = 255;
    if (a == 255 && opacityQ16 == 65536) {
      out[o] = rgba[o];
      out[o + 1] = rgba[o + 1];
      out[o + 2] = rgba[o + 2];
      continue;
    }
    final aEff = (a / 255) * opacity;
    for (var ch = 0; ch < 3; ch++) {
      out[o + ch] = aEff == 0 ? 0 : encodeBt709(decodeBt709(rgba[o + ch]) * aEff);
    }
  }
  return out;
}

/// PEC G28: true when the sampled clip may take the joint "G27 still alpha x
/// G26 clip mask" path. Document-level facts only (image asset, no sampled
/// transform2d / crop / colorBasic, not in a transition window, and the clip
/// carries an admitted G26 mask). PNG header subset checks are done by the
/// SDK decoder. Does not change [stillImageAlphaEligible].
bool stillImageAlphaMaskEligible({
  required Map<String, dynamic> project,
  required String clipId,
  required String assetId,
  Map<String, double>? transform2d,
  Map<String, Map<String, double>>? rasterEffects,
  bool inTransitionWindow = false,
}) {
  final asset = _assetById(project, assetId);
  if (asset == null || asset['kind'] != 'image') return false;
  if (transform2d != null || rasterEffects != null || inTransitionWindow) {
    return false;
  }
  return clipMaskSpec(project, clipId) != null;
}

void _checkMask(
  Uint8List rgba,
  int width,
  int height,
  Uint8List maskGray,
  int maskWidth,
  int maskHeight,
) {
  _check(rgba, width, height);
  if (maskWidth < 1 ||
      maskHeight < 1 ||
      maskGray.length != maskWidth * maskHeight) {
    _refuse();
  }
}

/// Coverage frame: C' = round(A * m), straight RGB kept, C' == 0 clears RGB.
/// m = g / 255 (1 - g / 255 when [invert]). Opacity is applied once later.
Uint8List composeStillAlphaMaskCoverageLayer({
  required Uint8List rgba,
  required int width,
  required int height,
  required Uint8List maskGray,
  required int maskWidth,
  required int maskHeight,
  bool invert = false,
}) {
  _checkMask(rgba, width, height, maskGray, maskWidth, maskHeight);
  final out = Uint8List.fromList(rgba);
  if (maskWidth == width && maskHeight == height) {
    for (var i = 0; i < width * height; i++) {
      final o = i * 4;
      final g = maskGray[i];
      final c = invert
          ? (rgba[o + 3] * (255 - g) / 255).round()
          : (rgba[o + 3] * g / 255).round();
      out[o + 3] = c;
      if (c == 0) {
        out[o] = 0;
        out[o + 1] = 0;
        out[o + 2] = 0;
      }
    }
    return out;
  }
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final o = (y * width + x) * 4;
      final m = clipMaskCoverageScaledIdentityAt(
        maskGray,
        maskWidth,
        maskHeight,
        width,
        height,
        invert,
        x,
        y,
      );
      final c = (rgba[o + 3] * m).round().clamp(0, 255);
      out[o + 3] = c;
      if (c == 0) {
        out[o] = 0;
        out[o + 1] = 0;
        out[o + 2] = 0;
      }
    }
  }
  return out;
}

/// Black-composite frame: a_eff = (A / 255) * m * (opacityQ16 / 65536);
/// each channel encodeBt709(decodeBt709(v) * a_eff); alpha 255.
Uint8List composeStillAlphaMaskBlackComposite({
  required Uint8List rgba,
  required int width,
  required int height,
  required Uint8List maskGray,
  required int maskWidth,
  required int maskHeight,
  required int opacityQ16,
  bool invert = false,
}) {
  _checkMask(rgba, width, height, maskGray, maskWidth, maskHeight);
  if (opacityQ16 < 0 || opacityQ16 > 65536) _refuse();
  final out = Uint8List(rgba.length);
  final opacity = opacityQ16 / 65536;
  if (maskWidth == width && maskHeight == height) {
    for (var i = 0; i < width * height; i++) {
      final o = i * 4;
      final g = maskGray[i];
      final m = (invert ? 255 - g : g) / 255;
      final a = rgba[o + 3];
      out[o + 3] = 255;
      if (a == 255 && m == 1 && opacityQ16 == 65536) {
        out[o] = rgba[o];
        out[o + 1] = rgba[o + 1];
        out[o + 2] = rgba[o + 2];
        continue;
      }
      final aEff = (a / 255) * m * opacity;
      for (var ch = 0; ch < 3; ch++) {
        out[o + ch] =
            aEff == 0 ? 0 : encodeBt709(decodeBt709(rgba[o + ch]) * aEff);
      }
    }
    return out;
  }
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final o = (y * width + x) * 4;
      final m = clipMaskCoverageScaledIdentityAt(
        maskGray,
        maskWidth,
        maskHeight,
        width,
        height,
        invert,
        x,
        y,
      );
      final a = rgba[o + 3];
      out[o + 3] = 255;
      if (a == 255 && m == 1.0 && opacityQ16 == 65536) {
        out[o] = rgba[o];
        out[o + 1] = rgba[o + 1];
        out[o + 2] = rgba[o + 2];
        continue;
      }
      final aEff = (a / 255) * m * opacity;
      for (var ch = 0; ch < 3; ch++) {
        out[o + ch] =
            aEff == 0 ? 0 : encodeBt709(decodeBt709(rgba[o + ch]) * aEff);
      }
    }
  }
  return out;
}
