import 'package:studio_media/studio_media.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_media library surface.
void main() {
  test('L0607 studio_media StudioException refuse token shape', () {
    const e = StudioException('PROBE_SURFACE_REFUSE');
    expect(e.code, 'PROBE_SURFACE_REFUSE');
  });
}
