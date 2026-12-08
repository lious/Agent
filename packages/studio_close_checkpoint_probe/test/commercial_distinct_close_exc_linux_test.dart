import 'package:studio_close_checkpoint_probe/studio_close_checkpoint_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0603 — CloseCheckpointAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = CloseCheckpointAdmission();

  test('L0603 EXC.CLOSE_TRIGGER_UNKNOWN', () {
    expect(
      () => a.admit(const CloseCheckpointRequest(
        trigger: 'save',
        checkpointRequestedImmediately: true,
      )),
      code('CLOSE_TRIGGER_UNKNOWN'),
    );
  });

  test('L0603 EXC.CLOSE_MUST_NOT_WAIT long generation', () {
    expect(
      () => a.admit(const CloseCheckpointRequest(
        trigger: 'close',
        checkpointRequestedImmediately: true,
        waitsForLongGeneration: true,
      )),
      code('CLOSE_MUST_NOT_WAIT'),
    );
  });

  test('L0603 EXC.CLOSE_MUST_NOT_WAIT zip', () {
    expect(
      () => a.admit(const CloseCheckpointRequest(
        trigger: 'background',
        checkpointRequestedImmediately: true,
        waitsForZip: true,
      )),
      code('CLOSE_MUST_NOT_WAIT'),
    );
  });

  test('L0603 EXC.CHECKPOINT_REQUIRED_IMMEDIATELY', () {
    expect(
      () => a.admit(const CloseCheckpointRequest(
        trigger: 'projectSwitch',
        checkpointRequestedImmediately: false,
      )),
      code('CHECKPOINT_REQUIRED_IMMEDIATELY'),
    );
  });

  test('L0603 CloseCheckpointAdmission happy close', () {
    final r = a.admit(const CloseCheckpointRequest(
      trigger: 'close',
      checkpointRequestedImmediately: true,
      localRecoveryPointRetained: true,
    ));
    expect(r.checkpointRequested, isTrue);
  });

  test('L0603 CloseCheckpointAdmission desktopExit retains recovery', () {
    final r = a.admit(const CloseCheckpointRequest(
      trigger: 'desktopExit',
      checkpointRequestedImmediately: true,
      localRecoveryPointRetained: true,
    ));
    expect(r.localRecoveryPointRetained, isTrue);
  });

  test('L0603 EXC.EXTERNAL_FILE_NOT_WRITTEN unfinished package claim', () {
    expect(
      () => a.admit(const CloseCheckpointRequest(
        trigger: 'close',
        checkpointRequestedImmediately: true,
        externalPackageUnfinished: true,
        claimsExternalFileWritten: true,
        localRecoveryPointRetained: true,
      )),
      code('EXTERNAL_FILE_NOT_WRITTEN'),
    );
  });

  test('L0603 EXC.LOCAL_RECOVERY_POINT_REQUIRED desktopExit', () {
    expect(
      () => a.admit(const CloseCheckpointRequest(
        trigger: 'desktopExit',
        checkpointRequestedImmediately: true,
        externalPackageUnfinished: true,
        localRecoveryPointRetained: false,
      )),
      code('LOCAL_RECOVERY_POINT_REQUIRED'),
    );
  });

  test('L0603 EXC.UNBOUNDED_BACKGROUND_TASK_FORBIDDEN exact', () {
    expect(
      () => a.admit(const CloseCheckpointRequest(
        trigger: 'mobileOsExpiry',
        checkpointRequestedImmediately: true,
        unboundedBackgroundTask: true,
      )),
      code('UNBOUNDED_BACKGROUND_TASK_FORBIDDEN'),
    );
  });
}
