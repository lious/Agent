import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'program_compositor_contract.dart';
import 'program_frame_pixels.dart';

/// Effect type names that mean a timeline-bound file / 3D LUT cube.
bool isS2FileLutEffectType(String type) =>
    type == 'lut' ||
    type == 'lut3d' ||
    type == 'fileLut' ||
    type.startsWith('lut');

/// Sequence-owned timeline file LUT (design 3.11 item 9). Not a clip
/// raster node — applied on the program frame after native sample.
bool isAdmittedSequenceFileLut(Map<String, dynamic> d, Map effect) {
  if (effect['enabled'] == false) return false;
  final type = effect['type'];
  if (type is! String || !isS2FileLutEffectType(type)) return false;
  if (effect['pluginVersion'] != '1.0.0') return false;
  final owner = effect['owner'];
  if (owner is! Map || owner['kind'] != 'sequence') return false;
  final sequences = d['sequences'] as List? ?? const [];
  if (sequences.isEmpty) return false;
  if (owner['id'] != sequences[0]['id']) return false;
  if ((effect['extensions'] as Map?)?.isNotEmpty ?? false) return false;
  if ((effect['keyframes'] as List?)?.isNotEmpty ?? false) return false;
  return true;
}

/// Minimal IRIDAS `.cube` 3D LUT for program-compositor evaluation
/// (design 3.11 item 9). Not ffmpeg lut3d.
final class S2FileLut3d {
  S2FileLut3d({
    required this.size,
    required Float64List table,
  }) : table = Float64List.fromList(table) {
    if (size < 2) {
      throw const StudioException('S2_LUT_CUBE_INVALID', 'size');
    }
    final expected = size * size * size * 3;
    if (this.table.length != expected) {
      throw StudioException('S2_LUT_CUBE_INVALID', 'table:${this.table.length}');
    }
  }

  factory S2FileLut3d.parseCubeText(String text) {
    var size = 0;
    final values = <double>[];
    for (final raw in text.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      final upper = line.toUpperCase();
      if (upper.startsWith('TITLE') ||
          upper.startsWith('DOMAIN_') ||
          upper.startsWith('LUT_1D_SIZE')) {
        continue;
      }
      if (upper.startsWith('LUT_3D_SIZE')) {
        size = int.tryParse(line.split(RegExp(r'\s+')).last) ?? 0;
        continue;
      }
      if (RegExp(r'^[A-Za-z]').hasMatch(line)) continue;
      final parts = line.split(RegExp(r'\s+'));
      if (parts.length < 3) {
        throw const StudioException('S2_LUT_CUBE_INVALID', 'row');
      }
      final r = double.tryParse(parts[0]);
      final g = double.tryParse(parts[1]);
      final b = double.tryParse(parts[2]);
      if (r == null || g == null || b == null) {
        throw const StudioException('S2_LUT_CUBE_INVALID', 'parse');
      }
      values.addAll([r, g, b]);
    }
    return S2FileLut3d(size: size, table: Float64List.fromList(values));
  }

  final int size;
  final Float64List table;

  List<double> sample(double r, double g, double b) {
    final u = r.clamp(0.0, 1.0);
    final v = g.clamp(0.0, 1.0);
    final w = b.clamp(0.0, 1.0);
    final n = size - 1;
    final r0 = (u * n).floor().clamp(0, n);
    final g0 = (v * n).floor().clamp(0, n);
    final b0 = (w * n).floor().clamp(0, n);
    final r1 = (r0 + 1).clamp(0, n);
    final g1 = (g0 + 1).clamp(0, n);
    final b1 = (b0 + 1).clamp(0, n);
    final rf = u * n - r0;
    final gf = v * n - g0;
    final bf = w * n - b0;
    List<double> at(int ri, int gi, int bi) {
      final i = ((bi * size + gi) * size + ri) * 3;
      return [table[i], table[i + 1], table[i + 2]];
    }

    double lerp(double a, double b, double t) => a + (b - a) * t;
    double trilerp(
      double c000,
      double c100,
      double c010,
      double c110,
      double c001,
      double c101,
      double c011,
      double c111,
    ) {
      final c00 = lerp(c000, c100, rf);
      final c10 = lerp(c010, c110, rf);
      final c01 = lerp(c001, c101, rf);
      final c11 = lerp(c011, c111, rf);
      final c0 = lerp(c00, c10, gf);
      final c1 = lerp(c01, c11, gf);
      return lerp(c0, c1, bf);
    }

    final c000 = at(r0, g0, b0);
    final c100 = at(r1, g0, b0);
    final c010 = at(r0, g1, b0);
    final c110 = at(r1, g1, b0);
    final c001 = at(r0, g0, b1);
    final c101 = at(r1, g0, b1);
    final c011 = at(r0, g1, b1);
    final c111 = at(r1, g1, b1);
    return [
      trilerp(c000[0], c100[0], c010[0], c110[0], c001[0], c101[0], c011[0],
          c111[0]),
      trilerp(c000[1], c100[1], c010[1], c110[1], c001[1], c101[1], c011[1],
          c111[1]),
      trilerp(c000[2], c100[2], c010[2], c110[2], c001[2], c101[2], c011[2],
          c111[2]),
    ];
  }
}

/// Resolve cube text/bytes for a timeline file-LUT effect.
/// Return null when the cube cannot be loaded — compositor then refuses
/// with [S2_LUT_CUBE_UNAVAILABLE] (honest; not ffmpeg lut3d).
typedef S2FileLutCubeResolver = String? Function(Map<String, dynamic> effect);

/// Collect enabled file-LUT effects from project JSON effects list.
List<Map<String, dynamic>> fileLutEffectsFromProjectJson(
  Map<String, dynamic>? project,
) {
  if (project == null) return const [];
  final out = <Map<String, dynamic>>[];
  for (final e in project['effects'] as List? ?? const []) {
    if (e is! Map) continue;
    if (e['enabled'] == false) continue;
    final type = e['type'];
    if (type is! String || !isS2FileLutEffectType(type)) continue;
    out.add(Map<String, dynamic>.from(e));
  }
  return out;
}

/// Default resolver: use inline `parameters.cubeText` when present.
String? defaultS2FileLutCubeResolver(Map<String, dynamic> effect) {
  final params = effect['parameters'];
  if (params is Map && params['cubeText'] is String) {
    final text = params['cubeText'] as String;
    if (text.trim().isNotEmpty) return text;
  }
  return null;
}

/// Apply [lut] to every RGB pixel of [base]. Alpha unchanged.
/// Same compositor evaluation as captions — call **before** caption draw.
ProgramFramePixels applyS2FileLutToProgramFrame(
  ProgramFramePixels base,
  S2FileLut3d lut,
) {
  final rgba = Uint8List.fromList(base.rgba);
  for (var i = 0; i < rgba.length; i += 4) {
    final r = rgba[i] / 255.0;
    final g = rgba[i + 1] / 255.0;
    final b = rgba[i + 2] / 255.0;
    final out = lut.sample(r, g, b);
    rgba[i] = (out[0].clamp(0.0, 1.0) * 255.0).round();
    rgba[i + 1] = (out[1].clamp(0.0, 1.0) * 255.0).round();
    rgba[i + 2] = (out[2].clamp(0.0, 1.0) * 255.0).round();
  }
  return ProgramFramePixels(
    frame: ProgramFrame(
      deliveryFrameIndex: base.frame.deliveryFrameIndex,
      effectEvaluationId: '${base.frame.effectEvaluationId}+fileLut',
    ),
    width: base.width,
    height: base.height,
    rgba: rgba,
  );
}

/// Resolve and apply all file-LUT effects on [base]. Empty list → [base].
ProgramFramePixels applyFileLutsFromProjectJson(
  ProgramFramePixels base, {
  required Map<String, dynamic>? project,
  S2FileLutCubeResolver cubeResolver = defaultS2FileLutCubeResolver,
}) {
  final effects = fileLutEffectsFromProjectJson(project);
  if (effects.isEmpty) return base;
  var pixels = base;
  for (final effect in effects) {
    final text = cubeResolver(effect);
    if (text == null || text.trim().isEmpty) {
      throw const StudioException('S2_LUT_CUBE_UNAVAILABLE');
    }
    final lut = S2FileLut3d.parseCubeText(text);
    pixels = applyS2FileLutToProgramFrame(pixels, lut);
  }
  return pixels;
}
