import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_demo/linux_hw_codec_probe_delegate.dart';
import 'package:studio_editor_ui/hw_codec_diagnostics_panel.dart';
import 'package:studio_hw_codec_ports/studio_hw_codec_ports.dart';
import 'package:studio_hw_codec_ports/studio_hw_codec_ports_io.dart';

Future<FfmpegProcessOutput> _gplRunner(
  String executable,
  List<String> arguments,
) async {
  if (arguments.contains('-version')) {
    return const FfmpegProcessOutput(
      exitCode: 0,
      stdout: 'ffmpeg version 7.1.5-test Copyright (c) 2000-2025\n',
      stderr: '',
    );
  }
  if (arguments.contains('-buildconf')) {
    return const FfmpegProcessOutput(
      exitCode: 0,
      stdout: simulatedGplBuildconf,
      stderr: '',
    );
  }
  if (arguments.contains('-hwaccels')) {
    return const FfmpegProcessOutput(
      exitCode: 0,
      stdout: simulatedHwaccels,
      stderr: '',
    );
  }
  if (arguments.contains('-encoders')) {
    return const FfmpegProcessOutput(
      exitCode: 0,
      stdout: simulatedGplEncoders,
      stderr: '',
    );
  }
  return const FfmpegProcessOutput(exitCode: 1, stdout: '', stderr: 'unknown');
}

void main() {
  late Directory emptyRender;

  setUp(() {
    emptyRender = Directory.systemTemp.createTempSync('studio-hw-codec-ui-');
  });

  tearDown(() {
    if (emptyRender.existsSync()) emptyRender.deleteSync(recursive: true);
  });

  test(
    'injected runner reports GPL taint and never marks commercial compliance passed',
    () async {
      final delegate = LinuxHwCodecProbeDelegate(
        runner: _gplRunner,
        renderDeviceDirectory: emptyRender.path,
      );
      final gated = await delegate.probe(requireLgplOnly: true);
      expect(gated.liveHostProbe, isFalse);
      expect(gated.gplEnabled, isTrue);
      expect(gated.refusalCode, hwCodecGplForbidden);
      expect(gated.vaapiUsableOnThisHost, isFalse);
      expect(gated.renderNodePresent, isFalse);
      expect(gated.commercialCompliancePassed, isFalse);
      expect(gated.inventory, isNotNull);

      final dev = await delegate.probe(requireLgplOnly: false);
      expect(dev.gplEnabled, isTrue);
      expect(dev.refusalCode, isNull);
      expect(dev.commercialCompliancePassed, isFalse);
      expect(
        dev.notes.join(' '),
        contains('never marks commercial LGPL compliance as passed'),
      );
    },
  );
}
