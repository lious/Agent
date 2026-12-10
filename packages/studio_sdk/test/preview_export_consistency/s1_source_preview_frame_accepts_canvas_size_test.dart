import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_sdk/preview_cache.dart';
import 'package:test/test.dart';

/// Design v6 §6.4 S1: SourcePreviewFrame on the program-frame path must admit
/// dimensions up to the native FRAME_SIZE_LIMIT (8192), not product-cap at 128.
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

  test('SourcePreviewFrame accepts 3840x2160 (raised FRAME_SIZE_LIMIT)', () {
    final f = SourcePreviewFrame(frame(width: 3840, height: 2160));
    expect(f.width, 3840);
    expect(f.height, 2160);
  });

  test('SourcePreviewFrame accepts 8192 long edge (schema FRAME_SIZE_LIMIT)', () {
    final f = SourcePreviewFrame(frame(width: 8192, height: 1152));
    expect(f.width, 8192);
    expect(f.height, 1152);
  });

  test('SourcePreviewFrame still rejects above FRAME_SIZE_LIMIT', () {
    expect(
      () => SourcePreviewFrame(frame(width: 8193, height: 1)),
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
