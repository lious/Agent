import 'package:studio_hw_codec_ports/studio_hw_codec_ports.dart';
import 'package:test/test.dart';

void main() {
  group('HwPortDiagnosticsReport.fromJson & toPeerCapabilityAdvertisement', () {
    test('roundtrips fromBridges -> toJson -> fromJson with exact fidelity', () {
      final apple = AppleVideoToolboxBridge(runtime: AppleRuntime.macos);
      final android = AndroidMediaCodecBridge();
      final windows = WindowsD3d11MfBridge(
        texturePath: WindowsTexturePath.cpuCopy,
      );
      final linux = LinuxVaapiPipeWireBridge(
        renderNodePresent: false,
        modifierMatches: true,
      );

      final report = HwPortDiagnosticsReport.fromBridges(
        bridges: [apple, android, windows, linux],
        inventory: const FfmpegBuildInventory(
          configurationFlags: {'--enable-shared'},
          hwaccels: {},
          encoders: {'h264_videotoolbox', 'libopenh264'},
        ),
      );

      final encoded = report.toJson();
      final decoded = HwPortDiagnosticsReport.fromJson(encoded);

      expect(decoded.hasAnyRealDeviceVerification, isFalse);
      expect(decoded.totalActiveHandles, equals(report.totalActiveHandles));
      expect(
        decoded.totalDoubleReleaseAttempts,
        equals(report.totalDoubleReleaseAttempts),
      );
      expect(decoded.platforms.length, equals(4));
      expect(decoded.toJson(), equals(encoded));
    });

    test(
      'rejects unsubstantiated realDeviceVerified claim and tampered aggregates by default',
      () {
        final base = HwPortDiagnosticsReport(
          platforms: const [
            HwPortPlatformStatus(
              platform: HwPortPlatform.linux,
              maturity: HwPortMaturity.planned,
              lgplPolicyVerdict: HwLgplPolicyVerdict.lgplCpuFallback,
              activeHandles: 1,
              doubleReleaseAttempts: 0,
              selectedEncoder: 'libopenh264',
            ),
          ],
        ).toJson();

        // 1. Tamper maturity to realDeviceVerified with default allowRealDeviceClaim=false.
        final forgedRealDevice = Map<String, Object?>.from(base);
        forgedRealDevice['hasAnyRealDeviceVerification'] = true;
        forgedRealDevice['platforms'] = [
          <String, Object?>{
            ...((base['platforms'] as List<Object?>).single
                as Map<String, Object?>),
            'maturity': 'realDeviceVerified',
          },
        ];
        expect(
          () => HwPortDiagnosticsReport.fromJson(forgedRealDevice),
          throwsA(
            isA<FormatException>().having(
              (e) => e.message,
              'message',
              contains('REAL_DEVICE_VERIFICATION_UNSUBSTANTIATED'),
            ),
          ),
        );

        // Explicit opt-in allows realDeviceVerified only when aggregates also match.
        final explicitReal = HwPortDiagnosticsReport.fromJson(
          forgedRealDevice,
          allowRealDeviceClaim: true,
        );
        expect(explicitReal.hasAnyRealDeviceVerification, isTrue);

        // 2. Tamper hasAnyRealDeviceVerification mismatch.
        final tamperedFlag = Map<String, Object?>.from(base)
          ..['hasAnyRealDeviceVerification'] = true;
        expect(
          () => HwPortDiagnosticsReport.fromJson(tamperedFlag),
          throwsFormatException,
        );

        // 3. Tamper totalActiveHandles mismatch.
        final tamperedHandles = Map<String, Object?>.from(base)
          ..['totalActiveHandles'] = 99;
        expect(
          () => HwPortDiagnosticsReport.fromJson(tamperedHandles),
          throwsFormatException,
        );

        // 4. Tamper totalDoubleReleaseAttempts mismatch.
        final tamperedDoubleRelease = Map<String, Object?>.from(base)
          ..['totalDoubleReleaseAttempts'] = 2;
        expect(
          () => HwPortDiagnosticsReport.fromJson(tamperedDoubleRelease),
          throwsFormatException,
        );
      },
    );

    test('rejects invalid enum names, negative handle counts, and bad types', () {
      const validItem = <String, Object?>{
        'platform': 'linux',
        'maturity': 'planned',
        'lgplPolicyVerdict': 'notProbed',
        'activeHandles': 0,
        'doubleReleaseAttempts': 0,
      };

      expect(
        () => HwPortPlatformStatus.fromJson({
          ...validItem,
          'platform': 'solaris',
        }),
        throwsFormatException,
      );
      expect(
        () => HwPortPlatformStatus.fromJson({
          ...validItem,
          'maturity': 'shipped',
        }),
        throwsFormatException,
      );
      expect(
        () => HwPortPlatformStatus.fromJson({
          ...validItem,
          'lgplPolicyVerdict': 'mitOnly',
        }),
        throwsFormatException,
      );
      expect(
        () => HwPortPlatformStatus.fromJson({
          ...validItem,
          'activeHandles': -1,
        }),
        throwsFormatException,
      );
      expect(
        () => HwPortPlatformStatus.fromJson({
          ...validItem,
          'doubleReleaseAttempts': -2,
        }),
        throwsFormatException,
      );
      expect(
        () => HwPortDiagnosticsReport.fromJson({
          'hasAnyRealDeviceVerification': false,
          'totalActiveHandles': 0,
          'totalDoubleReleaseAttempts': 0,
          'platforms': 'not-a-list',
        }),
        throwsFormatException,
      );
    });

    test(
      'toPeerCapabilityAdvertisement projects XD10 summary with directRtcAvailable=false',
      () {
        final report = HwPortDiagnosticsReport(
          platforms: const [
            HwPortPlatformStatus(
              platform: HwPortPlatform.linux,
              maturity: HwPortMaturity.planned,
              lgplPolicyVerdict: HwLgplPolicyVerdict.lgplCpuFallback,
              activeHandles: 2,
              doubleReleaseAttempts: 1,
              selectedEncoder: 'libopenh264',
              fallbackReason: 'VAAPI render node absent',
            ),
            HwPortPlatformStatus(
              platform: HwPortPlatform.windows,
              maturity: HwPortMaturity.planned,
              lgplPolicyVerdict: HwLgplPolicyVerdict.gplForbidden,
              activeHandles: 0,
              refusalCode: hwCodecGplForbidden,
              fallbackReason: 'GPL libx264 forbidden',
            ),
          ],
        );

        expect(
          () => report.toPeerCapabilityAdvertisement(deviceId: ''),
          throwsArgumentError,
        );
        expect(
          () => report.toPeerCapabilityAdvertisement(deviceId: '   '),
          throwsArgumentError,
        );

        final ad = report.toPeerCapabilityAdvertisement(
          deviceId: 'dev-linux-1',
        );
        expect(ad['schema'], equals('studio.hwCodecCapability.v1'));
        expect(ad['deviceId'], equals('dev-linux-1'));
        expect(ad['hasAnyRealDeviceVerification'], isFalse);
        expect(ad['directRtcAvailable'], isFalse);

        final platforms = ad['platforms'] as List<Object?>;
        expect(platforms.length, equals(2));
        final first = platforms[0] as Map<String, Object?>;
        expect(
          first.keys.toSet(),
          equals({
            'platform',
            'maturity',
            'lgplPolicyVerdict',
            'selectedEncoder',
            'refusalCode',
          }),
        );
        expect(first['platform'], equals('linux'));
        expect(first['maturity'], equals('planned'));
        expect(first['lgplPolicyVerdict'], equals('lgplCpuFallback'));
        expect(first['selectedEncoder'], equals('libopenh264'));
        expect(first['refusalCode'], isNull);

        final second = platforms[1] as Map<String, Object?>;
        expect(second['platform'], equals('windows'));
        expect(second['lgplPolicyVerdict'], equals('gplForbidden'));
        expect(second['refusalCode'], equals(hwCodecGplForbidden));
      },
    );
  });
}
