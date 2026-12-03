import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

void main() {
  const planner = AdaptiveEncoderPlanner();

  group('ffmpeg probe parsing', () {
    test(
      'identifies exact video encoder names and skips lookalikes and audio',
      () {
        final probe = HardwareCodecProbeResult.parse(
          encodersText: _linuxEncoders,
          hwaccelsText: _linuxHwaccels,
        );
        expect(probe.videoEncoderNames, contains('libx264'));
        expect(probe.videoEncoderNames, contains('libx264rgb'));
        expect(probe.videoEncoderNames, contains('libvpx-vp9'));
        expect(probe.videoEncoderNames, contains('libvpx'));
        expect(probe.videoEncoderNames, contains('h264_nvenc'));
        expect(probe.videoEncoderNames, isNot(contains('aac')));
        expect(probe.videoEncoderNames, isNot(contains('=')));
        expect(
          probe.encoders.map((encoder) => encoder.name),
          containsAll([
            'libx264',
            'libx265',
            'libvpx-vp9',
            'prores_ks',
            'h264_nvenc',
          ]),
        );
        expect(
          probe.encoders.map((encoder) => encoder.name),
          isNot(contains('libx264rgb')),
        );
        expect(
          probe.encoders.map((encoder) => encoder.name),
          isNot(contains('libvpx')),
        );
        expect(probe.hwaccels, ['vdpau', 'cuda', 'vaapi', 'qsv', 'drm']);
        expect(probe.encoderNamed('h264_nvenc')!.hwaccelAdvertised, isTrue);
        expect(probe.encoderNamed('h264_vaapi')!.hwaccelAdvertised, isTrue);
        expect(probe.encoderNamed('h264_qsv')!.hwaccelAdvertised, isTrue);
        expect(probe.encoderNamed('libx264')!.isHardware, isFalse);
      },
    );

    test('parses macOS VideoToolbox fixtures including CRLF lines', () {
      final probe = HardwareCodecProbeResult.parse(
        encodersText: _macEncoders.replaceAll('\n', '\r\n'),
        hwaccelsText: _macHwaccels.replaceAll('\n', '\r\n'),
      );
      expect(
        probe.encoders.map((encoder) => encoder.name),
        containsAll([
          'h264_videotoolbox',
          'hevc_videotoolbox',
          'prores_videotoolbox',
          'libx264',
          'libx265',
          'prores_ks',
          'libvpx-vp9',
        ]),
      );
      expect(probe.hwaccels, ['videotoolbox']);
      expect(
        probe.encoderNamed('h264_videotoolbox')!.hwaccelAdvertised,
        isTrue,
      );
      expect(probe.encoderNamed('prores_videotoolbox')!.supportsAlpha, isTrue);
    });

    test(
      'parses Windows NVENC / QSV / AMF and Android MediaCodec fixtures',
      () {
        final windows = HardwareCodecProbeResult.parse(
          encodersText: _windowsEncoders,
          hwaccelsText: _windowsHwaccels,
        );
        expect(
          windows.encoders.map((encoder) => encoder.name),
          containsAll([
            'h264_nvenc',
            'hevc_nvenc',
            'h264_qsv',
            'hevc_qsv',
            'h264_amf',
            'hevc_amf',
            'libx264',
            'libx265',
          ]),
        );
        expect(windows.hwaccels, containsAll(['cuda', 'qsv', 'd3d11va']));

        final android = HardwareCodecProbeResult.parse(
          encodersText: _androidEncoders,
          hwaccelsText: _androidHwaccels,
        );
        expect(
          android.encoders.map((encoder) => encoder.name),
          containsAll(['h264_mediacodec', 'hevc_mediacodec', 'libx264']),
        );
        expect(android.hwaccels, ['mediacodec']);
        expect(
          android.encoderNamed('h264_mediacodec')!.hwaccelAdvertised,
          isTrue,
        );
      },
    );
  });

  group('platform hardware preference', () {
    test('macOS prefers VideoToolbox before libx264', () {
      final plan = planner.plan(
        probe: HardwareCodecProbeResult.parse(
          encodersText: _macEncoders,
          hwaccelsText: _macHwaccels,
        ),
        request: AdaptiveEncoderRequest(
          targetCodec: VideoCodecFamily.h264,
          platform: TargetPlatformKind.macOS,
        ),
      );
      expect(plan.encoder, 'h264_videotoolbox');
      expect(plan.backend, HardwareCodecBackend.videotoolbox);
      expect(plan.isHardware, isTrue);
      expect(plan.usedFallback, isFalse);
      expect(plan.fallbackReasonZh, isNull);
      expect(plan.candidateChain, ['h264_videotoolbox', 'libx264']);
    });

    test('iOS prefers VideoToolbox for HEVC and ProRes', () {
      final probe = HardwareCodecProbeResult.parse(
        encodersText: _macEncoders,
        hwaccelsText: _macHwaccels,
      );
      final hevc = planner.plan(
        probe: probe,
        request: AdaptiveEncoderRequest(
          targetCodec: VideoCodecFamily.hevc,
          platform: TargetPlatformKind.ios,
        ),
      );
      expect(hevc.encoder, 'hevc_videotoolbox');
      final prores = planner.plan(
        probe: probe,
        request: AdaptiveEncoderRequest(
          targetCodec: VideoCodecFamily.prores,
          platform: TargetPlatformKind.ios,
        ),
      );
      expect(prores.encoder, 'prores_videotoolbox');
      expect(prores.candidateChain, ['prores_videotoolbox', 'prores_ks']);
    });

    test('Linux ranks NVENC then QSV then VAAPI then AMF then software', () {
      final plan = planner.plan(
        probe: HardwareCodecProbeResult.parse(
          encodersText: _linuxAllHardwareEncoders,
          hwaccelsText: _linuxAllHardwareHwaccels,
        ),
        request: AdaptiveEncoderRequest(
          targetCodec: VideoCodecFamily.h264,
          platform: TargetPlatformKind.linux,
        ),
      );
      expect(plan.consideredEncoders, [
        'h264_nvenc',
        'h264_qsv',
        'h264_vaapi',
        'h264_amf',
        'libx264',
      ]);
      expect(plan.encoder, 'h264_nvenc');
      expect(plan.usedFallback, isFalse);
    });

    test('Windows uses the same NVENC / QSV / VAAPI / AMF ranking', () {
      final plan = planner.plan(
        probe: HardwareCodecProbeResult.parse(
          encodersText: _linuxAllHardwareEncoders,
          hwaccelsText: _windowsHwaccels,
        ),
        request: AdaptiveEncoderRequest(
          targetCodec: VideoCodecFamily.hevc,
          platform: TargetPlatformKind.windows,
        ),
      );
      expect(plan.consideredEncoders, [
        'hevc_nvenc',
        'hevc_qsv',
        'hevc_vaapi',
        'hevc_amf',
        'libx265',
      ]);
      expect(plan.encoder, 'hevc_nvenc');
    });

    test('Android prefers MediaCodec before libx264', () {
      final plan = planner.plan(
        probe: HardwareCodecProbeResult.parse(
          encodersText: _androidEncoders,
          hwaccelsText: _androidHwaccels,
        ),
        request: AdaptiveEncoderRequest(
          targetCodec: VideoCodecFamily.h264,
          platform: TargetPlatformKind.android,
        ),
      );
      expect(plan.encoder, 'h264_mediacodec');
      expect(plan.candidateChain, ['h264_mediacodec', 'libx264']);
    });

    test('Web ignores advertised hardware and selects software', () {
      final plan = planner.plan(
        probe: HardwareCodecProbeResult.parse(
          encodersText: _macEncoders,
          hwaccelsText: _macHwaccels,
        ),
        request: AdaptiveEncoderRequest(
          targetCodec: VideoCodecFamily.h264,
          platform: TargetPlatformKind.web,
        ),
      );
      expect(plan.encoder, 'libx264');
      expect(plan.isHardware, isFalse);
      expect(plan.usedFallback, isTrue);
      expect(plan.candidateChain, ['libx264']);
      expect(plan.consideredEncoders, ['libx264']);
      expect(plan.fallbackReasonZh, contains('Web 平台不提供硬件编码器'));
      expect(
        plan.fallbackReasonEn,
        contains('The Web platform does not expose hardware encoders'),
      );
    });
  });

  group('10-bit and alpha constraints', () {
    test('require10Bit skips H.264 hardware and uses libx264 high10', () {
      final plan = planner.plan(
        probe: HardwareCodecProbeResult.parse(
          encodersText: _linuxEncoders,
          hwaccelsText: _linuxHwaccels,
        ),
        request: AdaptiveEncoderRequest(
          targetCodec: VideoCodecFamily.h264,
          platform: TargetPlatformKind.linux,
          require10Bit: true,
        ),
      );
      expect(plan.encoder, 'libx264');
      expect(plan.usedFallback, isTrue);
      expect(plan.pixelFormat, 'yuv420p10le');
      expect(
        plan.ffmpegArgs,
        containsAllInOrder([
          '-c:v',
          'libx264',
          '-pix_fmt',
          'yuv420p10le',
          '-profile:v',
          'high10',
        ]),
      );
      expect(plan.candidateChain, ['libx264']);
      expect(plan.consideredEncoders.first, 'h264_nvenc');
      expect(plan.fallbackReasonZh, contains('不支持 10-bit'));
      expect(plan.fallbackReasonEn, contains('does not support 10-bit'));
    });

    test('require10Bit may keep HEVC NVENC with p010le and main10', () {
      final plan = planner.plan(
        probe: HardwareCodecProbeResult.parse(
          encodersText: _linuxEncoders,
          hwaccelsText: _linuxHwaccels,
        ),
        request: AdaptiveEncoderRequest(
          targetCodec: VideoCodecFamily.hevc,
          platform: TargetPlatformKind.linux,
          require10Bit: true,
        ),
      );
      expect(plan.encoder, 'hevc_nvenc');
      expect(plan.usedFallback, isFalse);
      expect(plan.pixelFormat, 'p010le');
      expect(
        plan.ffmpegArgs,
        containsAllInOrder(['-pix_fmt', 'p010le', '-profile:v', 'main10']),
      );
    });

    test('requireAlpha on H.264 falls back to prores_ks 4444', () {
      final plan = planner.plan(
        probe: HardwareCodecProbeResult.parse(
          encodersText: _linuxEncoders,
          hwaccelsText: _linuxHwaccels,
        ),
        request: AdaptiveEncoderRequest(
          targetCodec: VideoCodecFamily.h264,
          platform: TargetPlatformKind.linux,
          requireAlpha: true,
        ),
      );
      expect(plan.encoder, 'prores_ks');
      expect(plan.family, VideoCodecFamily.prores);
      expect(plan.usedFallback, isTrue);
      expect(plan.pixelFormat, 'yuva444p10le');
      expect(plan.ffmpegArgs, containsAllInOrder(['-profile:v', '4']));
      expect(plan.candidateChain, ['prores_ks', 'libvpx-vp9']);
      expect(plan.fallbackReasonZh, contains('Alpha 透明通道'));
      expect(plan.fallbackReasonEn, contains('alpha channel'));
    });

    test(
      'requireAlpha on VP9 skips hardware VP9 and uses libvpx-vp9 yuva420p',
      () {
        final plan = planner.plan(
          probe: HardwareCodecProbeResult.parse(
            encodersText: _linuxEncoders,
            hwaccelsText: _linuxHwaccels,
          ),
          request: AdaptiveEncoderRequest(
            targetCodec: VideoCodecFamily.vp9,
            platform: TargetPlatformKind.linux,
            requireAlpha: true,
          ),
        );
        expect(plan.encoder, 'libvpx-vp9');
        expect(plan.usedFallback, isTrue);
        expect(plan.pixelFormat, 'yuva420p');
        expect(plan.ffmpegArgs, containsAllInOrder(['-auto-alt-ref', '0']));
        expect(plan.consideredEncoders, ['vp9_qsv', 'vp9_vaapi', 'libvpx-vp9']);
        expect(plan.candidateChain, ['libvpx-vp9']);
        expect(plan.fallbackReasonZh, contains('Alpha 透明通道'));
      },
    );

    test('requireAlpha on ProRes may keep VideoToolbox with 4444', () {
      final plan = planner.plan(
        probe: HardwareCodecProbeResult.parse(
          encodersText: _macEncoders,
          hwaccelsText: _macHwaccels,
        ),
        request: AdaptiveEncoderRequest(
          targetCodec: VideoCodecFamily.prores,
          platform: TargetPlatformKind.macOS,
          quality: EncodeQualityTier.high,
          requireAlpha: true,
        ),
      );
      expect(plan.encoder, 'prores_videotoolbox');
      expect(plan.usedFallback, isFalse);
      expect(plan.pixelFormat, 'yuva444p10le');
      expect(plan.ffmpegArgs, containsAllInOrder(['-profile:v', '4']));
    });
  });

  group('quality-tier arguments', () {
    test('emits deterministic software arguments for each quality tier', () {
      final probe = HardwareCodecProbeResult.parse(
        encodersText: _softwareOnlyEncoders,
        hwaccelsText: 'Hardware acceleration methods:\n',
      );
      expect(
        planner
            .plan(
              probe: probe,
              request: AdaptiveEncoderRequest(
                targetCodec: VideoCodecFamily.h264,
                platform: TargetPlatformKind.linux,
                quality: EncodeQualityTier.fast,
              ),
            )
            .ffmpegArgs,
        [
          '-c:v',
          'libx264',
          '-pix_fmt',
          'yuv420p',
          '-preset',
          'veryfast',
          '-crf',
          '23',
        ],
      );
      expect(
        planner
            .plan(
              probe: probe,
              request: AdaptiveEncoderRequest(
                targetCodec: VideoCodecFamily.h264,
                platform: TargetPlatformKind.linux,
                quality: EncodeQualityTier.master,
              ),
            )
            .ffmpegArgs,
        [
          '-c:v',
          'libx264',
          '-pix_fmt',
          'yuv420p',
          '-preset',
          'veryslow',
          '-crf',
          '14',
        ],
      );
      expect(
        planner
            .plan(
              probe: probe,
              request: AdaptiveEncoderRequest(
                targetCodec: VideoCodecFamily.hevc,
                platform: TargetPlatformKind.linux,
                quality: EncodeQualityTier.balanced,
              ),
            )
            .ffmpegArgs,
        [
          '-c:v',
          'libx265',
          '-pix_fmt',
          'yuv420p',
          '-preset',
          'medium',
          '-crf',
          '24',
        ],
      );
      expect(
        planner
            .plan(
              probe: probe,
              request: AdaptiveEncoderRequest(
                targetCodec: VideoCodecFamily.vp9,
                platform: TargetPlatformKind.linux,
                quality: EncodeQualityTier.high,
              ),
            )
            .ffmpegArgs,
        [
          '-c:v',
          'libvpx-vp9',
          '-pix_fmt',
          'yuv420p',
          '-deadline',
          'good',
          '-cpu-used',
          '1',
          '-crf',
          '24',
          '-b:v',
          '0',
        ],
      );
      expect(
        planner
            .plan(
              probe: probe,
              request: AdaptiveEncoderRequest(
                targetCodec: VideoCodecFamily.prores,
                platform: TargetPlatformKind.linux,
                quality: EncodeQualityTier.balanced,
              ),
            )
            .ffmpegArgs,
        ['-c:v', 'prores_ks', '-pix_fmt', 'yuv422p10le', '-profile:v', '2'],
      );
    });

    test('emits deterministic hardware arguments for NVENC and MediaCodec', () {
      final linux = planner.plan(
        probe: HardwareCodecProbeResult.parse(
          encodersText: _linuxEncoders,
          hwaccelsText: _linuxHwaccels,
        ),
        request: AdaptiveEncoderRequest(
          targetCodec: VideoCodecFamily.h264,
          platform: TargetPlatformKind.linux,
          quality: EncodeQualityTier.balanced,
        ),
      );
      expect(linux.ffmpegArgs, [
        '-c:v',
        'h264_nvenc',
        '-pix_fmt',
        'yuv420p',
        '-preset',
        'p4',
        '-rc',
        'vbr',
        '-cq',
        '23',
      ]);
      final android = planner.plan(
        probe: HardwareCodecProbeResult.parse(
          encodersText: _androidEncoders,
          hwaccelsText: _androidHwaccels,
        ),
        request: AdaptiveEncoderRequest(
          targetCodec: VideoCodecFamily.h264,
          platform: TargetPlatformKind.android,
          quality: EncodeQualityTier.high,
        ),
      );
      expect(android.ffmpegArgs, [
        '-c:v',
        'h264_mediacodec',
        '-pix_fmt',
        'yuv420p',
        '-b:v',
        '16M',
      ]);
    });
  });

  group('runtime failure fallback', () {
    test('failedEncoders forces a bilingual software fallback', () {
      final probe = HardwareCodecProbeResult.parse(
        encodersText: _linuxEncoders,
        hwaccelsText: _linuxHwaccels,
      );
      final first = planner.plan(
        probe: probe,
        request: AdaptiveEncoderRequest(
          targetCodec: VideoCodecFamily.h264,
          platform: TargetPlatformKind.linux,
        ),
      );
      expect(first.encoder, 'h264_nvenc');

      final fallback = planner.plan(
        probe: probe,
        request: AdaptiveEncoderRequest(
          targetCodec: VideoCodecFamily.h264,
          platform: TargetPlatformKind.linux,
          failedEncoders: {'h264_vaapi', 'h264_nvenc', 'h264_qsv'},
        ),
      );
      expect(fallback.encoder, 'libx264');
      expect(fallback.usedFallback, isTrue);
      expect(fallback.candidateChain, ['libx264']);
      expect(fallback.consideredEncoders, [
        'h264_nvenc',
        'h264_qsv',
        'h264_vaapi',
        'libx264',
      ]);
      expect(
        fallback.fallbackReasonZh,
        '硬件编码器 h264_nvenc, h264_qsv, h264_vaapi 运行失败，已回退到软件编码器 libx264。',
      );
      expect(
        fallback.fallbackReasonEn,
        'Hardware encoder h264_nvenc, h264_qsv, h264_vaapi failed at runtime; fell back to software encoder libx264.',
      );
    });

    test(
      'software-only inventories report that no hardware was advertised',
      () {
        final plan = planner.plan(
          probe: HardwareCodecProbeResult.parse(
            encodersText: _softwareOnlyEncoders,
            hwaccelsText: 'Hardware acceleration methods:\n',
          ),
          request: AdaptiveEncoderRequest(
            targetCodec: VideoCodecFamily.h264,
            platform: TargetPlatformKind.linux,
          ),
        );
        expect(plan.encoder, 'libx264');
        expect(plan.usedFallback, isTrue);
        expect(plan.fallbackReasonZh, contains('没有可用的硬件编码器'));
        expect(plan.fallbackReasonEn, contains('No usable hardware encoder'));
      },
    );
  });

  group('errors, determinism and JSON', () {
    test('throws when no encoder can satisfy the request', () {
      expect(
        () => planner.plan(
          probe: HardwareCodecProbeResult.parse(
            encodersText: _softwareOnlyEncoders,
            hwaccelsText: '',
          ),
          request: AdaptiveEncoderRequest(
            targetCodec: VideoCodecFamily.h264,
            platform: TargetPlatformKind.linux,
            requireAlpha: true,
            failedEncoders: {'prores_ks', 'libvpx-vp9'},
          ),
        ),
        throwsA(
          isA<HardwareCodecPlannerException>().having(
            (error) => error.code,
            'code',
            'NO_ENCODER_AVAILABLE',
          ),
        ),
      );
    });

    test('rejects unknown enum values and invalid JSON types', () {
      expect(
        () => VideoCodecFamily.fromId('av1'),
        throwsA(
          isA<HardwareCodecPlannerException>().having(
            (error) => error.code,
            'code',
            'UNKNOWN_CODEC',
          ),
        ),
      );
      expect(
        () => TargetPlatformKind.fromId('freebsd'),
        throwsA(
          isA<HardwareCodecPlannerException>().having(
            (error) => error.code,
            'code',
            'UNKNOWN_PLATFORM',
          ),
        ),
      );
      expect(
        () => AdaptiveEncoderRequest.fromJson({
          'targetCodec': 'h264',
          'platform': 1,
        }),
        throwsA(
          isA<HardwareCodecPlannerException>().having(
            (error) => error.code,
            'code',
            'INVALID_JSON',
          ),
        ),
      );
      expect(
        () => AdaptiveEncoderRequest(
          targetCodec: VideoCodecFamily.h264,
          platform: TargetPlatformKind.linux,
          failedEncoders: {''},
        ),
        throwsA(
          isA<HardwareCodecPlannerException>().having(
            (error) => error.code,
            'code',
            'INVALID_REQUEST',
          ),
        ),
      );
    });

    test('the same probe and request always yield the same plan', () {
      final request = AdaptiveEncoderRequest(
        targetCodec: VideoCodecFamily.h264,
        platform: TargetPlatformKind.linux,
        quality: EncodeQualityTier.high,
        failedEncoders: {'h264_amf', 'h264_nvenc'},
      );
      final first = planner.planFromProbeTexts(
        encodersText: _linuxEncoders,
        hwaccelsText: _linuxHwaccels,
        request: request,
      );
      final second = planner.planFromProbeTexts(
        encodersText: _linuxEncoders,
        hwaccelsText: _linuxHwaccels,
        request: request,
      );
      expect(first, second);
      expect(first.ffmpegArgs, second.ffmpegArgs);
      expect(first.candidateChain, second.candidateChain);
      expect(first.encoder, 'h264_qsv');
    });

    test('core types survive a strict JSON round trip', () {
      final probe = HardwareCodecProbeResult.parse(
        encodersText: _linuxEncoders,
        hwaccelsText: _linuxHwaccels,
      );
      expect(HardwareCodecProbeResult.fromJson(probe.toJson()), probe);
      final request = AdaptiveEncoderRequest(
        targetCodec: VideoCodecFamily.hevc,
        platform: TargetPlatformKind.windows,
        quality: EncodeQualityTier.master,
        require10Bit: true,
        failedEncoders: {'hevc_amf'},
      );
      expect(AdaptiveEncoderRequest.fromJson(request.toJson()), request);
      final plan = planner.plan(probe: probe, request: request);
      expect(AdaptiveEncoderPlan.fromJson(plan.toJson()), plan);
      expect(plan.toJson()['fallbackReasonZh'], isNull);
      for (final name in officialEncoderOrder) {
        final catalog = officialEncoderCatalog[name]!;
        expect(HardwareEncoderCapability.fromJson(catalog.toJson()), catalog);
      }
    });
  });
}

const _macHwaccels = '''
Hardware acceleration methods:
videotoolbox
''';

const _macEncoders = '''
Encoders:
 V..... = Video
 A..... = Audio
 ------
 V....D libx264              libx264 H.264 / AVC / MPEG-4 AVC / MPEG-4 part 10 (codec h264)
 V....D libx264rgb           libx264 H.264 / AVC / MPEG-4 AVC / MPEG-4 part 10 RGB (codec h264)
 V....D h264_videotoolbox    VideoToolbox H.264 Encoder (codec h264)
 V....D libx265              libx265 H.265 / HEVC (codec hevc)
 V....D hevc_videotoolbox    VideoToolbox H.265 Encoder (codec hevc)
 VF...D prores               Apple ProRes
 VF...D prores_aw            Apple ProRes (codec prores)
 VFS... prores_ks            Apple ProRes (iCodec Pro) (codec prores)
 V..... prores_videotoolbox  VideoToolbox ProRes Encoder (codec prores)
 V....D libvpx               libvpx VP8 (codec vp8)
 V....D libvpx-vp9           libvpx VP9 (codec vp9)
 A....D aac                  AAC (Advanced Audio Coding)
 A....D libmp3lame           libmp3lame MP3 (MPEG audio layer 3)
''';

const _linuxHwaccels = '''
Hardware acceleration methods:
vdpau
cuda
vaapi
qsv
drm
''';

const _linuxEncoders = '''
Encoders:
 V..... = Video
 A..... = Audio
 ------
 V....D libx264              libx264 H.264 / AVC / MPEG-4 AVC / MPEG-4 part 10 (codec h264)
 V....D libx264rgb           libx264 H.264 / AVC / MPEG-4 AVC / MPEG-4 part 10 RGB (codec h264)
 V....D h264_nvenc           NVIDIA NVENC H.264 encoder (codec h264)
 V..... h264_qsv             H.264 / AVC (Intel Quick Sync Video acceleration) (codec h264)
 V....D h264_vaapi           H.264/AVC (VAAPI) (codec h264)
 V....D libx265              libx265 H.265 / HEVC (codec hevc)
 V....D hevc_nvenc           NVIDIA NVENC hevc encoder (codec hevc)
 V..... hevc_qsv             HEVC (Intel Quick Sync Video acceleration) (codec hevc)
 V....D hevc_vaapi           H.265/HEVC (VAAPI) (codec hevc)
 VFS... prores_ks            Apple ProRes (iCodec Pro) (codec prores)
 V....D libvpx               libvpx VP8 (codec vp8)
 V....D libvpx-vp9           libvpx VP9 (codec vp9)
 V....D vp9_vaapi            VP9 (VAAPI) (codec vp9)
 V..... vp9_qsv              VP9 video (Intel Quick Sync Video acceleration) (codec vp9)
 A....D aac                  AAC (Advanced Audio Coding)
 A....D libopus              libopus Opus (codec opus)
''';

const _linuxAllHardwareHwaccels = '''
Hardware acceleration methods:
cuda
qsv
vaapi
d3d11va
''';

const _linuxAllHardwareEncoders = '''
Encoders:
 V..... = Video
 ------
 V....D h264_nvenc           NVIDIA NVENC H.264 encoder (codec h264)
 V..... h264_qsv             H.264 QSV (codec h264)
 V....D h264_vaapi           H.264/AVC (VAAPI) (codec h264)
 V....D h264_amf             AMD AMF H.264 encoder (codec h264)
 V....D hevc_nvenc           NVIDIA NVENC hevc encoder (codec hevc)
 V..... hevc_qsv             HEVC QSV (codec hevc)
 V....D hevc_vaapi           H.265/HEVC (VAAPI) (codec hevc)
 V....D hevc_amf             AMD AMF HEVC encoder (codec hevc)
 V....D libx264              libx264 H.264 (codec h264)
 V....D libx265              libx265 H.265 (codec hevc)
''';

const _windowsHwaccels = '''
Hardware acceleration methods:
cuda
qsv
d3d11va
dxva2
''';

const _windowsEncoders = '''
Encoders:
 V..... = Video
 ------
 V....D h264_nvenc           NVIDIA NVENC H.264 encoder (codec h264)
 V....D hevc_nvenc           NVIDIA NVENC hevc encoder (codec hevc)
 V..... h264_qsv             H.264 QSV (codec h264)
 V..... hevc_qsv             HEVC QSV (codec hevc)
 V....D h264_amf             AMD AMF H.264 encoder (codec h264)
 V....D hevc_amf             AMD AMF HEVC encoder (codec hevc)
 V....D libx264              libx264 H.264 (codec h264)
 V....D libx265              libx265 H.265 (codec hevc)
 A....D aac                  AAC
''';

const _androidHwaccels = '''
Hardware acceleration methods:
mediacodec
''';

const _androidEncoders = '''
Encoders:
 V..... = Video
 ------
 V..... h264_mediacodec      Android MediaCodec H.264 (codec h264)
 V..... hevc_mediacodec      Android MediaCodec HEVC (codec hevc)
 V....D libx264              libx264 H.264 (codec h264)
 V....D libx265              libx265 H.265 (codec hevc)
 A....D aac                  AAC
''';

const _softwareOnlyEncoders = '''
Encoders:
 V..... = Video
 ------
 V....D libx264              libx264 H.264 (codec h264)
 V....D libx265              libx265 H.265 (codec hevc)
 VFS... prores_ks            Apple ProRes (iCodec Pro) (codec prores)
 V....D libvpx-vp9           libvpx VP9 (codec vp9)
''';
