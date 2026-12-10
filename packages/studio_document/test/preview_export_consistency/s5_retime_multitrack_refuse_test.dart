import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// Task 11 S5: speed change and multi-track not in program compositor yet.
void main() {
  test('admitS5ProgramScope refuses multiple video tracks', () {
    expect(
      () => admitS5ProgramScope(
        videoTrackCount: 2,
        clipRates: const [],
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'S5_MULTI_VIDEO_TRACK_NOT_IMPLEMENTED',
        ),
      ),
    );
  });

  test('admitS5ProgramScope refuses rate != 1', () {
    expect(
      () => admitS5ProgramScope(
        videoTrackCount: 1,
        clipRates: [Q.of(2)],
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'RETIME_RENDER_NOT_IMPLEMENTED',
        ),
      ),
    );
  });

  test('admitS5ProgramScope allows single track rate=1', () {
    expect(
      () => admitS5ProgramScope(
        videoTrackCount: 1,
        clipRates: [Q.of(1)],
      ),
      returnsNormally,
    );
    expect(
      () => admitS5ProgramScope(
        videoTrackCount: 0,
        clipRates: const [],
      ),
      returnsNormally,
    );
  });
}
