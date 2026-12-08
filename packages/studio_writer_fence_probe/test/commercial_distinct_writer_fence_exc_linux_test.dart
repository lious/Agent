import 'package:studio_writer_fence_probe/studio_writer_fence_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0604 — WriterFenceAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = WriterFenceAdmission();

  test('L0604 EXC.STEAL_LIVE_LOCK_FORBIDDEN', () {
    expect(
      () => a.admit(const WriterFenceRequest(
        lockLive: true, stealByExpiryOnly: true,
      )),
      code('STEAL_LIVE_LOCK_FORBIDDEN'),
    );
  });

  test('L0604 EXC.STALE_WRITER', () {
    expect(
      () => a.admit(const WriterFenceRequest(
        staleWorkerResult: true, mutatesHead: true,
      )),
      code('STALE_WRITER'),
    );
  });

  test('L0604 WriterFenceAdmission happy', () {
    final r = a.admit(const WriterFenceRequest(
      lockLive: false, stealByExpiryOnly: true,
    ));
    expect(r, isNotNull);
  });

}
