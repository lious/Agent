/// ADR 0608 — v4 1:1 BEHAVIOR coverage.
import 'package:studio_prefab_assets/brand_kit.dart';
import 'package:studio_prefab_assets/lut_cube.dart';
import 'package:studio_prefab_assets/transition_presets.dart';
import 'package:test/test.dart';

void main() {
  test('BEHAVIOR.type.studio_prefab_assets.CubeLut distinct product assert', () {
    final lut = CubeLut.parseText(['TITLE "t"','LUT_3D_SIZE 2','0 0 0','1 0 0','0 1 0','1 1 0','0 0 1','1 0 1','0 1 1','1 1 1'].join('\n'));
    expect(lut.size, 2);
  });

  test('BEHAVIOR.type.studio_prefab_assets.TransitionPreset distinct product assert', () {
    expect(const TransitionPreset(id: 't', kind: 'dissolve', label: 'D', beforeSeconds: 0.5, afterSeconds: 0.5).kind, 'dissolve');
  });

  test('BEHAVIOR.type.studio_prefab_assets.BuiltInBrandKits distinct product assert', () {
    expect(BuiltInBrandKits.starter.rights.commercialRights, isTrue);
  });

}
