import 'package:studio_artifact_kind_probe/studio_artifact_kind_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0604 — ArtifactKindAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = ArtifactKindAdmission();

  test('L0604 EXC.ARTIFACT_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const ArtifactKindRequest(
        kind: 'nope',
      )),
      code('ARTIFACT_KIND_UNKNOWN'),
    );
  });

  test('L0604 EXC.EXPORT_NOT_EDITABLE_PROJECT', () {
    expect(
      () => a.admit(const ArtifactKindRequest(
        kind: 'finishedExport', usedAsEditableProject: true,
      )),
      code('EXPORT_NOT_EDITABLE_PROJECT'),
    );
  });

  test('L0604 EXC.PROVIDER_WRITTEN_NOT_SYNCED', () {
    expect(
      () => a.admit(const ArtifactKindRequest(
        kind: 'sync', providerWritten: true, claimedDeviceSynced: true, remoteDeviceAck: false,
      )),
      code('PROVIDER_WRITTEN_NOT_SYNCED'),
    );
  });

  test('L0604 ArtifactKindAdmission happy backup', () {
    final r = a.admit(const ArtifactKindRequest(
      kind: 'backup',
    ));
    expect(r, isNotNull);
  });

}
