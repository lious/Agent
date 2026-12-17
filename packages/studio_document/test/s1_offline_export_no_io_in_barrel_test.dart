import 'dart:io';

import 'package:test/test.dart';

void main() {
  test('studio_document barrel does not directly import dart:io; offline encode is conditional',
      () {
    final root = Directory.current.path.contains('studio_document')
        ? Directory.current.path
        : '${Directory.current.path}/packages/studio_document';
    final barrel = File('$root/lib/studio_document.dart').readAsStringSync();
    expect(barrel.contains("import 'dart:io'"), isFalse);
    expect(barrel.contains('s1_offline_program_frame_export.dart'), isTrue);

    final shim = File('$root/lib/s1_offline_program_frame_export.dart')
        .readAsStringSync();
    expect(
      shim.contains('dart.library.io'),
      isTrue,
      reason: 'offline encode must be conditional so Web does not pull dart:io',
    );
    expect(shim.contains("import 'dart:io'"), isFalse);

    final ioFile =
        File('$root/lib/src/s1_offline_program_frame_export_io.dart');
    final stubFile =
        File('$root/lib/src/s1_offline_program_frame_export_stub.dart');
    expect(ioFile.existsSync(), isTrue);
    expect(stubFile.existsSync(), isTrue);
    expect(ioFile.readAsStringSync().contains("import 'dart:io'"), isTrue);
    expect(stubFile.readAsStringSync().contains("import 'dart:io'"), isFalse);
  });
}
