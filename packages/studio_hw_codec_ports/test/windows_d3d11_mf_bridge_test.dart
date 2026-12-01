import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_hw_codec_ports/studio_hw_codec_ports.dart';
import 'package:test/test.dart';

void main() {
  test('NV12 and CPU copy paths are reported explicitly', () {
    final nv12 = WindowsD3d11MfBridge(texturePath: WindowsTexturePath.nv12);
    final nv12Session = nv12.openSession();
    final nv12Result = nv12.encodeFrame(nv12Session);
    expect(nv12.reportsNv12, isTrue);
    expect(nv12.reportsCpuCopy, isFalse);
    expect(nv12Result.executionPath, HwExecutionPath.hardware);
    expect(nv12Result.fallbackReason, isNull);
    nv12.close(nv12Session);

    final copy = WindowsD3d11MfBridge(texturePath: WindowsTexturePath.cpuCopy);
    final copySession = copy.openSession();
    final copyResult = copy.encodeFrame(copySession);
    expect(copy.reportsCpuCopy, isTrue);
    expect(copyResult.executionPath, HwExecutionPath.cpuFallback);
    expect(copyResult.fallbackReason, contains('CPU copy'));
    expect(copyResult.isHardware, isFalse);
    copy.close(copySession);
  });

  test('COM thread affinity and Release pairing are enforced', () {
    final port = WindowsD3d11MfBridge(threadToken: 7);
    final session = port.openSession();
    final texture = port.acquireTexture(session);
    expect(
      () => port.releaseOnThread(texture.id, threadToken: 8),
      throwsA(
        isA<StudioException>().having(
          (error) => error.code,
          'code',
          hwComThreadAffinity,
        ),
      ),
    );
    port.releaseOnThread(texture.id, threadToken: 7);
    expect(
      () => port.releaseOnThread(texture.id, threadToken: 7),
      throwsA(
        isA<StudioException>().having(
          (error) => error.code,
          'code',
          hwHandleDoubleRelease,
        ),
      ),
    );
    port.close(session);
    expect(port.ledger.liveCount, 0);
  });

  test('device reset refuses stale D3D11 textures', () {
    final port = WindowsD3d11MfBridge();
    final session = port.openSession();
    final stale = port.acquireTexture(session);
    port.resetDevice();
    expect(
      () => port.encodeFrame(session, textureId: stale.id),
      throwsA(
        isA<StudioException>().having(
          (error) => error.code,
          'code',
          d3d11DeviceResetStaleTexture,
        ),
      ),
    );
    expect(
      () => port.releaseOnThread(stale.id, threadToken: port.threadToken),
      throwsA(
        isA<StudioException>().having(
          (error) => error.code,
          'code',
          'D3D11_DEVICE_RESET_STALE_TEXTURE',
        ),
      ),
    );
    final fresh = port.acquireTexture(session);
    final result = port.encodeFrame(session, textureId: fresh.id);
    expect(result.published, isTrue);
    port.releaseOnThread(fresh.id, threadToken: port.threadToken);
    port.close(session);
    expect(port.ledger.liveCount, 0);
  });
}
