// ignore_for_file: prefer_interpolation_to_compose_strings

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_sdk/s5_still_rgba_png_decoder.dart';
import 'package:test/test.dart';

/// PEC G31 decoder unit tests U1-U8: grayscale (colour type 0, bit depth
/// 1 / 2 / 4 / 8 / 16) and RGB truecolour (colour type 2, bit depth 8 / 16)
/// still PNGs carrying a tRNS colour key, decoded to 8-bit straight RGBA by
/// decodeStillAlphaPng. Colour type 0 / 2 without tRNS stay outside the subset.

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

/// Chunks are (type, data). [before] are written between IHDR and IDAT,
/// [after] between IDAT and IEND.
Uint8List pngOf(
  int w,
  int h,
  int bitDepth,
  int colorType,
  List<int> rows, {
  required int bpp,
  List<(String, List<int>)> before = const [],
  List<(String, List<int>)> after = const [],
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
  for (final c in before) {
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
  for (final c in after) {
    chunk(c.$1, c.$2, badCrc: corruptCrcOf == c.$1);
  }
  chunk('IEND', const []);
  return out.toBytes();
}

/// Packs grayscale [samples] (w*h) at [bitDepth] high-bits-first.
List<int> packGray(int w, int h, int bitDepth, List<int> samples) {
  if (bitDepth >= 8) return List<int>.of(samples);
  final rowBytes = (w * bitDepth + 7) ~/ 8;
  final out = List<int>.filled(rowBytes * h, 0);
  final perByte = 8 ~/ bitDepth;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final slot = x % perByte;
      final shift = 8 - bitDepth * (slot + 1);
      out[y * rowBytes + x ~/ perByte] |=
          (samples[y * w + x] & ((1 << bitDepth) - 1)) << shift;
    }
  }
  return out;
}

List<int> be16(List<int> samples) => [
  for (final v in samples) ...[(v >> 8) & 0xff, v & 0xff],
];

List<int> trnsGray(int key) => [(key >> 8) & 0xff, key & 0xff];

List<int> trnsRgb(int r, int g, int b) => [...trnsGray(r), ...trnsGray(g), ...trnsGray(b)];

int down16(int v) {
  final r = (v + 128) >> 8;
  return r > 255 ? 255 : r;
}

int scaleGray(int s, int bd) => s * 255 ~/ ((1 << bd) - 1);

Matcher get unsup => throwsA(isA<StudioException>()
    .having((e) => e.code, 'code', 'UNSUPPORTED_EDIT_TECHNIQUE'));

void main() {
  const w = 16, h = 8;

  group('PEC G31 decoder', () {
    test('U1: grayscale bit depth 1/2/4/8 + tRNS -> raw sample == key is alpha 0, else 255; 2/4-bit keys non-zero non-max compared raw; g8 = s*255~/(2^bd-1); hit RGB kept; all 5 filters agree', () {
      for (final bd in [1, 2, 4, 8]) {
        final maxS = (1 << bd) - 1;
        final key = switch (bd) { 1 => 1, 2 => 1, 4 => 7, _ => 17 };
        final samples = <int>[
          for (var y = 0; y < h; y++)
            for (var x = 0; x < w; x++) (x + 3 * y) % (maxS + 1),
        ];
        expect(samples.contains(key), isTrue);
        expect(samples.any((s) => s != key), isTrue);
        final ref = <List<int>>[];
        for (var f = 0; f < 5; f++) {
          final png = pngOf(w, h, bd, 0, packGray(w, h, bd, samples),
              bpp: 1, before: [('tRNS', trnsGray(key))], filter: (_) => f);
          expect(isStillAlphaPngSubsetHeader(png), isTrue, reason: 'bd ' + bd.toString());
          final img = decodeStillAlphaPng(png);
          expect(img, isNotNull, reason: 'bd ' + bd.toString() + ' f ' + f.toString());
          expect(img!.width, w);
          expect(img.height, h);
          expect(img.rgba.length, w * h * 4);
          for (var i = 0; i < w * h; i++) {
            final g = scaleGray(samples[i], bd);
            expect(img.rgba.sublist(i * 4, i * 4 + 4),
                [g, g, g, samples[i] == key ? 0 : 255],
                reason: 'bd ' + bd.toString() + ' f ' + f.toString() + ' i ' + i.toString());
          }
          expect(img.hasTransparency, isTrue);
          ref.add(img.rgba);
        }
        for (final r in ref) {
          expect(r, ref.first);
        }
        if (bd == 2 || bd == 4) {
          // Raw comparison: the sample whose *scaled* 8-bit value equals the
          // scaled key (e.g. 2-bit sample 3 -> 255) is not the key itself and
          // stays opaque; only raw sample == key is transparent.
          expect(scaleGray(key, bd), isNot(key));
          final img = decodeStillAlphaPng(pngOf(w, h, bd, 0, packGray(w, h, bd, samples),
              bpp: 1, before: [('tRNS', trnsGray(key))]))!;
          var hits = 0;
          for (var i = 0; i < w * h; i++) {
            if (img.rgba[i * 4 + 3] == 0) {
              hits++;
              expect(samples[i], key);
            }
          }
          expect(hits, samples.where((s) => s == key).length);
        }
      }
      // 8-bit key with non-zero high byte: high bits masked off (spec).
      final s8 = <int>[for (var i = 0; i < w * h; i++) (i * 7) % 256];
      final img = decodeStillAlphaPng(pngOf(w, h, 8, 0, s8, bpp: 1, before: [('tRNS', [0xab, 49])]))!;
      for (var i = 0; i < w * h; i++) {
        expect(img.rgba.sublist(i * 4, i * 4 + 4), [s8[i], s8[i], s8[i], s8[i] == 49 ? 0 : 255]);
      }
    });

    test('U2: grayscale 16-bit + tRNS compared on raw 16-bit samples before down-conversion; g8 = min(255, (v16+128)>>8); big-endian', () {
      const vals = [0x1234, 0x1235, 0x1233, 0x0100, 0x0080, 0x0000, 0xffff, 0xff80];
      final s = <int>[for (var y = 0; y < h; y++) for (var x = 0; x < w; x++) vals[(x + y) % vals.length]];
      for (final key in [0x1234, 0x0100]) {
        final ref = <List<int>>[];
        for (var f = 0; f < 5; f++) {
          final img = decodeStillAlphaPng(pngOf(w, h, 16, 0, be16(s),
              bpp: 2, before: [('tRNS', trnsGray(key))], filter: (_) => f));
          expect(img, isNotNull, reason: 'key ' + key.toString() + ' f ' + f.toString());
          for (var i = 0; i < w * h; i++) {
            final g = down16(s[i]);
            expect(img!.rgba.sublist(i * 4, i * 4 + 4), [g, g, g, s[i] == key ? 0 : 255],
                reason: 'key ' + key.toString() + ' i ' + i.toString());
          }
          expect(img!.hasTransparency, isTrue);
          ref.add(img.rgba);
        }
        for (final r in ref) {
          expect(r, ref.first);
        }
      }
      expect(down16(0x1234), down16(0x1235));
      expect(down16(0x1234), down16(0x1233));
    });

    test('U3: RGB bit depth 8 and 16 + tRNS -> transparent only when all three channels equal the key; 16-bit compared raw; down-conversion per G29; 8-bit key high bytes masked', () {
      // 8-bit RGB
      const key = [230, 40, 60];
      final rgb = <int>[
        for (var y = 0; y < h; y++)
          for (var x = 0; x < w; x++)
            ...switch (x % 4) {
              0 => key,
              1 => [231, 40, 60],
              2 => [230, 41, 60],
              _ => [230, 40, 61],
            },
      ];
      final ref = <List<int>>[];
      for (var f = 0; f < 5; f++) {
        final img = decodeStillAlphaPng(pngOf(w, h, 8, 2, rgb, bpp: 3,
            before: [('tRNS', trnsRgb(key[0], key[1], key[2]))], filter: (_) => f));
        expect(img, isNotNull, reason: 'rgb8 f ' + f.toString());
        for (var i = 0; i < w * h; i++) {
          final p = rgb.sublist(i * 3, i * 3 + 3);
          final hit = p[0] == key[0] && p[1] == key[1] && p[2] == key[2];
          expect(img!.rgba.sublist(i * 4, i * 4 + 4), [...p, hit ? 0 : 255], reason: 'rgb8 i ' + i.toString());
        }
        expect(img!.hasTransparency, isTrue);
        ref.add(img.rgba);
      }
      for (final r in ref) {
        expect(r, ref.first);
      }
      // 8-bit key with non-zero high bytes -> masked.
      final masked = decodeStillAlphaPng(pngOf(w, h, 8, 2, rgb, bpp: 3,
          before: [('tRNS', trnsRgb(0x7700 | 230, 0x1200 | 40, 0x3400 | 60))]))!;
      expect(masked.rgba, ref.first);
      // Suggested PLTE allowed for colour type 2 after which tRNS follows.
      final withPlte = decodeStillAlphaPng(pngOf(w, h, 8, 2, rgb, bpp: 3,
          before: [('PLTE', key), ('tRNS', trnsRgb(key[0], key[1], key[2]))]))!;
      expect(withPlte.rgba, ref.first);

      // 16-bit RGB
      const k16 = [0x1234, 0x5678, 0x9abc];
      final rgb16 = <int>[
        for (var y = 0; y < h; y++)
          for (var x = 0; x < w; x++)
            ...switch (x % 4) {
              0 => k16,
              1 => [0x1235, 0x5678, 0x9abc],
              2 => [0x1234, 0x5679, 0x9abc],
              _ => [0x1234, 0x5678, 0x9abd],
            },
      ];
      expect(down16(0x1234), down16(0x1235));
      final ref16 = <List<int>>[];
      for (var f = 0; f < 5; f++) {
        final img = decodeStillAlphaPng(pngOf(w, h, 16, 2, be16(rgb16), bpp: 6,
            before: [('tRNS', trnsRgb(k16[0], k16[1], k16[2]))], filter: (_) => f));
        expect(img, isNotNull, reason: 'rgb16 f ' + f.toString());
        for (var i = 0; i < w * h; i++) {
          final p = rgb16.sublist(i * 3, i * 3 + 3);
          final hit = i % 4 == 0;
          expect(img!.rgba.sublist(i * 4, i * 4 + 4),
              [down16(p[0]), down16(p[1]), down16(p[2]), hit ? 0 : 255],
              reason: 'rgb16 i ' + i.toString());
        }
        expect(img!.hasTransparency, isTrue);
        ref16.add(img.rgba);
      }
      for (final r in ref16) {
        expect(r, ref16.first);
      }
    });

    test('U4: colour type 0 (all legal bit depths) and 2 (8/16) without tRNS -> null, even when CRC / IDAT corrupt', () {
      for (final bd in [1, 2, 4, 8, 16]) {
        final samples = <int>[for (var i = 0; i < w * h; i++) i % (1 << (bd > 8 ? 8 : bd))];
        final rows = bd == 16 ? be16(samples) : packGray(w, h, bd, samples);
        final bpp = bd == 16 ? 2 : 1;
        expect(decodeStillAlphaPng(pngOf(w, h, bd, 0, rows, bpp: bpp)), isNull, reason: 'gray bd ' + bd.toString());
        expect(decodeStillAlphaPng(pngOf(w, h, bd, 0, rows, bpp: bpp, corruptCrcOf: 'IDAT')), isNull,
            reason: 'gray bd ' + bd.toString() + ' crc');
        expect(decodeStillAlphaPng(pngOf(w, h, bd, 0, rows, bpp: bpp, corruptIdatData: true)), isNull,
            reason: 'gray bd ' + bd.toString() + ' idat');
      }
      for (final bd in [8, 16]) {
        final s = <int>[for (var i = 0; i < w * h * 3; i++) (i * 13) % 256];
        final rows = bd == 16 ? be16(s) : s;
        final bpp = bd == 16 ? 6 : 3;
        expect(decodeStillAlphaPng(pngOf(w, h, bd, 2, rows, bpp: bpp)), isNull, reason: 'rgb bd ' + bd.toString());
        expect(decodeStillAlphaPng(pngOf(w, h, bd, 2, rows, bpp: bpp, corruptCrcOf: 'IDAT')), isNull);
        expect(decodeStillAlphaPng(pngOf(w, h, bd, 2, rows, bpp: bpp, corruptIdatData: true)), isNull);
        expect(decodeStillAlphaPng(pngOf(w, h, bd, 2, rows, bpp: bpp, before: [('PLTE', [1, 2, 3])])), isNull);
      }
    });

    test('U5: tRNS present but no pixel matches the key -> non-null, hasTransparency false, all alpha 255', () {
      final g = <int>[for (var i = 0; i < w * h; i++) 7];
      final gi = decodeStillAlphaPng(pngOf(w, h, 8, 0, g, bpp: 1, before: [('tRNS', [0, 0])]));
      expect(gi, isNotNull);
      expect(gi!.hasTransparency, isFalse);
      for (var i = 0; i < w * h; i++) {
        expect(gi.rgba.sublist(i * 4, i * 4 + 4), [7, 7, 7, 255]);
      }
      final r = <int>[for (var i = 0; i < w * h; i++) ...[7, 7, 7]];
      final ri = decodeStillAlphaPng(pngOf(w, h, 8, 2, r, bpp: 3, before: [('tRNS', [0, 0, 0, 0, 0, 0])]));
      expect(ri, isNotNull);
      expect(ri!.hasTransparency, isFalse);
      for (var i = 0; i < w * h; i++) {
        expect(ri.rgba.sublist(i * 4, i * 4 + 4), [7, 7, 7, 255]);
      }
      // 4-bit grayscale, no hit.
      final g4 = <int>[for (var i = 0; i < w * h; i++) (i % 3) + 1];
      final g4i = decodeStillAlphaPng(pngOf(w, h, 4, 0, packGray(w, h, 4, g4), bpp: 1, before: [('tRNS', [0, 0])]))!;
      expect(g4i.hasTransparency, isFalse);
    });

    test('U6: corrupt K0 / K2 PNGs carrying tRNS throw UNSUPPORTED_EDIT_TECHNIQUE', () {
      final g = <int>[for (var i = 0; i < w * h; i++) (i * 5) % 256];
      final r = <int>[for (var i = 0; i < w * h * 3; i++) (i * 5) % 256];
      Uint8List gp({List<(String, List<int>)>? before, List<(String, List<int>)> after = const [], String? crc, bool idat = false, int? badFilter, List<int>? rows}) =>
          pngOf(w, h, 8, 0, rows ?? g, bpp: 1, before: before ?? [('tRNS', [0, 5])], after: after,
              corruptCrcOf: crc, corruptIdatData: idat, badFilter: badFilter);
      Uint8List rp({List<(String, List<int>)>? before, List<(String, List<int>)> after = const [], String? crc, bool idat = false}) =>
          pngOf(w, h, 8, 2, r, bpp: 3, before: before ?? [('tRNS', trnsRgb(1, 2, 3))], after: after,
              corruptCrcOf: crc, corruptIdatData: idat);
      final bad = <String, Uint8List>{
        'gray tRNS length 1': gp(before: [('tRNS', [0])]),
        'gray tRNS length 3': gp(before: [('tRNS', [0, 5, 0])]),
        'rgb tRNS length 2': rp(before: [('tRNS', [0, 1])]),
        'rgb tRNS length 5': rp(before: [('tRNS', [0, 1, 0, 2, 0])]),
        'rgb tRNS length 7': rp(before: [('tRNS', [0, 1, 0, 2, 0, 3, 0])]),
        'gray tRNS after IDAT': gp(before: [], after: [('tRNS', [0, 5])]),
        'rgb tRNS after IDAT': rp(before: [], after: [('tRNS', trnsRgb(1, 2, 3))]),
        'gray duplicate tRNS': gp(before: [('tRNS', [0, 5]), ('tRNS', [0, 6])]),
        'rgb duplicate tRNS': rp(before: [('tRNS', trnsRgb(1, 2, 3)), ('tRNS', trnsRgb(1, 2, 3))]),
        'rgb tRNS before PLTE': rp(before: [('tRNS', trnsRgb(1, 2, 3)), ('PLTE', [1, 2, 3])]),
        'gray with PLTE': gp(before: [('PLTE', [1, 2, 3]), ('tRNS', [0, 5])]),
        'gray tRNS CRC': gp(crc: 'tRNS'),
        'rgb tRNS CRC': rp(crc: 'tRNS'),
        'gray IDAT CRC': gp(crc: 'IDAT'),
        'rgb IDAT CRC': rp(crc: 'IDAT'),
        'gray IDAT inflate failure': gp(idat: true),
        'rgb IDAT inflate failure': rp(idat: true),
        'gray inflated length mismatch': gp(rows: g.sublist(0, g.length - w)),
        'gray filter byte > 4': gp(badFilter: 5),
      };
      bad.forEach((name, png) {
        expect(isStillAlphaPngSubsetHeader(png), isTrue, reason: name + ' header');
        expect(() => decodeStillAlphaPng(png), unsup, reason: name);
      });
    });

    test('U7: out-of-subset K0 / K2 inputs return null: Adam7 interlaced, odd size, APNG, colour type 2 bit depth 4', () {
      final g = <int>[for (var i = 0; i < w * h; i++) (i * 5) % 256];
      final r = <int>[for (var i = 0; i < w * h * 3; i++) (i * 5) % 256];
      final go = <int>[for (var i = 0; i < 15 * h; i++) (i * 5) % 256];
      final out = <String, Uint8List>{
        'interlaced gray + tRNS': pngOf(w, h, 8, 0, g, bpp: 1, before: [('tRNS', [0, 5])], interlace: 1),
        'interlaced rgb + tRNS': pngOf(w, h, 8, 2, r, bpp: 3, before: [('tRNS', trnsRgb(1, 2, 3))], interlace: 1),
        'odd gray + tRNS': pngOf(15, h, 8, 0, go, bpp: 1, before: [('tRNS', [0, 5])]),
        'odd rgb + tRNS': pngOf(w, 7, 8, 2, r.sublist(0, w * 7 * 3), bpp: 3, before: [('tRNS', trnsRgb(1, 2, 3))]),
        'colour type 2 bit depth 4 + tRNS': pngOf(w, h, 4, 2, r, bpp: 3, before: [('tRNS', trnsRgb(1, 2, 3))]),
      };
      out.forEach((name, png) {
        expect(isStillAlphaPngSubsetHeader(png), isFalse, reason: name + ' header');
        expect(decodeStillAlphaPng(png), isNull, reason: name);
      });
      final apng = <String, Uint8List>{
        'APNG gray + tRNS': pngOf(w, h, 8, 0, g, bpp: 1, before: [('acTL', [0, 0, 0, 1, 0, 0, 0, 0]), ('tRNS', [0, 5])]),
        'APNG rgb + tRNS': pngOf(w, h, 8, 2, r, bpp: 3, before: [('acTL', [0, 0, 0, 1, 0, 0, 0, 0]), ('tRNS', trnsRgb(1, 2, 3))]),
      };
      apng.forEach((name, png) {
        expect(decodeStillAlphaPng(png), isNull, reason: name);
      });
    });

    test('U8: regression: 8-bit 6 / 4, palette + tRNS, 16-bit 6 / 4 keep G29 semantics; 8-bit 6 / 4 with tRNS still corrupt; length w*h*4; deterministic', () {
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
      expect(() => decodeStillAlphaPng(pngOf(w, h, 8, 6, rgba, bpp: 4, before: [('tRNS', [0, 0, 0, 0, 0, 0])])), unsup);
      expect(() => decodeStillAlphaPng(pngOf(w, h, 8, 4, ga, bpp: 2, before: [('tRNS', [0, 0])])), unsup);
      const pal = [230, 40, 60, 20, 180, 90, 30, 60, 220, 250, 250, 10];
      final idx = <int>[for (var y = 0; y < h; y++) for (var x = 0; x < w; x++) (x ~/ 3 + y ~/ 2) % 4];
      final p = decodeStillAlphaPng(pngOf(w, h, 8, 3, idx, bpp: 1, before: [('PLTE', pal), ('tRNS', [0, 128])]))!;
      for (var i = 0; i < w * h; i++) {
        final k = idx[i];
        expect(p.rgba.sublist(i * 4, i * 4 + 4), [pal[k * 3], pal[k * 3 + 1], pal[k * 3 + 2], k < 2 ? [0, 128][k] : 255]);
      }
      final s16 = <int>[for (var i = 0; i < w * h * 4; i++) (i * 4051) & 0xffff];
      final r16 = decodeStillAlphaPng(pngOf(w, h, 16, 6, be16(s16), bpp: 8))!;
      for (var i = 0; i < w * h * 4; i++) {
        expect(r16.rgba[i], down16(s16[i]));
      }
      final g16 = <int>[for (var i = 0; i < w * h * 2; i++) (i * 2053) & 0xffff];
      final ga16 = decodeStillAlphaPng(pngOf(w, h, 16, 4, be16(g16), bpp: 4))!;
      for (var i = 0; i < w * h; i++) {
        final gg = down16(g16[i * 2]);
        expect(ga16.rgba.sublist(i * 4, i * 4 + 4), [gg, gg, gg, down16(g16[i * 2 + 1])]);
      }
      final all = <Uint8List>[
        pngOf(w, h, 8, 6, rgba, bpp: 4),
        pngOf(w, h, 8, 3, idx, bpp: 1, before: [('PLTE', pal), ('tRNS', [0, 128])]),
        pngOf(w, h, 2, 0, packGray(w, h, 2, [for (var i = 0; i < w * h; i++) i % 4]), bpp: 1, before: [('tRNS', [0, 1])]),
        pngOf(w, h, 16, 2, be16([for (var i = 0; i < w * h * 3; i++) (i * 977) & 0xffff]), bpp: 6, before: [('tRNS', [0, 0, 0, 0, 0, 0])]),
      ];
      for (final png in all) {
        final a = decodeStillAlphaPng(png);
        final b = decodeStillAlphaPng(png);
        expect(a, isNotNull);
        expect(a!.rgba.length, w * h * 4);
        expect(a.rgba, b!.rgba);
        expect(a.hasTransparency, b.hasTransparency);
      }
    });
  });
}
