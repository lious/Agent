import 'package:studio_proxy_seek_probe/studio_proxy_seek_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_proxy_seek_probe with a real admission fixture.
void main() {
  test('L0607 ProxySourceSeekAdmission constructs', () {
    final a = ProxySourceSeekAdmission();
    expect(a, isNotNull);
  });

  test('L0607 ProxySourceSeekAdmission runtime type name', () {
    expect(ProxySourceSeekAdmission().runtimeType.toString(), contains('Admission'));
  });
}
