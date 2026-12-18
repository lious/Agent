import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

/// PEC G27: bounded decoder for 8-bit non-interlaced RGBA (colour type 6) and
/// grayscale+alpha (colour type 4) still-image PNGs with even dimensions.
/// Uses dart:io [ZLibCodec]; zero new third-party dependencies.
///
/// PEC G29 extends the subset with:
/// - indexed-colour PNGs (colour type 3, bit depth 1 / 2 / 4 / 8, PLTE with
///   optional tRNS; indices not covered by tRNS are opaque);
/// - 16-bit RGBA (colour type 6) and grayscale+alpha (colour type 4) PNGs,
///   each sample reduced by min(255, (v16 + 128) >> 8).
/// Both are returned as the same 8-bit straight RGBA [StillRgbaImage].
///
/// Classification:
/// - not a PNG, or header outside the subset (other colour type / bit depth,
///   interlaced, odd size, out-of-range size, APNG `acTL`) -> `null`
///   (caller keeps the native frame, no new refusal);
/// - header inside the subset but CRC / chunk structure / IDAT corrupt ->
///   `UNSUPPORTED_EDIT_TECHNIQUE` (fail closed on preview and export).
final class StillRgbaImage {
  StillRgbaImage(this.width, this.height, this.rgba, this.hasTransparency);

  final int width;
  final int height;

  /// Row-major straight (non-premultiplied) RGBA, `width * height * 4` bytes.
  /// Grayscale+alpha is expanded as R = G = B = gray.
  final Uint8List rgba;

  /// True when at least one pixel has alpha < 255.
  final bool hasTransparency;
}

const _signature = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];
const _maxDim = 8192;

final List<int> _crcTable = List<int>.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = (c & 1) != 0 ? 0xedb88320 ^ (c >> 1) : c >> 1;
  }
  return c;
});

int _crc32(Uint8List b, int start, int end) {
  var c = 0xffffffff;
  for (var i = start; i < end; i++) {
    c = _crcTable[(c ^ b[i]) & 0xff] ^ (c >> 8);
  }
  return (c ^ 0xffffffff) & 0xffffffff;
}

int _be32(Uint8List b, int o) =>
    (b[o] << 24) | (b[o + 1] << 16) | (b[o + 2] << 8) | b[o + 3];

Never _corrupt() => throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');

int _paeth(int a, int b, int c) {
  final p = a + b - c;
  final pa = (p - a).abs(), pb = (p - b).abs(), pc = (p - c).abs();
  if (pa <= pb && pa <= pc) return a;
  if (pb <= pc) return b;
  return c;
}

/// Cheap header probe: true when the PNG signature and IHDR put the file
/// inside the G27 v1 subset (8-bit, colour type 6 or 4, compression 0,
/// filter 0, non-interlaced, even width/height within 1..8192).
bool isStillAlphaPngSubsetHeader(List<int> bytes) {
  final b = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
  if (b.length < 8 + 25) return false;
  for (var i = 0; i < 8; i++) {
    if (b[i] != _signature[i]) return false;
  }
  if (_be32(b, 8) != 13) return false;
  if (b[12] != 0x49 || b[13] != 0x48 || b[14] != 0x44 || b[15] != 0x52) {
    return false;
  }
  final width = _be32(b, 16);
  final height = _be32(b, 20);
  final bitDepth = b[24];
  final colorType = b[25];
  final compression = b[26];
  final filter = b[27];
  final interlace = b[28];
  if (width < 1 || height < 1 || width > _maxDim || height > _maxDim) {
    return false;
  }
  if (width.isOdd || height.isOdd) return false;
  final g27 = bitDepth == 8 && (colorType == 6 || colorType == 4);
  // G29: indexed colour (1/2/4/8-bit) and 16-bit RGBA / gray+alpha.
  final g29Palette =
      colorType == 3 &&
      (bitDepth == 1 || bitDepth == 2 || bitDepth == 4 || bitDepth == 8);
  final g29Sixteen = bitDepth == 16 && (colorType == 6 || colorType == 4);
  if (!g27 && !g29Palette && !g29Sixteen) return false;
  if (compression != 0 || filter != 0 || interlace != 0) return false;
  return true;
}

/// Decodes a subset PNG. Returns `null` when the file is outside the subset
/// (including APNG). Throws `UNSUPPORTED_EDIT_TECHNIQUE` when the header is
/// inside the subset but the file is corrupt.
StillRgbaImage? decodeStillAlphaPng(List<int> bytes) {
  if (!isStillAlphaPngSubsetHeader(bytes)) return null;
  final b = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
  var o = 8;
  var seenIhdr = false, seenIdat = false, idatClosed = false, seenIend = false;
  var width = 0, height = 0, colorType = 6, bitDepth = 8;
  Uint8List? plte;
  Uint8List? trns;
  var seenPlte = false, seenTrns = false;
  final idat = BytesBuilder(copy: false);
  while (o < b.length) {
    if (o + 12 > b.length) _corrupt();
    final len = _be32(b, o);
    if (len > b.length || o + 12 + len > b.length) _corrupt();
    final typeStart = o + 4;
    final dataStart = o + 8;
    final dataEnd = dataStart + len;
    for (var i = typeStart; i < dataStart; i++) {
      final c = b[i];
      final upper = c >= 0x41 && c <= 0x5a, lower = c >= 0x61 && c <= 0x7a;
      if (!upper && !lower) _corrupt();
    }
    if (b[typeStart + 2] >= 0x61) _corrupt();
    final type = String.fromCharCodes(b.sublist(typeStart, dataStart));
    if (_crc32(b, typeStart, dataEnd) != _be32(b, dataEnd)) _corrupt();
    if (!seenIhdr && type != 'IHDR') _corrupt();
    switch (type) {
      case 'IHDR':
        if (seenIhdr || len != 13) _corrupt();
        seenIhdr = true;
        width = _be32(b, dataStart);
        height = _be32(b, dataStart + 4);
        colorType = b[dataStart + 9];
        bitDepth = b[dataStart + 8];
      case 'IDAT':
        if (idatClosed) _corrupt();
        seenIdat = true;
        idat.add(Uint8List.sublistView(b, dataStart, dataEnd));
      case 'IEND':
        if (len != 0 || !seenIdat) _corrupt();
        seenIend = true;
      case 'acTL':
      case 'fcTL':
      case 'fdAT':
        // Animated PNG is outside the G27 still subset: keep native frame.
        return null;
      case 'tRNS':
        if (colorType == 3) {
          // G29: palette tRNS must follow PLTE, precede IDAT, be unique.
          if (!seenPlte || seenTrns || seenIdat) _corrupt();
          seenTrns = true;
          trns = Uint8List.sublistView(b, dataStart, dataEnd);
        } else {
          // tRNS is not permitted for colour types 4 / 6.
          _corrupt();
        }
      case 'PLTE':
        if (seenIdat) _corrupt();
        if (colorType == 3) {
          if (seenPlte) _corrupt();
          seenPlte = true;
          plte = Uint8List.sublistView(b, dataStart, dataEnd);
        }
      default:
        if (b[typeStart] >= 0x41 && b[typeStart] <= 0x5a) _corrupt();
    }
    if (seenIdat && type != 'IDAT') idatClosed = true;
    o = dataEnd + 4;
    if (seenIend) break;
  }
  if (!seenIend || o != b.length) _corrupt();

  final palette = colorType == 3;
  final sixteen = bitDepth == 16;
  var paletteCount = 0;
  if (palette) {
    if (!seenPlte || plte == null) _corrupt();
    if (plte.length % 3 != 0) _corrupt();
    paletteCount = plte.length ~/ 3;
    if (paletteCount < 1 || paletteCount > 256) _corrupt();
    if (paletteCount > (1 << bitDepth)) _corrupt();
    if (trns != null && trns.length > paletteCount) _corrupt();
  }
  final channels = colorType == 6 ? 4 : (colorType == 4 ? 2 : 1);
  final int rowBytes;
  final int bpp;
  if (palette) {
    rowBytes = (width * bitDepth + 7) ~/ 8;
    bpp = 1;
  } else if (sixteen) {
    bpp = channels * 2;
    rowBytes = width * bpp;
  } else {
    bpp = channels;
    rowBytes = width * channels;
  }
  final stride = rowBytes + 1;
  final expected = stride * height;
  final Uint8List raw;
  try {
    raw = Uint8List.fromList(ZLibCodec().decode(idat.toBytes()));
  } catch (_) {
    _corrupt();
  }
  if (raw.length != expected) _corrupt();

  final samples = Uint8List(rowBytes * height);
  for (var y = 0; y < height; y++) {
    final f = raw[y * stride];
    if (f > 4) _corrupt();
    final rowIn = y * stride + 1;
    final rowOut = y * rowBytes;
    final prevOut = rowOut - rowBytes;
    for (var x = 0; x < rowBytes; x++) {
      final v = raw[rowIn + x];
      final a = x >= bpp ? samples[rowOut + x - bpp] : 0;
      final up = y > 0 ? samples[prevOut + x] : 0;
      final c = (x >= bpp && y > 0) ? samples[prevOut + x - bpp] : 0;
      final recon = switch (f) {
        0 => v,
        1 => v + a,
        2 => v + up,
        3 => v + ((a + up) >> 1),
        _ => v + _paeth(a, up, c),
      };
      samples[rowOut + x] = recon & 0xff;
    }
  }

  final n = width * height;
  final rgba = Uint8List(n * 4);
  var transparent = false;
  if (palette) {
    final pal = plte!;
    final alpha = trns;
    final mask = (1 << bitDepth) - 1;
    final perByte = 8 ~/ bitDepth;
    for (var y = 0; y < height; y++) {
      final row = y * rowBytes;
      for (var x = 0; x < width; x++) {
        final byte = samples[row + x ~/ perByte];
        final shift = 8 - bitDepth * ((x % perByte) + 1);
        final index = (byte >> shift) & mask;
        if (index >= paletteCount) _corrupt();
        final o = (y * width + x) * 4;
        rgba[o] = pal[index * 3];
        rgba[o + 1] = pal[index * 3 + 1];
        rgba[o + 2] = pal[index * 3 + 2];
        final al = (alpha != null && index < alpha.length) ? alpha[index] : 255;
        rgba[o + 3] = al;
        if (al != 255) transparent = true;
      }
    }
  } else if (sixteen) {
    int d(int o) {
      final v16 = (samples[o] << 8) | samples[o + 1];
      final v = (v16 + 128) >> 8;
      return v > 255 ? 255 : v;
    }

    if (channels == 4) {
      for (var i = 0; i < n; i++) {
        final s = i * 8;
        rgba[i * 4] = d(s);
        rgba[i * 4 + 1] = d(s + 2);
        rgba[i * 4 + 2] = d(s + 4);
        final al = d(s + 6);
        rgba[i * 4 + 3] = al;
        if (al != 255) transparent = true;
      }
    } else {
      for (var i = 0; i < n; i++) {
        final s = i * 4;
        final g = d(s);
        final al = d(s + 2);
        rgba[i * 4] = g;
        rgba[i * 4 + 1] = g;
        rgba[i * 4 + 2] = g;
        rgba[i * 4 + 3] = al;
        if (al != 255) transparent = true;
      }
    }
  } else if (channels == 4) {
    rgba.setAll(0, samples);
    for (var i = 0; i < n; i++) {
      if (samples[i * 4 + 3] != 255) {
        transparent = true;
        break;
      }
    }
  } else {
    for (var i = 0; i < n; i++) {
      final g = samples[i * 2];
      final al = samples[i * 2 + 1];
      rgba[i * 4] = g;
      rgba[i * 4 + 1] = g;
      rgba[i * 4 + 2] = g;
      rgba[i * 4 + 3] = al;
      if (al != 255) transparent = true;
    }
  }
  return StillRgbaImage(width, height, rgba, transparent);
}
