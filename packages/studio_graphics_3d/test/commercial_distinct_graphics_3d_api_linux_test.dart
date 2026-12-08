import 'package:studio_graphics_3d/studio_graphics_3d.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_graphics_3d library surface.
void main() {
  test('L0607 studio_graphics_3d StudioException refuse token shape', () {
    const e = StudioException('PROBE_SURFACE_REFUSE');
    expect(e.code, 'PROBE_SURFACE_REFUSE');
  });
}
