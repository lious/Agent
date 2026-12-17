import 'package:test/test.dart';

/// Task 12 S6: record which ends can run the same compositor. Honest fail for
/// unrunnable ends. Do NOT mark device / store / paid / I-010 / I-023 pass.
void main() {
  const matrix = <String, String>{
    'Linux': 'native studio_media CPU compositor runnable in this worktree when '
        'libstudio_media.so loads — not a claim of preview/export parity',
    'macOS': 'S6_ENDPOINT_COMPOSITOR_UNAVAILABLE — same native compositor build '
        'not verified in this worktree',
    'Windows': 'S6_ENDPOINT_COMPOSITOR_UNAVAILABLE — same native compositor build '
        'not verified in this worktree',
    'iOS': 'S6_ENDPOINT_COMPOSITOR_UNAVAILABLE — no device/store verification; '
        'honest fail',
    'Android': 'S6_ENDPOINT_COMPOSITOR_UNAVAILABLE — no device/store verification; '
        'honest fail',
    'Web': 'S6_ENDPOINT_COMPOSITOR_UNAVAILABLE — no studio_media wasm build '
        'verified; studio_web leaves compositor unset',
  };

  test('six endpoints listed with honest Linux-only runnable note', () {
    expect(matrix.keys, containsAll(['Linux', 'macOS', 'Windows', 'iOS', 'Android', 'Web']));
    expect(matrix['Linux'], contains('runnable'));
    for (final e in ['macOS', 'Windows', 'iOS', 'Android', 'Web']) {
      expect(matrix[e], contains('S6_ENDPOINT_COMPOSITOR_UNAVAILABLE'));
    }
  });

  test('does not claim device/store/paid acceptance', () {
    final joined = matrix.values.join(' ');
    expect(joined.toLowerCase(), isNot(contains('store pass')));
    expect(joined.toLowerCase(), isNot(contains('真机通过')));
    expect(joined, isNot(contains('I-010 pass')));
    expect(joined, isNot(contains('I-023 pass')));
  });
}
