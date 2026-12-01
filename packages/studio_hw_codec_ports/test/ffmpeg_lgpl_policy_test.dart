import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_hw_codec_ports/studio_hw_codec_ports.dart';
import 'package:test/test.dart';

const _lgplBuildconf = '''
  configuration:
    --prefix=/usr
    --enable-gnutls
    --enable-libvpx
    --enable-libopenh264
    --disable-gpl
''';

const _lgplHwaccels = '''
Hardware acceleration methods:
vaapi
videotoolbox
mediacodec
d3d11va
''';

const _lgplEncoders = '''
Encoders:
 V..... = Official fixture
 ------
 V....D h264_vaapi           H.264/AVC (VAAPI) (codec h264)
 V....D hevc_vaapi           H.265/HEVC (VAAPI) (codec hevc)
 V....D h264_videotoolbox    VideoToolbox H.264 Encoder (codec h264)
 V....D hevc_videotoolbox    VideoToolbox H.265 Encoder (codec hevc)
 V....D h264_mediacodec      Android MediaCodec H.264 (codec h264)
 V....D hevc_mediacodec      Android MediaCodec HEVC (codec hevc)
 V....D h264_mf              MediaFoundation H.264 (codec h264)
 V....D hevc_mf              MediaFoundation HEVC (codec hevc)
 V....D libopenh264          OpenH264 H.264 (codec h264)
 V....D libvpx               libvpx VP8 (codec vp8)
 V....D libvpx-vp9           libvpx VP9 (codec vp9)
 V.S... mpeg4                MPEG-4 part 2
''';

const _gplBuildconf = '''
  configuration:
    --prefix=/usr
    --enable-gpl
    --enable-libx264
    --enable-libx265
    --enable-libxvid
''';

const _gplEncoders = '''
Encoders:
 V....D libx264              libx264 H.264
 V....D libx265              libx265 H.265
 V....D libxvid              libxvidcore MPEG-4
 V....D h264_vaapi           H.264/AVC (VAAPI)
 V....D libvpx               libvpx VP8
''';

void main() {
  const parser = FfmpegBuildProbeParser();
  const policy = FfmpegLgplPolicy();

  test('LGPL inventory accepts official hardware encoders', () {
    final inventory = parser.parse(
      buildconf: _lgplBuildconf,
      hwaccels: _lgplHwaccels,
      encoders: _lgplEncoders,
    );
    expect(inventory.gplEnabled, isFalse);
    policy.assessBinary(inventory);
    final selected = policy.select(
      inventory: inventory,
      requestedEncoder: 'h264_videotoolbox',
    );
    expect(selected.encoder, 'h264_videotoolbox');
    expect(selected.executionPath, HwExecutionPath.hardware);
    expect(selected.fallbackReason, isNull);
  });

  test('--enable-gpl and libx264 are refused with HW_CODEC_GPL_FORBIDDEN', () {
    final inventory = parser.parse(
      buildconf: _gplBuildconf,
      hwaccels: 'Hardware acceleration methods:\nvaapi\n',
      encoders: _gplEncoders,
    );
    expect(inventory.gplEnabled, isTrue);
    expect(inventory.gplFlagsFound, contains('--enable-gpl'));
    expect(inventory.gplEncodersFound, contains('libx264'));
    expect(
      () => policy.assessBinary(inventory),
      throwsA(
        isA<StudioException>().having(
          (error) => error.code,
          'code',
          hwCodecGplForbidden,
        ),
      ),
    );
    expect(
      () => policy.select(inventory: inventory, requestedEncoder: 'h264_vaapi'),
      throwsA(
        isA<StudioException>().having(
          (error) => error.code,
          'code',
          'HW_CODEC_GPL_FORBIDDEN',
        ),
      ),
    );
  });

  test('requesting libx264 on a clean binary is still forbidden', () {
    final inventory = parser.parse(
      buildconf: _lgplBuildconf,
      hwaccels: _lgplHwaccels,
      encoders: '$_lgplEncoders\n V....D libx264              libx264\n',
    );
    expect(
      () => policy.select(inventory: inventory, requestedEncoder: 'libx264'),
      throwsA(
        isA<StudioException>().having(
          (error) => error.code,
          'code',
          hwCodecGplForbidden,
        ),
      ),
    );
  });

  test('missing hardware falls back explicitly to an LGPL CPU encoder', () {
    final inventory = parser.parse(
      buildconf: _lgplBuildconf,
      hwaccels: 'Hardware acceleration methods:\n',
      encoders: '''
Encoders:
 V....D libopenh264          OpenH264
 V....D libvpx               libvpx VP8
''',
    );
    final selected = policy.select(
      inventory: inventory,
      requestedEncoder: 'h264_vaapi',
      vaapiRenderNodePresent: false,
    );
    expect(selected.encoder, 'libopenh264');
    expect(selected.executionPath, HwExecutionPath.cpuFallback);
    expect(selected.isHardware, isFalse);
    expect(selected.fallbackReason, contains('VAAPI render node absent'));
  });

  test('official LGPL software encoder is an explicit CPU path', () {
    final inventory = parser.parse(
      buildconf: _lgplBuildconf,
      hwaccels: _lgplHwaccels,
      encoders: _lgplEncoders,
    );
    final selected = policy.select(
      inventory: inventory,
      requestedEncoder: 'libvpx-vp9',
      hardwarePreferred: false,
    );
    expect(selected.executionPath, HwExecutionPath.cpuFallback);
    expect(selected.encoder, 'libvpx-vp9');
    expect(selected.fallbackReason, isNotEmpty);
  });
}
