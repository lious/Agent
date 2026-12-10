import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

void main() {
  ProgramFramePixels frame(int index, List<int> rgba, {int w = 2, int h = 2}) {
    return ProgramFramePixels(
      frame: ProgramFrame(
        deliveryFrameIndex: index,
        effectEvaluationId: 't13-$index',
      ),
      width: w,
      height: h,
      rgba: Uint8List.fromList(rgba),
    );
  }

  test('sameDeliveryFramePixels true for identical buffers', () {
    final rgba = List<int>.filled(2 * 2 * 4, 0);
    rgba[0] = 10;
    expect(
      sameDeliveryFramePixels(
        preview: frame(3, rgba),
        exportSample: frame(3, List<int>.from(rgba)),
      ),
      isTrue,
    );
  });

  test('sameDeliveryFramePixels false when pixels differ', () {
    final a = List<int>.filled(16, 0);
    final b = List<int>.filled(16, 0)..[0] = 1;
    expect(
      sameDeliveryFramePixels(
        preview: frame(0, a),
        exportSample: frame(0, b),
      ),
      isFalse,
    );
  });

  test('sameDeliveryFramePixels refuses mismatched delivery index', () {
    final rgba = List<int>.filled(16, 0);
    expect(
      () => sameDeliveryFramePixels(
        preview: frame(0, rgba),
        exportSample: frame(1, rgba),
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'TASK13_DELIVERY_FRAME_INDEX_MISMATCH',
        ),
      ),
    );
  });
}
