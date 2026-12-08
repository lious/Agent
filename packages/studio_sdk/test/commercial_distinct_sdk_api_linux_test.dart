import 'package:studio_sdk/autosave_scheduler.dart';
import 'package:test/test.dart';

void main() {
  test('L0607 AutosaveScheduler rejects invalid policy', () {
    expect(
      () => AutosaveScheduler(
        checkpoint: () {},
        idle: Duration.zero,
      ),
      throwsArgumentError,
    );
  });

  test('L0607 AutosaveScheduler flush clears pending', () {
    var n = 0;
    final s = AutosaveScheduler(checkpoint: () { n++; });
    s.onDurableCommit();
    expect(s.pending, isTrue);
    s.flush();
    expect(s.pending, isFalse);
    expect(n, 1);
  });

  test('L0607 AutosaveScheduler dispose closes further commits', () {
    final s = AutosaveScheduler(checkpoint: () {});
    s.dispose();
    expect(() => s.onDurableCommit(), throwsStateError);
  });

  test('L0607 AutosaveScheduler commitLimit triggers attempt', () {
    var n = 0;
    final s = AutosaveScheduler(checkpoint: () { n++; }, commitLimit: 2, idle: const Duration(hours: 1), maximum: const Duration(hours: 2));
    s.onDurableCommit();
    s.onDurableCommit();
    expect(n, greaterThanOrEqualTo(1));
    s.dispose();
  });

  test('L0607 AutosaveScheduler surfaces checkpoint errors', () {
    final s = AutosaveScheduler(checkpoint: () { throw StateError('x'); });
    s.onDurableCommit();
    expect(() => s.flush(), throwsStateError);
    expect(s.lastError, isA<StateError>());
    s.dispose();
  });
}
