import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_model_install/studio_model_install.dart';

/// Installs one official pinned pack into a directory outside the git
/// work tree. Default pack is whisper-base@1.0.0. Pass
/// `--pack demucs-htdemucs@1.0.0` for the 4.48 official pin,
/// `--pack realesrgan-x4plus@1.0.0` for the 4.50 official pin, or
/// `--pack kokoro-82m@1.0.0` for the 4.52 official pin,
/// `--pack cosyvoice2-0.5b@1.0.0` for the 4.54 official snapshot pin,
/// `--pack mobilesam-vit-t@1.0.0` for the 4.56 official pin,
/// `--pack sam2.1-hiera-tiny@1.0.0` for the 4.58 official pin,
/// `--pack birefnet-general@1.0.0` for the 4.60 official pin, or
/// `--pack lama-big@1.0.0` for the 4.62 official pin, or
/// `--pack qwen3-1.7b@1.0.0` for the 4.64 official pin, or
/// `--pack acestep-1.5@1.0.0` for the 4.66 official snapshot pin, or
/// `--pack yue2-3b@1.0.0` for the 4.68 official snapshot pin.
void main(List<String> args) async {
  String packId = packWhisperBase;
  var root = defaultStudioModelPackRoot;
  for (var i = 0; i < args.length; i++) {
    final arg = args[i];
    if (arg == '--pack' && i + 1 < args.length) {
      packId = args[++i];
    } else if (arg == '--root' && i + 1 < args.length) {
      root = args[++i];
    } else if (arg == '--help' || arg == '-h') {
      stdout.writeln(
        'usage: install_official_pack.dart [--pack id] [--root path]',
      );
      return;
    } else {
      stderr.writeln('unknown argument: $arg');
      exitCode = 2;
      return;
    }
  }
  final pin = officialStudioPackPins[packId];
  if (pin == null) {
    stderr.writeln('no official pin for $packId');
    exitCode = 2;
    return;
  }
  stdout.writeln('installing ${pin.packId} ${pin.filename}');
  stdout.writeln('url ${pin.payloadUrl}');
  stdout.writeln('size ${pin.sizeBytes}');
  stdout.writeln('sha256 ${pin.digestSha256}');
  stdout.writeln('root $root');
  try {
    final record = await installOfficialPack(
      pin: pin,
      packRoot: Directory(root),
    );
    stdout.writeln('state ${record.state}');
    stdout.writeln('licenseStatus ${record.licenseStatus}');
    stdout.writeln('warnings ${record.warnings.join(',')}');
    stdout.writeln('grantRef ${record.grantRef ?? ''}');
    stdout.writeln('artifactPath ${record.artifactPath ?? ''}');
    stdout.writeln('digestSha256 ${record.digestSha256}');
    if (pin.isSnapshot) {
      stdout.writeln('snapshot files ${pin.artifacts.length}');
      for (final artifact in pin.artifacts) {
        stdout.writeln(
          'file ${artifact.relativePath} ${artifact.sizeBytes} '
          '${artifact.digestSha256}',
        );
      }
    }
    if (!record.installed) {
      exitCode = 1;
    }
  } on StudioException catch (error) {
    stderr.writeln('${error.code} at ${error.path}');
    exitCode = 1;
  }
}
