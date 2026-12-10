import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// Knife 2: file LUT / non-dissolve transitions cannot enter the same native
/// program compositor (no lut node; only dissolve + luma wipe). Keep honest
/// refuse — not a silent drop, not a claim of completion.
void main() {
  test('file LUT stays S2_LUT_FILE_NOT_IMPLEMENTED (cannot wire compositor)', () {
    expect(
      () => admitS2ProgramEffectsFromProjectJson({
        'effects': [
          {'type': 'lut3d', 'enabled': true, 'parameters': {}},
        ],
        'transitions': [],
      }),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'S2_LUT_FILE_NOT_IMPLEMENTED',
        ),
      ),
    );
  });

  test('push transition stays S2_TRANSITION_KIND_UNSUPPORTED', () {
    expect(
      () => admitS2ProgramEffectsFromProjectJson({
        'effects': [],
        'transitions': [
          {'kind': 'push'},
        ],
      }),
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
