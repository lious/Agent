import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

void main() {
  test('admitS2ProgramEffects allows colorBasic and dissolve/luma only', () {
    expect(
      () => admitS2ProgramEffects(
        effectTypes: const ['colorBasic', 'crop', 'opacity'],
        transitionKinds: const ['dissolve'],
        hasLumaWipe: true,
      ),
      returnsNormally,
    );
  });

  test('admitS2ProgramEffects admits file LUT into the same compositor set', () {
    expect(
      () => admitS2ProgramEffects(
        effectTypes: const ['lut3d', 'fileLut'],
        transitionKinds: const [],
        hasLumaWipe: false,
      ),
      returnsNormally,
    );
  });

  test('admitS2ProgramEffects refuses other transition kinds', () {
    expect(
      () => admitS2ProgramEffects(
        effectTypes: const [],
        transitionKinds: const ['push'],
        hasLumaWipe: false,
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'S2_TRANSITION_KIND_UNSUPPORTED',
        ),
      ),
    );
  });
}
