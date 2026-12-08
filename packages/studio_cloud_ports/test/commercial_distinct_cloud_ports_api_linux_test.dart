import 'package:studio_cloud_ports/studio_cloud_ports.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_cloud_ports library surface.
void main() {
  test('L0607 studio_cloud_ports StudioException refuse token shape', () {
    const e = StudioException('PROBE_SURFACE_REFUSE');
    expect(e.code, 'PROBE_SURFACE_REFUSE');
  });
}
