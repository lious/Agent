import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_hw_codec_ports/studio_hw_codec_ports.dart';
import 'package:test/test.dart';

void main() {
  test('10-reopen lifecycle leaves 0 Surface/JNI leaks', () {
    final port = AndroidMediaCodecBridge();
    const id = 'sku-1080p30';
    port.reopenCycle(id);
    expect(port.reopenCountOf(id), 10);
    expect(port.publishedOutputsOf(id), 11);
    port.close(id);
    expect(port.ledger.liveCount, 0);
    expect(port.ledger.liveCountWhere(kind: HwHandleKind.surface), 0);
    expect(port.ledger.liveCountWhere(kind: HwHandleKind.jniRef), 0);
  });

  test('device-lost recovery releases handles and requires a reopen', () {
    final port = AndroidMediaCodecBridge();
    final id = port.openSession();
    port.encodeFrame(id);
    port.notifyDeviceLost();
    expect(port.stateOf(id), HwSessionState.deviceLost);
    expect(port.ledger.liveCount, 0);
    expect(
      () => port.encodeFrame(id),
      throwsA(
        isA<StudioException>().having(
          (error) => error.code,
          'code',
          deviceLostRecoverable,
        ),
      ),
    );
    port.recover();
    expect(port.recoveries, 1);
    final reopened = port.openSession(sessionId: id);
    expect(reopened, id);
    final result = port.encodeFrame(id);
    expect(result.published, isTrue);
    port.close(id);
    expect(port.ledger.liveCount, 0);
  });

  test('encode failure publishes 0 empty outputs', () {
    final port = AndroidMediaCodecBridge();
    final id = port.openSession();
    final result = port.encodeFrame(id, fail: true);
    expect(result.published, isFalse);
    expect(result.bytes, 0);
    expect(result.completed, isFalse);
    expect(result.statusCode, emptyExportPublishForbidden);
    expect(port.emptyOutputsPublished, 0);
    expect(port.stateOf(id), HwSessionState.failed);
    port.close(id);
    expect(port.ledger.liveCount, 0);
  });
}
