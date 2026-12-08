import 'package:studio_delete_kind_probe/studio_delete_kind_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0604 — DeleteKindAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = DeleteKindAdmission();

  test('L0604 EXC.DELETE_KIND_UNKNOWN kind', () {
    expect(
      () => a.admit(const DeleteKindRequest(
        kind: 'nope', target: 'session', treatedAs: 'session',
      )),
      code('DELETE_KIND_UNKNOWN'),
    );
  });

  test('L0604 EXC.SESSION_DELETE_NOT_PROJECT', () {
    expect(
      () => a.admit(const DeleteKindRequest(
        kind: 'deleteKind', target: 'session', treatedAs: 'project',
      )),
      code('SESSION_DELETE_NOT_PROJECT'),
    );
  });

  test('L0604 EXC.PROJECT_DELETE_NOT_SESSION', () {
    expect(
      () => a.admit(const DeleteKindRequest(
        kind: 'deleteKind', target: 'project', treatedAs: 'session',
      )),
      code('PROJECT_DELETE_NOT_SESSION'),
    );
  });

  test('L0604 DeleteKindAdmission happy session', () {
    final r = a.admit(const DeleteKindRequest(
      kind: 'deleteKind', target: 'session', treatedAs: 'session',
    ));
    expect(r, isNotNull);
  });

}
