import 'package:studio_hw_codec_ports/studio_hw_codec_ports.dart';
import 'package:test/test.dart';

void main() {
  test('DMA-BUF modifier mismatch is an explicit CPU copy', () {
    final port = LinuxVaapiPipeWireBridge(
      modifierMatches: false,
      renderNodePresent: true,
    );
    final id = port.openSession();
    expect(port.reportsModifierMismatch, isTrue);
    expect(port.lastSelection?.executionPath, HwExecutionPath.cpuFallback);
    expect(port.lastSelection?.fallbackReason, contains('modifier'));
    final result = port.encodeFrame(id);
    expect(result.executionPath, HwExecutionPath.cpuFallback);
    expect(result.statusCode, modifierMismatchCpuCopy);
    expect(result.fallbackReason, contains('CPU copy'));
    port.close(id);
    expect(port.ledger.liveCount, 0);
  });

  test('100-round cancel leaves 0 DMA-BUF fds', () {
    final port = LinuxVaapiPipeWireBridge(renderNodePresent: false);
    for (var i = 0; i < 100; i++) {
      final id = port.openSession();
      port.encodeFrame(id);
      port.cancel(id);
    }
    expect(port.ledger.liveCount, 0);
    expect(port.ledger.liveCountWhere(kind: HwHandleKind.dmaBufFd), 0);
    expect(port.ledger.doubleReleaseAttempts, 0);
  });

  test('missing render node never claims a hardware path', () {
    final port = LinuxVaapiPipeWireBridge(renderNodePresent: false);
    final id = port.openSession();
    final result = port.encodeFrame(id);
    expect(result.executionPath, HwExecutionPath.cpuFallback);
    expect(result.fallbackReason, contains('render node'));
    port.close(id);
  });
}
