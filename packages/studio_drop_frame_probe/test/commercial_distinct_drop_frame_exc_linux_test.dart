import 'package:studio_drop_frame_probe/studio_drop_frame_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0604 — DropFrameAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = DropFrameAdmission();

  test('L0604 EXC.DROP_FRAME_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const DropFrameRequest(
        kind: 'nope',
      )),
      code('DROP_FRAME_KIND_UNKNOWN'),
    );
  });

  test('L0604 EXC.DROP_FRAME_DELETES_MEDIA', () {
    expect(
      () => a.admit(const DropFrameRequest(
        kind: 'dropFrameDisplay', deletesMediaFrames: true,
      )),
      code('DROP_FRAME_DELETES_MEDIA'),
    );
  });

  test('L0604 DropFrameAdmission happy', () {
    final r = a.admit(const DropFrameRequest(
      kind: 'dropFrameDisplay',
    ));
    expect(r, isNotNull);
  });

}
