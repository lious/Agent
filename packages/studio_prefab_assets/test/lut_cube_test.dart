import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart';

import 'lut_goldens.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PrefabAssetLoader loader;

  setUp(() {
    loader = PrefabAssetLoader();
  });

  test('neutral calibration LUT is an identity map at lattice and mid points', () async {
    final lut = await loader.loadLut('lut.neutral-calibration');
    expect(lut.size, 17);
    expect(lut.title, 'Studio Neutral Calibration');
    for (final sample in lutGoldens['lut.neutral-calibration']!) {
      final out = lut.sample(sample.$1[0], sample.$1[1], sample.$1[2]);
      expect(out[0], closeTo(sample.$2[0], 1e-6));
      expect(out[1], closeTo(sample.$2[1], 1e-6));
      expect(out[2], closeTo(sample.$2[2], 1e-6));
    }
  });

  test('style LUTs sample to deterministic golden colour values', () async {
    for (final entry in lutGoldens.entries) {
      final lut = await loader.loadLut(entry.key);
      for (final sample in entry.value) {
        final out = lut.sample(sample.$1[0], sample.$1[1], sample.$1[2]);
        expect(out[0], closeTo(sample.$2[0], 1e-6), reason: '${entry.key} R ${sample.$1}');
        expect(out[1], closeTo(sample.$2[1], 1e-6), reason: '${entry.key} G ${sample.$1}');
        expect(out[2], closeTo(sample.$2[2], 1e-6), reason: '${entry.key} B ${sample.$1}');
      }
    }
  });

  test('the same LUT bytes always yield the same transform', () async {
    final a = await loader.loadLut('lut.warm-cinema');
    final b = await loader.loadLut('lut.warm-cinema');
    final pa = a.transform(0.5, 0.25, 0.75);
    final pb = b.transform(0.5, 0.25, 0.75);
    expect(pa, pb);
  });

  test('a truncated or 1D cube is refused', () {
    expect(
      () => CubeLut.parseText('LUT_1D_SIZE 17\n0 0 0\n'),
      throwsA(isA<StudioException>().having((e) => e.code, 'code', prefabLutInvalid)),
    );
    expect(
      () => CubeLut.parseText('LUT_3D_SIZE 3\n0 0 0\n'),
      throwsA(isA<StudioException>().having((e) => e.code, 'code', prefabLutInvalid)),
    );
  });

  test('out-of-domain samples clamp rather than throw', () async {
    final lut = await loader.loadLut('lut.neutral-calibration');
    expect(lut.sample(-1, 0, 2), [0.0, 0.0, 1.0]);
  });

  test('all 24 LUTs parse as legal 17^3 cubes and stay visibly distinct', () async {
    final registry = await loader.loadRegistry();
    final luts = registry.ofType('lutCube').toList();
    expect(luts, hasLength(24));
    const probes = <List<double>>[
      [0.2, 0.2, 0.2],
      [0.5, 0.5, 0.5],
      [0.85, 0.85, 0.85],
      [0.76, 0.58, 0.48],
      [0.15, 0.35, 0.75],
      [0.20, 0.55, 0.22],
      [1, 0, 0],
      [0, 1, 0],
      [0, 0, 1],
    ];
    final samples = <String, List<List<double>>>{};
    for (final asset in luts) {
      expect(asset.meta['subcategory'], isA<String>());
      expect(asset.meta['swatches'], isA<List>());
      final lut = await loader.loadLut(asset.id);
      expect(lut.size, 17);
      for (final value in lut.table) {
        expect(value.isFinite, isTrue);
        expect(value, inInclusiveRange(-1e-9, 1.0 + 1e-9));
      }
      samples[asset.id] = [for (final p in probes) lut.sample(p[0], p[1], p[2])];
    }
    for (var i = 0; i < luts.length; i++) {
      for (var j = i + 1; j < luts.length; j++) {
        var maxDistance = 0.0;
        final a = samples[luts[i].id]!;
        final b = samples[luts[j].id]!;
        for (var k = 0; k < a.length; k++) {
          var acc = 0.0;
          for (var c = 0; c < 3; c++) {
            final d = a[k][c] - b[k][c];
            acc += d * d;
          }
          maxDistance = math.max(maxDistance, math.sqrt(acc));
        }
        expect(
          maxDistance,
          greaterThanOrEqualTo(0.12),
          reason: '${luts[i].id} vs ${luts[j].id}',
        );
      }
    }
  });
}
