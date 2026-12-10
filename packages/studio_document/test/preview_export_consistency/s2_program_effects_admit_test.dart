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

  test('admitS2ProgramEffects refuses file LUT as not implemented', () {
    expect(
      () => admitS2ProgramEffects(
        effectTypes: const ['lut3d'],
        transitionKinds: const [],
        hasLumaWipe: false,
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'S2_LUT_FILE_NOT_IMPLEMENTED',
        ),
      ),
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
