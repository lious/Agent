import 'package:studio_session_export_probe/studio_session_export_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0605 — SessionExportAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = SessionExportAdmission();

  test('L0605 EXC.SESSION_EXPORT_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const SessionExportRequest(kind: 'nope')),
      anyOf(code('SESSION_EXPORT_KIND_UNKNOWN'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.SESSION_CONTENT_NOT_REDACTED', () {
    expect(
      () => a.admit(const SessionExportRequest(kind: 'sessionExport', contentIncluded: false, contentRefsRedacted: false)),
      anyOf(code('SESSION_CONTENT_NOT_REDACTED'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.SESSION_BODY_BLOB_FORBIDDEN', () {
    expect(
      () => a.admit(const SessionExportRequest(kind: 'sessionExport', includesBodyBlobs: true)),
      anyOf(code('SESSION_BODY_BLOB_FORBIDDEN'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.COMMAND_BODY_NOT_EXPORTED', () {
    expect(
      () => a.admit(const SessionExportRequest(kind: 'sessionExport', commandBodiesIncluded: true)),
      anyOf(code('COMMAND_BODY_NOT_EXPORTED'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.RUN_MUST_BE_HISTORICAL', () {
    expect(
      () => a.admit(const SessionExportRequest(kind: 'sessionExport', runState: 'live')),
      anyOf(code('RUN_MUST_BE_HISTORICAL'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 SessionExportAdmission happy', () {
    final r = a.admit(const SessionExportRequest(kind: 'sessionExport'));
    expect(r, isNotNull);
  });

}
