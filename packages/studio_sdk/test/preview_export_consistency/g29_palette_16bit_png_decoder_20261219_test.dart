// ignore_for_file: prefer_interpolation_to_compose_strings

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_sdk/s5_still_rgba_png_decoder.dart';
import 'package:test/test.dart';

/// PEC G29 decoder unit tests U1-U8: indexed-colour (colour type 3, bit depth
/// 1 / 2 / 4 / 8, PLTE + tRNS) and 16-bit RGBA / gray+alpha (colour type 6 / 4)
/// still PNGs decoded to 8-bit straight RGBA by decodeStillAlphaPng.

final List<int> _crcTable = List<int>.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = (c & 1) != 0 ? 0xedb88320 ^ (c >> 1) : c >> 1;
  }
  return c;
});

int _crc32(List<int> bytes) {
  var c = 0xffffffff;
  for (final b in bytes) {
    c = _crcTable[(c ^ b) & 0xff] ^ (c >> 8);
  }
  return (c ^ 0xffffffff) & 0xffffffff;
}

void _u32(BytesBuilder b, int v) =>
    b.add([(v >> 24) & 0xff, (v >> 16) & 0xff, (v >> 8) & 0xff, v & 0xff]);

int _paeth(int a, int b, int c) {
  final p = a + b - c;
  final pa = (p - a).abs(), pb = (p - b).abs(), pc = (p - c).abs();
  if (pa <= pb && pa <= pc) return a;
  if (pb <= pc) return b;
  return c;
}

/// Generic fixture PNG writer. [rows] are the unfiltered scanline bytes
/// (row-major, packed for bit depth < 8, big-endian for 16-bit).
Uint8List pngOf(
  int w,
  int h,
  int bitDepth,
  int colorType,
  List<int> rows, {
  required int bpp,
  List<(String, List<int>)> chunks = const [],
  int interlace = 0,
  int Function(int y)? filter,
  int? badFilter,
  String? corruptCrcOf,
  bool corruptIdatData = false,
}) {
  final rowBytes = rows.length ~/ h;
  final raw = BytesBuilder();
  var prev = List<int>.filled(rowBytes, 0);
  for (var y = 0; y < h; y++) {
    final row = rows.sublist(y * rowBytes, (y + 1) * rowBytes);
    final f = filter == null ? y % 5 : filter(y);
    raw.addByte(badFilter != null && y == 0 ? badFilter : f);
    for (var x = 0; x < rowBytes; x++) {
      final a = x >= bpp ? row[x - bpp] : 0;
      final b = prev[x];
      final c = x >= bpp ? prev[x - bpp] : 0;
      final v = switch (f) {
        0 => row[x],
        1 => row[x] - a,
        2 => row[x] - b,
        3 => row[x] - ((a + b) >> 1),
        _ => row[x] - _paeth(a, b, c),
      };
      raw.addByte(v & 0xff);
    }
    prev = row;
  }
  final out = BytesBuilder();
  void chunk(String type, List<int> data, {bool badCrc = false}) {
    _u32(out, data.length);
    final td = [...ascii.encode(type), ...data];
    out.add(td);
    _u32(out, _crc32(td) ^ (badCrc ? 1 : 0));
  }

  out.add([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
  final ihdr = BytesBuilder();
  _u32(ihdr, w);
  _u32(ihdr, h);
  ihdr.add([bitDepth, colorType, 0, 0, interlace]);
  chunk('IHDR', ihdr.toBytes());
  for (final c in chunks) {
    chunk(c.$1, c.$2, badCrc: corruptCrcOf == c.$1);
  }
  var z = Uint8List.fromList(ZLibCodec().encode(raw.toBytes()));
  if (corruptIdatData) {
    z = Uint8List.fromList(z);
    for (var i = 2; i < z.length - 4; i++) {
      z[i] ^= 0xff;
    }
  }
  chunk('IDAT', z, badCrc: corruptCrcOf == 'IDAT');
  chunk('IEND', const []);
  return out.toBytes();
}

/// Packs palette [indices] (w*h) at [bitDepth] high-bits-first.
List<int> packIndices(int w, int h, int bitDepth, List<int> indices) {
  final rowBytes = (w * bitDepth + 7) ~/ 8;
  final out = List<int>.filled(rowBytes * h, 0);
  final perByte = 8 ~/ bitDepth;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final slot = x % perByte;
      final shift = 8 - bitDepth * (slot + 1);
      out[y * rowBytes + x ~/ perByte] |=
          (indices[y * w + x] & ((1 << bitDepth) - 1)) << shift;
    }
  }
  return out;
}

/// Big-endian bytes of 16-bit [samples].
List<int> be16(List<int> samples) => [
  for (final v in samples) ...[(v >> 8) & 0xff, v & 0xff],
];

int down16(int v) {
  final r = (v + 128) >> 8;
  return r > 255 ? 255 : r;
}

const _pal = <int>[
  230, 40, 60, // 0
  20, 180, 90, // 1
  30, 60, 220, // 2
  250, 250, 10, // 3
];

List<int> _idxGrid(int w, int h, int mod) => [
  for (var y = 0; y < h; y++)
    for (var x = 0; x < w; x++) (x ~/ 3 + y ~/ 2) % mod,
];

Matcher get unsup => throwsA(isA<StudioException>()
    .having((e) => e.code, 'code', 'UNSUPPORTED_EDIT_TECHNIQUE'));

void main() {
  const w = 16, h = 8;

  group('PEC G29 decoder', () {
    test('U1: palette bit depth 1/2/4/8 + tRNS -> PLTE colour + tRNS alpha; uncovered index alpha 255; all 5 filters agree', () {
      for (final bd in [1, 2, 4, 8]) {
        final mod = bd == 1 ? 2 : 4;
        final idx = _idxGrid(w, h, mod);
        // bit depth 1 allows at most 2 PLTE entries.
        final pal = bd == 1 ? _pal.sublist(0, 6) : _pal;
        final trns = [0, 128]; // uncovered indices -> 255
        final ref = <List<int>>[];
        for (var f = 0; f < 5; f++) {
          final png = pngOf(w, h, bd, 3, packIndices(w, h, bd, idx),
              bpp: 1,
              chunks: [('PLTE', pal), ('tRNS', trns)],
              filter: (_) => f);
          expect(isStillAlphaPngSubsetHeader(png), isTrue, reason: 'bd ' + bd.toString());
          final img = decodeStillAlphaPng(png);
          expect(img, isNotNull, reason: 'bd ' + bd.toString() + ' f ' + f.toString());
          expect(img!.width, w);
          expect(img.height, h);
          expect(img.rgba.length, w * h * 4);
          for (var i = 0; i < w * h; i++) {
            final k = idx[i];
            final a = k < trns.length ? trns[k] : 255;
            expect(img.rgba.sublist(i * 4, i * 4 + 4),
                [pal[k * 3], pal[k * 3 + 1], pal[k * 3 + 2], a],
                reason: 'bd ' + bd.toString() + ' f ' + f.toString() + ' i ' + i.toString());
          }
          expect(img.hasTransparency, isTrue);
          ref.add(img.rgba);
        }
        for (final r in ref) {
          expect(r, ref.first);
        }
      }
      // Default (mixed per-row) filters, palette with tRNS covering all
      // indices, opaque only when alpha 255 everywhere: hasTransparency false.
      final idx = _idxGrid(w, h, 4);
      final op = decodeStillAlphaPng(pngOf(w, h, 8, 3, idx,
          bpp: 1, chunks: [('PLTE', _pal), ('tRNS', [255, 255, 255, 255])]))!;
      expect(op.hasTransparency, isFalse);
    });

    test('U2: palette boundaries: tRNS length 0 / absent -> opaque; tRNS length == paletteCount -> ok', () {
      final idx = _idxGrid(w, h, 4);
      for (final chunks in <List<(String, List<int>)>>[
        [('PLTE', _pal)],
        [('PLTE', _pal), ('tRNS', <int>[])],
      ]) {
        final img = decodeStillAlphaPng(pngOf(w, h, 8, 3, idx, bpp: 1, chunks: chunks))!;
        expect(img.hasTransparency, isFalse);
        for (var i = 0; i < w * h; i++) {
          expect(img.rgba[i * 4 + 3], 255);
        }
      }
      final full = decodeStillAlphaPng(pngOf(w, h, 8, 3, idx,
          bpp: 1, chunks: [('PLTE', _pal), ('tRNS', [255, 0, 64, 255])]))!;
      expect(full.hasTransparency, isTrue);
      for (var i = 0; i < w * h; i++) {
        expect(full.rgba[i * 4 + 3], [255, 0, 64, 255][idx[i]]);
      }
    });

    test('U3: corrupt palette PNGs (header in subset) throw UNSUPPORTED_EDIT_TECHNIQUE', () {
      final idx = _idxGrid(w, h, 4);
      final packed = packIndices(w, h, 2, idx);
      Uint8List p(List<(String, List<int>)> chunks,
              {List<int>? rows, int bd = 2, String? crc, bool idat = false}) =>
          pngOf(w, h, bd, 3, rows ?? packed, bpp: 1, chunks: chunks,
              corruptCrcOf: crc, corruptIdatData: idat);
      final bad = <String, Uint8List>{
        'missing PLTE': p([('tRNS', [0, 255])]),
        'PLTE not multiple of 3': p([('PLTE', [1, 2, 3, 4])]),
        'paletteCount > 2^bitDepth': p([('PLTE', [..._pal, 1, 2, 3])], bd: 2),
        'empty PLTE': p([('PLTE', <int>[])]),
        'tRNS longer than palette': p([('PLTE', _pal), ('tRNS', [0, 1, 2, 3, 4])]),
        'tRNS before PLTE': p([('tRNS', [0, 255]), ('PLTE', _pal)]),
        'duplicate PLTE': p([('PLTE', _pal), ('PLTE', _pal)]),
        'duplicate tRNS': p([('PLTE', _pal), ('tRNS', [0]), ('tRNS', [0])]),
        'index out of palette': p([('PLTE', [230, 40, 60, 20, 180, 90])],
            rows: packIndices(w, h, 2, _idxGrid(w, h, 4))),
        'PLTE CRC': p([('PLTE', _pal), ('tRNS', [0])], crc: 'PLTE'),
        'tRNS CRC': p([('PLTE', _pal), ('tRNS', [0])], crc: 'tRNS'),
        'IDAT CRC': p([('PLTE', _pal), ('tRNS', [0])], crc: 'IDAT'),
        'IDAT inflate failure': p([('PLTE', _pal), ('tRNS', [0])], idat: true),
      };
      bad.forEach((name, png) {
        expect(isStillAlphaPngSubsetHeader(png), isTrue, reason: name + ' header');
        expect(() => decodeStillAlphaPng(png), unsup, reason: name);
      });
    });

    test('U4: 16-bit colour type 6 and 4 -> min(255, (v16 + 128) >> 8); GA expanded; big-endian; filters agree', () {
      const vals = [0x0000, 0x007f, 0x0080, 0x00ff, 0x0100, 0x0180, 0x7f80, 0xff7f, 0xffff, 0xff80, 0xff7e];
      expect(vals.map(down16).toList(), [0, 0, 1, 1, 1, 2, 128, 255, 255, 255, 255]);
      // RGBA16
      final rgba16 = <int>[
        for (var y = 0; y < h; y++)
          for (var x = 0; x < w; x++) ...[
            vals[(x + y) % vals.length],
            vals[(x * 3 + 1) % vals.length],
            vals[(x + 2 * y + 5) % vals.length],
            x < w ~/ 2 ? vals[x % 4] : 0xffff,
          ],
      ];
      List<int>? first;
      for (var f = 0; f < 5; f++) {
        final png = pngOf(w, h, 16, 6, be16(rgba16), bpp: 8, filter: (_) => f);
        expect(isStillAlphaPngSubsetHeader(png), isTrue);
        final img = decodeStillAlphaPng(png);
        expect(img, isNotNull, reason: 'rgba16 f ' + f.toString());
        expect(img!.rgba.length, w * h * 4);
        for (var i = 0; i < w * h * 4; i++) {
          expect(img.rgba[i], down16(rgba16[i]), reason: 'rgba16 i ' + i.toString());
        }
        expect(img.hasTransparency, isTrue);
        first ??= img.rgba;
        expect(img.rgba, first);
      }
      // GA16
      final ga16 = <int>[
        for (var y = 0; y < h; y++)
          for (var x = 0; x < w; x++) ...[
            vals[(x * 2 + y) % vals.length],
            x < w ~/ 2 ? 0x0000 : 0x8080,
          ],
      ];
      for (var f = 0; f < 5; f++) {
        final img = decodeStillAlphaPng(
            pngOf(w, h, 16, 4, be16(ga16), bpp: 4, filter: (_) => f));
        expect(img, isNotNull, reason: 'ga16 f ' + f.toString());
        for (var i = 0; i < w * h; i++) {
          final g = down16(ga16[i * 2]);
          expect(img!.rgba.sublist(i * 4, i * 4 + 4), [g, g, g, down16(ga16[i * 2 + 1])]);
        }
        expect(img!.hasTransparency, isTrue);
      }
      // Fully opaque 16-bit alpha that rounds to 255 -> hasTransparency false.
      final opaque = <int>[
        for (var i = 0; i < w * h; i++) ...[0x1234, 0x5678, 0x9abc, 0xff80],
      ];
      expect(decodeStillAlphaPng(pngOf(w, h, 16, 6, be16(opaque), bpp: 8))!.hasTransparency,
          isFalse);
    });

    test('U5: corrupt 16-bit PNGs throw UNSUPPORTED_EDIT_TECHNIQUE', () {
      final s = <int>[for (var i = 0; i < w * h * 4; i++) (i * 977) & 0xffff];
      final ok = pngOf(w, h, 16, 6, be16(s), bpp: 8);
      expect(decodeStillAlphaPng(ok), isNotNull);
      final bad = <String, Uint8List>{
        'IDAT CRC': pngOf(w, h, 16, 6, be16(s), bpp: 8, corruptCrcOf: 'IDAT'),
        'IDAT inflate failure': pngOf(w, h, 16, 6, be16(s), bpp: 8, corruptIdatData: true),
        'inflated length mismatch': pngOf(w, h, 16, 6, be16(s.sublist(0, s.length - 4)), bpp: 8),
        'filter byte > 4': pngOf(w, h, 16, 6, be16(s), bpp: 8, badFilter: 5),
        'tRNS on colour type 6': pngOf(w, h, 16, 6, be16(s), bpp: 8, chunks: [('tRNS', [0, 1, 0, 2, 0, 3])]),
        'tRNS on colour type 4': pngOf(w, h, 16, 4, be16(s.sublist(0, w * h * 2)), bpp: 4, chunks: [('tRNS', [0, 1])]),
        'GA IDAT CRC': pngOf(w, h, 16, 4, be16(s.sublist(0, w * h * 2)), bpp: 4, corruptCrcOf: 'IDAT'),
      };
      bad.forEach((name, png) {
        expect(isStillAlphaPngSubsetHeader(png), isTrue, reason: name + ' header');
        expect(() => decodeStillAlphaPng(png), unsup, reason: name);
      });
    });

    // G31 migration (G31 plan §3.8, 4/4 confirmed): colour type 0 / 2 + tRNS are
    // in the still-alpha subset since G31; checked separately below.
    test('U6: out-of-subset inputs return null', () {
      final idx = _idxGrid(w, h, 4);
      final s16 = <int>[for (var i = 0; i < w * h * 4; i++) (i * 131) & 0xffff];
      final out = <String, Uint8List>{
        'colour type 3 bit depth 16 (illegal)': pngOf(w, h, 16, 3, List<int>.filled(w * h * 2, 0), bpp: 2, chunks: [('PLTE', _pal)]),
        'interlaced palette': pngOf(w, h, 8, 3, idx, bpp: 1, chunks: [('PLTE', _pal), ('tRNS', [0])], interlace: 1),
        'interlaced 16-bit': pngOf(w, h, 16, 6, be16(s16), bpp: 8, interlace: 1),
        'odd palette': pngOf(15, h, 8, 3, _idxGrid(15, h, 4), bpp: 1, chunks: [('PLTE', _pal), ('tRNS', [0])]),
        'odd 16-bit': pngOf(w, 7, 16, 6, be16(s16.sublist(0, w * 7 * 4)), bpp: 8),
        'APNG palette': pngOf(w, h, 8, 3, idx, bpp: 1, chunks: [('acTL', [0, 0, 0, 1, 0, 0, 0, 0]), ('PLTE', _pal), ('tRNS', [0])]),
        'APNG 16-bit': pngOf(w, h, 16, 6, be16(s16), bpp: 8, chunks: [('acTL', [0, 0, 0, 1, 0, 0, 0, 0])]),
        'not a PNG': Uint8List.fromList([1, 2, 3, 4]),
      };
      out.forEach((name, png) {
        if (!name.startsWith('APNG')) {
          // APNG is detected by the acTL chunk, not by the IHDR probe.
          expect(isStillAlphaPngSubsetHeader(png), isFalse, reason: name + ' header');
        }
        expect(decodeStillAlphaPng(png), isNull, reason: name);
      });
    });

    test('U6 (G31 migration): colour type 0 / 2 + tRNS are in the subset since G31; samples all 7, key 0 -> no hit, opaque', () {
      final g0 = pngOf(w, h, 8, 0, List<int>.filled(w * h, 7), bpp: 1, chunks: [('tRNS', [0, 0])]);
      final r2 = pngOf(w, h, 8, 2, List<int>.filled(w * h * 3, 7), bpp: 3, chunks: [('tRNS', [0, 0, 0, 0, 0, 0])]);
      for (final e in {'colour type 0 + tRNS': g0, 'colour type 2 + tRNS': r2}.entries) {
        expect(isStillAlphaPngSubsetHeader(e.value), isTrue, reason: e.key + ' header');
        final img = decodeStillAlphaPng(e.value);
        expect(img, isNotNull, reason: e.key);
        expect(img!.hasTransparency, isFalse, reason: e.key);
        for (var i = 0; i < w * h; i++) {
          expect(img.rgba.sublist(i * 4, i * 4 + 4), [7, 7, 7, 255], reason: e.key);
        }
      }
    });

    test('U7: regression: 8-bit colour type 6 / 4 unchanged; 8-bit 6 / 4 with tRNS still corrupt', () {
      final rgba = <int>[
        for (var y = 0; y < h; y++)
          for (var x = 0; x < w; x++) ...[10 + x, 20 + y, 30, x < w ~/ 2 ? 0 : 255],
      ];
      final img = decodeStillAlphaPng(pngOf(w, h, 8, 6, rgba, bpp: 4))!;
      expect(img.rgba, rgba);
      expect(img.hasTransparency, isTrue);
      final ga = <int>[
        for (var y = 0; y < h; y++)
          for (var x = 0; x < w; x++) ...[99, x < w ~/ 2 ? 128 : 255],
      ];
      final g = decodeStillAlphaPng(pngOf(w, h, 8, 4, ga, bpp: 2))!;
      for (var i = 0; i < w * h; i++) {
        expect(g.rgba.sublist(i * 4, i * 4 + 4), [99, 99, 99, ga[i * 2 + 1]]);
      }
      expect(() => decodeStillAlphaPng(pngOf(w, h, 8, 6, rgba, bpp: 4, chunks: [('tRNS', [0, 0, 0, 0, 0, 0])])), unsup);
      expect(() => decodeStillAlphaPng(pngOf(w, h, 8, 4, ga, bpp: 2, chunks: [('tRNS', [0, 0])])), unsup);
    });

    test('U8: output length w*h*4; repeated decode byte-identical', () {
      final idx = _idxGrid(w, h, 4);
      final pngs = <Uint8List>[
        pngOf(w, h, 4, 3, packIndices(w, h, 4, idx), bpp: 1, chunks: [('PLTE', _pal), ('tRNS', [0, 128])]),
        pngOf(w, h, 16, 6, be16([for (var i = 0; i < w * h * 4; i++) (i * 4051) & 0xffff]), bpp: 8),
        pngOf(w, h, 16, 4, be16([for (var i = 0; i < w * h * 2; i++) (i * 2053) & 0xffff]), bpp: 4),
      ];
      for (final p in pngs) {
        final a = decodeStillAlphaPng(p);
        final b = decodeStillAlphaPng(p);
        expect(a, isNotNull);
        expect(a!.rgba.length, w * h * 4);
        expect(a.rgba, b!.rgba);
        expect(a.hasTransparency, b.hasTransparency);
      }
    });
  });
}
