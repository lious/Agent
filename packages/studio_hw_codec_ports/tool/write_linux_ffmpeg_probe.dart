import 'dart:io';

import 'package:studio_hw_codec_ports/studio_hw_codec_ports_io.dart';

/// Writes the live host probe into the increment evidence bundle.
void main() async {
  final probe = LinuxFfmpegHostProbe();
  final report = await probe.run();
  final file = File(
    '${Directory.current.path}/../../docs/implementation/evidence/'
    's10-ffmpeg-lgpl-hw-codec-ports-v1/linux-ffmpeg-probe.json',
  );
  probe.writeJson(report, file);
  stdout.writeln(
    'wrote ${file.path} gplEnabled=${report.gplEnabled} '
    'refusal=${report.refusalCode} '
    'renderNodePresent=${report.renderNodePresent} '
    'vaapiUsable=${report.vaapiUsableOnThisHost}',
  );
}
