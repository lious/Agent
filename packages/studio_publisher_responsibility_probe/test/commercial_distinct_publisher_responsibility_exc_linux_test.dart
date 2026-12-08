import 'package:studio_publisher_responsibility_probe/studio_publisher_responsibility_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0604 — PublisherResponsibilityAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = PublisherResponsibilityAdmission();

  test('L0604 EXC.PUBLISHER_RESPONSIBILITY_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const PublisherResponsibilityRequest(
        kind: 'nope',
      )),
      code('PUBLISHER_RESPONSIBILITY_KIND_UNKNOWN'),
    );
  });

  test('L0604 EXC.USER_DOWNLOAD_DOES_NOT_EXEMPT_PUBLISHER', () {
    expect(
      () => a.admit(const PublisherResponsibilityRequest(
        kind: 'publisherResponsibility', userInitiatedDownload: true, userDownloadExemptsPublisher: true,
      )),
      code('USER_DOWNLOAD_DOES_NOT_EXEMPT_PUBLISHER'),
    );
  });

  test('L0604 PublisherResponsibilityAdmission happy', () {
    final r = a.admit(const PublisherResponsibilityRequest(
      kind: 'publisherResponsibility',
    ));
    expect(r, isNotNull);
  });

}
