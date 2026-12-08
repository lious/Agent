import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_prefab_assets/brand_kit.dart';
import 'package:studio_prefab_assets/lut_cube.dart';
import 'package:studio_prefab_assets/transition_presets.dart';
import 'package:test/test.dart';

void main() {
  test('L0607 CubeLut identity parse 2x2x2', () {
    final text = [
      'TITLE "id"',
      'LUT_3D_SIZE 2',
      '0 0 0',
      '1 0 0',
      '0 1 0',
      '1 1 0',
      '0 0 1',
      '1 0 1',
      '0 1 1',
      '1 1 1',
    ].join('\n');
    final lut = CubeLut.parseText(text);
    expect(lut.size, 2);
    expect(lut.title, 'id');
  });

  test('L0607 CubeLut rejects incomplete table', () {
    expect(
      () => CubeLut.parseText('TITLE "x"\nLUT_3D_SIZE 2\n0 0 0\n'),
      throwsA(isA<StudioException>()),
    );
  });

  test('L0607 TransitionPreset admits dissolve', () {
    const p = TransitionPreset(
      id: 't1',
      kind: 'dissolve',
      label: 'Dissolve',
      beforeSeconds: 0.5,
      afterSeconds: 0.5,
    );
    expect(p.kind, 'dissolve');
  });

  test('L0607 TransitionPreset refuses maskWipe via JSON', () {
    expect(
      () => TransitionPreset.fromJson({
        'id': 'x',
        'kind': 'maskWipe',
        'label': 'X',
        'beforeSeconds': 0.5,
        'afterSeconds': 0.5,
      }),
      throwsA(isA<StudioException>()),
    );
  });

  test('L0607 BuiltInBrandKits starter has commercial rights', () {
    final kit = BuiltInBrandKits.starter;
    expect(kit.rights.commercialRights, isTrue);
    expect(kit.palette.primary.hex, startsWith('#'));
  });

  test('L0607 BrandSwatch roles are distinct in starter palette', () {
    final p = BuiltInBrandKits.starter.palette;
    expect(p.primary.role, isNot(p.accent.role));
  });

  test('L0607 FontPolicy declares host-provided license', () {
    expect(
      BuiltInBrandKits.starter.fontPolicy!.license,
      contains('host-provided'),
    );
  });

  test('L0607 LogoWatermark opacity in unit range', () {
    expect(
      BuiltInBrandKits.starter.watermark.opacity,
      inInclusiveRange(0, 1),
    );
  });
}
