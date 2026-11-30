import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:studio_contracts/studio_contracts.dart';

import 'types.dart';

/// SHA-256 identity of font bytes, shared across clients.
String fontHashOf(List<int> bytes) => 'sha256:${sha256.convert(bytes)}';

bool isFontHash(String value) =>
    RegExp(r'^sha256:[0-9a-f]{64}$').hasMatch(value);

/// Loaded OpenType / TrueType face. Outlines, composites, and curve
/// flattening belong here — not to the shaper.
final class LoadedFont {
  LoadedFont._({
    required this.fontRef,
    required this.fontHash,
    required this.licensedForFallback,
    required this.unitsPerEm,
    required this.ascent,
    required this.descent,
    required this.lineGap,
    required this.numGlyphs,
    required this.tableTags,
    required this.colorFontForms,
    required this.hasGsub,
    required this.hasGpos,
    required this.hasGlyf,
    required Map<int, int> cmap,
    required List<int> advances,
    required List<int> leftSideBearings,
    required List<GlyphOutline?> outlines,
  }) : _cmap = Map.unmodifiable(cmap),
       _advances = List.unmodifiable(advances),
       _leftSideBearings = List.unmodifiable(leftSideBearings),
       _outlines = List.unmodifiable(outlines);

  final String fontRef, fontHash;
  final bool licensedForFallback, hasGsub, hasGpos, hasGlyf;
  final int unitsPerEm, ascent, descent, lineGap, numGlyphs;
  final Set<String> tableTags;
  final ColorFontForms colorFontForms;
  final Map<int, int> _cmap;
  final List<int> _advances, _leftSideBearings;
  final List<GlyphOutline?> _outlines;

  /// Mapped glyph id, or null when the face does not cover [codePoint].
  int? glyphFor(int codePoint) {
    final gid = _cmap[codePoint];
    if (gid == null || gid == 0) return null;
    return gid;
  }

  int advanceFUnit(int glyphId) {
    if (glyphId < 0 || glyphId >= _advances.length) {
      throw const StudioException('FONT_BYTES_INVALID', 'hmtx');
    }
    return _advances[glyphId];
  }

  int leftSideBearing(int glyphId) {
    if (glyphId < 0 || glyphId >= _leftSideBearings.length) {
      throw const StudioException('FONT_BYTES_INVALID', 'hmtx');
    }
    return _leftSideBearings[glyphId];
  }

  GlyphOutline? outline(int glyphId) {
    if (glyphId < 0 || glyphId >= _outlines.length) return null;
    return _outlines[glyphId];
  }
}

final class GlyphOutline {
  const GlyphOutline({required this.contours, required this.composite});

  final List<OutlineContour> contours;
  final bool composite;
}

final class OutlineContour {
  const OutlineContour({required this.points});

  final List<OutlinePoint> points;
}

final class OutlinePoint {
  const OutlinePoint(this.x, this.y, {this.onCurve = true});

  final double x, y;
  final bool onCurve;
}

final class FontRegistry {
  FontRegistry();

  final Map<String, LoadedFont> _byRef = {};
  final Map<String, LoadedFont> _byHash = {};
  final List<LoadedFont> _order = [];

  void register(FontRecord record) {
    requireId(record.fontRef);
    final font = loadFont(record);
    if (_byRef.containsKey(font.fontRef)) {
      throw const StudioException('FONT_REF_DUPLICATE', 'fontRef');
    }
    final existing = _byHash[font.fontHash];
    if (existing != null && existing.fontRef != font.fontRef) {
      throw const StudioException('FONT_HASH_COLLISION', 'fontHash');
    }
    _byRef[font.fontRef] = font;
    _byHash[font.fontHash] = font;
    _order.add(font);
  }

  LoadedFont resolve({String? fontRef, String? fontHash}) {
    final ref = fontRef ?? '';
    final hash = fontHash ?? '';
    if (ref.isEmpty && hash.isEmpty) {
      throw const StudioException('FONT_REF_REQUIRED', 'font');
    }
    if (hash.isNotEmpty && !isFontHash(hash)) {
      throw const StudioException('FONT_HASH_MISMATCH', 'fontHash');
    }
    LoadedFont? font;
    if (ref.isNotEmpty) {
      font = _byRef[ref];
      if (font == null) {
        throw const StudioException('FONT_NOT_REGISTERED', 'fontRef');
      }
      if (hash.isNotEmpty && font.fontHash != hash) {
        throw const StudioException('FONT_HASH_MISMATCH', 'fontHash');
      }
      return font;
    }
    font = _byHash[hash];
    if (font == null) {
      throw const StudioException('FONT_NOT_REGISTERED', 'fontHash');
    }
    return font;
  }

  List<LoadedFont> get licensedFallbacks => [
    for (final font in _order)
      if (font.licensedForFallback) font,
  ];
}

LoadedFont loadFont(FontRecord record) {
  requireId(record.fontRef);
  final computed = fontHashOf(record.bytes);
  if (record.fontHash != null &&
      record.fontHash!.isNotEmpty &&
      record.fontHash != computed) {
    throw const StudioException('FONT_HASH_MISMATCH', 'fontHash');
  }
  final reader = _SfntReader(record.bytes);
  return reader.load(
    fontRef: record.fontRef,
    fontHash: computed,
    licensedForFallback: record.licensedForFallback,
  );
}

final class _Table {
  const _Table(this.offset, this.length);
  final int offset, length;
}

final class _SfntReader {
  _SfntReader(this.bytes) : data = ByteData.sublistView(bytes);

  final Uint8List bytes;
  final ByteData data;
  late final Map<String, _Table> tables;

  LoadedFont load({
    required String fontRef,
    required String fontHash,
    required bool licensedForFallback,
  }) {
    if (bytes.length < 12) {
      throw const StudioException('FONT_BYTES_INVALID', 'offset');
    }
    final scaler = _u32(0);
    if (scaler != 0x00010000 && scaler != 0x4F54544F) {
      // 0x00010000 TrueType, 'OTTO' CFF OpenType
      throw const StudioException('FONT_BYTES_INVALID', 'scaler');
    }
    final numTables = _u16(4);
    var cursor = 12;
    tables = {};
    for (var i = 0; i < numTables; i++) {
      if (cursor + 16 > bytes.length) {
        throw const StudioException('FONT_BYTES_INVALID', 'tableDirectory');
      }
      final name = utf8.decode(bytes.sublist(cursor, cursor + 4));
      final offset = _u32(cursor + 8);
      final length = _u32(cursor + 12);
      if (offset < 0 ||
          length < 0 ||
          offset + length > bytes.length) {
        throw const StudioException('FONT_BYTES_INVALID', 'tableBounds');
      }
      tables[name] = _Table(offset, length);
      cursor += 16;
    }
    final tags = Set<String>.unmodifiable(tables.keys);
    final color = ColorFontForms(
      colr: tables.containsKey('COLR'),
      sbix: tables.containsKey('sbix'),
      cbdt: tables.containsKey('CBDT'),
      svg: tables.containsKey('SVG '),
    );
    final head = _require('head');
    if (head.length < 54) {
      throw const StudioException('FONT_BYTES_INVALID', 'head');
    }
    final unitsPerEm = _u16(head.offset + 18);
    final locaLong = _i16(head.offset + 50) == 1;
    final maxp = _require('maxp');
    if (maxp.length < 6) {
      throw const StudioException('FONT_BYTES_INVALID', 'maxp');
    }
    final numGlyphs = _u16(maxp.offset + 4);
    final hhea = _require('hhea');
    if (hhea.length < 36) {
      throw const StudioException('FONT_BYTES_INVALID', 'hhea');
    }
    final ascent = _i16(hhea.offset + 4);
    final descent = _i16(hhea.offset + 6);
    final lineGap = _i16(hhea.offset + 8);
    final numberOfHMetrics = _u16(hhea.offset + 34);
    final metrics = _hmtx(numberOfHMetrics, numGlyphs);
    final cmap = _cmap();
    final hasGlyf = tables.containsKey('glyf') && tables.containsKey('loca');
    final outlines = hasGlyf
        ? _outlines(numGlyphs, locaLong)
        : List<GlyphOutline?>.filled(numGlyphs, null);
    return LoadedFont._(
      fontRef: fontRef,
      fontHash: fontHash,
      licensedForFallback: licensedForFallback,
      unitsPerEm: unitsPerEm,
      ascent: ascent,
      descent: descent,
      lineGap: lineGap,
      numGlyphs: numGlyphs,
      tableTags: tags,
      colorFontForms: color,
      hasGsub: tables.containsKey('GSUB'),
      hasGpos: tables.containsKey('GPOS'),
      hasGlyf: hasGlyf,
      cmap: cmap,
      advances: metrics.$1,
      leftSideBearings: metrics.$2,
      outlines: outlines,
    );
  }

  _Table _require(String tag) {
    final table = tables[tag];
    if (table == null) {
      throw StudioException('FONT_BYTES_INVALID', tag);
    }
    return table;
  }

  (List<int>, List<int>) _hmtx(int numberOfHMetrics, int numGlyphs) {
    if (numberOfHMetrics < 1 || numberOfHMetrics > numGlyphs) {
      throw const StudioException('FONT_BYTES_INVALID', 'hhea.hMetrics');
    }
    final table = _require('hmtx');
    final need = numberOfHMetrics * 4 + (numGlyphs - numberOfHMetrics) * 2;
    if (table.length < need) {
      throw const StudioException('FONT_BYTES_INVALID', 'hmtx');
    }
    final advances = <int>[];
    final lsbs = <int>[];
    var off = table.offset;
    var lastAdvance = 0;
    for (var i = 0; i < numberOfHMetrics; i++) {
      lastAdvance = _u16(off);
      advances.add(lastAdvance);
      lsbs.add(_i16(off + 2));
      off += 4;
    }
    for (var i = numberOfHMetrics; i < numGlyphs; i++) {
      advances.add(lastAdvance);
      lsbs.add(_i16(off));
      off += 2;
    }
    return (advances, lsbs);
  }

  Map<int, int> _cmap() {
    final table = _require('cmap');
    if (table.length < 4) {
      throw const StudioException('FONT_BYTES_INVALID', 'cmap');
    }
    final numTables = _u16(table.offset + 2);
    var bestOffset = -1;
    var bestScore = -1;
    for (var i = 0; i < numTables; i++) {
      final rec = table.offset + 4 + i * 8;
      if (rec + 8 > table.offset + table.length) {
        throw const StudioException('FONT_BYTES_INVALID', 'cmap.record');
      }
      final platform = _u16(rec);
      final encoding = _u16(rec + 2);
      final offset = _u32(rec + 4);
      if (offset < 0 || offset >= table.length) {
        throw const StudioException('FONT_BYTES_INVALID', 'cmap.offset');
      }
      final format = _u16(table.offset + offset);
      // Prefer Windows Unicode BMP / full, then Unicode.
      var score = -1;
      if (platform == 3 && encoding == 10 && format == 12) score = 40;
      if (platform == 3 && encoding == 1 && format == 4) score = 30;
      if (platform == 0 && format == 12) score = 25;
      if (platform == 0 && format == 4) score = 20;
      if (score > bestScore) {
        bestScore = score;
        bestOffset = table.offset + offset;
      }
    }
    if (bestOffset < 0) {
      throw const StudioException('FONT_BYTES_INVALID', 'cmap.format');
    }
    final format = _u16(bestOffset);
    if (format == 4) return _cmap4(bestOffset, table.offset + table.length);
    if (format == 12) return _cmap12(bestOffset, table.offset + table.length);
    throw const StudioException('FONT_BYTES_INVALID', 'cmap.format');
  }

  Map<int, int> _cmap4(int offset, int limit) {
    if (offset + 16 > limit) {
      throw const StudioException('FONT_BYTES_INVALID', 'cmap4');
    }
    final length = _u16(offset + 2);
    if (offset + length > limit) {
      throw const StudioException('FONT_BYTES_INVALID', 'cmap4.length');
    }
    final segCount = _u16(offset + 6) >> 1;
    final endCodeOff = offset + 14;
    final startCodeOff = endCodeOff + 2 * segCount + 2;
    final idDeltaOff = startCodeOff + 2 * segCount;
    final idRangeOff = idDeltaOff + 2 * segCount;
    if (idRangeOff + 2 * segCount > offset + length) {
      throw const StudioException('FONT_BYTES_INVALID', 'cmap4.segments');
    }
    final map = <int, int>{};
    for (var i = 0; i < segCount; i++) {
      final end = _u16(endCodeOff + 2 * i);
      final start = _u16(startCodeOff + 2 * i);
      final delta = _i16(idDeltaOff + 2 * i);
      final rangeOffset = _u16(idRangeOff + 2 * i);
      if (start == 0xFFFF && end == 0xFFFF) continue;
      for (var cp = start; cp <= end; cp++) {
        int gid;
        if (rangeOffset == 0) {
          gid = (cp + delta) & 0xFFFF;
        } else {
          final glyphOff = idRangeOff + 2 * i + rangeOffset + 2 * (cp - start);
          if (glyphOff + 2 > offset + length) {
            throw const StudioException('FONT_BYTES_INVALID', 'cmap4.glyphId');
          }
          final raw = _u16(glyphOff);
          gid = raw == 0 ? 0 : (raw + delta) & 0xFFFF;
        }
        if (gid != 0) map[cp] = gid;
      }
    }
    return map;
  }

  Map<int, int> _cmap12(int offset, int limit) {
    if (offset + 16 > limit) {
      throw const StudioException('FONT_BYTES_INVALID', 'cmap12');
    }
    final length = _u32(offset + 4);
    if (offset + length > limit) {
      throw const StudioException('FONT_BYTES_INVALID', 'cmap12.length');
    }
    final nGroups = _u32(offset + 12);
    final map = <int, int>{};
    for (var i = 0; i < nGroups; i++) {
      final rec = offset + 16 + i * 12;
      if (rec + 12 > offset + length) {
        throw const StudioException('FONT_BYTES_INVALID', 'cmap12.group');
      }
      final start = _u32(rec);
      final end = _u32(rec + 4);
      final startGid = _u32(rec + 8);
      for (var cp = start; cp <= end; cp++) {
        final gid = startGid + (cp - start);
        if (gid != 0) map[cp] = gid;
      }
    }
    return map;
  }

  List<GlyphOutline?> _outlines(int numGlyphs, bool locaLong) {
    final loca = _require('loca');
    final glyf = _require('glyf');
    final expected = (numGlyphs + 1) * (locaLong ? 4 : 2);
    if (loca.length < expected) {
      throw const StudioException('FONT_BYTES_INVALID', 'loca');
    }
    int loc(int i) {
      if (locaLong) return _u32(loca.offset + 4 * i);
      return _u16(loca.offset + 2 * i) * 2;
    }

    final offsets = [for (var i = 0; i <= numGlyphs; i++) loc(i)];
    final cache = List<GlyphOutline?>.filled(numGlyphs, null);
    final visiting = <int>{};

    GlyphOutline? load(int gid, int depth) {
      if (gid < 0 || gid >= numGlyphs) return null;
      if (depth > 8) {
        throw const StudioException('FONT_BYTES_INVALID', 'composite.depth');
      }
      if (cache[gid] != null) return cache[gid];
      if (!visiting.add(gid)) {
        throw const StudioException('FONT_BYTES_INVALID', 'composite.cycle');
      }
      final start = offsets[gid];
      final end = offsets[gid + 1];
      if (start == end) {
        visiting.remove(gid);
        cache[gid] = const GlyphOutline(contours: [], composite: false);
        return cache[gid];
      }
      if (start < 0 || end > glyf.length || start > end) {
        throw const StudioException('FONT_BYTES_INVALID', 'glyf.range');
      }
      final go = glyf.offset + start;
      if (go + 10 > glyf.offset + glyf.length) {
        throw const StudioException('FONT_BYTES_INVALID', 'glyf.header');
      }
      final contours = _i16(go);
      final outline = contours >= 0
          ? _simpleOutline(go, glyf.offset + end)
          : _compositeOutline(go, glyf.offset + end, load, depth);
      visiting.remove(gid);
      cache[gid] = outline;
      return outline;
    }

    for (var i = 0; i < numGlyphs; i++) {
      load(i, 0);
    }
    return cache;
  }

  GlyphOutline _simpleOutline(int go, int limit) {
    final nContours = _i16(go);
    if (nContours == 0) {
      return const GlyphOutline(contours: [], composite: false);
    }
    var p = go + 10;
    if (p + 2 * nContours + 2 > limit) {
      throw const StudioException('FONT_BYTES_INVALID', 'glyf.endPts');
    }
    final endPts = [for (var i = 0; i < nContours; i++) _u16(p + 2 * i)];
    p += 2 * nContours;
    final instructionLen = _u16(p);
    p += 2 + instructionLen;
    final nPoints = nContours == 0 ? 0 : endPts.last + 1;
    final flags = <int>[];
    var i = 0;
    while (i < nPoints) {
      if (p >= limit) {
        throw const StudioException('FONT_BYTES_INVALID', 'glyf.flags');
      }
      final flag = _u8(p);
      p += 1;
      flags.add(flag);
      i += 1;
      if (flag & 0x08 != 0) {
        if (p >= limit) {
          throw const StudioException('FONT_BYTES_INVALID', 'glyf.repeat');
        }
        final repeat = _u8(p);
        p += 1;
        for (var r = 0; r < repeat; r++) {
          flags.add(flag);
          i += 1;
        }
      }
    }
    if (flags.length != nPoints) {
      throw const StudioException('FONT_BYTES_INVALID', 'glyf.pointCount');
    }
    final xs = List<int>.filled(nPoints, 0);
    final ys = List<int>.filled(nPoints, 0);
    var x = 0;
    for (var k = 0; k < nPoints; k++) {
      final flag = flags[k];
      if (flag & 0x02 != 0) {
        if (p >= limit) {
          throw const StudioException('FONT_BYTES_INVALID', 'glyf.x');
        }
        final v = _u8(p);
        p += 1;
        x += (flag & 0x10 != 0) ? v : -v;
      } else if (flag & 0x10 == 0) {
        if (p + 2 > limit) {
          throw const StudioException('FONT_BYTES_INVALID', 'glyf.x');
        }
        x += _i16(p);
        p += 2;
      }
      xs[k] = x;
    }
    var y = 0;
    for (var k = 0; k < nPoints; k++) {
      final flag = flags[k];
      if (flag & 0x04 != 0) {
        if (p >= limit) {
          throw const StudioException('FONT_BYTES_INVALID', 'glyf.y');
        }
        final v = _u8(p);
        p += 1;
        y += (flag & 0x20 != 0) ? v : -v;
      } else if (flag & 0x20 == 0) {
        if (p + 2 > limit) {
          throw const StudioException('FONT_BYTES_INVALID', 'glyf.y');
        }
        y += _i16(p);
        p += 2;
      }
      ys[k] = y;
    }
    final contours = <OutlineContour>[];
    var start = 0;
    for (final end in endPts) {
      final pts = <OutlinePoint>[];
      for (var k = start; k <= end; k++) {
        pts.add(
          OutlinePoint(xs[k].toDouble(), ys[k].toDouble(), onCurve: flags[k] & 0x01 != 0),
        );
      }
      contours.add(OutlineContour(points: pts));
      start = end + 1;
    }
    return GlyphOutline(contours: contours, composite: false);
  }

  GlyphOutline _compositeOutline(
    int go,
    int limit,
    GlyphOutline? Function(int gid, int depth) load,
    int depth,
  ) {
    var p = go + 10;
    final contours = <OutlineContour>[];
    var more = true;
    while (more) {
      if (p + 4 > limit) {
        throw const StudioException('FONT_BYTES_INVALID', 'composite');
      }
      final flags = _u16(p);
      final gid = _u16(p + 2);
      p += 4;
      more = flags & 0x0020 != 0;
      int arg1, arg2;
      if (flags & 0x0001 != 0) {
        if (p + 4 > limit) {
          throw const StudioException('FONT_BYTES_INVALID', 'composite.args');
        }
        arg1 = _i16(p);
        arg2 = _i16(p + 2);
        p += 4;
      } else {
        if (p + 2 > limit) {
          throw const StudioException('FONT_BYTES_INVALID', 'composite.args');
        }
        arg1 = data.getInt8(p);
        arg2 = data.getInt8(p + 1);
        p += 2;
      }
      var xx = 1.0, xy = 0.0, yx = 0.0, yy = 1.0;
      if (flags & 0x0008 != 0) {
        if (p + 2 > limit) {
          throw const StudioException('FONT_BYTES_INVALID', 'composite.scale');
        }
        xx = yy = _f2dot14(p);
        p += 2;
      } else if (flags & 0x0040 != 0) {
        if (p + 4 > limit) {
          throw const StudioException('FONT_BYTES_INVALID', 'composite.xyScale');
        }
        xx = _f2dot14(p);
        yy = _f2dot14(p + 2);
        p += 4;
      } else if (flags & 0x0080 != 0) {
        if (p + 8 > limit) {
          throw const StudioException('FONT_BYTES_INVALID', 'composite.matrix');
        }
        xx = _f2dot14(p);
        xy = _f2dot14(p + 2);
        yx = _f2dot14(p + 4);
        yy = _f2dot14(p + 6);
        p += 8;
      }
      final dx = (flags & 0x0002 != 0) ? arg1.toDouble() : 0.0;
      final dy = (flags & 0x0002 != 0) ? arg2.toDouble() : 0.0;
      final child = load(gid, depth + 1);
      if (child == null) continue;
      for (final contour in child.contours) {
        contours.add(
          OutlineContour(
            points: [
              for (final pt in contour.points)
                OutlinePoint(
                  xx * pt.x + xy * pt.y + dx,
                  yx * pt.x + yy * pt.y + dy,
                  onCurve: pt.onCurve,
                ),
            ],
          ),
        );
      }
    }
    return GlyphOutline(contours: contours, composite: true);
  }

  int _u8(int offset) => bytes[offset];
  int _u16(int offset) => data.getUint16(offset, Endian.big);
  int _i16(int offset) => data.getInt16(offset, Endian.big);
  int _u32(int offset) => data.getUint32(offset, Endian.big);
  double _f2dot14(int offset) => _i16(offset) / 16384.0;
}

/// Flatten TrueType quadratic contours to polylines in the same
/// coordinate space. Midpoints between consecutive off-curve points
/// are implied on-curve points.
List<List<math.Point<double>>> flattenOutline(
  GlyphOutline outline, {
  double flatness = 0.5,
}) {
  final lines = <List<math.Point<double>>>[];
  for (final contour in outline.contours) {
    if (contour.points.isEmpty) continue;
    final expanded = _expandImplied(contour.points);
    if (expanded.isEmpty) continue;
    final pts = <math.Point<double>>[];
    for (var i = 0; i < expanded.length; i++) {
      final current = expanded[i];
      final next = expanded[(i + 1) % expanded.length];
      if (i == 0) {
        pts.add(math.Point(current.x, current.y));
      }
      if (current.onCurve && next.onCurve) {
        pts.add(math.Point(next.x, next.y));
        continue;
      }
      if (current.onCurve && !next.onCurve) {
        final after = expanded[(i + 2) % expanded.length];
        _quad(
          pts,
          math.Point(current.x, current.y),
          math.Point(next.x, next.y),
          math.Point(after.x, after.y),
          flatness,
        );
      }
    }
    if (pts.length >= 2) lines.add(pts);
  }
  return lines;
}

List<OutlinePoint> _expandImplied(List<OutlinePoint> points) {
  final out = <OutlinePoint>[];
  for (var i = 0; i < points.length; i++) {
    final current = points[i];
    final next = points[(i + 1) % points.length];
    out.add(current);
    if (!current.onCurve && !next.onCurve) {
      out.add(
        OutlinePoint(
          (current.x + next.x) / 2,
          (current.y + next.y) / 2,
        ),
      );
    }
  }
  return out;
}

void _quad(
  List<math.Point<double>> out,
  math.Point<double> a,
  math.Point<double> control,
  math.Point<double> c,
  double flatness, [
  int depth = 0,
]) {
  if (depth > 16) {
    out.add(c);
    return;
  }
  final dx = a.x - 2 * control.x + c.x;
  final dy = a.y - 2 * control.y + c.y;
  if (dx * dx + dy * dy <= flatness * flatness) {
    out.add(c);
    return;
  }
  final ab = math.Point((a.x + control.x) / 2, (a.y + control.y) / 2);
  final bc = math.Point((control.x + c.x) / 2, (control.y + c.y) / 2);
  final mid = math.Point((ab.x + bc.x) / 2, (ab.y + bc.y) / 2);
  _quad(out, a, ab, mid, flatness, depth + 1);
  _quad(out, mid, bc, c, flatness, depth + 1);
}
