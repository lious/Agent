import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_sdk/preview_cache.dart';
import 'package:test/test.dart';

/// Design v6 §6.4 S1: SourcePreviewFrame on the program-frame path must admit
/// dimensions up to the native FRAME_SIZE_LIMIT (2048), not product-cap at 128.
void main() {
  Map<String, dynamic> frame({
    required int width,
    required int height,
  }) =>
      {
        'width': width,
        'height': height,
        'rgba': List<int>.filled(width * height * 4, 0),
        'pts': '0',
        'startPts': '0',
        'timeBase': {'n': '1', 'd': 1},
        'packetsRead': 0,
      };

  test('SourcePreviewFrame accepts 180x320 program-frame size', () {
    final f = SourcePreviewFrame(frame(width: 180, height: 320));
    expect(f.width, 180);
    expect(f.height, 320);
    expect(f.rgba.length, 180 * 320 * 4);
  });

  test('SourcePreviewFrame accepts 2048 long edge (FRAME_SIZE_LIMIT)', () {
    final f = SourcePreviewFrame(frame(width: 2048, height: 1152));
    expect(f.width, 2048);
    expect(f.height, 1152);
  });

  test('SourcePreviewFrame still rejects above FRAME_SIZE_LIMIT', () {
    expect(
      () => SourcePreviewFrame(frame(width: 2049, height: 1)),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'PREVIEW_FRAME_INVALID',
        ),
      ),
    );
  });
}
