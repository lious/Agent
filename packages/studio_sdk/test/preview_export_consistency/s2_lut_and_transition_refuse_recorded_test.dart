import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// Knife 2: file LUT enters the same program compositor (design 3.11 item 9).
/// Non-dissolve transitions still refuse honestly.
void main() {
  test('file LUT is admitted for compositor evaluation (design 3.11 item 9)', () {
    expect(
      () => admitS2ProgramEffectsFromProjectJson({
        'effects': [
          {'type': 'lut3d', 'enabled': true, 'parameters': {}},
        ],
        'transitions': [],
      }),
      returnsNormally,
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
