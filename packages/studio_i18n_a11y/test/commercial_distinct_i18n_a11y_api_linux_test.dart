import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_i18n_a11y library surface.
void main() {
  test('L0607 studio_i18n_a11y StudioException refuse token shape', () {
    const e = StudioException('PROBE_SURFACE_REFUSE');
    expect(e.code, 'PROBE_SURFACE_REFUSE');
  });
}
