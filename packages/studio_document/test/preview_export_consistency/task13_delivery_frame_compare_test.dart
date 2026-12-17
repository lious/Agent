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

  test('measureDeliveryFramePixelDiff reports max channel and differing pixels',
      () {
    final a = List<int>.filled(16, 0); // 2x2 RGBA
    final b = List<int>.filled(16, 0);
    b[0] = 10; // R of pixel 0
    b[5] = 3; // G of pixel 1
    final diff = measureDeliveryFramePixelDiff(
      preview: frame(1, a),
      exportSample: frame(1, b),
    );
    expect(diff.deliveryFrameIndex, 1);
    expect(diff.maxChannelDelta, 10);
    expect(diff.differingPixelCount, 2);
    expect(diff.byteCount, 16);
    expect(diff.identical, isFalse);
  });

  test('measureDeliveryFramePixelDiff identical when equal', () {
    final rgba = List<int>.filled(16, 7);
    final diff = measureDeliveryFramePixelDiff(
      preview: frame(2, rgba),
      exportSample: frame(2, List<int>.from(rgba)),
    );
    expect(diff.maxChannelDelta, 0);
    expect(diff.differingPixelCount, 0);
    expect(diff.identical, isTrue);
  });

  test('measureDeliveryFramePixelDiff reports per-channel max and differing counts',
      () {
    final a = List<int>.filled(16, 0); // 2x2 RGBA
    final b = List<int>.filled(16, 0);
    b[0] = 10; // R pixel0
    b[5] = 3; // G pixel1
    b[10] = 7; // B pixel2
    b[15] = 1; // A pixel3
    final diff = measureDeliveryFramePixelDiff(
      preview: frame(4, a),
      exportSample: frame(4, b),
    );
    expect(diff.maxChannelDeltaR, 10);
    expect(diff.maxChannelDeltaG, 3);
    expect(diff.maxChannelDeltaB, 7);
    expect(diff.maxChannelDeltaA, 1);
    expect(diff.differingPixelCountR, 1);
    expect(diff.differingPixelCountG, 1);
    expect(diff.differingPixelCountB, 1);
    expect(diff.differingPixelCountA, 1);
    expect(diff.maxChannelDelta, 10);
    expect(diff.differingPixelCount, 4);
    expect(diff.toJson()['maxChannelDeltaR'], 10);
    expect(diff.toJson()['differingPixelCountG'], 1);
  });
}
