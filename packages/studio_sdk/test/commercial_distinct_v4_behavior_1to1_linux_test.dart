/// ADR 0608 — v4 1:1 BEHAVIOR coverage.
import 'package:studio_sdk/autosave_scheduler.dart';
import 'package:test/test.dart';

void main() {
  test('BEHAVIOR.type.studio_sdk.AutosaveScheduler distinct product assert', () {
    var n=0; final s=AutosaveScheduler(checkpoint: (){n++;}); s.onDurableCommit(); s.flush(); expect(n,1); s.dispose();
  });

}
