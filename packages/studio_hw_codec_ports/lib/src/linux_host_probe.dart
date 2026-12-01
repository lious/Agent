/// Live Linux FFmpeg / VAAPI render-node probe. This library imports
/// dart:io and is not part of the web-safe barrel.
library;

import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';

import 'policy.dart';

typedef FfmpegProcessRunner = Future<FfmpegProcessOutput> Function(
  String executable,
  List<String> arguments,
);

final class FfmpegProcessOutput {
  const FfmpegProcessOutput({
    required this.exitCode,
    required this.stdout,
    required this.stderr,
  });

  final int exitCode;
  final String stdout;
  final String stderr;
}

final class LinuxFfmpegProbeReport {
  const LinuxFfmpegProbeReport({
    required this.executable,
    required this.versionLine,
    required this.buildconfExitCode,
    required this.hwaccelsExitCode,
    required this.encodersExitCode,
    required this.rawBuildconf,
    required this.rawHwaccels,
    required this.hwaccels,
    required this.encoders,
    required this.configurationFlags,
    required this.gplEnabled,
    required this.gplFlagsFound,
    required this.gplEncodersFound,
    required this.hardwareEncodersFound,
    required this.lgplFallbacksFound,
    required this.renderNodes,
    required this.renderNodePresent,
    required this.vaapiListedInHwaccels,
    required this.vaapiEncoderPresent,
    required this.vaapiUsableOnThisHost,
    required this.commercialDistributionAllowed,
    required this.refusalCode,
    required this.notes,
  });

  final String executable;
  final String versionLine;
  final int buildconfExitCode, hwaccelsExitCode, encodersExitCode;
  final String rawBuildconf, rawHwaccels;
  final List<String> hwaccels, encoders, configurationFlags;
  final bool gplEnabled;
  final List<String> gplFlagsFound, gplEncodersFound;
  final List<String> hardwareEncodersFound, lgplFallbacksFound;
  final List<String> renderNodes;
  final bool renderNodePresent, vaapiListedInHwaccels, vaapiEncoderPresent;
  final bool vaapiUsableOnThisHost, commercialDistributionAllowed;
  final String? refusalCode;
  final List<String> notes;

  Map<String, Object?> toJson() => {
    'executable': executable,
    'versionLine': versionLine,
    'buildconfExitCode': buildconfExitCode,
    'hwaccelsExitCode': hwaccelsExitCode,
    'encodersExitCode': encodersExitCode,
    'rawBuildconf': rawBuildconf,
    'rawHwaccels': rawHwaccels,
    'configurationFlags': configurationFlags,
    'hwaccels': hwaccels,
    'encoders': encoders,
    'gplEnabled': gplEnabled,
    'gplFlagsFound': gplFlagsFound,
    'gplEncodersFound': gplEncodersFound,
    'hardwareEncodersFound': hardwareEncodersFound,
    'lgplFallbacksFound': lgplFallbacksFound,
    'renderNodes': renderNodes,
    'renderNodePresent': renderNodePresent,
    'vaapiListedInHwaccels': vaapiListedInHwaccels,
    'vaapiEncoderPresent': vaapiEncoderPresent,
    'vaapiUsableOnThisHost': vaapiUsableOnThisHost,
    'commercialDistributionAllowed': commercialDistributionAllowed,
    'refusalCode': refusalCode,
    'notes': notes,
  };
}

/// Executes `ffmpeg -buildconf`, `ffmpeg -hwaccels`, `ffmpeg -encoders`
/// and inspects `/dev/dri/renderD*` on the host. Results are recorded
/// honestly; a GPL-configured binary is refused for commercial
/// distribution when [FfmpegLgplPolicy.requireLgplOnly] is true.
final class LinuxFfmpegHostProbe {
  LinuxFfmpegHostProbe({
    this.executable = 'ffmpeg',
    this.renderDeviceDirectory = '/dev/dri',
    this.policy = const FfmpegLgplPolicy(),
    FfmpegProcessRunner? runner,
  }) : runner = runner ?? _runProcess;

  final String executable;
  final String renderDeviceDirectory;
  final FfmpegLgplPolicy policy;
  final FfmpegProcessRunner runner;

  static Future<FfmpegProcessOutput> _runProcess(
    String executable,
    List<String> arguments,
  ) async {
    final result = await Process.run(executable, arguments);
    return FfmpegProcessOutput(
      exitCode: result.exitCode,
      stdout: result.stdout is String
          ? result.stdout as String
          : utf8.decode(result.stdout as List<int>),
      stderr: result.stderr is String
          ? result.stderr as String
          : utf8.decode(result.stderr as List<int>),
    );
  }

  Future<LinuxFfmpegProbeReport> run() async {
    final version = await runner(executable, ['-hide_banner', '-version']);
    final buildconf = await runner(executable, ['-hide_banner', '-buildconf']);
    final hwaccels = await runner(executable, ['-hide_banner', '-hwaccels']);
    final encoders = await runner(executable, ['-hide_banner', '-encoders']);
    final versionText = _combined(version);
    final buildconfText = _combined(buildconf);
    final hwaccelsText = _combined(hwaccels);
    final encodersText = _combined(encoders);
    final inventory = const FfmpegBuildProbeParser().parse(
      buildconf: buildconfText,
      hwaccels: hwaccelsText,
      encoders: encodersText,
    );
    String? refusal;
    var allowed = true;
    try {
      policy.assessBinary(inventory);
    } on StudioException catch (error) {
      refusal = error.code;
      allowed = false;
    }
    final nodes = _renderNodes();
    final vaapiAccel = inventory.hwaccels.contains('vaapi');
    final vaapiEnc =
        inventory.encoders.contains('h264_vaapi') ||
        inventory.encoders.contains('hevc_vaapi');
    final usable = vaapiAccel && vaapiEnc && nodes.isNotEmpty && allowed;
    final notes = <String>[
      if (inventory.gplEnabled) 'Host FFmpeg is GPL-configured and is not approved for LGPL-only commercial distribution.',
      if (nodes.isEmpty) 'VAAPI render node is absent in this headless VM (/dev/dri/renderD* missing).',
      if (vaapiAccel && vaapiEnc && nodes.isEmpty) 'h264_vaapi/hevc_vaapi are listed by ffmpeg but cannot be used without a render node. This is not a hardware-path claim.',
      if (!allowed && refusal != null)
        'FfmpegLgplPolicy(requireLgplOnly: true) refused the host binary with $refusal.',
    ];
    final versionLine = versionText
        .split('\n')
        .map((line) => line.trim())
        .firstWhere((line) => line.isNotEmpty, orElse: () => '');
    return LinuxFfmpegProbeReport(
      executable: executable,
      versionLine: versionLine,
      buildconfExitCode: buildconf.exitCode,
      hwaccelsExitCode: hwaccels.exitCode,
      encodersExitCode: encoders.exitCode,
      rawBuildconf: buildconfText,
      rawHwaccels: hwaccelsText,
      hwaccels: _sorted(inventory.hwaccels),
      encoders: _sorted(inventory.encoders),
      configurationFlags: _sorted(inventory.configurationFlags),
      gplEnabled: inventory.gplEnabled,
      gplFlagsFound: _sorted(inventory.gplFlagsFound),
      gplEncodersFound: _sorted(inventory.gplEncodersFound),
      hardwareEncodersFound: _sorted(inventory.hardwareEncodersFound),
      lgplFallbacksFound: _sorted(inventory.lgplFallbacksFound),
      renderNodes: nodes,
      renderNodePresent: nodes.isNotEmpty,
      vaapiListedInHwaccels: vaapiAccel,
      vaapiEncoderPresent: vaapiEnc,
      vaapiUsableOnThisHost: usable,
      commercialDistributionAllowed: allowed,
      refusalCode: refusal,
      notes: notes,
    );
  }

  void writeJson(LinuxFfmpegProbeReport report, File file) {
    file.parent.createSync(recursive: true);
    const encoder = JsonEncoder.withIndent('  ');
    file.writeAsStringSync('${encoder.convert(report.toJson())}\n');
  }

  List<String> _renderNodes() {
    final dir = Directory(renderDeviceDirectory);
    if (!dir.existsSync()) return const [];
    final nodes = [
      for (final entity in dir.listSync(followLinks: false))
        if (entity is File || entity is Link)
          if (RegExp(r'renderD\d+$').hasMatch(entity.path)) entity.path,
    ]..sort();
    return nodes;
  }

  String _combined(FfmpegProcessOutput output) {
    final stdout = output.stdout.trim();
    final stderr = output.stderr.trim();
    if (stdout.isEmpty) return stderr;
    if (stderr.isEmpty) return stdout;
    return '$stdout\n$stderr';
  }

  List<String> _sorted(Iterable<String> items) {
    final list = items.toList()..sort();
    return list;
  }
}
