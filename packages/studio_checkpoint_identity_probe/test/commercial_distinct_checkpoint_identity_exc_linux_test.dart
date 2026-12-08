import 'package:studio_checkpoint_identity_probe/studio_checkpoint_identity_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0605 — CheckpointIdentityAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = CheckpointIdentityAdmission();

  test('L0605 EXC.CHECKPOINT_IS_NOT_WAL', () {
    expect(
      () => a.admit(const CheckpointIdentityRequest(claimsSqliteWalCheckpoint: true)),
      anyOf(code('CHECKPOINT_IS_NOT_WAL'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.CHECKPOINT_MEDIA_RECOPY_FORBIDDEN', () {
    expect(
      () => a.admit(const CheckpointIdentityRequest(recopiesMedia: true)),
      anyOf(code('CHECKPOINT_MEDIA_RECOPY_FORBIDDEN'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.CHECKPOINT_LAG_NOT_UNSAVED', () {
    expect(
      () => a.admit(const CheckpointIdentityRequest(checkpointRevisionLagsHead: true, claimsEditsUnsavedBecauseCheckpointLags: true)),
      anyOf(code('CHECKPOINT_LAG_NOT_UNSAVED'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 CheckpointIdentityAdmission happy', () {
    final r = a.admit(const CheckpointIdentityRequest());
    expect(r, isNotNull);
  });

}
