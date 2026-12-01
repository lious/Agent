import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_hw_codec_ports/studio_hw_codec_ports.dart';
import 'package:test/test.dart';

void main() {
  test('iOS refuses a static FFmpeg LGPL backend', () {
    expect(
      () => AppleVideoToolboxBridge(
        runtime: AppleRuntime.ios,
        backend: AppleCodecBackend.ffmpegLgplVideotoolbox,
      ),
      throwsA(
        isA<StudioException>().having(
          (error) => error.code,
          'code',
          hwCodecGplForbidden,
        ),
      ),
    );
    final ios = AppleVideoToolboxBridge(runtime: AppleRuntime.ios);
    expect(ios.allowsIosStaticFfmpegLgpl, isFalse);
    expect(ios.resolvedBackend, AppleCodecBackend.nativeAvfoundation);
  });

  test(
    'CV/CF handles are single-release and 100 cancel rounds leak nothing',
    () {
      final port = AppleVideoToolboxBridge(runtime: AppleRuntime.macos);
      final session = port.openSession();
      final extra = port.retainPool(session, HwHandleKind.cvPixelBuffer);
      expect(port.ledger.liveCount, greaterThan(0));
      port.releaseHandle(extra.id);
      expect(
        () => port.releaseHandle(extra.id),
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

      for (var i = 0; i < 100; i++) {
        final id = port.openSession();
        port.retainPool(id, HwHandleKind.cvPixelBuffer);
        port.retainPool(id, HwHandleKind.cfTypeRef);
        port.cancel(id);
      }
      expect(port.ledger.liveCount, 0);
      expect(port.ledger.doubleReleaseAttempts, 1);
    },
  );

  test('background expiration checkpoints and never fake-completes', () {
    final port = AppleVideoToolboxBridge(runtime: AppleRuntime.ios);
    final id = port.openSession();
    port.encodeFrame(id);
    final result = port.expireBackground(id);
    expect(result.statusCode, backgroundCheckpointSaved);
    expect(result.statusCode, 'BACKGROUND_CHECKPOINT_SAVED');
    expect(result.completed, isFalse);
    expect(result.published, isFalse);
    expect(port.fakeCompletedOnBackground, isFalse);
    expect(port.stateOf(id), HwSessionState.checkpointed);
    expect(port.ledger.liveCount, 0);
    expect(
      () => port.encodeFrame(id),
      throwsA(
        isA<StudioException>().having(
          (error) => error.code,
          'code',
          backgroundCheckpointSaved,
        ),
      ),
    );
  });
}
