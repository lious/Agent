import 'dart:io';

import 'package:studio_hw_codec_ports/studio_hw_codec_ports.dart';
import 'package:studio_hw_codec_ports/studio_hw_codec_ports_io.dart';
import 'package:test/test.dart';

void main() {
  test(
    'live Linux FFmpeg probe records GPL taint and missing VAAPI node',
    () async {
      final probe = LinuxFfmpegHostProbe();
      final report = await probe.run();
      expect(report.buildconfExitCode, 0);
      expect(report.hwaccelsExitCode, 0);
      expect(report.encodersExitCode, 0);
      expect(report.versionLine.toLowerCase(), contains('ffmpeg'));
      // This cloud box ships Debian's GPL FFmpeg and has no /dev/dri.
      expect(report.gplEnabled, isTrue);
      expect(report.gplFlagsFound, contains('--enable-gpl'));
      expect(report.commercialDistributionAllowed, isFalse);
      expect(report.refusalCode, hwCodecGplForbidden);
      expect(report.renderNodePresent, isFalse);
      expect(report.renderNodes, isEmpty);
      expect(report.vaapiUsableOnThisHost, isFalse);
      expect(report.notes.join(' '), contains('GPL-configured'));
      expect(report.notes.join(' '), contains('render node'));

      final dir = Directory.systemTemp.createTempSync('studio-ffmpeg-probe-');
      final file = File('${dir.path}/linux-ffmpeg-probe.json');
      probe.writeJson(report, file);
      expect(file.existsSync(), isTrue);
      expect(file.readAsStringSync(), contains('HW_CODEC_GPL_FORBIDDEN'));
      dir.deleteSync(recursive: true);
    },
  );
}
