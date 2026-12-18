import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

/// PEC G26: exact decoder for 8-bit grayscale non-interlaced PNG clip masks.
/// Uses dart:io [ZLibCodec]; zero new third-party dependencies.
final class MaskGrayImage {
  MaskGrayImage(this.width, this.height, this.gray);

  final int width;
  final int height;

  /// Row-major grayscale samples, exactly `width * height` bytes.
  final Uint8List gray;
}

const _signature = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];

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

Never _unsupported() => throw const StudioException('MASK_MEDIA_UNSUPPORTED');

int _paeth(int a, int b, int c) {
  final p = a + b - c;
  final pa = (p - a).abs(), pb = (p - b).abs(), pc = (p - c).abs();
  if (pa <= pb && pa <= pc) return a;
  if (pb <= pc) return b;
  return c;
}

/// Decodes an 8-bit grayscale, non-interlaced PNG without `tRNS`.
/// Any other PNG variant, malformed chunk/CRC or corrupt IDAT fails closed
/// with `MASK_MEDIA_UNSUPPORTED`.
MaskGrayImage decodeMaskGrayPng(List<int> bytes) {
  final b = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
  if (b.length < 8 + 25 + 12) _unsupported();
  for (var i = 0; i < 8; i++) {
    if (b[i] != _signature[i]) _unsupported();
  }
  var o = 8;
  var seenIhdr = false, seenIdat = false, idatClosed = false, seenIend = false;
  var width = 0, height = 0;
  final idat = BytesBuilder(copy: false);
  while (o < b.length) {
    if (o + 12 > b.length) _unsupported();
    final len = _be32(b, o);
    if (len < 0 || len > b.length || o + 12 + len > b.length) _unsupported();
    final typeStart = o + 4;
    final dataStart = o + 8;
    final dataEnd = dataStart + len;
    for (var i = typeStart; i < dataStart; i++) {
      final c = b[i];
      final upper = c >= 0x41 && c <= 0x5a, lower = c >= 0x61 && c <= 0x7a;
      if (!upper && !lower) _unsupported();
    }
    // Reserved bit (3rd type byte) must be uppercase.
    if (b[typeStart + 2] >= 0x61) _unsupported();
    final type = String.fromCharCodes(b.sublist(typeStart, dataStart));
    if (_crc32(b, typeStart, dataEnd) != _be32(b, dataEnd)) _unsupported();
    if (!seenIhdr && type != 'IHDR') _unsupported();
    switch (type) {
      case 'IHDR':
        if (seenIhdr || len != 13) _unsupported();
        seenIhdr = true;
        width = _be32(b, dataStart);
        height = _be32(b, dataStart + 4);
        final bitDepth = b[dataStart + 8];
        final colorType = b[dataStart + 9];
        final compression = b[dataStart + 10];
        final filter = b[dataStart + 11];
        final interlace = b[dataStart + 12];
        if (width < 1 ||
            height < 1 ||
            width > 8192 ||
            height > 8192 ||
            bitDepth != 8 ||
            colorType != 0 ||
            compression != 0 ||
            filter != 0 ||
            interlace != 0) {
          _unsupported();
        }
      case 'IDAT':
        if (idatClosed) _unsupported();
        seenIdat = true;
        idat.add(Uint8List.sublistView(b, dataStart, dataEnd));
      case 'IEND':
        if (len != 0 || !seenIdat) _unsupported();
        seenIend = true;
      case 'tRNS':
        _unsupported();
      default:
        // Unknown critical chunks are not decodable; ancillary chunks
        // (e.g. gAMA) are ignored: coverage = sample / 255, no gamma.
        if (b[typeStart] >= 0x41 && b[typeStart] <= 0x5a) _unsupported();
    }
    if (seenIdat && type != 'IDAT') idatClosed = true;
    o = dataEnd + 4;
    if (seenIend) break;
  }
  if (!seenIend || o != b.length) _unsupported();

  final stride = width + 1;
  final expected = stride * height;
  final Uint8List raw;
  try {
    raw = Uint8List.fromList(ZLibCodec().decode(idat.toBytes()));
  } catch (_) {
    _unsupported();
  }
  if (raw.length != expected) _unsupported();
  final gray = Uint8List(width * height);
  for (var y = 0; y < height; y++) {
    final f = raw[y * stride];
    if (f > 4) _unsupported();
    final rowIn = y * stride + 1;
    final rowOut = y * width;
    final prevOut = rowOut - width;
    for (var x = 0; x < width; x++) {
      final v = raw[rowIn + x];
      final a = x > 0 ? gray[rowOut + x - 1] : 0;
      final up = y > 0 ? gray[prevOut + x] : 0;
      final c = (x > 0 && y > 0) ? gray[prevOut + x - 1] : 0;
      final recon = switch (f) {
        0 => v,
        1 => v + a,
        2 => v + up,
        3 => v + ((a + up) >> 1),
        _ => v + _paeth(a, up, c),
      };
      gray[rowOut + x] = recon & 0xff;
    }
  }
  return MaskGrayImage(width, height, gray);
}
