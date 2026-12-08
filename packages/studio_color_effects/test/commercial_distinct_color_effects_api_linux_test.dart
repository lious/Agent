import 'package:studio_color_effects/studio_color_effects.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_color_effects library surface.
void main() {
  test('L0607 studio_color_effects StudioException refuse token shape', () {
    const e = StudioException('PROBE_SURFACE_REFUSE');
    expect(e.code, 'PROBE_SURFACE_REFUSE');
  });
}
