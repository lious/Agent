/// Desktop-only Linux FFmpeg / VAAPI host probe delegate.
/// This library imports dart:io via studio_hw_codec_ports_io and
/// must not be imported by apps/studio_web or the web-safe editor
/// panel library.
library;

import 'package:studio_editor_ui/hw_codec_diagnostics_panel.dart';
import 'package:studio_hw_codec_ports/studio_hw_codec_ports.dart';
import 'package:studio_hw_codec_ports/studio_hw_codec_ports_io.dart';

final class LinuxHwCodecProbeDelegate implements HwCodecHostProbeDelegate {
  const LinuxHwCodecProbeDelegate({
    this.executable = 'ffmpeg',
    this.renderDeviceDirectory = '/dev/dri',
    this.runner,
  });

  final String executable;
  final String renderDeviceDirectory;
  final FfmpegProcessRunner? runner;

  @override
  Future<HwCodecProbeSnapshot> probe({required bool requireLgplOnly}) async {
    final host = LinuxFfmpegHostProbe(
      executable: executable,
      renderDeviceDirectory: renderDeviceDirectory,
      policy: FfmpegLgplPolicy(requireLgplOnly: requireLgplOnly),
      runner: runner,
    );
    final report = await host.run();
    final inventory = const FfmpegBuildProbeParser().parse(
      buildconf: report.rawBuildconf,
      hwaccels: report.rawHwaccels,
      encoders: [
        'Encoders:',
        for (final name in report.encoders) ' V....D $name',
      ].join('\n'),
    );
    return HwCodecProbeSnapshot(
      hostLabel: 'Linux host probe (${report.executable})',
      hostProbeAvailable: true,
      liveHostProbe: runner == null,
      executable: report.executable,
      versionLine: report.versionLine,
      gplEnabled: report.gplEnabled,
      refusalCode: report.refusalCode,
      vaapiUsableOnThisHost: report.vaapiUsableOnThisHost,
      renderNodePresent: report.renderNodePresent,
      hwaccels: report.hwaccels,
      hardwareEncodersFound: report.hardwareEncodersFound,
      lgplFallbacksFound: report.lgplFallbacksFound,
      gplEncodersFound: report.gplEncodersFound,
      gplFlagsFound: report.gplFlagsFound,
      notes: [
        ...report.notes,
        'commercialCompliancePassed remains false: this UI never marks commercial LGPL compliance as passed.',
        'I-016–I-019 remain planned.',
      ],
      inventory: inventory,
    );
  }
}
