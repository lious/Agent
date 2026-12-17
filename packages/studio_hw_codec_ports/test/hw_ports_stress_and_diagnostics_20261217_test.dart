import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_hw_codec_ports/studio_hw_codec_ports.dart';
import 'package:test/test.dart';

Matcher _throwsStudioCode(String code) => throwsA(
  isA<StudioException>().having((e) => e.code, 'code', code),
);

void main() {
  group('I-019 LinuxVaapiPipeWireBridge 100-round stress & DMA-BUF contract', () {
    test('100 rounds open -> cancel -> close leave zero live handles and zero double-releases', () {
      final bridge = LinuxVaapiPipeWireBridge(renderNodePresent: false);
      for (var i = 0; i < 100; i++) {
        final id = bridge.openSession();
        expect(bridge.ledger.liveCount, 3);
        final res = bridge.encodeFrame(id);
        expect(res.executionPath, HwExecutionPath.cpuFallback);
        bridge.cancel(id);
        expect(bridge.stateOf(id), HwSessionState.canceled);
        expect(bridge.ledger.liveCount, 0);
        bridge.close(id);
        expect(bridge.stateOf(id), HwSessionState.closed);
        expect(bridge.ledger.liveCount, 0);
      }
      expect(bridge.ledger.allocationCount, 300);
      expect(bridge.ledger.releasedCount, 300);
      expect(bridge.ledger.liveCount, 0);
      expect(bridge.ledger.doubleReleaseAttempts, 0);
      bridge.ledger.assertNoLiveHandles();
    });

    test('DMA-BUF modifier mismatch throws MODIFIER_MISMATCH_CPU_COPY and records CPU fallback', () {
      final bridge = LinuxVaapiPipeWireBridge(
        modifierMatches: false,
        renderNodePresent: true,
      );
      final id = bridge.openSession();
      expect(
        () => bridge.importDmaBuf(id, modifier: 0xdeadbeef),
        _throwsStudioCode(modifierMismatchCpuCopy),
      );
      final result = bridge.encodeFrame(id);
      expect(result.executionPath, HwExecutionPath.cpuFallback);
      expect(result.statusCode, modifierMismatchCpuCopy);
      expect(result.fallbackReason, contains('DMA-BUF modifier mismatch'));
      bridge.close(id);
      bridge.ledger.assertNoLiveHandles();
      expect(bridge.ledger.doubleReleaseAttempts, 0);
    });
  });

  group('I-016 AppleVideoToolboxBridge 100-round stress & background checkpoint', () {
    test('100 rounds cancel leave zero CV/CF handle leaks', () {
      final bridge = AppleVideoToolboxBridge(runtime: AppleRuntime.macos);
      for (var i = 0; i < 100; i++) {
        final id = bridge.openSession();
        bridge.retainPool(id, HwHandleKind.cvPixelBuffer);
        bridge.retainPool(id, HwHandleKind.cfTypeRef);
        expect(bridge.ledger.liveCount, 4);
        bridge.cancel(id);
        expect(bridge.stateOf(id), HwSessionState.canceled);
        expect(bridge.ledger.liveCount, 0);
      }
      expect(bridge.ledger.allocationCount, 400);
      expect(bridge.ledger.releasedCount, 400);
      expect(bridge.ledger.doubleReleaseAttempts, 0);
      bridge.ledger.assertNoLiveHandles();
    });

    test('background expiration records BACKGROUND_CHECKPOINT_SAVED without fake completion or double-release', () {
      final bridge = AppleVideoToolboxBridge(runtime: AppleRuntime.ios);
      final id = bridge.openSession();
      final expired = bridge.expireBackground(id);
      expect(expired.published, isFalse);
      expect(expired.completed, isFalse);
      expect(expired.statusCode, backgroundCheckpointSaved);
      expect(bridge.fakeCompletedOnBackground, isFalse);
      expect(bridge.stateOf(id), HwSessionState.checkpointed);
      expect(bridge.ledger.liveCount, 0);

      expect(
        () => bridge.encodeFrame(id),
        _throwsStudioCode(backgroundCheckpointSaved),
      );

      // Closing and reopening after checkpoint does not double-release.
      bridge.close(id);
      expect(bridge.ledger.doubleReleaseAttempts, 0);

      final resumed = bridge.openSession(sessionId: id);
      expect(bridge.stateOf(resumed), HwSessionState.open);
      final encoded = bridge.encodeFrame(resumed);
      expect(encoded.published, isTrue);
      bridge.close(resumed);
      bridge.ledger.assertNoLiveHandles();
      expect(bridge.ledger.doubleReleaseAttempts, 0);
    });
  });

  group('I-017 AndroidMediaCodecBridge reopen lifecycle & device-lost recovery', () {
    test('10 consecutive reopens leave zero Surface/JNI/AAudio leaks', () {
      final bridge = AndroidMediaCodecBridge();
      bridge.reopenCycle('android-1080p30', times: 10);
      expect(bridge.reopenCountOf('android-1080p30'), 10);
      expect(bridge.publishedOutputsOf('android-1080p30'), 11);
      bridge.close('android-1080p30');
      bridge.ledger.assertNoLiveHandles();
      expect(bridge.ledger.doubleReleaseAttempts, 0);
    });

    test('DEVICE_LOST_RECOVERABLE recovery and EMPTY_EXPORT_PUBLISH_FORBIDDEN guard', () {
      final bridge = AndroidMediaCodecBridge();
      final id = bridge.openSession(sessionId: 'android-recover');
      expect(bridge.ledger.liveCount, 3);

      final failed = bridge.encodeFrame(id, fail: true);
      expect(failed.published, isFalse);
      expect(failed.bytes, 0);
      expect(failed.completed, isFalse);
      expect(failed.statusCode, emptyExportPublishForbidden);
      expect(bridge.emptyOutputsPublished, 0);

      bridge.notifyDeviceLost();
      expect(bridge.ledger.liveCount, 0);
      expect(
        () => bridge.openSession(),
        _throwsStudioCode(deviceLostRecoverable),
      );
      expect(
        () => bridge.encodeFrame(id),
        _throwsStudioCode(deviceLostRecoverable),
      );

      bridge.recover();
      expect(bridge.recoveries, 1);
      final reopened = bridge.openSession(sessionId: id);
      final ok = bridge.encodeFrame(reopened);
      expect(ok.published, isTrue);
      bridge.close(reopened);
      bridge.ledger.assertNoLiveHandles();
      expect(bridge.ledger.doubleReleaseAttempts, 0);
    });
  });

  group('I-018 WindowsD3d11MfBridge COM affinity & D3D11 device reset', () {
    test('100 rounds cancel leave zero D3D11/COM leaks', () {
      final bridge = WindowsD3d11MfBridge(threadToken: 7);
      for (var i = 0; i < 100; i++) {
        final id = bridge.openSession();
        bridge.acquireTexture(id);
        expect(bridge.ledger.liveCount, 3);
        bridge.cancel(id);
        expect(bridge.ledger.liveCount, 0);
      }
      expect(bridge.ledger.allocationCount, 300);
      expect(bridge.ledger.releasedCount, 300);
      expect(bridge.ledger.doubleReleaseAttempts, 0);
      bridge.ledger.assertNoLiveHandles();
    });

    test('COM thread affinity violation and D3D11 device reset stale texture refusal', () {
      final bridge = WindowsD3d11MfBridge(threadToken: 11);
      final id = bridge.openSession();
      final tex = bridge.acquireTexture(id);

      expect(
        () => bridge.releaseOnThread(tex.id, threadToken: 99),
        _throwsStudioCode(hwComThreadAffinity),
      );

      bridge.resetDevice();
      expect(
        () => bridge.encodeFrame(id, textureId: tex.id),
        _throwsStudioCode(d3d11DeviceResetStaleTexture),
      );
      expect(
        () => bridge.releaseOnThread(tex.id, threadToken: 11),
        _throwsStudioCode(d3d11DeviceResetStaleTexture),
      );

      // Closing releases old handles cleanly on the owning COM thread.
      bridge.close(id);
      bridge.ledger.assertNoLiveHandles();
      expect(bridge.ledger.doubleReleaseAttempts, 0);
    });
  });

  group('HwPortDiagnosticsReport read-only aggregation & honest maturity', () {
    List<HwCodecPort> makeFourBridges() => [
      AppleVideoToolboxBridge(runtime: AppleRuntime.macos),
      AndroidMediaCodecBridge(),
      WindowsD3d11MfBridge(texturePath: WindowsTexturePath.cpuCopy),
      LinuxVaapiPipeWireBridge(renderNodePresent: false),
    ];

    test('GPL-tainted FFmpeg inventory refuses all ports with HW_CODEC_GPL_FORBIDDEN and keeps maturity planned', () {
      final bridges = makeFourBridges();
      const gplInventory = FfmpegBuildInventory(
        configurationFlags: {'--enable-gpl', '--enable-libx264'},
        hwaccels: {'vaapi'},
        encoders: {'libx264', 'h264_vaapi'},
      );

      final report = HwPortDiagnosticsReport.fromBridges(
        bridges: bridges,
        inventory: gplInventory,
      );

      expect(report.platforms, hasLength(4));
      expect(report.hasAnyRealDeviceVerification, isFalse);
      expect(report.totalActiveHandles, 0);
      for (final status in report.platforms) {
        expect(status.maturity, HwPortMaturity.planned);
        expect(status.isRealDeviceVerified, isFalse);
        expect(status.lgplPolicyVerdict, HwLgplPolicyVerdict.gplForbidden);
        expect(status.refusalCode, hwCodecGplForbidden);
      }
    });

    test('clean LGPL inventory without hardware encoders reports lgplCpuFallback and planned maturity', () {
      final bridges = makeFourBridges();
      const lgplCpuOnly = FfmpegBuildInventory(
        configurationFlags: {'--enable-shared'},
        hwaccels: {},
        encoders: {'libopenh264'},
      );

      final report = HwPortDiagnosticsReport.fromBridges(
        bridges: bridges,
        inventory: lgplCpuOnly,
      );

      expect(report.hasAnyRealDeviceVerification, isFalse);
      for (final status in report.platforms) {
        expect(status.maturity, HwPortMaturity.planned);
        expect(status.lgplPolicyVerdict, HwLgplPolicyVerdict.lgplCpuFallback);
        expect(status.selectedEncoder, 'libopenh264');
        expect(status.refusalCode, isNull);
        expect(status.fallbackReason, isNotEmpty);
      }
    });

    test('empty clean inventory reports HW_CODEC_NOT_AVAILABLE and never mutates bridge ledgers', () {
      final linux = LinuxVaapiPipeWireBridge(renderNodePresent: false);
      final openId = linux.openSession();
      final bridges = <HwCodecPort>[
        AppleVideoToolboxBridge(runtime: AppleRuntime.ios),
        AndroidMediaCodecBridge(),
        WindowsD3d11MfBridge(),
        linux,
      ];
      const emptyInventory = FfmpegBuildInventory(
        configurationFlags: {'--enable-shared'},
        hwaccels: {},
        encoders: {},
      );

      final report = HwPortDiagnosticsReport.fromBridges(
        bridges: bridges,
        inventory: emptyInventory,
      );

      expect(report.hasAnyRealDeviceVerification, isFalse);
      expect(report.totalActiveHandles, 3);
      expect(report.statusFor(HwPortPlatform.linux)?.activeHandles, 3);
      for (final status in report.platforms) {
        expect(status.maturity, HwPortMaturity.planned);
        expect(status.lgplPolicyVerdict, HwLgplPolicyVerdict.codecNotAvailable);
        expect(status.refusalCode, hwCodecNotAvailable);
      }
      // Read-only guarantee: open session remained untouched.
      expect(linux.stateOf(openId), HwSessionState.open);
      expect(linux.ledger.liveCount, 3);
      linux.close(openId);
      linux.ledger.assertNoLiveHandles();
    });

    test('unprobed report honestly outputs notProbed and planned without fabricating hardware verification', () {
      final report = HwPortDiagnosticsReport.fromBridges(
        bridges: makeFourBridges(),
      );
      expect(report.hasAnyRealDeviceVerification, isFalse);
      expect(
        report.statusFor(HwPortPlatform.linux)?.fallbackReason,
        contains('VAAPI render node absent'),
      );
      expect(
        report.statusFor(HwPortPlatform.windows)?.fallbackReason,
        contains('CPU copy'),
      );
      for (final status in report.platforms) {
        expect(status.maturity, HwPortMaturity.planned);
        expect(status.lgplPolicyVerdict, HwLgplPolicyVerdict.notProbed);
      }
      expect(report.toJson()['hasAnyRealDeviceVerification'], isFalse);
    });
  });
}
