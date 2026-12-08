import 'package:studio_video_tools/studio_video_tools.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_video_tools library surface.
void main() {
  test('L0607 studio_video_tools StudioException refuse token shape', () {
    const e = StudioException('PROBE_SURFACE_REFUSE');
    expect(e.code, 'PROBE_SURFACE_REFUSE');
  });
}
