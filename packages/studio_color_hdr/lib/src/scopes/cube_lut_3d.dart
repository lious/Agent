import '../color_math.dart';
import '../optical/optical_json.dart';
import '../optical/optical_validate.dart';
import 'scopes_codes.dart';

/// A single RGB sample produced by [CubeLut3D.sample].
///
/// Channels are not automatically gamut-clamped: a LUT may legally
/// emit values slightly outside `[0, 1]`. Web-safe: no `dart:io`.
final class LutRgbSample {
  const LutRgbSample(this.r, this.g, this.b);

  final double r;
  final double g;
  final double b;

  Map<String, dynamic> toJson() => {'b': b, 'g': g, 'r': r};

  static LutRgbSample fromJson(Map<String, dynamic> json) {
    return LutRgbSample(
      requireFinite(json['r'], 'r', code: cubeLutInvalid),
      requireFinite(json['g'], 'g', code: cubeLutInvalid),
      requireFinite(json['b'], 'b', code: cubeLutInvalid),
    );
  }

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is LutRgbSample && other.r == r && other.g == g && other.b == b;

  @override
  int get hashCode => Object.hash(r, g, b);

  @override
  String toString() => 'LutRgbSample($r, $g, $b)';
}

/// Standard Adobe / IRIDAS `.cube` 3D LUT with deterministic
/// trilinear sampling, `.cube` text (de)serialization, and
/// lexicographic canonical JSON.
///
/// Lattice indexing follows the Adobe convention: R varies fastest,
/// then G, then B (`index = r + size * (g + size * b)`). This is a
/// self-contained parser and does not claim binary compatibility
/// with any vendor LUT runtime. Web-safe: no `dart:io`.
final class CubeLut3D {
  factory CubeLut3D({
    required int size,
    required List<double> table,
    List<double>? domainMin,
    List<double>? domainMax,
    String title = '',
    String id = '',
  }) {
    _requireSize(size);
    final min = _requireDomainVector(
      domainMin ?? const [0.0, 0.0, 0.0],
      'domainMin',
    );
    final max = _requireDomainVector(
      domainMax ?? const [1.0, 1.0, 1.0],
      'domainMax',
    );
    for (var c = 0; c < 3; c++) {
      if (!(min[c] < max[c])) {
        throwInvalid(cubeLutInvalid, 'domain');
      }
    }
    final expected = size * size * size * 3;
    if (table.length != expected) {
      throwInvalid(cubeLutInvalid, 'table.length');
    }
    final copy = List<double>.filled(expected, 0);
    for (var i = 0; i < expected; i++) {
      final value = table[i];
      if (!value.isFinite) {
        throwInvalid(cubeLutInvalid, 'table');
      }
      copy[i] = value;
    }
    return CubeLut3D._(
      size: size,
      table: List<double>.unmodifiable(copy),
      domainMin: List<double>.unmodifiable(min),
      domainMax: List<double>.unmodifiable(max),
      title: title,
      id: id,
    );
  }

  const CubeLut3D._({
    required this.size,
    required this.table,
    required this.domainMin,
    required this.domainMax,
    required this.title,
    required this.id,
  });

  /// Lattice resolution along each axis, in `2 ..= 65`.
  final int size;

  /// RGB triplets in Adobe order, length `size³ * 3`.
  final List<double> table;

  /// Per-channel input domain minimum (length 3).
  final List<double> domainMin;

  /// Per-channel input domain maximum (length 3).
  final List<double> domainMax;

  /// Optional `.cube` `TITLE` (may be empty).
  final String title;

  /// Optional stable identifier such as `teal_orange_cinematic`.
  final String id;

  /// Number of RGB lattice entries (`size³`).
  int get entryCount => size * size * size;

  /// Exact identity LUT. Trilinear interpolation of an identity
  /// lattice is mathematically identity, so any sample in
  /// `[domainMin, domainMax]` (default `[0, 1]³`) reproduces the
  /// input with error well below `1e-9`.
  factory CubeLut3D.identity({
    int size = 17,
    String title = 'Identity',
    String id = 'identity',
    List<double>? domainMin,
    List<double>? domainMax,
  }) {
    return CubeLut3D.fromMapper(
      (r, g, b) => LutRgbSample(r, g, b),
      size: size,
      title: title,
      id: id,
      domainMin: domainMin,
      domainMax: domainMax,
    );
  }

  /// Original cinematic split-tone look: shadows lean teal / cyan-
  /// blue and highlights / skin lean warm orange. Purely parametric;
  /// not a scan or copy of any commercial LUT.
  factory CubeLut3D.tealOrangeCinematic({int size = 17}) {
    return CubeLut3D.fromMapper(
      _tealOrangeMap,
      size: size,
      title: 'Teal Orange Cinematic',
      id: 'teal_orange_cinematic',
    );
  }

  /// Original vintage fade: lifted blacks, softened contrast, warm
  /// brown highlights. Purely parametric; not a scan or copy of any
  /// commercial LUT.
  factory CubeLut3D.warmVintageFade({int size = 17}) {
    return CubeLut3D.fromMapper(
      _warmVintageMap,
      size: size,
      title: 'Warm Vintage Fade',
      id: 'warm_vintage_fade',
    );
  }

  /// Fill every lattice node by evaluating [map] at the node's
  /// domain coordinates.
  factory CubeLut3D.fromMapper(
    LutRgbSample Function(double r, double g, double b) map, {
    int size = 17,
    String title = '',
    String id = '',
    List<double>? domainMin,
    List<double>? domainMax,
  }) {
    _requireSize(size);
    final min = _requireDomainVector(
      domainMin ?? const [0.0, 0.0, 0.0],
      'domainMin',
    );
    final max = _requireDomainVector(
      domainMax ?? const [1.0, 1.0, 1.0],
      'domainMax',
    );
    final table = List<double>.filled(size * size * size * 3, 0);
    final last = size - 1;
    for (var bi = 0; bi < size; bi++) {
      final b = min[2] + (max[2] - min[2]) * (bi / last);
      for (var gi = 0; gi < size; gi++) {
        final g = min[1] + (max[1] - min[1]) * (gi / last);
        for (var ri = 0; ri < size; ri++) {
          final r = min[0] + (max[0] - min[0]) * (ri / last);
          final rgb = map(r, g, b);
          if (!rgb.r.isFinite || !rgb.g.isFinite || !rgb.b.isFinite) {
            throwInvalid(cubeLutInvalid, 'table');
          }
          final index = (ri + size * (gi + size * bi)) * 3;
          table[index] = rgb.r;
          table[index + 1] = rgb.g;
          table[index + 2] = rgb.b;
        }
      }
    }
    return CubeLut3D(
      size: size,
      table: table,
      domainMin: min,
      domainMax: max,
      title: title,
      id: id,
    );
  }

  /// Parse a standard Adobe `.cube` 3D LUT. Comments (`#…`), blank
  /// lines, and both LF / CRLF line endings are skipped. `TITLE` may
  /// be quoted or unquoted. `LUT_1D_SIZE` is rejected as an illegal
  /// mixed 1D/3D file. Missing `LUT_3D_SIZE`, a wrong entry count,
  /// non-finite numbers, or an inverted domain throw
  /// [cubeLutInvalid].
  factory CubeLut3D.parse(String text, {String id = ''}) {
    final lines = text.split(RegExp(r'\r\n|\n|\r'));
    var title = '';
    int? size;
    List<double>? domainMin;
    List<double>? domainMax;
    var sawTitle = false;
    var sawSize = false;
    var sawDomainMin = false;
    var sawDomainMax = false;
    final entries = <double>[];

    for (var lineIndex = 0; lineIndex < lines.length; lineIndex++) {
      final raw = lines[lineIndex];
      final trimmed = raw.trim();
      if (trimmed.isEmpty || trimmed.startsWith('#')) {
        continue;
      }
      final keyword = _leadingKeyword(trimmed);
      if (keyword == 'TITLE') {
        if (sawTitle) {
          throwInvalid(cubeLutInvalid, 'TITLE.duplicate');
        }
        title = _parseTitle(trimmed);
        sawTitle = true;
        continue;
      }
      if (keyword == 'LUT_1D_SIZE') {
        throwInvalid(cubeLutInvalid, 'LUT_1D_SIZE');
      }
      if (keyword == 'LUT_3D_SIZE') {
        if (sawSize) {
          throwInvalid(cubeLutInvalid, 'LUT_3D_SIZE.duplicate');
        }
        if (entries.isNotEmpty) {
          throwInvalid(cubeLutInvalid, 'LUT_3D_SIZE');
        }
        size = _parseSizeKeyword(trimmed);
        sawSize = true;
        continue;
      }
      if (keyword == 'DOMAIN_MIN') {
        if (sawDomainMin) {
          throwInvalid(cubeLutInvalid, 'domainMin.duplicate');
        }
        if (entries.isNotEmpty) {
          throwInvalid(cubeLutInvalid, 'domainMin');
        }
        domainMin = _parseDomainKeyword(trimmed, 'domainMin');
        sawDomainMin = true;
        continue;
      }
      if (keyword == 'DOMAIN_MAX') {
        if (sawDomainMax) {
          throwInvalid(cubeLutInvalid, 'domainMax.duplicate');
        }
        if (entries.isNotEmpty) {
          throwInvalid(cubeLutInvalid, 'domainMax');
        }
        domainMax = _parseDomainKeyword(trimmed, 'domainMax');
        sawDomainMax = true;
        continue;
      }
      if (size == null) {
        throwInvalid(cubeLutInvalid, 'LUT_3D_SIZE');
      }
      entries.addAll(_parseTriplet(trimmed, 'table'));
    }

    if (size == null) {
      throwInvalid(cubeLutInvalid, 'LUT_3D_SIZE');
    }
    final expected = size * size * size * 3;
    if (entries.length != expected) {
      throwInvalid(cubeLutInvalid, 'table.length');
    }
    return CubeLut3D(
      size: size,
      table: entries,
      domainMin: domainMin,
      domainMax: domainMax,
      title: title,
      id: id,
    );
  }

  factory CubeLut3D.fromJson(Map<String, dynamic> json) {
    final rawTable = json['table'];
    if (rawTable is! List) {
      throwInvalid(cubeLutInvalid, 'table');
    }
    final table = <double>[];
    for (var i = 0; i < rawTable.length; i++) {
      table.add(requireFinite(rawTable[i], 'table[$i]', code: cubeLutInvalid));
    }
    return CubeLut3D(
      size: requireIntInRange(
        json['size'],
        'size',
        code: cubeLutInvalid,
        min: cubeLutMinSize,
        max: cubeLutMaxSize,
      ),
      table: table,
      domainMin: _optionalDomainFromJson(json['domainMin'], 'domainMin'),
      domainMax: _optionalDomainFromJson(json['domainMax'], 'domainMax'),
      title: _optionalString(json['title'], 'title'),
      id: _optionalString(json['id'], 'id'),
    );
  }

  /// Trilinear sample at `(r, g, b)`. The input is normalized by
  /// [domainMin] / [domainMax] and clamped to `[0, 1]` before
  /// interpolation. [strength] in `[0, 1]` blends the original input
  /// (`0`) with the LUT output (`1`).
  LutRgbSample sample(double r, double g, double b, {double strength = 1.0}) {
    if (!r.isFinite) {
      throwInvalid(cubeLutInvalid, 'r');
    }
    if (!g.isFinite) {
      throwInvalid(cubeLutInvalid, 'g');
    }
    if (!b.isFinite) {
      throwInvalid(cubeLutInvalid, 'b');
    }
    if (!strength.isFinite || strength < 0.0 || strength > 1.0) {
      throwInvalid(cubeLutInvalid, 'strength');
    }
    final mapped = _trilinear(r, g, b);
    if (strength == 1.0) {
      return mapped;
    }
    if (strength == 0.0) {
      return LutRgbSample(r, g, b);
    }
    return LutRgbSample(
      r + (mapped.r - r) * strength,
      g + (mapped.g - g) * strength,
      b + (mapped.b - b) * strength,
    );
  }

  LutRgbSample _trilinear(double r, double g, double b) {
    final u = _normalize(r, 0);
    final v = _normalize(g, 1);
    final w = _normalize(b, 2);
    final n = size - 1;
    final scaledR = u * n;
    final scaledG = v * n;
    final scaledB = w * n;
    final r0 = scaledR.floor().clamp(0, n);
    final g0 = scaledG.floor().clamp(0, n);
    final b0 = scaledB.floor().clamp(0, n);
    final r1 = (r0 + 1).clamp(0, n);
    final g1 = (g0 + 1).clamp(0, n);
    final b1 = (b0 + 1).clamp(0, n);
    final rf = scaledR - r0;
    final gf = scaledG - g0;
    final bf = scaledB - b0;
    final c000 = _at(r0, g0, b0);
    final c100 = _at(r1, g0, b0);
    final c010 = _at(r0, g1, b0);
    final c110 = _at(r1, g1, b0);
    final c001 = _at(r0, g0, b1);
    final c101 = _at(r1, g0, b1);
    final c011 = _at(r0, g1, b1);
    final c111 = _at(r1, g1, b1);
    return LutRgbSample(
      _trilerp(
        c000[0],
        c100[0],
        c010[0],
        c110[0],
        c001[0],
        c101[0],
        c011[0],
        c111[0],
        rf,
        gf,
        bf,
      ),
      _trilerp(
        c000[1],
        c100[1],
        c010[1],
        c110[1],
        c001[1],
        c101[1],
        c011[1],
        c111[1],
        rf,
        gf,
        bf,
      ),
      _trilerp(
        c000[2],
        c100[2],
        c010[2],
        c110[2],
        c001[2],
        c101[2],
        c011[2],
        c111[2],
        rf,
        gf,
        bf,
      ),
    );
  }

  List<double> _at(int r, int g, int b) {
    final index = (r + size * (g + size * b)) * 3;
    return [table[index], table[index + 1], table[index + 2]];
  }

  double _normalize(double channel, int axis) {
    final t = (channel - domainMin[axis]) / (domainMax[axis] - domainMin[axis]);
    if (t <= 0) return 0;
    if (t >= 1) return 1;
    return t;
  }

  /// Serialize to a standard Adobe `.cube` text (LF endings, quoted
  /// `TITLE` when non-empty, explicit domain, no comments). Re-parsing
  /// the result with [CubeLut3D.parse] reconstructs an equivalent LUT.
  String toCubeString() {
    final buffer = StringBuffer();
    if (title.isNotEmpty) {
      buffer.writeln('TITLE ${_quoteCubeTitle(title)}');
    }
    buffer.writeln('LUT_3D_SIZE $size');
    buffer.writeln(
      'DOMAIN_MIN ${_fmtCube(domainMin[0])} ${_fmtCube(domainMin[1])} ${_fmtCube(domainMin[2])}',
    );
    buffer.writeln(
      'DOMAIN_MAX ${_fmtCube(domainMax[0])} ${_fmtCube(domainMax[1])} ${_fmtCube(domainMax[2])}',
    );
    buffer.writeln();
    for (var i = 0; i < entryCount; i++) {
      final o = i * 3;
      buffer.writeln(
        '${_fmtCube(table[o])} ${_fmtCube(table[o + 1])} ${_fmtCube(table[o + 2])}',
      );
    }
    return buffer.toString();
  }

  Map<String, dynamic> toJson() => {
    'domainMax': List<double>.from(domainMax),
    'domainMin': List<double>.from(domainMin),
    'id': id,
    'size': size,
    'table': List<double>.from(table),
    'title': title,
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! CubeLut3D) return false;
    if (other.size != size || other.title != title || other.id != id) {
      return false;
    }
    for (var i = 0; i < 3; i++) {
      if (other.domainMin[i] != domainMin[i] ||
          other.domainMax[i] != domainMax[i]) {
        return false;
      }
    }
    if (other.table.length != table.length) return false;
    for (var i = 0; i < table.length; i++) {
      if (other.table[i] != table[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    size,
    title,
    id,
    Object.hashAll(domainMin),
    Object.hashAll(domainMax),
    Object.hashAll(table),
  );
}

void _requireSize(int size) {
  if (size < cubeLutMinSize || size > cubeLutMaxSize) {
    throwInvalid(cubeLutInvalid, 'size');
  }
}

List<double> _requireDomainVector(List<double> values, String path) {
  if (values.length != 3) {
    throwInvalid(cubeLutInvalid, path);
  }
  final out = List<double>.filled(3, 0);
  for (var i = 0; i < 3; i++) {
    if (!values[i].isFinite) {
      throwInvalid(cubeLutInvalid, path);
    }
    out[i] = values[i];
  }
  return out;
}

List<double>? _optionalDomainFromJson(Object? value, String path) {
  if (value == null) return null;
  if (value is! List || value.length != 3) {
    throwInvalid(cubeLutInvalid, path);
  }
  return [
    requireFinite(value[0], '$path[0]', code: cubeLutInvalid),
    requireFinite(value[1], '$path[1]', code: cubeLutInvalid),
    requireFinite(value[2], '$path[2]', code: cubeLutInvalid),
  ];
}

String _optionalString(Object? value, String path) {
  if (value == null) return '';
  if (value is! String) {
    throwInvalid(cubeLutInvalid, path);
  }
  return value;
}

String _leadingKeyword(String trimmed) {
  final match = RegExp(r'^[A-Za-z][A-Za-z0-9_]*').firstMatch(trimmed);
  if (match == null) return '';
  return match.group(0)!.toUpperCase();
}

String _parseTitle(String trimmed) {
  final rest = trimmed.substring(5).trim();
  if (rest.isEmpty) return '';
  if (!rest.startsWith('"')) {
    return rest;
  }
  final buffer = StringBuffer();
  var escaped = false;
  for (var i = 1; i < rest.length; i++) {
    final ch = rest[i];
    if (escaped) {
      buffer.write(ch);
      escaped = false;
      continue;
    }
    if (ch == r'\') {
      escaped = true;
      continue;
    }
    if (ch == '"') {
      return buffer.toString();
    }
    buffer.write(ch);
  }
  throwInvalid(cubeLutInvalid, 'TITLE');
}

int _parseSizeKeyword(String trimmed) {
  final tokens = trimmed.split(RegExp(r'\s+'));
  if (tokens.length != 2) {
    throwInvalid(cubeLutInvalid, 'LUT_3D_SIZE');
  }
  return requireIntInRange(
    _parseCubeNumber(tokens[1], 'LUT_3D_SIZE'),
    'LUT_3D_SIZE',
    code: cubeLutInvalid,
    min: cubeLutMinSize,
    max: cubeLutMaxSize,
  );
}

List<double> _parseDomainKeyword(String trimmed, String path) {
  final tokens = trimmed.split(RegExp(r'\s+'));
  if (tokens.length != 4) {
    throwInvalid(cubeLutInvalid, path);
  }
  return [
    _parseCubeNumber(tokens[1], path),
    _parseCubeNumber(tokens[2], path),
    _parseCubeNumber(tokens[3], path),
  ];
}

List<double> _parseTriplet(String trimmed, String path) {
  final tokens = trimmed.split(RegExp(r'\s+'));
  if (tokens.length != 3) {
    throwInvalid(cubeLutInvalid, path);
  }
  return [
    _parseCubeNumber(tokens[0], path),
    _parseCubeNumber(tokens[1], path),
    _parseCubeNumber(tokens[2], path),
  ];
}

double _parseCubeNumber(String token, String path) {
  final value = double.tryParse(token);
  if (value == null || !value.isFinite) {
    throwInvalid(cubeLutInvalid, path);
  }
  return value;
}

String _quoteCubeTitle(String title) {
  final buffer = StringBuffer('"');
  for (var i = 0; i < title.length; i++) {
    final ch = title[i];
    if (ch == r'\' || ch == '"') {
      buffer.write(r'\');
    }
    buffer.write(ch);
  }
  buffer.write('"');
  return buffer.toString();
}

String _fmtCube(double value) {
  if (!value.isFinite) {
    throwInvalid(cubeLutInvalid, 'table');
  }
  final normalized = value == 0.0 ? 0.0 : value;
  if (normalized == normalized.roundToDouble()) {
    return normalized.toStringAsFixed(6);
  }
  var text = normalized.toStringAsFixed(12);
  while (text.contains('.') && text.endsWith('0')) {
    text = text.substring(0, text.length - 1);
  }
  if (text.endsWith('.')) {
    text = '${text}0';
  }
  return text;
}

double _trilerp(
  double c000,
  double c100,
  double c010,
  double c110,
  double c001,
  double c101,
  double c011,
  double c111,
  double rf,
  double gf,
  double bf,
) {
  final c00 = c000 + (c100 - c000) * rf;
  final c10 = c010 + (c110 - c010) * rf;
  final c01 = c001 + (c101 - c001) * rf;
  final c11 = c011 + (c111 - c011) * rf;
  final c0 = c00 + (c10 - c00) * gf;
  final c1 = c01 + (c11 - c01) * gf;
  return c0 + (c1 - c0) * bf;
}

double _smoothUnit(double edge0, double edge1, double x) {
  if (edge1 == edge0) {
    return x >= edge1 ? 1.0 : 0.0;
  }
  final t = ((x - edge0) / (edge1 - edge0)).clamp(0.0, 1.0);
  return t * t * (3.0 - 2.0 * t);
}

LutRgbSample _tealOrangeMap(double r, double g, double b) {
  final y = rec709Luma(r, g, b);
  final shadow = 1.0 - _smoothUnit(0.12, 0.55, y);
  final highlight = _smoothUnit(0.35, 0.88, y);
  var nr = r - 0.16 * shadow * r;
  var ng = g + 0.04 * shadow * (0.55 - g);
  var nb = b + 0.16 * shadow * (1.0 - b);
  nr = nr + 0.18 * highlight * (1.0 - nr);
  ng = ng + 0.05 * highlight * (1.0 - ng);
  nb = nb - 0.18 * highlight * nb;
  const amount = 0.10;
  nr = (nr - 0.5) * (1.0 + amount) + 0.5;
  ng = (ng - 0.5) * (1.0 + amount) + 0.5;
  nb = (nb - 0.5) * (1.0 + amount) + 0.5;
  return LutRgbSample(nr, ng, nb);
}

LutRgbSample _warmVintageMap(double r, double g, double b) {
  const liftR = 0.08;
  const liftG = 0.068;
  const liftB = 0.052;
  const gainR = 0.84;
  const gainG = 0.84;
  const gainB = 0.80;
  var nr = liftR + r * gainR;
  var ng = liftG + g * gainG;
  var nb = liftB + b * gainB;
  final warm = _smoothUnit(0.2, 1.0, rec709Luma(r, g, b));
  nr += 0.06 * warm;
  ng += 0.02 * warm;
  nb -= 0.06 * warm;
  final fadedY = rec709Luma(nr, ng, nb);
  const desat = 0.18;
  nr = nr * (1.0 - desat) + fadedY * desat * 1.05;
  ng = ng * (1.0 - desat) + fadedY * desat;
  nb = nb * (1.0 - desat) + fadedY * desat * 0.90;
  return LutRgbSample(nr, ng, nb);
}
