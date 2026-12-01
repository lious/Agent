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
}
