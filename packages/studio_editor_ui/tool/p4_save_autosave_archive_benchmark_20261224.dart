// P4 standalone CLI benchmark (large payload >= 1 GiB).
// Usage (from packages/studio_editor_ui):
//   dart run tool/p4_save_autosave_archive_benchmark_20261224.dart --original-mib=1024 [--out=FILE]
import 'dart:convert';
import 'dart:io';

import 'p4_benchmark_harness_20261224.dart';

Future<void> main(List<String> args) async {
  var originalMiB = 1024;
  var saveIterations = 40;
  var unpackIterations = 3;
  String? out;
  for (final a in args) {
    if (a.startsWith('--original-mib=')) {
      originalMiB = int.parse(a.substring('--original-mib='.length));
    } else if (a.startsWith('--save-iterations=')) {
      saveIterations = int.parse(a.substring('--save-iterations='.length));
    } else if (a.startsWith('--unpack-iterations=')) {
      unpackIterations = int.parse(a.substring('--unpack-iterations='.length));
    } else if (a.startsWith('--out=')) {
      out = a.substring('--out='.length);
    }
  }
  final report = await runP4Benchmarks(
    originalMiB: originalMiB,
    saveIterations: saveIterations,
    unpackIterations: unpackIterations,
    log: (m) => stderr.writeln('[p4] $m'),
  );
  report['environment'] = environmentInfo();
  final json = const JsonEncoder.withIndent('  ').convert(report);
  if (out != null) {
    File(out).writeAsStringSync(json);
  }
  stdout.writeln(json);
}
