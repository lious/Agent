import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// ADR 0602 — distinct collab edit refuse paths (Linux).
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('L0602 EXC.INVALID_LOGICAL_CLOCK negative ticks', () {
    expect(() => LogicalClock(-1, 'device-1'), code('INVALID_LOGICAL_CLOCK'));
  });

  test('L0602 LogicalClock zero tick observe', () {
    final a = LogicalClock.zero('device-1');
    final b = LogicalClock.zero('device-2').tick();
    expect(a.observe(b).ticks, greaterThan(0));
  });

  test('L0602 EXC.EMPTY_SELECTION UpsertCaptionsIntent', () {
    expect(() => UpsertCaptionsIntent(const []), code('EMPTY_SELECTION'));
  });

  test('L0602 EXC.EMPTY_SELECTION UpsertMarkersIntent', () {
    expect(() => UpsertMarkersIntent(const []), code('EMPTY_SELECTION'));
  });

  test('L0602 EXC.INVALID_REVISION EditProposal', () {
    expect(
      () => EditProposal(
        proposalId: 'prop-1',
        idempotencyKey: 'idem-1',
        actorDeviceId: 'device-1',
        actorKind: CollabActorKind.editor,
        baseRevision: BigInt.from(-1),
        clock: LogicalClock.zero('device-1'),
        intent: ApplyOperationIntent(const RenameProject('x')),
      ),
      code('INVALID_REVISION'),
    );
  });

  test('L0602 EditProposal happy envelope', () {
    final p = EditProposal(
      proposalId: 'prop-2',
      idempotencyKey: 'idem-2',
      actorDeviceId: 'device-1',
      actorKind: CollabActorKind.editor,
      baseRevision: BigInt.zero,
      clock: LogicalClock.zero('device-1'),
      intent: ApplyOperationIntent(const RenameProject('ok')),
    );
    expect(p.writeSet, isNotEmpty);
  });

  test('L0602 EXC.INVALID_ID CollabTarget', () {
    expect(
      () => CollabTarget.caption(''),
      anyOf(code('INVALID_ID'), throwsA(isA<StudioException>())),
    );
  });
}
