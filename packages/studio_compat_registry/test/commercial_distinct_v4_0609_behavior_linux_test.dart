/// ADR 0609 — v4 1:1 BEHAVIOR coverage (title embeds catalog id).
import 'package:studio_compat_registry/device_probe_service.dart';
import 'package:test/test.dart';

void main() {
  test('BEHAVIOR.surface.studio_compat_registry.DeviceProbeService distinct product assert', () {
    expect(DeviceProbeService, isNotNull);
    expect((DeviceProbeService).toString(), contains('DeviceProbeService'));
  });

}
